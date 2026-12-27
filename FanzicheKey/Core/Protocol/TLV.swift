import Foundation

/// TLV 结构： [len(1B)][type(1B)][value(len-1)B]
/// 与 Android 端 d/b.c(String) 解析规则一致
struct TLV {
    let type: UInt8
    let value: [UInt8]

    static func parse(_ hex: String) -> [TLV] {
        var result: [TLV] = []
        var work = hex
        while work.count > 3 {
            guard let lenByte = UInt8(work.prefix(2), radix: 16) else { break }
            let totalHexLen = Int(lenByte) * 2 + 2
            guard work.count >= totalHexLen else { break }
            let segment = String(work.prefix(totalHexLen))
            let typeHex = String(segment.dropFirst(2).prefix(2))
            let valueHex = String(segment.dropFirst(4))
            if let type = UInt8(typeHex, radix: 16) {
                result.append(TLV(type: type, value: Hex.decode(valueHex)))
            }
            work = String(work.dropFirst(segment.count))
        }
        return result
    }
}

/// 十六进制编解码，行为对齐 Android HexUtils（输出大写入参大小写无关）
enum Hex {
    private static let digits = Array("0123456789ABCDEF".utf8)

    static func encode(_ bytes: [UInt8]) -> String {
        var out = [UInt8]()
        out.reserveCapacity(bytes.count * 2)
        for b in bytes {
            out.append(digits[Int(b >> 4)])
            out.append(digits[Int(b & 0x0F)])
        }
        return String(bytes: out, encoding: .ascii) ?? ""
    }

    static func decode(_ hex: String) -> [UInt8] {
        let cleaned = hex.count % 2 == 0 ? hex : "0" + hex
        var out = [UInt8]()
        out.reserveCapacity(cleaned.count / 2)
        var idx = cleaned.startIndex
        while idx < cleaned.endIndex {
            let next = cleaned.index(idx, offsetBy: 2)
            if let b = UInt8(cleaned[idx..<next], radix: 16) {
                out.append(b)
            }
            idx = next
        }
        return out
    }
}
