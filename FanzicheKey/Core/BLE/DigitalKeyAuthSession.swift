import Foundation
import UIKit
import CryptoKit
import Security
import Darwin

/// 数字钥匙 BLE 认证会话，逐行对齐 uaes_sdk_pack.bin → classes38.dex → DigitalKeySDK
///
/// 状态推进（真机 2026-12-27 抓包顺序）：
/// 1. 车端下发 `msg01/cmd01`（GetProcessDataRequest，control=0x10）
///    payload 内含 9F1E(bleSn)、9F37(8B vrnd)，可能还有 9F35(readerType)、9F0C
/// 2. App 生成 8B prnd → k2 = SessionKey.deriveK2(ks, vrnd, prnd)
///    → s1 = SessionKey.deriveS1(k2, atc=00000001, vrnd, prnd)
/// 3. App 回 `msg01/cmd01`（GetProcessDataResponse，**明文**）
/// 4. 车端下发 K1 下发流程（msg80/cmd01 等），随后走云端激活
/// 5. 车端下发 `msg02/cmd06` 要移动终端信息 → 回 `msg02/cmd06`
final class DigitalKeyAuthSession {

    struct KeyMaterial {
        /// 长期密钥 ks，来自云端 getVkData().ks（32 hex → 16 字节）
        var ks: [UInt8]
        /// 16 字节 keyId，来自 getVkData().kr.keyId
        var keyId: [UInt8]
        /// 钥匙记录原始字节，来自 getVkData().krHex
        var krHex: [UInt8]
    }

    private let material: KeyMaterial
    /// 手机随机数，8 字节 SecureRandom，等价 Android 的 PhoneUtils.getPhonePRnd()
    private(set) var prnd: [UInt8]
    /// 车端随机数，8 字节，从 9F37 解析
    private(set) var vrnd: [UInt8] = []
    /// 会话密钥
    private(set) var k2: [UInt8] = []
    /// 认证是否已完成（s1 已发出）
    private(set) var isAuthenticated = false

    /// s1 与卡片 IV，供后续业务帧复用
    var cardIV: [UInt8] { vrnd + prnd }

    init(material: KeyMaterial) {
        self.material = material
        var r = [UInt8](repeating: 0, count: 8)
        _ = SecRandomCopyBytes(kSecRandomDefault, r.count, &r)
        self.prnd = r
    }

    /// 处理车端一条响应，返回需要回给车端的请求（nil 表示不需要回）
    func handle(_ resp: BleFrame.Response) throws -> BleFrame.Request? {
        switch (resp.messageId, resp.commandId) {
        case (0x01, 0x01):
            return try handleGetProcessDataRequest(resp.payload)
        case (0x02, 0x08):
            // ICCE 版本协商：车端连上后第一个请求。不回会在约 3 秒后断开
            RLog("ICCE version request, raw=\(resp.payload.map { String(format: "%02x", $0) }.joined())")
            return BleFrame.Request(messageId: 0x02, commandId: 0x08,
                                    payload: AuthPayloads.icceVersionResponse(),
                                    isEncrypted: false, isRequest: false)
        case (0x02, 0x06):
            return mobileTerminalResponse()
        case (0x80, 0x01):
            // K1 下发：Step3 拿 pk2/sp12/bleNum、Step6 拿 ka、Step9 灌装成功
            if let event = K1ResponseParser.parse(resp.payload) {
                switch event {
                case let .temporaryKeyInfo(pk2, bleNum, sp12):
                    onTemporaryKeyInfo?(pk2, sp12, bleNum)
                case let .activationInfo(ka, bleNum):
                    onActivationInfo?(ka, bleNum)
                case .k1Written:
                    onK1Written?()
                case .failure:
                    break
                }
            }
            return nil
        case (0x02, 0x01):
            // 车端测距请求：Android 只回「不支持」（000103）
            return BleFrame.Request(messageId: 0x02, commandId: 0x01,
                                    payload: [0x00, 0x01, 0x03],
                                    isEncrypted: false, isRequest: false)
        default:
            return nil
        }
    }

    // MARK: - 认证第一步

    private func handleGetProcessDataRequest(_ payload: [UInt8]) throws -> BleFrame.Request {
        let tlvs = Self.scanTLV(payload)
        guard let vrndBytes = tlvs[0x9F37], vrndBytes.count == 8 else {
            throw AuthError.missingVRnd
        }
        vrnd = vrndBytes

        k2 = try SessionKey.deriveK2(ks: material.ks, vrnd: vrnd, prnd: prnd)
        let s1 = try SessionKey.deriveS1(k2: k2, atc: [0x00, 0x00, 0x00, 0x01],
                                         vrnd: vrnd, prnd: prnd)

        let body = AuthPayloads.getProcessDataResponse(keyId: material.keyId,
                                                       prnd: prnd,
                                                       krHex: material.krHex,
                                                       s1: s1)
        isAuthenticated = true
        return BleFrame.Request(messageId: 0x01, commandId: 0x01,
                                payload: body,
                                isEncrypted: false, isRequest: false)
    }

    // MARK: - 移动终端信息

    private func mobileTerminalResponse() -> BleFrame.Request {
        let deviceId = Self.deviceIdBytes()
        let model = Self.hardwareModel()
        let body = AuthPayloads.mobileTerminalResponse(deviceId: deviceId,
                                                       brand: "Apple",
                                                       model: model,
                                                       localizedName: Self.deviceLocalizedName())
        return BleFrame.Request(messageId: 0x02, commandId: 0x06,
                                payload: body,
                                isEncrypted: false, isRequest: false)
    }

    enum AuthError: Error {
        case missingVRnd
    }

    // MARK: - TLV 扫描

    /// 宽松扫描：单字节 tag 或 9F xx 双字节 tag，支持 1/0x81/0x82 三种长度
    static func scanTLV(_ bytes: [UInt8]) -> [UInt16: [UInt8]] {
        var out: [UInt16: [UInt8]] = [:]
        var i = 0
        while i < bytes.count {
            var tag: UInt16
            if bytes[i] == 0x9F, i + 1 < bytes.count {
                tag = 0x9F00 | UInt16(bytes[i + 1])
                i += 2
            } else {
                tag = UInt16(bytes[i])
                i += 1
            }
            guard i < bytes.count else { break }
            var len = Int(bytes[i]); i += 1
            if len == 0x81, i < bytes.count {
                len = Int(bytes[i]); i += 1
            } else if len == 0x82, i + 1 < bytes.count {
                len = (Int(bytes[i]) << 8) | Int(bytes[i + 1]); i += 2
            }
            guard len > 0, i + len <= bytes.count else { break }
            out[tag] = Array(bytes[i..<(i + len)])
            i += len
        }
        return out
    }

    // MARK: - K1 下发（认证完成后才有意义）

    /// 车端上报 pk2/sp12/bleNum 时回调，宿主据此调云端 uploadActivationCondition
    var onTemporaryKeyInfo: ((_ pk2: String, _ sp12: String, _ bleNum: String) -> Void)?
    /// 车端返回激活条件 ka 时回调
    var onActivationInfo: ((_ ka: String, _ bleNum: String) -> Void)?
    /// 车端灌装成功时回调，宿主据此调云端 uploadK1WriteResult
    var onK1Written: (() -> Void)?

    /// 个性化参数请求（0x80/0x10，加密 + 异步）
    /// 认证完成后车端会要这组能力位，真机参数是 "100111" → 0x27
    func personalizedRequest(bits: String = "100111") -> BleFrame.Request {
        BleFrame.Request(messageId: 0x80, commandId: 0x10,
                         payload: AuthPayloads.personalizedRequest(bits: bits),
                         isEncrypted: true, isRequest: true, isAsync: true,
                         iv: cardIV, key: k2)
    }

    /// K1 Step1：把 App 生成的 pk1 与云端回来的 sp01 一起下发给车端（异步、不加密）
    func k1Step1Request(pk1Hex: String, sp01Hex: String) -> BleFrame.Request {
        BleFrame.Request(messageId: 0x80, commandId: 0x01,
                         payload: AuthPayloads.k1Step1(pk1Hex: pk1Hex, sp01Hex: sp01Hex),
                         isEncrypted: false, isRequest: true, isAsync: true)
    }

    /// K1 Step2：查询车辆激活状态（payload 01 01 F3）
    func k1Step2Request() -> BleFrame.Request {
        BleFrame.Request(messageId: 0x80, commandId: 0x01,
                         payload: AuthPayloads.k1Step2ActivationStatus(),
                         isEncrypted: false, isRequest: true, isAsync: true)
    }

    // MARK: - 设备信息

    /// 32 字节设备 ID：对齐 Android 的 sha256(android_id)[-32:]
    /// iOS 用 identifierForVendor 代替 android_id
    static func deviceIdBytes() -> [UInt8] {
        let raw = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
        let digest = Array(SHA256.hash(data: Data(raw.utf8)))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        let tail = String(hex.suffix(32))
        return stride(from: 0, to: 32, by: 2).map {
            let s = tail.index(tail.startIndex, offsetBy: $0)
            let e = tail.index(s, offsetBy: 2)
            return UInt8(tail[s..<e], radix: 16) ?? 0
        }
    }

    /// 机型字符串，Android 端是 "iPhone16,1"；iOS 用 utsname.machine 拿到同样的值
    static func hardwareModel() -> String {
        var sys = utsname()
        uname(&sys)
        let machine = withUnsafeBytes(of: &sys.machine) { buf -> String in
            let bytes = buf.prefix(while: { $0 != 0 })
            return String(decoding: bytes, as: UTF8.self)
        }
        return machine
    }

    static func deviceLocalizedName() -> String {
        UIDevice.current.name
    }
}
