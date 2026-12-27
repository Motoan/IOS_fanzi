import Foundation
import CryptoKit

/// 配对码生成，与 Android 端 com.uaes.key.utils.AlgorithmUtil 完全一致
enum PairingCode {
    /// DF = SHA256(SHA256(reverse(G)))[0..4]
    /// 注意：G 不是完整 VIN。DigitalKeyService.java:352-360 取的是 VIN 后 12 位
    /// （`if (len == 17) vin.substring(5)`），例如 LSVWM40T9PS006362 → 4093PS066382。
    /// 用完整 VIN 会算出错误的码（实测 201589 vs 正确 771442）。
    static func deriveDF(vin: String) -> [UInt8] {
        let g = vin.count == 17 ? String(vin.suffix(12)) : vin
        let reversed = String(g.reversed())
        let h1 = Array(SHA256.hash(data: Data(reversed.utf8)))
        let h2 = Array(SHA256.hash(data: Data(h1)))
        return Array(h2.prefix(4))
    }

    /// 配对码 = (random ⊕ df)[1..3] 的整数值 % 1000000，小于 100000 则 +100000
    static func pairCode(random: [UInt8], df: [UInt8]) -> Int {
        guard !df.isEmpty, random.count >= 4 else { return 0 }
        var xored = [UInt8](repeating: 0, count: random.count)
        for i in 0..<random.count {
            xored[i] = random[i] ^ df[i % df.count]
        }
        let slice = Array(xored[1..<4])
        let value = (Int(slice[0]) << 16) | (Int(slice[1]) << 8) | Int(slice[2])
        var code = value % 1_000_000
        if code < 100_000 { code += 100_000 }
        return code
    }

    /// 从广播/握手数据中解析随机数：TLV type = 0xFF，value 前 4 字节
    static func extractRandom(from tlvHex: String) -> [UInt8]? {
        for tlv in TLV.parse(tlvHex) where tlv.type == 0xFF {
            guard tlv.value.count >= 5 else { continue }
            return Array(tlv.value.prefix(4))
        }
        return nil
    }

    /// 从数据中解析 VIN：TLV type = 0x09，长度 15 字节
    static func extractVIN(from tlvHex: String) -> String? {
        for tlv in TLV.parse(tlvHex) where tlv.type == 0x09 {
            guard let s = String(bytes: tlv.value, encoding: .ascii) else { continue }
            return s
        }
        return nil
    }
}
