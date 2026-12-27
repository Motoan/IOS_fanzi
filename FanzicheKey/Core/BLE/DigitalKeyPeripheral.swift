import Foundation
import CoreBluetooth

/// 数字钥匙 BLE 客户端：扫描 → 连接 → 发现 FFE0/FFE1 → 订阅通知 → 收发帧
/// 对应 Android 端 com.uaes.key.ble.DigitalKeyService + CommandPool
@MainActor
final class DigitalKeyPeripheral: NSObject, ObservableObject {

    /// 全局唯一实例：首页快捷控车与蓝牙钥匙控制台共用同一条连接
    static let shared = DigitalKeyPeripheral()

    enum State: String {
        case idle = "未连接"
        case scanning = "扫描中"
        case connecting = "连接中"
        case discovering = "发现服务"
        case ready = "已连接"
        case authenticating = "等待认证"
        case authenticated = "已认证可用"
        case failed = "连接失败"
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var lastRSSI: Int = 0
    @Published private(set) var lastMessage: String = ""

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var dataChar: CBCharacteristic?
    private let assembler = BleFrame.Assembler()

    /// 目标车辆蓝牙 MAC（服务端下发，Android 端存于 SP_BLE_MAC_ADDRESS）
    private var targetMAC: String?
    private var iv: [UInt8] = []
    private var key: [UInt8] = []

    /// 认证会话：装配好 KeyMaterial 后置入，收到 msg01/cmd01 即自动完成 k2/s1 握手
    var authSession: DigitalKeyAuthSession?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
        // 内置真机抓取的钥匙素材，连上后即可完成 k2/s1 认证握手。
        // 云端登录打通后改为 DigitalKeyAPI.downloadKey 动态下发。
        authSession = DigitalKeyAuthSession(material: CapturedKey.material)
        RLog("auth session armed, krBytes=\(CapturedKey.krByteCount)")
    }

    func configure(mac: String?, iv: [UInt8], key: [UInt8]) {
        if let mac { self.targetMAC = mac }
        self.iv = iv
        self.key = key
    }

    func startScan() {
        guard central.state == .poweredOn else {
            state = .failed
            lastMessage = "蓝牙未开启或未授权"
            return
        }
        state = .scanning
        central.scanForPeripherals(withServices: GattProfile.scanServices,
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func stopScan() {
        central.stopScan()
    }

    func disconnect() {
        if let p = peripheral {
            central.cancelPeripheralConnection(p)
        }
        reset()
    }

    private func reset() {
        dataChar = nil
        assembler.reset()
        state = .idle
    }

    // MARK: - 发送

    func send(_ request: BleFrame.Request) {
        guard let p = peripheral, let ch = dataChar else {
            lastMessage = "蓝牙通道未就绪"
            RLog("send aborted: channel not ready")
            return
        }
        do {
            let frames = try BleFrame.buildFrames(request)
            for (i, frame) in frames.enumerated() {
                RLog("TX msg=\(request.messageId) cmd=\(request.commandId) enc=\(request.isEncrypted) async=\(request.isAsync) frame[\(i)]=\(frame.map { String(format: "%02x", $0) }.joined())")
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * BleConstants.interChunkDelay) {
                    p.writeValue(Data(frame), for: ch, type: .withResponse)
                }
            }
        } catch {
            lastMessage = "组包失败: \(error)"
            RLog("build frame failed: \(error)")
        }
    }
}

// MARK: - CBCentralManagerDelegate

extension DigitalKeyPeripheral: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in
            RLog("central state changed: \(central.state.rawValue)")
            if central.state != .poweredOn {
                self.state = .failed
                self.lastMessage = "蓝牙状态异常: \(central.state.rawValue)"
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDiscover peripheral: CBPeripheral,
                                    advertisementData: [String: Any],
                                    rssi RSSI: NSNumber) {
        Task { @MainActor in
            self.lastRSSI = RSSI.intValue
            RLog("discovered: name=\(peripheral.name ?? "nil") rssi=\(RSSI.intValue) targetMAC=\(self.targetMAC ?? "nil")")
            // 有目标 MAC 时按 MAC 过滤；iOS 拿不到 MAC，用广播名与 RSSI 兜底
            if let name = peripheral.name, let mac = self.targetMAC, !mac.isEmpty {
                if !name.contains(mac.suffix(4)) && self.peripheral != nil { return }
            }
            if self.peripheral == nil {
                self.stopScan()
                self.peripheral = peripheral
                self.state = .connecting
                RLog("connecting to \(peripheral.identifier.uuidString)")
                central.connect(peripheral, options: nil)
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            self.state = .discovering
            RLog("connected: \(peripheral.identifier.uuidString), discovering services")
            peripheral.delegate = self
            peripheral.discoverServices([GattProfile.service])
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didFailToConnect peripheral: CBPeripheral,
                                    error: Error?) {
        Task { @MainActor in
            self.state = .failed
            self.lastMessage = "连接失败: \(error?.localizedDescription ?? "unknown")"
            RLog("connect failed: \(error?.localizedDescription ?? "unknown")")
            self.peripheral = nil
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager,
                                    didDisconnectPeripheral peripheral: CBPeripheral,
                                    error: Error?) {
        Task { @MainActor in
            self.reset()
            self.lastMessage = "连接已断开"
            RLog("disconnected: \(error?.localizedDescription ?? "no error")")
            self.peripheral = nil
        }
    }
}

// MARK: - CBPeripheralDelegate

extension DigitalKeyPeripheral: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        Task { @MainActor in
            guard let svc = peripheral.services?.first(where: { $0.uuid == GattProfile.service }) else {
                self.state = .failed
                self.lastMessage = "未找到 FFE0 服务"
                return
            }
            peripheral.discoverCharacteristics(
                [GattProfile.writeCharacteristic, GattProfile.notifyCharacteristic],
                for: svc
            )
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didDiscoverCharacteristicsFor service: CBService,
                                error: Error?) {
        Task { @MainActor in
            guard let write = service.characteristics?.first(where: { $0.uuid == GattProfile.writeCharacteristic }) else {
                self.state = .failed
                self.lastMessage = "未找到 FFFD 写特征"
                return
            }
            self.dataChar = write
            guard let notify = service.characteristics?.first(where: { $0.uuid == GattProfile.notifyCharacteristic }) else {
                self.state = .failed
                self.lastMessage = "未找到 FFFE 通知特征"
                return
            }
            peripheral.setNotifyValue(true, for: notify)
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didUpdateNotificationStateFor characteristic: CBCharacteristic,
                                error: Error?) {
        Task { @MainActor in
            if characteristic.isNotifying {
                self.state = .ready
                self.lastMessage = "已连接蓝牙通道"
            } else {
                self.lastMessage = "通知订阅失败: \(error?.localizedDescription ?? "")"
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didUpdateValueFor characteristic: CBCharacteristic,
                                error: Error?) {
        guard let data = characteristic.value else { return }
        let bytes = [UInt8](data)
        RLog("RX raw=\(bytes.map { String(format: "%02x", $0) }.joined())")
        Task { @MainActor in
            do {
                if let resp = try self.assembler.feed(bytes, iv: self.iv, key: self.key) {
                    self.lastMessage = "RX msg=\(resp.messageId) cmd=\(resp.commandId) " +
                        (resp.checksumValid ? "CRC-OK" : "CRC-BAD")
                    RLog("RX frame msg=\(resp.messageId) cmd=\(resp.commandId) crc=\(resp.checksumValid) payload=\(resp.payload.map { String(format: "%02x", $0) }.joined())")

                    // 无云端钥匙时的最小握手：ICCE 版本协商不依赖 ks，
                    // 不回这帧车端会在约 3 秒后主动断开。
                    if self.authSession == nil,
                       resp.messageId == 0x02, resp.commandId == 0x08 {
                        let reply = BleFrame.Request(messageId: 0x02, commandId: 0x08,
                                                     payload: AuthPayloads.icceVersionResponse(),
                                                     isEncrypted: false, isRequest: false)
                        self.send(reply)
                        RLog("ICCE version replied (no-key mode)")
                    }

                    // 认证链 / 移动终端信息：交给会话层生成回包，并沿用已经协商出的 k2
                    if let auth = self.authSession,
                       let reply = try? auth.handle(resp) {
                        if auth.k2.count == 16 {
                            self.configure(mac: nil, iv: auth.cardIV, key: auth.k2)
                            RLog("k2 negotiated, switching session key")
                        }
                        self.send(reply)
                        self.state = auth.isAuthenticated ? .authenticated : .authenticating
                    }
                }
            } catch {
                self.lastMessage = "解帧失败: \(error)"
                RLog("frame parse failed: \(error)")
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral,
                                didReadRSSI RSSI: NSNumber,
                                error: Error?) {
        Task { @MainActor in
            self.lastRSSI = RSSI.intValue
        }
    }
}
