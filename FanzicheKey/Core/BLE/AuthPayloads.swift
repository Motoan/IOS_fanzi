import Foundation
import CoreFoundation

/// 数字钥匙认证链的 BLE payload 构造，逐行对齐
/// uaes_sdk_pack.bin → classes38.dex → com.uaes.key.core.CommandCenter
///
/// 每个函数只产出 `fullCmdBody`（未加密的明文指令体），
/// 是否加密由消息头 control 位决定（见 BleFrame / DigitalKeyPeripheral）。
enum AuthPayloads {

    // MARK: - 0x01 / 0x01  GetProcessData 响应（认证第二步）

    /// 对齐 CommandCenter#createGetProcessDataResponseCmd
    ///
    /// 实机扛下来的 payload（137 字节 kr）：
    /// ```
    /// 00 01 00                      固定前缀 (bArrHexStringToBytes "000100")
    /// 01 81 dc                      TLV 01，长度 220（含 9000）
    ///   77 81 d7                    TLV 77，长度 215
    ///     5a 08 0000000000000000
    ///     9f 3b 10 <keyId 16B>
    ///     9f 3e 08 <prnd 8B>
    ///     9f 05 81 89 <krHex 137B>
    ///     73 20 <s1 32B>
    ///   90 00                       状态字
    /// ```
    /// - Parameters:
    ///   - keyId: 16 字节的钥匙 ID（来自云端 getVkData().kr.keyId）
    ///   - prnd: 8 字节手机随机数
    ///   - krHex: 钥匙记录原始字节（getVkData().krHex）
    ///   - s1: SessionKey.deriveS1 的结果
    static func getProcessDataResponse(keyId: [UInt8],
                                       prnd: [UInt8],
                                       krHex: [UInt8],
                                       s1: [UInt8]) -> [UInt8] {
        // 5a 08 0000000000000000 —— 固定全 0 的 8 字节
        var tlv: [UInt8] = [0x5A, 0x08] + [UInt8](repeating: 0, count: 8)
        tlv += tlvField(0x9F, 0x3B, keyId)
        tlv += tlvField(0x9F, 0x3E, prnd)
        tlv += tlvField(0x9F, 0x05, krHex)
        tlv += tlvField(0x73, nil, s1)

        var inner = tlvField(0x77, nil, tlv)
        inner += [0x90, 0x00]

        var body: [UInt8] = [0x00, 0x01, 0x00]
        body += tlvField(0x01, nil, inner)
        return body
    }

    // MARK: - 0x02 / 0x06  移动终端信息响应

    /// 对齐 CommandCenter#createMobileTerminalResponseCmd
    ///
    /// 实机 payload（iPhone 上需换成 iPhone 的机型和名称）：
    /// ```
    /// 00 01 00
    /// 01 6a
    ///   00 00 b234a48c0ecaa5679c6efc6bd83471517815f9861e56ec096d7f1327 (deviceId 32B)
    ///   69 50 68 6f 6e 65 ...   "iPhone"
    ///   69 50 68 6f 6e 65 31 36 2c 31   "iPhone16,1"
    ///   20 f0 0a 00 + GBK 中文名
    /// ```
    /// 这里按 TLV 01 聚合，内部 4 段按 Android 端的固定长度 32 字节右补 0xFF。
    static func mobileTerminalResponse(deviceId: [UInt8],
                                       brand: String,
                                       model: String,
                                       localizedName: String) -> [UInt8] {
        let brandBytes = Array(brand.utf8)
        let modelBytes = Array(model.utf8)
        let nameBytes = gbkBytes(localizedName)

        var tlv: [UInt8] = []
        tlv += fixedSized(deviceId, 32)
        tlv += fixedSized(brandBytes, 32)
        tlv += fixedSized(modelBytes, 32)
        // 名称段前置 2 字节长度（Android 用 0x20 0xF0 0x0A 0x00 这组常量头）
        tlv += [0x20, 0xF0, 0x0A, 0x00]
        tlv += fixedSized(nameBytes, 32)

        var body: [UInt8] = [0x00, 0x01, 0x00]
        body += tlvField(0x01, nil, tlv)
        return body
    }

    // MARK: - 0x02 / 0x08  ICCE 版本协商（车端连上后第一个请求）

    /// 车端发出 `msg=0x02 cmd=0x08`，payload 形如 `01 04 08 08 10 48`
    /// （TLV 01，4 字节）→ 解析成 hex 串 "08081048"，前 4 位是车端软件版本，
    /// 后 4 位是车端支持的 ICCE 版本列表。
    ///
    /// App 必须回自己的 ICCE 版本，否则车端等不到响应会在 3 秒后主动断开
    /// （真机实测：21:12:52 收到 0208，21:12:55 disconnected）。
    ///
    /// 对齐 DigitalKeySDK#responseICCESync → CommandCenter#createObtainPhoneICCECmd：
    /// ```java
    /// byte[] t0 = d.b.a((byte) 0);                       // TLV(00, [0x00])
    /// String body = HexUtils.encodeHexString(t0)          // "000100"
    ///             + c.a((byte) 1, str);                  // TLV(01, versionBytes)
    /// initRequestBodyBasicInfo(CMD_MSG_ID_02, CMD_COMMAND_ID_08, false, false, false, body);
    /// ```
    /// `Constants.SDK_ICCE_VERSION = "0100"`
    static func icceVersionResponse(versionHex: String = "0100") -> [UInt8] {
        var body: [UInt8] = [0x00, 0x01, 0x00]
        body += tlvField(0x01, nil, hexBytes(versionHex))
        return body
    }

    // MARK: - K1 下发（主机厂自定义业务通道 msg 0x80）

    /// Step1：下发 pk1 + sp01
    /// CommandCenter.java:269-274
    /// ```java
    /// bVar.a(c.a(Constants.LABEL_TLV_TYPE_01[0], pk1Hex + sp01Hex));
    /// initRequestBodyBasicInfo(CMD_MSG_ID_80, CMD_COMMAND_ID_01, false, true, ...);
    /// ```
    /// msg=0x80, cmd=0x01, **异步标志位开启**，不加密
    static func k1Step1(pk1Hex: String, sp01Hex: String) -> [UInt8] {
        var body: [UInt8] = [0x01]                      // TLV tag
        let joined = hexBytes(pk1Hex + sp01Hex)
        body.append(UInt8(joined.count & 0xFF))
        body += joined
        return body
    }

    /// 个性化参数请求（车端连上后会主动要，真机实测参数 "100111"）
    /// CommandCenter.java:426-432
    /// ```java
    /// payload = TLV(01, 1) + (byte) Integer.parseInt(str, 2)
    /// initRequestBodyBasicInfo(CMD_MSG_ID_80, CMD_COMMAND_ID_10, true, true, ...)
    /// ```
    /// msg=0x80, cmd=0x10, **加密 + 异步**，payload `01 01 27`
    /// 注意与 K1 Step1（0x80/0x01）是两条独立命令
    static func personalizedRequest(bits: String = "100111") -> [UInt8] {
        let value = UInt8(bits, radix: 2) ?? 0x27
        return [0x01, 0x01, value]
    }

    /// Step2：获取车辆激活状态
    /// CommandCenter.java:335-340
    /// `TLV(01, CMD_K1_ACTIVE_REQUEST="F3")` → payload `01 01 F3`
    /// msg=0x80, cmd=0x01，异步
    static func k1Step2ActivationStatus() -> [UInt8] {
        [0x01, 0x01, 0xF3]
    }

    /// Step9：K1 灌装成功回执（车端下发后由 App 转云端 uploadK1WriteResult）
    /// 该步没有 BLE payload，只有 TSP 请求，见 DigitalKeyAPI.uploadK1WriteResult

    // MARK: - TLV 工具

    /// 构造 TLV：tag(1 或 2 字节) + 长度(1 字节，>127 时用 0x81 + 长度) + value
    static func tlvField(_ tag1: UInt8, _ tag2: UInt8?, _ value: [UInt8]) -> [UInt8] {
        var out: [UInt8] = [tag1]
        if let t2 = tag2 { out.append(t2) }
        if value.count > 127 {
            out += [0x81, UInt8(value.count & 0xFF)]
        } else {
            out.append(UInt8(value.count & 0xFF))
        }
        out += value
        return out
    }

    /// 右补 0xFF 到固定长度（超出则截断），对齐 Android 的 fixed-length 字段
    private static func fixedSized(_ data: [UInt8], _ size: Int) -> [UInt8] {
        if data.count >= size { return Array(data.prefix(size)) }
        return data + [UInt8](repeating: 0xFF, count: size - data.count)
    }

    /// hex 字符串转字节（忽略空白，奇数长度时末尾补 0）
    static func hexBytes(_ hex: String) -> [UInt8] {
        let clean = hex.replacingOccurrences(of: " ", with: "")
        var out: [UInt8] = []
        var idx = clean.startIndex
        while idx < clean.endIndex {
            let next = clean.index(idx, offsetBy: 2, limitedBy: clean.endIndex) ?? clean.endIndex
            let pair = clean[idx..<next]
            if pair.count == 2, let b = UInt8(pair, radix: 16) { out.append(b) }
            idx = next
        }
        return out
    }

    /// GBK 编码（国产车机要求 GBK 设备名，iOS 无内置 GBK，用 CFString 转换）
    static func gbkBytes(_ s: String) -> [UInt8] {
        let enc = CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        guard let data = s.data(using: String.Encoding(rawValue: enc)) else {
            return Array(s.utf8)
        }
        return Array(data)
    }
}
