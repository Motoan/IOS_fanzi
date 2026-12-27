import Foundation
import CommonCrypto

/// 与 Android 端 com.uaes.key.utils.AESUtils 对齐：
/// 算法 AES/CBC/NoPadding，填充规则 0x80 后补 0x00 到 16 字节对齐
enum AES128CBC {
    enum CryptoError: Error {
        case badKeySize
        case cryptFailed(Int32)
    }

    static func encrypt(_ plain: [UInt8], iv: [UInt8], key: [UInt8]) throws -> [UInt8] {
        let padded = pad80(plain)
        return try crypt(padded, iv: iv, key: key, operation: CCOperation(kCCEncrypt))
    }

    static func decrypt(_ cipher: [UInt8], iv: [UInt8], key: [UInt8]) throws -> [UInt8] {
        let raw = try crypt(cipher, iv: iv, key: key, operation: CCOperation(kCCDecrypt))
        return unpad80(raw)
    }

    /// 0x80 + 0x00 填充
    static func pad80(_ data: [UInt8]) -> [UInt8] {
        guard !data.isEmpty else { return data }
        var out = data
        out.append(0x80)
        while out.count % 16 != 0 {
            out.append(0x00)
        }
        return out
    }

    /// 去掉最后一个 0x80 及其后的所有字节
    static func unpad80(_ data: [UInt8]) -> [UInt8] {
        guard !data.isEmpty else { return data }
        guard let idx = data.lastIndex(of: 0x80) else { return data }
        return Array(data[0..<idx])
    }

    private static func crypt(_ input: [UInt8],
                              iv: [UInt8],
                              key: [UInt8],
                              operation: CCOperation) throws -> [UInt8] {
        guard key.count == kCCKeySizeAES128, iv.count == kCCBlockSizeAES128 else {
            throw CryptoError.badKeySize
        }
        var outLength = 0
        var out = [UInt8](repeating: 0, count: input.count + kCCBlockSizeAES128)
        let status = key.withUnsafeBytes { keyPtr in
            iv.withUnsafeBytes { ivPtr in
                input.withUnsafeBytes { inPtr in
                    out.withUnsafeMutableBytes { outPtr in
                        CCCrypt(operation,
                                CCAlgorithm(kCCAlgorithmAES),
                                CCOptions(0),  // NoPadding，填充由 pad80 自行处理
                                keyPtr.baseAddress, key.count,
                                ivPtr.baseAddress,
                                inPtr.baseAddress, input.count,
                                outPtr.baseAddress, out.count,
                                &outLength)
                    }
                }
            }
        }
        guard status == kCCSuccess else {
            throw CryptoError.cryptFailed(status)
        }
        return Array(out.prefix(outLength))
    }
}
