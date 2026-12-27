import Foundation

/// 蓝牙会话密钥派生，与 Android 端 com.uaes.key.DigitalKeySDK#getK2 完全一致
///
/// 反编译来源：uaes_sdk_pack.bin → classes38.dex → DigitalKeySDK.java:3559-3573
/// ```java
/// byte[] iv = new byte[16];                              // 全 0
/// byte[] enc = AESUtils.aes128_cbc_encrypt(
///     ArrayUtils.addAll(vrnd, prnd), iv, hexToBytes(ks));
/// k2 = enc.length > 16 ? subarray(enc, enc.length - 16, enc.length) : enc;
/// ```
/// AESUtils 用的是 `AES/CBC/NoPadding` + 自定义填充 `0x80` 后补 `0x00`
/// （aes_cbc128_padding80_00），所以 16 字节明文会被补成 32 字节，
/// 前 16 字节是明文的密文块、后 16 字节是填充块的密文 —— **取后 16 字节**。
enum SessionKey {
    /// k1(长期密钥，云端 getVkData().ks) + vrnd(车端随机数 8B) + prnd(手机随机数 8B) → k2(16B)
    static func deriveK2(ks: [UInt8], vrnd: [UInt8], prnd: [UInt8]) throws -> [UInt8] {
        let plain = vrnd + prnd
        let zeroIV = [UInt8](repeating: 0, count: 16)
        let enc = try AES128CBC.encrypt(plain, iv: zeroIV, key: ks)
        return Array(enc.suffix(16))
    }

    /// 业务帧的 IV：与 Android 端日志里 `iv_vrnd_prnd` 一致，就是 vrnd ‖ prnd
    static func frameIV(vrnd: [UInt8], prnd: [UInt8]) -> [UInt8] {
        vrnd + prnd
    }

    /// s1 = 认证响应签名块，与 DigitalKeySDK#getS1 一致
    ///
    /// 明文 = 9F36 04 atc ‖ 9F37 08 vrnd（18 字节），再 pad80 到 32 字节
    /// 密钥 = k2，IV = vrnd ‖ prnd（注意与 deriveK2 的 IV 全 0 不同）
    ///
    /// 实测：k2=1d7860df…e82a, atc=00000001, vrnd=b5fdd5c6ed6dad25, prnd=a16c09456ba91dca
    ///   → 2f06e595758f4287ad125a6ac2ae12321d92b136e0c2aaed4b7b22613ead63c7（真机一致）
    static func deriveS1(k2: [UInt8], atc: [UInt8], vrnd: [UInt8], prnd: [UInt8]) throws -> [UInt8] {
        var plain: [UInt8] = [0x9F, 0x36, UInt8(atc.count)]
        plain += atc
        plain += [0x9F, 0x37, UInt8(vrnd.count)]
        plain += vrnd
        return try AES128CBC.encrypt(plain, iv: vrnd + prnd, key: k2)
    }

    /// 实测向量（2026-12-27 真车 LSJWM4093PS066382 配对，MyLog 逐字节核对）
    /// ks   = 98132040d058b2d6d3694e1cf9f17d97
    /// vrnd = b5fdd5c6ed6dad25
    /// prnd = a16c09456ba91dca
    /// k2   = 1d7860dfe27e5227fac3b9f1a6bde82a
    static let testVector = (
        ks: "98132040d058b2d6d3694e1cf9f17d97",
        vrnd: "b5fdd5c6ed6dad25",
        prnd: "a16c09456ba91dca",
        k2: "1d7860dfe27e5227fac3b9f1a6bde82a"
    )
}
