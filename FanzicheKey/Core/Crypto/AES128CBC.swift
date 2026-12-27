import Foundation

/// 与 Android 端 com.uaes.key.utils.AESUtils 对齐：
/// 算法 AES/CBC/NoPadding，填充规则 0x80 后补 0x00 到 16 字节对齐
///
/// 为什么不用 CommonCrypto：
/// `import CommonCrypto` 依赖 SDK 里的 C modulemap，在 Linux / xtool / WSL 工具链下经常缺失，
/// 纯 Swift 实现可以同时在 Xcode、GitHub Actions(macos-13) 和 xtool 下编译。
/// 正确性由 Tests/AESVectors.swift 用 FIPS-197 标准向量 + 真机抓包向量逐字节验证。
enum AES128CBC {
    enum CryptoError: Error {
        case badKeySize
        case badIVSize
        case badDataLength
    }

    static func encrypt(_ plain: [UInt8], iv: [UInt8], key: [UInt8]) throws -> [UInt8] {
        let padded = pad80(plain)
        return try crypt(padded, iv: iv, key: key, decrypt: false)
    }

    static func decrypt(_ cipher: [UInt8], iv: [UInt8], key: [UInt8]) throws -> [UInt8] {
        let raw = try crypt(cipher, iv: iv, key: key, decrypt: true)
        return unpad80(raw)
    }

    // MARK: - PKCS5 / PKCS7（CAPI 手机号加密用，Java 侧 aes/CBC/PKCS5Padding）

    static func encryptPKCS5(_ plain: [UInt8], iv: [UInt8], key: [UInt8]) throws -> [UInt8] {
        try crypt(padPKCS5(plain), iv: iv, key: key, decrypt: false)
    }

    static func decryptPKCS5(_ cipher: [UInt8], iv: [UInt8], key: [UInt8]) throws -> [UInt8] {
        let raw = try crypt(cipher, iv: iv, key: key, decrypt: true)
        return try unpadPKCS5(raw)
    }

    /// 补齐 1...16 个字节，值为补齐长度（AES 分组 16 字节，PKCS5 语义等同 PKCS7）
    static func padPKCS5(_ data: [UInt8]) -> [UInt8] {
        let n = 16 - (data.count % 16)
        return data + [UInt8](repeating: UInt8(n), count: n)
    }

    static func unpadPKCS5(_ data: [UInt8]) throws -> [UInt8] {
        guard let last = data.last else { return data }
        let n = Int(last)
        guard (1...16).contains(n), n <= data.count else { throw CryptoError.badDataLength }
        return Array(data.dropLast(n))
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

    // MARK: - CBC

    private static func crypt(_ input: [UInt8], iv: [UInt8], key: [UInt8],
                              decrypt: Bool) throws -> [UInt8] {
        guard key.count == 16 else { throw CryptoError.badKeySize }
        guard iv.count == 16 else { throw CryptoError.badIVSize }
        guard input.count % 16 == 0 else { throw CryptoError.badDataLength }

        let w = expandKey(key)
        var prev = iv
        var out: [UInt8] = []
        out.reserveCapacity(input.count)

        var offset = 0
        while offset < input.count {
            let block = Array(input[offset..<(offset + 16)])
            if decrypt {
                var plain = decryptBlock(block, w: w)
                for i in 0..<16 { plain[i] ^= prev[i] }
                out += plain
                prev = block
            } else {
                var mixed = block
                for i in 0..<16 { mixed[i] ^= prev[i] }
                let enc = encryptBlock(mixed, w: w)
                out += enc
                prev = enc
            }
            offset += 16
        }
        return out
    }

    // MARK: - 轮密钥

    /// 扩展成 176 字节（11 组 16 字节轮密钥）
    static func expandKey(_ key: [UInt8]) -> [UInt8] {
        var w = [UInt8](repeating: 0, count: 176)
        for i in 0..<16 { w[i] = key[i] }
        var rcon: UInt8 = 1
        var i = 16
        while i < 176 {
            var t = Array(w[(i - 4)..<i])
            if i % 16 == 0 {
                t = [t[1], t[2], t[3], t[0]]
                t = t.map { sbox[Int($0)] }
                t[0] ^= rcon
                rcon = xtime(rcon)
            }
            for j in 0..<4 {
                w[i + j] = w[i - 16 + j] ^ t[j]
            }
            i += 4
        }
        return w
    }

    // MARK: - 分组加解密

    private static func addRoundKey(_ s: inout [UInt8], _ w: [UInt8], _ offset: Int) {
        for i in 0..<16 { s[i] ^= w[offset + i] }
    }

    private static func subBytes(_ s: inout [UInt8]) {
        for i in 0..<16 { s[i] = sbox[Int(s[i])] }
    }

    private static func invSubBytes(_ s: inout [UInt8]) {
        for i in 0..<16 { s[i] = invSbox[Int(s[i])] }
    }

    /// state 按列主序存放：state[4*列 + 行]
    private static func shiftRows(_ s: inout [UInt8]) {
        for r in 1..<4 {
            let row = (0..<4).map { s[4 * $0 + r] }
            for c in 0..<4 {
                s[4 * c + r] = row[(c + r) % 4]
            }
        }
    }

    private static func invShiftRows(_ s: inout [UInt8]) {
        for r in 1..<4 {
            let row = (0..<4).map { s[4 * $0 + r] }
            for c in 0..<4 {
                s[4 * c + r] = row[(c + 4 - r) % 4]
            }
        }
    }

    private static func mixColumns(_ s: inout [UInt8]) {
        for c in 0..<4 {
            let a0 = s[4 * c], a1 = s[4 * c + 1], a2 = s[4 * c + 2], a3 = s[4 * c + 3]
            s[4 * c] = xtime(a0) ^ (xtime(a1) ^ a1) ^ a2 ^ a3
            s[4 * c + 1] = a0 ^ xtime(a1) ^ (xtime(a2) ^ a2) ^ a3
            s[4 * c + 2] = a0 ^ a1 ^ xtime(a2) ^ (xtime(a3) ^ a3)
            s[4 * c + 3] = (xtime(a0) ^ a0) ^ a1 ^ a2 ^ xtime(a3)
        }
    }

    private static func invMixColumns(_ s: inout [UInt8]) {
        for c in 0..<4 {
            let a0 = s[4 * c], a1 = s[4 * c + 1], a2 = s[4 * c + 2], a3 = s[4 * c + 3]
            s[4 * c] = mul(a0, 14) ^ mul(a1, 11) ^ mul(a2, 13) ^ mul(a3, 9)
            s[4 * c + 1] = mul(a0, 9) ^ mul(a1, 14) ^ mul(a2, 11) ^ mul(a3, 13)
            s[4 * c + 2] = mul(a0, 13) ^ mul(a1, 9) ^ mul(a2, 14) ^ mul(a3, 11)
            s[4 * c + 3] = mul(a0, 11) ^ mul(a1, 13) ^ mul(a2, 9) ^ mul(a3, 14)
        }
    }

    static func encryptBlock(_ input: [UInt8], w: [UInt8]) -> [UInt8] {
        var s = input
        addRoundKey(&s, w, 0)
        for round in 1..<10 {
            subBytes(&s)
            shiftRows(&s)
            mixColumns(&s)
            addRoundKey(&s, w, round * 16)
        }
        subBytes(&s)
        shiftRows(&s)
        addRoundKey(&s, w, 160)
        return s
    }

    static func decryptBlock(_ input: [UInt8], w: [UInt8]) -> [UInt8] {
        var s = input
        addRoundKey(&s, w, 160)
        for round in stride(from: 9, to: 0, by: -1) {
            invShiftRows(&s)
            invSubBytes(&s)
            addRoundKey(&s, w, round * 16)
            invMixColumns(&s)
        }
        invShiftRows(&s)
        invSubBytes(&s)
        addRoundKey(&s, w, 0)
        return s
    }

    // MARK: - GF(2^8) 运算

    /// 乘 2（xtime）
    static func xtime(_ x: UInt8) -> UInt8 {
        ((x << 1) ^ ((x & 0x80) != 0 ? 0x1B : 0x00)) & 0xFF
    }

    /// 通用 GF(2^8) 乘法（用于 InvMixColumns）
    static func mul(_ a: UInt8, _ b: UInt8) -> UInt8 {
        var result: UInt8 = 0
        var x = a
        var y = b
        while y != 0 {
            if (y & 1) != 0 { result ^= x }
            x = xtime(x)
            y >>= 1
        }
        return result
    }

    // MARK: - S 盒（按 GF 求逆 + 仿射变换生成，避免手抄 256 字节表出错）

    static let sbox: [UInt8] = {
        var s = [UInt8](repeating: 0, count: 256)
        var p = 1
        var q = 1
        func rotl8(_ x: Int, _ n: Int) -> Int {
            ((x << n) | (x >> (8 - n))) & 0xFF
        }
        repeat {
            // p = p * 3 in GF(2^8)
            p = (p ^ (p << 1) ^ ((p & 0x80) != 0 ? 0x1B : 0x00)) & 0xFF
            // q = q / 3 in GF(2^8)，即乘 3 的逆元
            q = (q ^ (q << 1)) & 0xFF
            q = (q ^ (q << 2)) & 0xFF
            q = (q ^ (q << 4)) & 0xFF
            if (q & 0x80) != 0 { q = (q ^ 0x09) & 0xFF }
            let x = q ^ rotl8(q, 1) ^ rotl8(q, 2) ^ rotl8(q, 3) ^ rotl8(q, 4)
            s[p] = UInt8((x ^ 0x63) & 0xFF)
        } while p != 1
        s[0] = 0x63
        return s
    }()

    static let invSbox: [UInt8] = {
        var inv = [UInt8](repeating: 0, count: 256)
        for i in 0..<256 {
            inv[Int(sbox[i])] = UInt8(i)
        }
        return inv
    }()
}
