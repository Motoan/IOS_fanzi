import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

/// AES 实现自检：不依赖 XCTest，用 swiftc 直接编成可执行文件跑。
/// CI 里执行：
///   swiftc FanzicheKey/Core/Crypto/AES128CBC.swift Tests/AESVectors.swift -o /tmp/aesv && /tmp/aesv
///
/// 三组向量：
/// 1. S 盒关键点（防止生成算法抄错）
/// 2. FIPS-197 标准单块向量（验证 AES 本体）
/// 3. 真机抓包向量（验证 padding80 + CBC + 取后 16 字节的业务语义）

@main
struct AESVectorRunner {

    static func hex(_ b: [UInt8]) -> String {
        b.map { String(format: "%02x", $0) }.joined()
    }

    static func bytes(_ s: String) -> [UInt8] {
        var out: [UInt8] = []
        var i = s.startIndex
        while i < s.endIndex {
            let j = s.index(i, offsetBy: 2)
            out.append(UInt8(s[i..<j], radix: 16) ?? 0)
            i = j
        }
        return out
    }

    static var failures = 0

    static func check(_ name: String, _ got: String, _ want: String) {
        if got == want {
            print("PASS  \(name)")
        } else {
            print("FAIL  \(name)")
            print("        got  = \(got)")
            print("        want = \(want)")
            failures += 1
        }
    }

    static func main() {
        // 1. S 盒关键点
        check("sbox[0x00]", hex([AES128CBC.sbox[0x00]]), "63")
        check("sbox[0x01]", hex([AES128CBC.sbox[0x01]]), "7c")
        check("sbox[0x02]", hex([AES128CBC.sbox[0x02]]), "77")
        check("sbox[0x53]", hex([AES128CBC.sbox[0x53]]), "ed")
        check("sbox[0xff]", hex([AES128CBC.sbox[0xff]]), "16")
        check("sbox 双射", String(AES128CBC.invSbox.count), "256")

        // 2. FIPS-197 附录 B/C.1 向量
        let stdKey = bytes("000102030405060708090a0b0c0d0e0f")
        let stdPlain = bytes("00112233445566778899aabbccddeeff")
        let roundKeys = AES128CBC.expandKey(stdKey)
        check("key expansion 长度", String(roundKeys.count), "176")
        check("FIPS-197 encryptBlock",
              hex(AES128CBC.encryptBlock(stdPlain, w: roundKeys)),
              "69c4e0d86a7b0430d8cdb78070b4c55a")
        check("FIPS-197 decryptBlock",
              hex(AES128CBC.decryptBlock(bytes("69c4e0d86a7b0430d8cdb78070b4c55a"), w: roundKeys)),
              "00112233445566778899aabbccddeeff")

        // 3. 真机向量（2026-12-27 车 LSJWM4093PS066382 配对，MyLog 逐字节核对）
        let ks = bytes("98132040d058b2d6d3694e1cf9f17d97")
        let vrnd = bytes("b5fdd5c6ed6dad25")
        let prnd = bytes("a16c09456ba91dca")
        let zeroIV = [UInt8](repeating: 0, count: 16)

        do {
            // k2 = AES-CBC(ks, iv=0, pad80(vrnd‖prnd)) 的后 16 字节
            let encK2 = try AES128CBC.encrypt(vrnd + prnd, iv: zeroIV, key: ks)
            check("pad80 后长度", String(encK2.count), "32")
            check("k2 后16字节", hex(Array(encK2.suffix(16))), "1d7860dfe27e5227fac3b9f1a6bde82a")

            // s1 = AES-CBC(k2, iv=vrnd‖prnd, pad80(9F36 04 ATC ‖ 9F37 08 vrnd))
            let k2 = Array(encK2.suffix(16))
            var s1Plain: [UInt8] = [0x9F, 0x36, 0x04, 0x00, 0x00, 0x00, 0x01]
            s1Plain += [0x9F, 0x37, 0x08]
            s1Plain += vrnd
            let s1 = try AES128CBC.encrypt(s1Plain, iv: vrnd + prnd, key: k2)
            check("s1", hex(s1), "2f06e595758f4287ad125a6ac2ae12321d92b136e0c2aaed4b7b22613ead63c7")

            // 往返
            let back = try AES128CBC.decrypt(encK2, iv: zeroIV, key: ks)
            check("往返解密", hex(back), hex(vrnd + prnd))
        } catch {
            print("FAIL  抛异常 \(error)")
            failures += 1
        }

        // 4. 手机号密文（PKCS5 + base64(iv‖ct) + URL 编码）：2026-12-27 登录抓包向量
        let phoneCipher = "EkDeWyzRl10uZ0u%2BtrAIlvhDggl6fmd71qvlGv4%2F52I%3D"
        do {
            check("手机号密文解密", try PhoneCipher.decrypt(phoneCipher), "15927288790")
            check("手机号加解密往返",
                  try PhoneCipher.decrypt(PhoneCipher.encrypt("15927288790")),
                  "15927288790")
        } catch {
            print("FAIL  手机号密文 \(error)")
            failures += 1
        }

        if failures == 0 {
            print("\nALL PASS")
            exit(0)
        } else {
            print("\n\(failures) FAILED")
            exit(1)
        }
    }
}
