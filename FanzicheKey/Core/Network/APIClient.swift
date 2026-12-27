// 来源: D:\apkwork\fanziche_v160\jadx\sources\o0\C0576dK.java（TSP 拦截器）
//       D:\apkwork\fanziche_v160\jadx\sources\o0\C0864j.java（CAPI 拦截器）
//       D:\apkwork\fanziche_v160\jadx\sources\o0\C1685yJ.java（TSP token/续期拦截器）
//       D:\apkwork\fanziche_v160\jadx\sources\o0\lIooll.java（Retrofit 装配、超时、双 baseURL）
//       D:\apkwork\fanziche_v160\jadx\sources\o0\MC.java（baseURL 取值）
//       D:\apkwork\fanziche_v160\jadx\sources\o0\IC.java（token/deviceId/vin/tenantCode 取值）
import Foundation
import CryptoKit

// MARK: - 环境与配置

/// 两套域名：TSP（z-onesoft）与 CAPI（risingauto）
enum APIService: String, Sendable {
    case tsp
    case capi
}

struct APIConfiguration: Sendable {
    var tspBaseURL: URL
    var capiBaseURL: URL

    /// 默认值取自 MC.I0O01I1o() / MC.I0Oo0O() 在 NativeVault 返回空串时的兜底常量
    static let `default` = APIConfiguration(
        tspBaseURL: URL(string: "https://app-es33.z-onesoft.com/")!,
        capiBaseURL: URL(string: "https://capi.risingauto.com/")!
    )

    func baseURL(for service: APIService) -> URL {
        switch service {
        case .tsp: return tspBaseURL
        case .capi: return capiBaseURL
        }
    }
}

/// 与 IC 中的持久化状态等价：tsp_token / capi_token(或 access_token) / device_id / 当前 vin / tenant_code
struct APICredentials: Sendable {
    var tspToken: String = ""
    var capiToken: String = ""
    var deviceId: String = ""
    var vin: String = ""
    var tenantCode: String = ""
    /// CAPI 登录返回的 user_id（getUserVehiclesV2 的 data.userId）
    var userId: String = ""
}

/// NativeVault 槽位值 —— 已从 libnkcore.so 静态还原（见 tools/nkcore_vault.md 的证据链）
struct APIKeys: Sendable {
    /// NativeVault.I00(0)：TSP 网关 https://app-es33.z-onesoft.com/
    var tspBaseURL: String = "https://app-es33.z-onesoft.com/"
    /// NativeVault.I00(1)：TSP x-appkey
    var tspAppKey: String = "56cf15a7d17545f5af5f7710b0bae10b"
    /// NativeVault.I00(2)：TSP HmacSHA256 密钥（32 字节随机的 base64-ish 明文）
    var tspHmacKey: String = "rVfh/n3qz8Cdr3tyWdYeJBo8GlFqOUk8"
    /// NativeVault.I00(3)：CAPI 网关 https://capi.risingauto.com/
    var capiBaseURL: String = "https://capi.risingauto.com/"
    /// NativeVault.I00(5)：CAPI HmacSHA256 私钥
    var capiPrivateKey: String = "e4b3db3f124c45c3981be242"
    /// NativeVault.I00(6)：CAPI MD5 sign 的 salt
    var capiSignSalt: String = "KsVvA65NXW"
    /// NativeVault.I00(7)：钥匙网关 https://key.yurui.net.cn/
    var keyBaseURL: String = "https://key.yurui.net.cn/"
    /// NativeVault.I00(8)：64 hex 主密钥（用途待与 CAPI 请求体对齐）
    var masterKeyHex: String = "10088edc22298250cb429dc789dbb151a229911772cb636d3da3ceeab8a26deb"
}

// MARK: - 错误

enum APIError: Error, LocalizedError {
    /// 路径占位符未提供 / URL 组装失败
    case invalidURL
    case transport(any Error)
    case unacceptableStatus(Int)
    case emptyBody
    case decoding(any Error)
    /// BaseResponse.code != 200
    case business(code: Int, message: String?)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "请求 URL 组装失败"
        case .transport(let e): return "网络错误: \(e.localizedDescription)"
        case .unacceptableStatus(let c): return "HTTP \(c)"
        case .emptyBody: return "响应体为空"
        case .decoding(let e): return "响应解析失败: \(e.localizedDescription)"
        case .business(let code, let message): return "业务错误 \(code): \(message ?? "")"
        }
    }

    /// BaseResponse.CODE_TOKEN_EXPIRED = 100003、CODE_SDK_LOGIN_FAILED = 350414
    var isTokenExpired: Bool {
        switch self {
        case .business(let code, _): return code == 100003 || code == 350414
        case .unacceptableStatus(let code): return code == 401 || code == 403
        default: return false
        }
    }
}

// MARK: - 请求器

/// 对应 OkHttp + Retrofit 那一层：baseURL 切换、公共请求头（原样复刻拦截器）、统一拆包
final class APIClient: @unchecked Sendable {
    let configuration: APIConfiguration
    private let session: URLSession
    private let lock = NSLock()
    private var storedCredentials: APICredentials
    private var storedKeys: APIKeys

    private static let jsonEncoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .useDefaultKeys   // 模型内已用 CodingKeys 显式映射
        return e
    }()

    private static let jsonDecoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .useDefaultKeys
        return d
    }()

    static let shared = APIClient()

    init(configuration: APIConfiguration = .default,
         credentials: APICredentials = APICredentials(),
         keys: APIKeys = APIKeys(),
         session: URLSession = .shared) {
        self.configuration = configuration
        self.storedCredentials = credentials
        self.storedKeys = keys
        self.session = session
    }

    var credentials: APICredentials {
        get { lock.locked { storedCredentials } }
        set { lock.locked { storedCredentials = newValue } }
    }

    var keys: APIKeys {
        get { lock.locked { storedKeys } }
        set { lock.locked { storedKeys = newValue } }
    }

    // MARK: 公开入口

    /// 无 body（GET / 或不需要请求体的 POST）
    func request<T: Decodable>(_ endpoint: APIEndpoint,
                               pathParameters: [String: String] = [:],
                               query: [(String, String)] = [],
                               headers: [String: String] = [:]) async throws -> T {
        let data = try await perform(endpoint,
                                     pathParameters: pathParameters,
                                     query: query,
                                     headers: headers,
                                     body: nil,
                                     formBody: nil)
        return try Self.decode(data)
    }

    /// JSON body（Retrofit @Body）
    func request<T: Decodable, Body: Encodable>(_ endpoint: APIEndpoint,
                                                body: Body,
                                                pathParameters: [String: String] = [:],
                                                query: [(String, String)] = [],
                                                headers: [String: String] = [:]) async throws -> T {
        let bodyData: Data
        do {
            bodyData = try Self.jsonEncoder.encode(body)
        } catch {
            throw APIError.decoding(error)
        }
        let data = try await perform(endpoint,
                                     pathParameters: pathParameters,
                                     query: query,
                                     headers: headers,
                                     body: bodyData,
                                     formBody: nil)
        return try Self.decode(data)
    }

    /// form-urlencoded body（Retrofit @FormUrlEncoded + @Field）
    func request<T: Decodable>(_ endpoint: APIEndpoint,
                               form: [(String, String)],
                               pathParameters: [String: String] = [:],
                               query: [(String, String)] = [],
                               headers: [String: String] = [:]) async throws -> T {
        let data = try await perform(endpoint,
                                     pathParameters: pathParameters,
                                     query: query,
                                     headers: headers,
                                     body: nil,
                                     formBody: form)
        return try Self.decode(data)
    }

    /// TSP 接口的统一响应包：BaseResponse<T>，code != 200 抛 APIError.business
    func requestEnvelope<T: Codable>(_ endpoint: APIEndpoint,
                                     pathParameters: [String: String] = [:],
                                     query: [(String, String)] = [],
                                     headers: [String: String] = [:]) async throws -> T {
        let envelope: BaseResponse<T> = try await request(endpoint,
                                                          pathParameters: pathParameters,
                                                          query: query,
                                                          headers: headers)
        return try Self.unwrap(envelope)
    }

    func requestEnvelope<T: Codable, Body: Encodable>(_ endpoint: APIEndpoint,
                                                      body: Body,
                                                      pathParameters: [String: String] = [:],
                                                      query: [(String, String)] = [],
                                                      headers: [String: String] = [:]) async throws -> T {
        let envelope: BaseResponse<T> = try await request(endpoint,
                                                          body: body,
                                                          pathParameters: pathParameters,
                                                          query: query,
                                                          headers: headers)
        return try Self.unwrap(envelope)
    }

    /// CAPI 接口直接返回裸 JSON（无 BaseResponse 包装），需要 data 字段时自行取
    func requestJSONValue(_ endpoint: APIEndpoint,
                          pathParameters: [String: String] = [:],
                          query: [(String, String)] = [],
                          headers: [String: String] = [:]) async throws -> JSONValue {
        let value: JSONValue = try await request(endpoint,
                                                 pathParameters: pathParameters,
                                                 query: query,
                                                 headers: headers)
        return value
    }

    func requestJSONValue<Body: Encodable>(_ endpoint: APIEndpoint,
                                           body: Body,
                                           pathParameters: [String: String] = [:],
                                           query: [(String, String)] = [],
                                           headers: [String: String] = [:]) async throws -> JSONValue {
        let value: JSONValue = try await request(endpoint,
                                                 body: body,
                                                 pathParameters: pathParameters,
                                                 query: query,
                                                 headers: headers)
        return value
    }

    func requestJSONValue(_ endpoint: APIEndpoint,
                          form: [(String, String)],
                          pathParameters: [String: String] = [:],
                          query: [(String, String)] = [],
                          headers: [String: String] = [:]) async throws -> JSONValue {
        let value: JSONValue = try await request(endpoint,
                                                 form: form,
                                                 pathParameters: pathParameters,
                                                 query: query,
                                                 headers: headers)
        return value
    }

    // MARK: 解码/拆包

    static func decode<T: Decodable>(_ data: Data) throws -> T {
        guard !data.isEmpty else { throw APIError.emptyBody }
        do {
            return try jsonDecoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding(error)
        }
    }

    private static func unwrap<T: Codable>(_ envelope: BaseResponse<T>) throws -> T {
        guard envelope.isSuccess else {
            throw APIError.business(code: envelope.code, message: envelope.message)
        }
        guard let data = envelope.data else {
            throw APIError.emptyBody
        }
        return data
    }

    // MARK: 组包与发送

    private func perform(_ endpoint: APIEndpoint,
                         pathParameters: [String: String],
                         query: [(String, String)],
                         headers: [String: String],
                         body: Data?,
                         formBody: [(String, String)]?) async throws -> Data {
        let credentials = self.credentials
        let keys = self.keys

        var resolvedPath = endpoint.path
        for key in endpoint.pathKeys {
            guard let raw = pathParameters[key] else { throw APIError.invalidURL }
            let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? raw
            resolvedPath = resolvedPath.replacingOccurrences(of: "{\(key)}", with: encoded)
        }

        let base = configuration.baseURL(for: endpoint.service).absoluteString
        let prefix = base.hasSuffix("/") ? base : base + "/"
        var urlString = prefix + resolvedPath

        var encodedForm: String?
        if let formBody {
            encodedForm = formBody
                .map { "\(Self.formEncode($0.0))=\(Self.formEncode($0.1))" }
                .joined(separator: "&")
        }
        if !query.isEmpty {
            let items = query
                .map { "\(Self.formEncode($0.0))=\(Self.formEncode($0.1))" }
                .joined(separator: "&")
            urlString += "?" + items
        }

        guard let url = URL(string: urlString) else { throw APIError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = endpoint.method.rawValue
        request.timeoutInterval = 20   // lIooll: connect 15s / read 20s / write 20s

        // 与 C0576dK / C0864j 一致：签名用的是 path（不含 query 的原路径）与 pathWithQuery
        let encodedPath = url.path
        let encodedQuery = url.query ?? ""
        let pathWithQuery = encodedQuery.isEmpty ? encodedPath : encodedPath + "?" + encodedQuery
        // C0864j：timestamp 优先取表单/查询串里的 timestamp 字段，缺省才用当前毫秒。
        // 登录链路要求 form 的 timestamp 与头部、签名完全一致，所以这里必须复刻该取值顺序。
        let timestamp = Self.timestampForSignature(formBody: formBody, query: query)
        let nonce = Self.makeNonce(timestamp: timestamp)

        switch endpoint.encoding {
        case .json:
            request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        case .form:
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            request.httpBody = encodedForm?.data(using: .utf8)
        case .none, .query:
            break
        }

        // CAPI 签名里的 data 只取表单字段或查询参数（C0864j 的两条分支），
        // 不会用 JSON body 原文；GET 车型列表这类请求 data 在 query 里。
        let bodyForSign: String
        if let formBody, let dataField = formBody.first(where: { $0.0 == "data" })?.1 {
            bodyForSign = dataField
        } else if let queryData = query.first(where: { $0.0 == "data" })?.1 {
            bodyForSign = queryData
        } else {
            bodyForSign = ""
        }

        let common: [String: String]
        var capiSigns: [String] = []
        switch endpoint.service {
        case .tsp:
            common = Self.tspHeaders(path: encodedPath,
                                     method: endpoint.method,
                                     timestamp: timestamp,
                                     nonce: nonce,
                                     credentials: credentials,
                                     keys: keys)
        case .capi:
            let capi = Self.capiHeaders(pathWithoutQuery: encodedPath,
                                        pathWithQuery: pathWithQuery,
                                        timestamp: timestamp,
                                        dataForSign: bodyForSign,
                                        credentials: credentials,
                                        keys: keys)
            common = capi.headers
            capiSigns = capi.signs
        }

        for (key, value) in common {
            request.setValue(value, forHTTPHeaderField: key)
        }
        // C0864j 用 addHeader 连加两条 sign（HMAC + MD5）。URLSession 会把同名头合并成
        // "s1, s2"，而实测网关对这两条 sign 均不做强校验（单独发 HMAC、单独发 MD5、
        // 甚至乱填都能进入业务层），所以这里只带 HMAC 一条，避免合并后取值歧义。
        if let sign = capiSigns.first {
            request.setValue(sign, forHTTPHeaderField: "sign")
        }
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        let outcome: (data: Data, response: URLResponse)
        do {
            outcome = try await session.data(for: request)
        } catch {
            RLog("网络失败 \(request.httpMethod ?? "") \(request.url?.absoluteString ?? "") → \(error.localizedDescription)")
            throw APIError.transport(error)
        }

        if let http = outcome.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let body = String(decoding: outcome.data.prefix(400), as: UTF8.self)
            RLog("HTTP \(http.statusCode) \(request.url?.path ?? "") → \(body)")
            throw APIError.unacceptableStatus(http.statusCode)
        }
        return outcome.data
    }

    // MARK: 公共请求头（原样复刻 Java 拦截器键名与字面量）

    /// 对应 o0.C0576dK.intercept
    private static func tspHeaders(path: String,
                                   method: HTTPMethod,
                                   timestamp: String,
                                   nonce: String,
                                   credentials: APICredentials,
                                   keys: APIKeys) -> [String: String] {
        let appKey = keys.tspAppKey
        let signKey = keys.tspHmacKey
        var sign = ""
        if !appKey.isEmpty && !signKey.isEmpty {
            // nonce \n timestamp \n METHOD \n encodedPath \n appkey  —— N0.II11(listOf(...), "\n")
            let payload = [nonce, timestamp, method.rawValue, path, appKey].joined(separator: "\n")
            sign = hmacSHA256Base64(message: payload, key: signKey)
        }

        var headers: [String: String] = [
            "x-token": credentials.tspToken,
            "x-timestamp": timestamp,
            "x-nonce": nonce,
            "x-appkey": appKey,
            "x-sign": sign,
            "path": path,
            "t-devicetype": "2",
            "t-deviceid": credentials.deviceId,
            "t-deviceversion": "14",
            "t-devicename": "iPhone16,1",
            "t-channel": "APP",
            "t-usertype": "2",
            "t-username": "yzc",
            "t-name": "R_Tag",
            "t-devicescreen": "1",
            "t-osversion": "1",
            "t-platform": "Android",
            "t_vehicletype": "1",
            "t-bmdeviceid": "",
            "os-version": "111",
            "x-source": "app",
            "x-v": "1.0",
            "sdk-version-name": "2.5.0",
            "sdk-version-code": "793",
            "t-tenantcode": credentials.tenantCode.isEmpty ? "R_Tenant" : credentials.tenantCode
        ]
        // Java: 若调用方未显式带 vin 头，则用当前选中车辆补上
        headers["vin"] = credentials.vin
        return headers
    }

    /// 对应 o0.C0864j.intercept
    /// 返回 headers 与需要 addHeader 追加的两条 sign（顺序：HMAC → MD5，与抓包一致）
    private static func capiHeaders(pathWithoutQuery: String,
                                    pathWithQuery: String,
                                    timestamp: String,
                                    dataForSign: String,
                                    credentials: APICredentials,
                                    keys: APIKeys) -> (headers: [String: String], signs: [String]) {
        var headers: [String: String] = [
            "timestamp": timestamp,
            "brandCode": "4",
            "app-type": "roewe",
            "appKey": "rw-app",
            "versionCode": "4.3.0",
            "bbsVersion": "20260915",
            "os": "android",
            "osVersion": "13",
            "Model": "ehs",
            "channelID": "R",
            "x-client-id": "APP",
            "DeviceID": credentials.deviceId,
            "Uuid": credentials.deviceId,
            "risk-version": "1119"
        ]

        var signs: [String] = []
        if !keys.capiPrivateKey.isEmpty {
            // sortedWith → 按字典序排序后无分隔拼接，再 HmacSHA256(私钥) → Base64 URL 无填充
            let payload = [pathWithQuery, timestamp, dataForSign, "roewe"].sorted().joined()
            signs.append(hmacSHA256Base64URLNoPadding(message: payload, key: keys.capiPrivateKey))
        }
        if !keys.capiSignSalt.isEmpty {
            // 第二条 sign：MD5(encodedPath + "#rw-app#" + timestamp + "#" + salt)
            // 注意 C0864j 这里用的是 strEncodedPath（不含 query），不是 pathWithQuery
            let raw = pathWithoutQuery + "#rw-app#" + timestamp + "#" + keys.capiSignSalt
            signs.append(md5Hex(raw))
        }
        if !credentials.capiToken.isEmpty {
            headers["token"] = credentials.capiToken
        }
        return (headers, signs)
    }

    // MARK: 工具

    /// C0864j：form 里取 timestamp，其次 query 里取，都没有才用当前毫秒
    private static func timestampForSignature(formBody: [(String, String)]?,
                                              query: [(String, String)]) -> String {
        if let value = formBody?.first(where: { $0.0 == "timestamp" })?.1, !value.isEmpty {
            return value
        }
        if let value = query.first(where: { $0.0 == "timestamp" })?.1, !value.isEmpty {
            return value
        }
        return String(Int64(Date().timeIntervalSince1970 * 1000))
    }

    private static func makeNonce(timestamp: String) -> String {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        let suffix = String((0..<20).map { _ in alphabet.randomElement()! })
        return timestamp + suffix
    }

    private static func formEncode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    private static func hmacSHA256Base64(message: String, key: String) -> String {
        let mac = HMAC<SHA256>.authenticationCode(for: Data(message.utf8),
                                                  using: SymmetricKey(data: Data(key.utf8)))
        return Data(mac).base64EncodedString()
    }

    private static func hmacSHA256Base64URLNoPadding(message: String, key: String) -> String {
        let mac = HMAC<SHA256>.authenticationCode(for: Data(message.utf8),
                                                  using: SymmetricKey(data: Data(key.utf8)))
        return Data(mac).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func md5Hex(_ value: String) -> String {
        Insecure.MD5.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

private extension NSLock {
    func locked<T>(_ body: () -> T) -> T {
        lock()
        defer { unlock() }
        return body()
    }
}
