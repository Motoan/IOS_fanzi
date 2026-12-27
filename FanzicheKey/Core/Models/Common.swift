// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\BaseResponse.java
//       D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\BaseBanmaResponse.java
//       D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\EncryptedEnvelope.java
import Foundation

/// 任意 JSON，对应 Java 侧的 kotlinx.serialization.json.JsonObject / JsonElement / JsonPrimitive
/// （TspApiService 中 `BaseResponse<I000>`、CapiApiService 中 `I001oI` 的 data）
enum JSONValue: Codable, Hashable, Sendable {
    case null
    case bool(Bool)
    case int(Int64)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int64.self) {
            self = .int(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "无法识别的 JSON 值")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }

    // MARK: 便捷访问

    var objectValue: [String: JSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }

    var arrayValue: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }

    var stringValue: String? {
        switch self {
        case .string(let value): return value
        case .int(let value): return String(value)
        case .double(let value): return String(value)
        case .bool(let value): return String(value)
        default: return nil
        }
    }

    var intValue: Int64? {
        switch self {
        case .int(let value): return value
        case .double(let value): return Int64(value)
        case .string(let value): return Int64(value)
        default: return nil
        }
    }

    var boolValue: Bool? {
        switch self {
        case .bool(let value): return value
        case .int(let value): return value != 0
        case .string(let value): return Bool(value)
        default: return nil
        }
    }

    subscript(key: String) -> JSONValue? {
        objectValue?[key]
    }
}

/// TSP 统一响应包：字段顺序 code / message / data
struct BaseResponse<T: Codable>: Codable {
    static var codeSuccess: Int { 200 }
    static var codeTokenExpired: Int { 100003 }
    static var codeSdkLoginFailed: Int { 350414 }
    static var codeBmTokenExpired: Int { 700641 }

    /// Java: int code，默认 -1
    var code: Int
    /// Java: String? message
    var message: String?
    /// Java: T? data
    var data: T?

    init(code: Int = -1, message: String? = nil, data: T? = nil) {
        self.code = code
        self.message = message
        self.data = data
    }

    enum CodingKeys: String, CodingKey {
        case code
        case message
        case data
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        code = try container.decodeIfPresent(Int.self, forKey: .code) ?? -1
        message = try container.decodeIfPresent(String.self, forKey: .message)
        data = try container.decodeIfPresent(T.self, forKey: .data)
    }

    var isSuccess: Bool { code == Self.codeSuccess }

    var isTokenExpired: Bool { code == Self.codeTokenExpired || code == Self.codeSdkLoginFailed }
}

/// Banma 风格响应包（code / resultCode / message / errMessage / data）
struct BaseBanmaResponse<T: Codable>: Codable {
    var code: Int?
    var resultCode: Int?
    var message: String?
    var errMessage: String?
    var data: T?
}

/// 加密信封（enc / data）
struct EncryptedEnvelope: Codable {
    /// 可选，Java 侧无默认值时为必填；descriptor 中 isOptional = true
    var enc: String?
    var data: String

    enum CodingKeys: String, CodingKey {
        case enc
        case data
    }
}
