import Foundation
import CoreBluetooth

/// UAES 数字钥匙 GATT 定义 —— 已用真机 logcat 报文校正（Observed）
///
/// 实证来源：`D:\apkwork\ble_capture.log`
/// ```
/// hello onServicesDiscovered service: 0000fff0-...  char 0000fffd / 0000fffe
/// hello onServicesDiscovered service: 0000ffe0-...  char 0000ffe1
/// onCharacteristicWrite UUID: 0000fffd  data: 5a00121c005e6178...
/// DigitalKeyService car receive hex: 5a001208005f305c...
/// ```
enum GattProfile {
    /// 数据服务 FFF0：FFFD 下行写、FFFE 上行通知（车端响应）
    static let service = CBUUID(string: "0000FFF0-0000-1000-8000-00805F9B34FB")
    static let writeCharacteristic = CBUUID(string: "0000FFFD-0000-1000-8000-00805F9B34FB")
    static let notifyCharacteristic = CBUUID(string: "0000FFFE-0000-1000-8000-00805F9B34FB")

    /// 配对服务 FFE0：FFE1 承载配对码与配对结果通知
    static let pairService = CBUUID(string: "0000FFE0-0000-1000-8000-00805F9B34FB")
    static let pairCharacteristic = CBUUID(string: "0000FFE1-0000-1000-8000-00805F9B34FB")

    /// 通知描述符 CCCD
    static let cccd = CBUUID(string: "00002902-0000-1000-8000-00805F9B34FB")

    /// 扫描时按两个服务过滤
    static let scanServices: [CBUUID] = [service, pairService]
}

/// 帧常量（报文校正后的取值）
enum BleConstants {
    /// 帧起始标签 sof = 0x5A（日志中 BleResponseHeader.sof=90）
    static let label5A: UInt8 = 0x5A

    /// 握手后协商的 MTU（日志：onMtuChanged - mtu = 160）
    static let mtuSize = 160
    static let mtuRatio = 0.9
    static let chunkSize = Int(Double(mtuSize) * mtuRatio)   // 144

    /// 长度字段 = body（msgId+cmdId+payload）+ CRC 2 字节，**大端**
    /// 日志：length='0012' → 18 字节 → 整帧 5 + 18 = 23 字节（gatt_send_write_msg len=23）
    static let checksumLength = 2
    static let headerLength = 5

    /// control 字段实测值
    /// 请求（App→车）：0x1C；响应（车→App）：0x08
    static let flagRequest: UInt8 = 0x1C
    static let flagResponse: UInt8 = 0x08
    /// 异步位：车端主动推送（真机 0x18 = 0x08 响应位 + 0x10 异步位）
    /// 注意 flagRequest(0x1C) 本身已含该位，这里保留独立常量用于语义表达
    static let flagAsync: UInt8 = 0x10
    /// 分片位（沿用 SDK 定义，长指令 >144 字节时使用）
    static let flagFragment: UInt8 = 0x01
    static let flagFirstChunk: UInt8 = 0x02

    /// 分包之间发送间隔（Android 端 Thread.sleep(100)）
    static let interChunkDelay: TimeInterval = 0.1
}

/// 车辆指令（msgId / commandId），日志实证：msgId=3, commandId=1 → 0x03 0x01
enum VehicleCommandId: UInt8 {
    case notifyPhoneState = 0x01   // 0301 移动终端状态通知（APP_STOP_MOVE）
    case k1Active = 0xF3           // K1 激活
}

enum MessageId: UInt8 {
    case m01 = 0x01
    case m02 = 0x02
    case m03 = 0x03                // 车身控制 / 终端状态
    case m04 = 0x04
    case m80 = 0x80
}
