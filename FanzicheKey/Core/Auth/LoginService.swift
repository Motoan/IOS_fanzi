import Foundation

// MARK: - 登录模型

/// 车辆摘要（登录链路里只需要展示和切换用到的字段）
struct LoginVehicle: Codable, Identifiable, Sendable {
    var vin: String
    var licensePlate: String?
    var saleModelName: String?
    var paintColor: String?
    var modelId: String?
    var paintColorCode: String?
    var roleName: String?
    var isCurrent: Bool

    var id: String { vin }

    /// 首页/设置页展示用的车型名
    var displayName: String {
        if let saleModelName, !saleModelName.isEmpty { return saleModelName }
        return vin
    }
}

/// 登录成功后落地的会话
struct LoginSession: Codable, Sendable {
    var phone: String
    var userId: String
    var deviceId: String
    /// capi token（换 token、拉车列表用，服务端 expiry ~ 20 天）
    var capiToken: String
    /// TSP 的 zoneToken（带 "Bearer " 前缀），后续全部 TSP 接口的 x-token
    var tspToken: String
    var vin: String
    var vehicles: [LoginVehicle]
    var savedAt: Date
}

enum LoginError: LocalizedError {
    case invalidPhone
    case invalidCode
    case server(code: Int, message: String)
    case capi(message: String)
    case noVehicle

    var errorDescription: String? {
        switch self {
        case .invalidPhone: return "请输入正确的 11 位手机号"
        case .invalidCode: return "请输入收到的短信验证码"
        case .server(_, let message): return message
        case .capi(let message): return message
        case .noVehicle: return "该账号下没有可用车辆"
        }
    }
}

// MARK: - 登录链路

/// 凡子车控 1.6.0 登录链路（全部字段/顺序对齐 Android 抓包）
///
/// 1. `POST TSP car/account/smsCode`            {phone, bussiness:1} → 短信验证码
/// 2. `POST CAPI app-mp/uais/1.0/quickLoginByVcodeV3`
///    form: data=<JSON>&brandCode=4&timestamp=<ms>，data 里的 phone 为 AES 密文
///    → data.loginData.token（capi token）、user_id、expiry_time
/// 3. `GET CAPI app-mp/vowner/1.0/getUserVehiclesV2?data=<JSON>&brandCode=4`
///    带 `token: <capi token>` → data[] 车辆列表
/// 4. `GET CAPI api/validation/toc/token/swap?types=2&deviceId=<d>`
///    带 `token:` 头 → data.zoneToken（"Bearer …"），TSP 全链路 x-token
struct LoginService {

    let client: APIClient

    init(client: APIClient = .shared) {
        self.client = client
    }

    // MARK: UserDefaults 键

    private enum Key {
        static let session = "fz.login.session"
        static let deviceId = "fz.deviceId"
        static let lastPhone = "fz.lastPhone"
    }

    // MARK: 设备号

    /// 首次启动生成 32 位小写 hex，之后固定（CAPI 的 DeviceID / Uuid / swap 的 deviceId 三处一致）
    func deviceId() -> String {
        let defaults = UserDefaults.standard
        if let existing = defaults.string(forKey: Key.deviceId), existing.count == 32 {
            return existing
        }
        var value = ""
        for _ in 0..<16 {
            value += String(format: "%02x", UInt8.random(in: 0...255))
        }
        defaults.set(value, forKey: Key.deviceId)
        return value
    }

    var lastPhone: String {
        UserDefaults.standard.string(forKey: Key.lastPhone) ?? ""
    }

    // MARK: 本地会话

    func restore() -> LoginSession? {
        guard let data = UserDefaults.standard.data(forKey: Key.session) else { return nil }
        return try? JSONDecoder().decode(LoginSession.self, from: data)
    }

    func save(_ session: LoginSession) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        let defaults = UserDefaults.standard
        defaults.set(data, forKey: Key.session)
        defaults.set(session.phone, forKey: Key.lastPhone)
        defaults.set(session.deviceId, forKey: Key.deviceId)
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: Key.session)
    }

    // MARK: 1. 发短信验证码（TSP 通道，无需网易滑块）

    func sendCode(phone: String) async throws {
        guard phone.count == 11, phone.allSatisfy({ $0.isNumber }) else {
            throw LoginError.invalidPhone
        }
        var credentials = client.credentials
        credentials.deviceId = deviceId()
        client.credentials = credentials
        // AuthCodeReq.bussiness 默认 1（极氪/飞凡短信登录业务线），服务端缺省会报 140101
        let envelope: BaseResponse<JSONValue> = try await client.request(
            Endpoints.TSP.requestSmsCode,
            body: AuthCodeReq(phone: phone, bussiness: 1)
        )
        RLog("发码 \(Self.mask(phone)) → code=\(envelope.code) msg=\(envelope.message ?? "")")
        guard envelope.code == 200 else {
            throw LoginError.server(code: envelope.code, message: envelope.message ?? "发送验证码失败")
        }
    }

    // MARK: 2~4. 登录 → 车辆 → 换 TSP token

    func login(phone: String, code: String) async throws -> LoginSession {
        guard phone.count == 11, phone.allSatisfy({ $0.isNumber }) else {
            throw LoginError.invalidPhone
        }
        guard code.count >= 4 else { throw LoginError.invalidCode }

        RLog("登录开始 \(Self.mask(phone)) deviceId=\(deviceId())")
        let deviceId = deviceId()
        do {
            return try await capiLogin(phone: phone, code: code, deviceId: deviceId)
        } catch {
            // TSP 发码池与 UAIS 若不同源，CAPI 会报验证码无效；此时退回 TSP 自己的短信登录
            // （car/account/smsLogin，checked=true 即通过协议校验，服务端不再要求 policyCode）
            RLog("CAPI 登录失败，转 TSP 通道: \(error.localizedDescription)")
            return try await tspLogin(phone: phone, code: code, deviceId: deviceId)
        }
    }

    /// 主通道：CAPI 短信登录 → 车辆列表 → token/swap 换 zoneToken
    private func capiLogin(phone: String, code: String, deviceId: String) async throws -> LoginSession {
        try await quickLogin(phone: phone, code: code, deviceId: deviceId)
        let capiToken = client.credentials.capiToken
        guard !capiToken.isEmpty else { throw LoginError.capi(message: "登录失败：未拿到 capi token") }

        let loginUserId = client.credentials.userId
        let vehicles = try await fetchVehicles(phone: phone, userId: loginUserId)
        RLog("车辆列表 count=\(vehicles.count) vins=\(vehicles.map(\.vin).joined(separator: ","))")
        guard !vehicles.isEmpty else { throw LoginError.noVehicle }

        let swap = try await swapToken(deviceId: deviceId)
        RLog("token/swap ok userId=\(swap.userId) tspToken=\(swap.token.prefix(12))…")
        let chosen = vehicles.first(where: { $0.isCurrent }) ?? vehicles[0]

        var credentials = client.credentials
        credentials.tspToken = swap.token
        credentials.tenantCode = "R_Tenant"
        credentials.vin = chosen.vin
        client.credentials = credentials

        let session = LoginSession(phone: phone,
                                   userId: swap.userId,
                                   deviceId: deviceId,
                                   capiToken: capiToken,
                                   tspToken: swap.token,
                                   vin: chosen.vin,
                                   vehicles: vehicles,
                                   savedAt: Date())
        save(session)
        return session
    }

    /// 备用通道：TSP 短信登录直接拿 accessToken，车辆列表走 TSP currentVehicle
    private func tspLogin(phone: String, code: String, deviceId: String) async throws -> LoginSession {
        var credentials = client.credentials
        credentials.deviceId = deviceId
        client.credentials = credentials

        let body = SecurityVerifyReq(phone: phone,
                                     smsCode: code,
                                     loginPath: 1,
                                     policyCodeList: [],
                                     checked: true,
                                     tenantUid: nil,
                                     vin: nil)
        let info: LoginInfo
        do {
            info = try await client.requestEnvelope(Endpoints.TSP.loginBySms, body: body)
        } catch {
            RLog("TSP smsLogin 失败 → \(error.localizedDescription)")
            throw error
        }
        RLog("TSP smsLogin ok userId=\(info.userId ?? "") token=\(info.accessToken?.prefix(12) ?? "nil")…")
        guard let token = info.accessToken, !token.isEmpty else {
            throw LoginError.server(code: -1, message: "短信登录失败：未返回 accessToken")
        }

        credentials = client.credentials
        credentials.tspToken = token
        credentials.userId = info.userId ?? ""
        credentials.tenantCode = info.tenantCode ?? "R_Tenant"
        client.credentials = credentials

        let list: [VehicleInfo] = try await TspAPI(client: client).getCurrentVehicles()
        let vehicles: [LoginVehicle] = list.compactMap { item in
            guard let vin = item.vin, !vin.isEmpty else { return nil }
            return LoginVehicle(vin: vin,
                                licensePlate: item.licensePlate,
                                saleModelName: item.saleModelName,
                                paintColor: item.paintColor,
                                modelId: item.modelId,
                                paintColorCode: item.paintColorCode,
                                roleName: item.roleName,
                                isCurrent: item.currentVehicleFlag ?? false)
        }
        guard let chosen = vehicles.first(where: { $0.isCurrent }) ?? vehicles.first else {
            throw LoginError.noVehicle
        }

        credentials.vin = chosen.vin
        client.credentials = credentials

        let session = LoginSession(phone: phone,
                                   userId: info.userId ?? "",
                                   deviceId: deviceId,
                                   capiToken: "",
                                   tspToken: token,
                                   vin: chosen.vin,
                                   vehicles: vehicles,
                                   savedAt: Date())
        save(session)
        return session
    }

    /// 恢复会话时把本地 token 灌回请求器
    func apply(_ session: LoginSession) {
        var credentials = client.credentials
        credentials.deviceId = session.deviceId
        credentials.capiToken = session.capiToken
        credentials.tspToken = session.tspToken
        credentials.tenantCode = "R_Tenant"
        credentials.vin = session.vin
        client.credentials = credentials
    }

    // MARK: - CAPI 三步

    private func quickLogin(phone: String, code: String, deviceId: String) async throws {
        let timestamp = String(Int64(Date().timeIntervalSince1970 * 1000))
        // 字段名与取值逐字对齐抓包（Android 指纹），服务端按 appPlatform 决定 token 受众
        let payload: [String: Any] = [
            "appPlatform": "Android",
            "appType": "mp4NRapp",
            "app_version": "飞凡汽车_4.3.0",
            "deviceId": deviceId,
            "mobile_brand": "Redmi",
            "mobile_type": "M2104K10AC",
            "os_version": "13",
            "phone": try PhoneCipher.encrypt(phone),
            "phoneName": "",
            "platformType": "Android",
            "sid": "",
            "userInfo": "",
            "uuid": deviceId,
            "vcode": code
        ]
        let data = try Self.jsonString(payload)

        var credentials = client.credentials
        credentials.deviceId = deviceId
        client.credentials = credentials

        let response = try await CapiAPI(client: client)
            .quickLoginByVcodeV3(mobile: phone, brandCode: "4", data: data, timestamp: timestamp)

        let errCode = response["err_resp"]?["code"]?.stringValue ?? "-"
        let gotToken = (response["data"]?["loginData"]?["token"]?.stringValue?.isEmpty == false)
        RLog("CAPI quickLogin → err=\(errCode) token=\(gotToken == true ? "yes" : "no") msg=\(Self.capiMessage(response, fallback: ""))")

        guard let loginData = response["data"]?["loginData"],
              let token = loginData["token"]?.stringValue,
              !token.isEmpty else {
            throw LoginError.capi(message: Self.capiMessage(response, fallback: "短信登录失败"))
        }

        credentials = client.credentials
        credentials.capiToken = token
        credentials.userId = loginData["user_id"]?.stringValue ?? ""
        client.credentials = credentials
    }

    private func fetchVehicles(phone: String, userId: String) async throws -> [LoginVehicle] {
        let payload: [String: Any] = [
            "phone": try PhoneCipher.encrypt(phone),
            "userId": userId
        ]
        let data = try Self.jsonString(payload)
        let response = try await CapiAPI(client: client)
            .getUserVehiclesV2(data: data, brandCode: "4")

        guard let items = response["data"]?.arrayValue else {
            throw LoginError.capi(message: Self.capiMessage(response, fallback: "获取车辆列表失败"))
        }
        return items.compactMap { item -> LoginVehicle? in
            guard let vin = item["vin"]?.stringValue, !vin.isEmpty else { return nil }
            return LoginVehicle(vin: vin,
                                licensePlate: item["licensePlate"]?.stringValue,
                                saleModelName: item["saleModelName"]?.stringValue,
                                paintColor: item["paintColor"]?.stringValue,
                                modelId: item["modelId"]?.stringValue,
                                paintColorCode: item["paintColorCode"]?.stringValue,
                                roleName: item["roleName"]?.stringValue,
                                isCurrent: item["currentVehicleFlag"]?.boolValue ?? false)
        }
    }

    private func swapToken(deviceId: String) async throws -> (token: String, userId: String) {
        let response = try await CapiAPI(client: client).swapToken(types: "2", deviceId: deviceId)
        let data = response["data"]
        guard let token = data?["zoneToken"]?.stringValue, !token.isEmpty else {
            throw LoginError.capi(message: Self.capiMessage(response, fallback: "换取 TSP token 失败"))
        }
        return (token, data?["zoneUserId"]?.stringValue ?? client.credentials.userId)
    }

    // MARK: - 工具

    /// 日志脱敏：159****8790
    static func mask(_ phone: String) -> String {
        guard phone.count == 11 else { return "***" }
        return phone.prefix(3) + "****" + phone.suffix(4)
    }

    private static func jsonString(_ object: [String: Any]) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: object,
                                              options: [.sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }

    /// CAPI 业务失败时把 err_code / err_message 之类的字段拼成人话
    private static func capiMessage(_ value: JSONValue, fallback: String) -> String {
        // UAIS 常见错误码（抓包实测：14680 验证码错、14682 尝试次数超限、22002 滑块校验失败）
        if let code = value["err_resp"]?["code"]?.stringValue ?? value["err_code"]?.stringValue {
            switch code {
            case "14680": return "验证码有误，请重新输入"
            case "14682": return "验证次数过多，已被风控拦截，请过一段时间再登录"
            case "22002": return "本次登录需要完成安全校验，请稍后重试"
            default: break
            }
        }
        let keys = ["err_message", "err_msg", "errMsg", "message", "msg", "desc"]
        for key in keys {
            if let text = value[key]?.stringValue, !text.isEmpty { return text }
        }
        if let inner = value["err_resp"] {
            for key in keys + ["code"] {
                if let text = inner[key]?.stringValue, !text.isEmpty { return text }
            }
        }
        if let code = value["err_code"]?.intValue ?? value["code"]?.intValue
            ?? value["resultCode"]?.intValue {
            return "\(fallback)（code=\(code)）"
        }
        return fallback
    }
}
