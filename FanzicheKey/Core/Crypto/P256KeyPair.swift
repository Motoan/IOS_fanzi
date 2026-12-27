import Foundation
import Security

/// P-256 密钥对，对齐 Android 端 K1 下发 Step1 用的 pk1/pk2 编码
///
/// 车端与云端交换的都是**未压缩点**格式：`04 ‖ X(32) ‖ Y(32)` = 65 字节，
/// 真机抓到的 pk1 = `0468193686a9c0819e77bc0e26bb2a6dded2787d26a5b2d0339cd8c8d90437b673fd8f5bea09ac87301fbe7c1484d54aa9ef251e5d132638abdef14246ef77576f`
/// iOS 的 `SecKeyCopyExternalRepresentation` 对 EC 公钥返回的正是这个 65 字节格式，无需手工拼 ANSI X9.63。
final class P256KeyPair {

    let privateKey: SecKey
    let publicKey: SecKey

    enum KeyError: Error {
        case generateFailed(OSStatus)
        case exportFailed(OSStatus)
    }

    init() throws {
        // kSecAttrTokenIDSecureEnclave 不能用：密钥需要在进程内导出私钥参与运算
        let attrs: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits: 256,
            kSecAttrIsPermanent: false
        ]
        var err: Unmanaged<CFError>?
        guard let key = SecKeyCreateRandomKey(attrs as CFDictionary, &err) else {
            throw KeyError.generateFailed(err?.takeRetainedValue()._code ?? -1)
        }
        privateKey = key
        guard let pub = SecKeyCopyPublicKey(key) else {
            throw KeyError.generateFailed(-2)
        }
        publicKey = pub
    }

    /// 未压缩点：04 ‖ X ‖ Y（65 字节）
    func publicKeyHex() throws -> String {
        var err: Unmanaged<CFError>?
        guard let data = SecKeyCopyExternalRepresentation(publicKey, &err) as Data? else {
            throw KeyError.exportFailed(err?.takeRetainedValue()._code ?? -1)
        }
        return data.map { String(format: "%02x", $0) }.joined()
    }

    /// 原始 65 字节
    func publicKeyBytes() throws -> [UInt8] {
        var err: Unmanaged<CFError>?
        guard let data = SecKeyCopyExternalRepresentation(publicKey, &err) as Data? else {
            throw KeyError.exportFailed(err?.takeRetainedValue()._code ?? -1)
        }
        return [UInt8](data)
    }
}

private extension CFError {
    /// CFError 的 domain/code 只用于日志，取整数码即可
    var _code: OSStatus {
        OSStatus((self as Error).code)
    }
}
