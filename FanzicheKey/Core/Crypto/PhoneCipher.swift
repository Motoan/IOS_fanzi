import Foundation

/// 手机号密文：对齐 Android 端 `o0.C0916k.I000(phone, secretKey)`
///
/// 1. AES-128-CBC / PKCS5Padding，key = NativeVault 槽位 4（"RMR3mP1qR7xL2nVz"）
/// 2. 随机 16 字节 IV 前置拼接密文：base64(iv ‖ cipher)
/// 3. 对 base64 再做一次 URLEncoder.encode（Java 表单编码语义：仅字母数字与 `-_.*` 保留）
///
/// CAPI 的 data 字段里直接放这个已编码串；整个 data 再被表单编码一次，
/// 所以抓包里会看到 `%253D` 这类二次编码，属于预期行为。
enum PhoneCipher {

    /// NativeVault.I00(4)：手机号 AES key
    static let key = "RMR3mP1qR7xL2nVz"

    enum CipherError: Error, LocalizedError {
        case badKey
        case badCiphertext

        var errorDescription: String? {
            switch self {
            case .badKey: return "手机号加密密钥长度错误"
            case .badCiphertext: return "手机号密文格式错误"
            }
        }
    }

    static func encrypt(_ phone: String) throws -> String {
        let keyBytes = Array(key.utf8)
        guard keyBytes.count == 16 else { throw CipherError.badKey }

        var iv = [UInt8](repeating: 0, count: 16)
        var rng = SystemRandomNumberGenerator()
        for i in 0..<16 {
            iv[i] = UInt8.random(in: 0...255, using: &rng)
        }

        let cipher = try AES128CBC.encryptPKCS5(Array(phone.utf8), iv: iv, key: keyBytes)
        let base64 = Data(iv + cipher).base64EncodedString()
        // Java URLEncoder 只保留 [A-Za-z0-9.-*_]；标准 base64 只可能命中 + / = 需要转义
        return base64.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? base64
    }

    static func decrypt(_ encoded: String) throws -> String {
        let raw = encoded.removingPercentEncoding ?? encoded
        guard let data = Data(base64Encoded: raw), data.count > 16 else {
            throw CipherError.badCiphertext
        }
        let iv = [UInt8](data.prefix(16))
        let cipher = [UInt8](data.dropFirst(16))
        let plain = try AES128CBC.decryptPKCS5(cipher, iv: iv, key: Array(key.utf8))
        return String(decoding: plain, as: UTF8.self)
    }
}
