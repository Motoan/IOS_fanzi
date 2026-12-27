import Foundation
import UIKit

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
    /// CAPI 侧下发的续期凭证（有则可用于静默刷新 TSP token）
    var refreshToken: String? = nil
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
        // 调试用：把完整凭证打到日志（PC 端 iphone_log.txt 可直接复制粘贴复用）
        RLog("【TOKEN-SAVE】phone=\(session.phone) userId=\(session.userId) vin=\(session.vin)")
        RLog("【TOKEN-SAVE】capi=\(session.capiToken)")
        RLog("【TOKEN-SAVE】tsp=\(session.tspToken)")
        RLog("【TOKEN-SAVE】refresh=\(session.refreshToken ?? "-")")
        RLog("【TOKEN-SAVE】deviceId=\(session.deviceId) savedAt=\(session.savedAt)")
    }

    /// 调试用：手工导入已有 token，跳过短信登录
    func saveManual(phone: String, tspToken: String, capiToken: String, vin: String) -> LoginSession {
        let deviceId = deviceId()
        let session = LoginSession(phone: phone,
                                   userId: "",
                                   deviceId: deviceId,
                                   capiToken: capiToken,
                                   tspToken: tspToken,
                                   vin: vin,
                                   vehicles: [LoginVehicle(vin: vin,
                                                           licensePlate: nil,
                                                           saleModelName: nil,
                                                           paintColor: nil,
                                                           modelId: nil,
                                                           paintColorCode: nil,
                                                           roleName: nil,
                                                           isCurrent: true)],
                                   savedAt: Date())
        save(session)
        RLog("【TOKEN-IMPORT】手工导入会话 vin=\(vin) phone=\(phone)")
        return session
    }

    func clear() {
        UserDefaults.standard.removeObject(forKey: Key.session)
    }

    // MARK: 1. 发短信验证码（CAPI + 网易易盾滑块，与 Android 端同一条链路）

    /// 对齐 CapiGetVCodePayload.DEFAULT_NETEASE_CAPTCHA_ID
    static let neteaseCaptchaId = "bac27f5655674a3ebf31d61ad02a2a3a"

    /// validate 由登录页内嵌的易盾滑块 WebView 回调（window.webkit.messageHandlers）
    func sendCode(phone: String, validate: String) async throws {
        guard phone.count == 11, phone.allSatisfy({ $0.isNumber }) else {
            throw LoginError.invalidPhone
        }
        guard !validate.isEmpty else {
            throw LoginError.server(code: -1, message: "滑块校验未完成，请重新验证")
        }
        var credentials = client.credentials
        credentials.deviceId = deviceId()
        client.credentials = credentials

        let timestamp = String(Int64(Date().timeIntervalSince1970 * 1000))
        let payload: [String: Any] = [
            "captchaId": Self.neteaseCaptchaId,
            "mobilePhone": try PhoneCipher.encrypt(phone),
            "NECaptchaValidate": validate
        ]
        let data = try Self.jsonString(payload)
        let response = try await CapiAPI(client: client)
            .graphicVerificationV2(mobile: phone, brandCode: "4", data: data, timestamp: timestamp)

        let sent = response["data"]?["send"]?.stringValue
        RLog("发码(CAPI) \(Self.mask(phone)) → send=\(sent ?? "nil") \(Self.capiMessage(response, fallback: ""))")
        guard sent == "true" else {
            throw LoginError.capi(message: Self.capiMessage(response, fallback: "发送验证码失败"))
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
            // 短信码只对 UAIS（CAPI）有效：TSP 发码池与 UAIS 不同源，退回 TSP smsLogin 只会再报 400
            RLog("登录失败: \(error.localizedDescription)")
            throw error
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
        RLog("token/swap ok userId=\(swap.userId) tspToken=\(swap.token.prefix(12))… refresh=\(swap.refresh?.prefix(8) ?? "-")")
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
                                   savedAt: Date(),
                                   refreshToken: swap.refresh)
        save(session)
        return session
    }

    /// TSP token 过期后静默续期：用本地 capiToken 重新 swap 一枚 zoneToken
    /// 返回 nil 表示 CAPI 侧也失效，此时才需要重新短信登录
    func refreshTspToken() async -> LoginSession? {
        guard let saved = restore(), !saved.capiToken.isEmpty else {
            RLog("【TOKEN-REFRESH】无 capiToken，跳过静默续期")
            return nil
        }
        do {
            let response = try await CapiAPI(client: client)
                .swapToken(types: "2", deviceId: saved.deviceId)
            let data = response["data"]
            guard let token = data?["zoneToken"]?.stringValue, !token.isEmpty else {
                RLog("【TOKEN-REFRESH】swap 未返回 zoneToken: \(Self.capiMessage(response, fallback: "-"))")
                return nil
            }
            var updated = saved
            updated.tspToken = token
            updated.savedAt = Date()
            if let refresh = data?["refreshToken"]?.stringValue, !refresh.isEmpty {
                updated.refreshToken = refresh
            }
            save(updated)
            apply(updated)
            RLog("【TOKEN-REFRESH】续期成功 tsp=\(token)")
            return updated
        } catch {
            RLog("【TOKEN-REFRESH】续期失败: \(error.localizedDescription)")
            return nil
        }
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
        var credentials = client.credentials
        credentials.deviceId = deviceId
        client.credentials = credentials

        // 字段名与取值逐字对齐抓包（Android 指纹），服务端按 appPlatform 决定 token 受众
        let androidPayload: [String: Any] = [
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
        var response = try await CapiAPI(client: client)
            .quickLoginByVcodeV3(mobile: phone, brandCode: "4",
                                 data: try Self.jsonString(androidPayload), timestamp: timestamp)

        var errCode = response["err_resp"]?["code"]?.stringValue ?? ""
        if response["data"]?["loginData"]?["token"]?.stringValue?.isEmpty != false,
           ["14681", "14683"].contains(errCode) {
            // 官方 iOS 3.4.1 用的是 V2：appType=mp4Rapp、platformType=IOS。
            // 只在风控类错误码上切换，避免无谓地多打一次消耗验证码。
            RLog("V3 返回 \(errCode)，改用官方 iOS 的 V2 形态重试")
            let iosPayload: [String: Any] = [
                "appType": "mp4Rapp",
                "deviceId": deviceId,
                "mobile_brand": "Apple",
                "mobile_type": "iPhone",
                "os_version": UIDevice.current.systemVersion,
                "phone": try PhoneCipher.encrypt(phone),
                "phoneName": UIDevice.current.name,
                "platformType": "IOS",
                "sid": "",
                "userInfo": "",
                "uuid": deviceId,
                "vcode": code
            ]
            response = try await CapiAPI(client: client)
                .quickLoginByVcodeV2(mobile: phone, brandCode: "4",
                                     data: try Self.jsonString(iosPayload), timestamp: timestamp)
            errCode = response["err_resp"]?["code"]?.stringValue ?? ""
        }

        let gotToken = (response["data"]?["loginData"]?["token"]?.stringValue?.isEmpty == false)
        RLog("CAPI quickLogin → err=\(errCode.isEmpty ? "-" : errCode) token=\(gotToken == true ? "yes" : "no") msg=\(Self.capiMessage(response, fallback: ""))")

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

    private func swapToken(deviceId: String) async throws -> (token: String, userId: String, refresh: String?) {
        let response = try await CapiAPI(client: client).swapToken(types: "2", deviceId: deviceId)
        let data = response["data"]
        guard let token = data?["zoneToken"]?.stringValue, !token.isEmpty else {
            throw LoginError.capi(message: Self.capiMessage(response, fallback: "换取 TSP token 失败"))
        }
        let refresh = data?["refreshToken"]?.stringValue
        return (token, data?["zoneUserId"]?.stringValue ?? client.credentials.userId, refresh)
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
