import Foundation

/// K1 下发响应拆包，逐行对齐 DigitalKeySDK.java:2269-2320
///
/// 车端回 `msg=0x80, cmd=0x01` 时，payload 是一串 TLV：
/// - 第 1 项：状态码，value 必须是 `00`，否则是错误码
/// - 第 2 项：业务码 + 数据
///     - 业务码 1 → Step3：value 是 hex 字符串，按固定长度切三段
///         `pk2 = [0,130)`（65 字节）`bleNum = [130,168)`（19 字节）`sp12 = [168,]`
///     - 业务码 2 → Step6：value 是 `ka` 激活条件
///     - 业务码 3 → Step9：灌装成功，value 无意义
///
/// 真机 Step3 实测（2026-12-27）：
/// value = `04EB6EDA…5954` + `06043508101EFFFFFFFFFFFFFFFFFFFFFFFFFF` + `3046022100…ADFB`
///   130 hex      38 hex       余下
///   = pk2(65B)   = bleNum(19B) = sp12(70B)
enum K1ResponseParser {

    enum Event: Equatable {
        /// Step3：车端协商出的数据，需转发云端 uploadActivationCondition
        case temporaryKeyInfo(pk2: String, bleNum: String, sp12: String)
        /// Step6：激活条件 ka
        case activationInfo(ka: String, bleNum: String)
        /// Step9：车端灌装成功
        case k1Written
        /// 车端返回非 00 状态码
        case failure(code: String)
    }

    private struct TLVItem {
        var tag: UInt8
        var value: [UInt8]
    }

    /// 解析 payload，返回事件；无法识别时返回 nil
    static func parse(_ payload: [UInt8]) -> Event? {
        let items = parseTLVList(payload)
        guard let status = items.first else { return nil }
        let statusCode = ascii(status.value)
        guard statusCode == "00" else { return .failure(code: statusCode) }
        guard items.count > 1 else { return nil }

        let item = items[1]
        let valueHex = ascii(item.value)

        switch item.tag {
        case 1:
            // 固定切分点：pk2 130 hex、bleNum 38 hex，余下为 sp12
            guard valueHex.count >= 168 else { return nil }
            let pk2 = String(valueHex.prefix(130))
            let bleNum = String(valueHex.dropFirst(130).prefix(38))
            let sp12 = String(valueHex.dropFirst(168))
            return .temporaryKeyInfo(pk2: pk2, bleNum: bleNum, sp12: sp12)
        case 2:
            return .activationInfo(ka: valueHex, bleNum: "")
        case 3:
            return .k1Written
        default:
            return nil
        }
    }

    // MARK: - 工具

    /// 有序 TLV 列表（与 AuthPayloads.scanTLV 不同，这里保留顺序与 tag）
    static func parseTLVList(_ bytes: [UInt8]) -> [(tag: UInt8, value: [UInt8])] {
        var out: [(tag: UInt8, value: [UInt8])] = []
        var i = 0
        while i < bytes.count {
            let tag = bytes[i]; i += 1
            guard i < bytes.count else { break }
            var len = Int(bytes[i]); i += 1
            if len == 0x81, i < bytes.count {
                len = Int(bytes[i]); i += 1
            } else if len == 0x82, i + 1 < bytes.count {
                len = (Int(bytes[i]) << 8) | Int(bytes[i + 1]); i += 2
            }
            guard len > 0, i + len <= bytes.count else { break }
            out.append((tag, Array(bytes[i..<(i + len)])))
            i += len
        }
        return out
    }

    /// value 是 ASCII 编码的 hex 字符串
    static func ascii(_ bytes: [UInt8]) -> String {
        String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
