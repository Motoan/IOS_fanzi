import Foundation

/// CRC 计算，与 Android 端 com.uaes.key.utils.CrcUtils 逐位算法保持完全一致
enum CRC16 {
    /// CRC16-CCITT-FALSE：init 0xFFFF，poly 0x1021，不反射，xorout 0x0000
    static func ccittFalse(_ data: [UInt8]) -> UInt16 {
        var crc: UInt16 = 0xFFFF
        for byte in data {
            for bit in 0..<8 {
                let dataBit = (byte >> (7 - UInt8(bit))) & 0x01
                let crcTop = UInt8((crc >> 15) & 0x01)
                crc = crc << 1
                if (dataBit ^ crcTop) == 1 {
                    crc ^= 0x1021
                }
            }
        }
        return crc
    }

    /// 返回两字节（高字节在前），对应 Android 端 CRC16_CCITT_FALSE_HEX 再 hexStringToBytes
    static func ccittFalseBytes(_ data: [UInt8]) -> [UInt8] {
        let v = ccittFalse(data)
        return [UInt8(v >> 8), UInt8(v & 0xFF)]
    }
}
