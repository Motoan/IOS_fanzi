// 作者自建网关（社区/授权/反馈/诊断）客户端
// 实证来源: D:\apkwork\fanziche_v162\decoded\smali\o0\Hm.1.smali（/api/v1/report）
//           Cm.1 / Fm.1 / Jm.1 / Lm.1 / Nm.1 / P1 / ym.3（其余 7 条路径）
//
// 实证事实（Observed）：
//   BASE   https://key.yurui.net.cn
//   METHOD POST，Content-Type: application/json; charset=utf-8
//   HEADER X-RK-Timestamp = String.valueOf(System.currentTimeMillis())
//          X-RK-Nonce     = Om.I0I0OlIO()
//          X-RK-Sign      = Om.I01ollo(path, timestamp + "\n" + nonce + "\n" + bodyJson)
//   响应    X-RK-Resp-Sign 响应签名；body.data.client_session_token
//
// 未确定（Assumed，待实测校准）：
//   1) Om.I01ollo 内部摘要算法与密钥（smali 里只留 "license secret unavailable"，
//      密钥在 NativeVault/librelease_crypto_tool.so 内）——此处按 HMAC-SHA256 实现，
//      签名串顺序  path \n timestamp \n nonce \n body。
//   2) 服务端是否强制校验 X-RK-Sign；若强制，需先从 so 取出 secret 再校准。
import Foundation
import CryptoKit

struct KeyGateway: Sendable {
    static let shared = KeyGateway()

    private let baseURL = URL(string: "https://key.yurui.net.cn")!
    private let session: URLSession

    /// 由 NativeVault 提供；当前留空表示「未取到 secret」，请求只带时间戳与 nonce。
    /// TODO(Assumed): 从 librelease_crypto_tool.so 提取 RK_LICENSE_SECRET 后填入。
    private let signSecret: String = ""

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        session = URLSession(configuration: config)
    }

    // MARK: - 对外接口

    /// POST /api/v1/report —— 同时承担「授权状态查询」（安卓每次进前台都调这个）
    func report(_ body: LicenseReportRequest) async throws -> LicenseStatus {
        try await post("/api/v1/report", body: body)
    }

    func roadmapList(phone: String, vin: String?) async throws -> RoadmapListResponse {
        try await post("/api/v1/roadmap/list",
                       body: RoadmapListRequest(phone: phone, vin: vin))
    }

    func roadmapCreate(phone: String, vin: String?, title: String, description: String) async throws -> JSONValue {
        var request = RoadmapCreateRequest(phone: phone, vin: vin, description: description, title: title)
        request.title = title
        return try await post("/api/v1/roadmap/create", body: request)
    }

    func roadmapVote(phone: String, vin: String?, featureId: Int64, vote: Int) async throws -> RoadmapVoteResponse {
        try await post("/api/v1/roadmap/vote",
                       body: RoadmapVoteRequest(phone: phone, vin: vin, featureId: featureId, vote: vote))
    }

    func chatList(phone: String, vin: String, markRead: Bool) async throws -> ChatListResponse {
        try await post("/api/v1/chat/list",
                       body: ChatListRequest(phone: phone, vin: vin, markRead: markRead))
    }

    func feedback(_ body: FeedbackRequest) async throws -> JSONValue {
        try await post("/api/v1/feedback", body: body)
    }

    func diagLog(_ body: DiagLogRequest) async throws -> JSONValue {
        try await post("/api/v1/diag-log", body: body)
    }

    func claimBonus(phone: String, vin: String, tier: String) async throws -> LicenseStatus {
        try await post("/api/v1/claim-bonus",
                       body: ClaimBonusRequest(phone: phone, vin: vin, tier: tier))
    }

    // MARK: - 传输

    private func post<T: Decodable, B: Encodable>(_ path: String, body: B) async throws -> T {
        let payload = try JSONEncoder().encode(body)
        let payloadText = String(data: payload, encoding: .utf8) ?? "{}"

        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        for (key, value) in Self.signHeaders(path: path, bodyText: payloadText, secret: signSecret) {
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.httpBody = payload

        RLog("KEY 请求 \(path) body=\(String(payloadText.prefix(300)))")

        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let text = String(data: data, encoding: .utf8) ?? ""
        RLog("KEY 响应 \(path) http=\(status) len=\(data.count) body=\(String(text.prefix(400)))")

        guard (200..<300).contains(status) else {
            throw APIError.unacceptableStatus(status)
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        if let value = try? decoder.decode(T.self, from: data) {
            return value
        }
        // 部分接口把业务体再包一层 data
        if let envelope = try? JSONDecoder().decode(JSONValue.self, from: data),
           let inner = envelope["data"], inner != .null,
           let innerData = try? JSONEncoder().encode(inner),
           let value = try? decoder.decode(T.self, from: innerData) {
            return value
        }
        throw APIError.decoding(DecodingError.dataCorrupted(
            .init(codingPath: [], debugDescription: "KEY \(path) 响应无法解析")))
    }

    /// 请求签名头（算法 Assumed，见文件头注释）
    static func signHeaders(path: String, bodyText: String, secret: String) -> [String: String] {
        let timestamp = String(Int64(Date().timeIntervalSince1970 * 1000))
        let nonce = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        guard !secret.isEmpty else {
            return ["X-RK-Timestamp": timestamp, "X-RK-Nonce": nonce]
        }
        let canonical = "\(path)\n\(timestamp)\n\(nonce)\n\(bodyText)"
        let sign = hmacSHA256Hex(key: secret, message: canonical)
        return ["X-RK-Timestamp": timestamp, "X-RK-Nonce": nonce, "X-RK-Sign": sign]
    }

    static func hmacSHA256Hex(key: String, message: String) -> String {
        let symmetric = SymmetricKey(data: Data(key.utf8))
        let mac = HMAC<SHA256>.authenticationCode(for: Data(message.utf8), using: symmetric)
        return mac.map { String(format: "%02x", $0) }.joined()
    }
}
