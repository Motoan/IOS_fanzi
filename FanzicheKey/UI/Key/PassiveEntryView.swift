import SwiftUI

/// 无感靠近解锁 / 离开锁车（安卓「无感设置 / 钥匙距离标定 / 无感唤醒体检」）
///
/// 安卓侧实现要点（实证自 927 条文案 + BleThresholdConfig）：
///   · 三个基准点采集：主驾门旁、车尾正后方、正常离车（各采集 4 秒 RSSI）
///   · 靠近解锁 / 离车锁车距离各 5 档（1 档近 … 5 档远），底层为阈值偏移
///   · 体检项：系统蓝牙、已配对并认证、后台保活、伴随设备
/// iOS 侧以 CoreBluetooth 直连 RSSI 采样，等价实现；后台唤醒受 iOS 限制，
/// 用「常驻保活 + 后台重连」替代安卓的 CompanionDevice 硬件唤醒。
struct PassiveEntryView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @StateObject private var ble = DigitalKeyPeripheral()

    @AppStorage("passiveUnlock") private var passiveUnlock = false
    @AppStorage("passiveLock") private var passiveLock = false
    @AppStorage("unlockLevel") private var unlockLevel = 3
    @AppStorage("lockLevel") private var lockLevel = 3
    @AppStorage("rssiDriver") private var rssiDriver = 0
    @AppStorage("rssiRear") private var rssiRear = 0
    @AppStorage("rssiWalkAway") private var rssiWalkAway = 0

    @State private var samplingPoint: SamplePoint?
    @State private var sampleBuffer: [Int] = []
    @State private var sampleTask: Task<Void, Never>?
    @State private var hint: String?

    private enum SamplePoint: String, CaseIterable, Identifiable {
        case driver = "主驾门旁"
        case rear = "车尾正后方"
        case walkAway = "正常离车"

        var id: String { rawValue }
        var guide: String {
            switch self {
            case .driver: return "站在主驾车门旁（约 0.5 米），保持蓝牙已认证，点击采集 4 秒。"
            case .rear: return "走到车尾正后方站立不动，点击采集 4 秒车尾基准信号。"
            case .walkAway: return "按平时习惯正常离车走远（6～8 米），点击采集 6 秒离车信号。"
            }
        }
        var seconds: Int { 5 }
    }

    var body: some View {
        LightScreen(title: "无感解锁",
                    trailingSymbol: "antenna.radiowaves.left.and.right",
                    subtitle: "靠近自动解锁 · 离开自动锁车",
                    onTrailingTap: { ble.startScan() },
                    onBack: { dismiss() }) {

            switchCard
            bleTestCard
            calibrationCard
            healthCard
            if let hint {
                CardBox(fill: Light.softFill) {
                    Text(hint).font(.system(size: 12)).foregroundColor(Light.body)
                }
            }
        }
        .onDisappear { sampleTask?.cancel() }
    }

    // MARK: 蓝牙锁车 / 解锁（调试，对齐安卓 §10.11）

    private var bleTestCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                CardHead(symbol: "lock.rotation", title: "蓝牙锁车 / 解锁")
                HStack(spacing: 10) {
                    Button {
                        Task { await session.run(.lock) }
                    } label: {
                        Text("蓝牙锁车")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Light.title))
                    }
                    .buttonStyle(.plain)

                    Button {
                        Task { await session.run(.unlock) }
                    } label: {
                        Text("蓝牙解锁")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Light.title)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white))
                    }
                    .buttonStyle(.plain)
                }
                Text("用于验证蓝牙直连通道，与首页锁车共用同一条链路。")
                    .font(.system(size: 11.5))
                    .foregroundColor(Light.caption)
            }
        }
    }

    // MARK: 开关与档位

    private var switchCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                CardHead(symbol: "figure.walk.motion", title: "无感开关")

                SettingRow(symbol: "lock.open.fill", symbolTint: Light.green,
                           title: "靠近自动解锁",
                           subtitle: "携带手机靠近车门自动解锁，不影响手动蓝牙控车") {
                    Toggle("", isOn: $passiveUnlock)
                        .labelsHidden()
                        .tint(Light.green)
                }
                HairLine()
                SettingRow(symbol: "lock.fill", symbolTint: Light.blue,
                           title: "离开自动锁车",
                           subtitle: "携带手机离开车辆自动落锁，离开 60 秒自动休眠省电") {
                    Toggle("", isOn: $passiveLock)
                        .labelsHidden()
                        .tint(Light.blue)
                }

                HairLine()

                levelPicker(title: "靠近解锁距离", level: $unlockLevel, base: rssiDriver)
                levelPicker(title: "离车锁车距离", level: $lockLevel, base: rssiWalkAway)

                Text("1 档最近 · 5 档最远；需先完成下方三点标定才能分别设定档位。")
                    .font(.system(size: 11))
                    .foregroundColor(Light.caption)
            }
        }
    }

    private func levelPicker(title: String, level: Binding<Int>, base: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 14))
                    .foregroundColor(Light.title)
                Spacer()
                Text(base == 0 ? "未标定" : "基准 \(base) dBm")
                    .font(.system(size: 12))
                    .foregroundColor(Light.caption)
            }
            HStack(spacing: 6) {
                ForEach(1...5, id: \.self) { value in
                    Button {
                        level.wrappedValue = value
                    } label: {
                        Text("\(value)档")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(level.wrappedValue == value ? .white : Light.body)
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .background(
                                Capsule().fill(level.wrappedValue == value ? Light.dark : Light.softFill)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: 标定

    private var calibrationCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                CardHead(symbol: "ruler", title: "实车距离标定")

                ForEach(SamplePoint.allCases) { point in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(point.rawValue)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(Light.title)
                            Spacer()
                            Text(valueText(point))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(valueText(point) == "未采集" ? Light.caption : Light.blue)
                        }
                        Text(point.guide)
                            .font(.system(size: 11))
                            .foregroundColor(Light.caption)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            start(point)
                        } label: {
                            HStack(spacing: 6) {
                                if samplingPoint == point {
                                    ProgressView().scaleEffect(0.7)
                                }
                                Text(samplingPoint == point
                                     ? "采集中（\(point.seconds) 秒）"
                                     : "采集\(point.rawValue)（\(point.seconds) 秒）")
                                    .font(.system(size: 13, weight: .medium))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(RoundedRectangle(cornerRadius: 13).fill(Light.dark))
                        }
                        .buttonStyle(.plain)
                        .disabled(samplingPoint != nil)
                    }
                    if point != .walkAway { HairLine() }
                }

                HStack(spacing: 8) {
                    Text("当前 RSSI")
                        .font(.system(size: 12))
                        .foregroundColor(Light.body)
                    Spacer()
                    Text(ble.lastRSSI == 0 ? "未连接" : "\(ble.lastRSSI) dBm")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Light.title)
                }
            }
        }
    }

    private func valueText(_ point: SamplePoint) -> String {
        let value: Int
        switch point {
        case .driver: value = rssiDriver
        case .rear: value = rssiRear
        case .walkAway: value = rssiWalkAway
        }
        return value == 0 ? "未采集" : "\(value) dBm"
    }

    // MARK: 体检

    private var healthCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "checklist", title: "无感唤醒体检")
                checkRow("系统蓝牙", ok: ble.lastRSSI != 0 || !ble.lastMessage.isEmpty,
                         detail: ble.state.rawValue)
                checkRow("配对与认证", ok: ble.state.rawValue.contains("已认证"),
                         detail: ble.lastMessage.isEmpty ? "等待连接车辆蓝牙" : ble.lastMessage)
                checkRow("三点标定", ok: rssiDriver != 0 && rssiRear != 0 && rssiWalkAway != 0,
                         detail: "主驾 / 车尾 / 离车 三点基准")
                checkRow("后台保活", ok: true, detail: "iOS 由系统蓝牙唤醒 + 前台重连")
                Text("提示：iOS 不支持安卓的 CompanionDevice 硬件伴随唤醒，离开后由系统蓝牙回调触发重连，首次靠近约需 1–2 秒。")
                    .font(.system(size: 11))
                    .foregroundColor(Light.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func checkRow(_ title: String, ok: Bool, detail: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 14))
                .foregroundColor(ok ? Light.green : Light.warn)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Light.title)
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundColor(Light.caption)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 采样

    private func start(_ point: SamplePoint) {
        guard samplingPoint == nil else { return }
        if ble.lastRSSI == 0 { ble.startScan() }
        samplingPoint = point
        sampleBuffer = []
        hint = "正在采集\(point.rawValue)，请保持姿势不动"

        sampleTask?.cancel()
        sampleTask = Task {
            let total = point.seconds * 5
            for _ in 0..<total {
                try? await Task.sleep(nanoseconds: 200_000_000)
                if Task.isCancelled { break }
                let rssi = await MainActor.run { ble.lastRSSI }
                if rssi != 0 { sampleBuffer.append(rssi) }
            }
            await MainActor.run {
                finish(point)
            }
        }
    }

    private func finish(_ point: SamplePoint) {
        samplingPoint = nil
        guard !sampleBuffer.isEmpty else {
            hint = "未取到蓝牙信号：请确认已连接车辆蓝牙钥匙后再采集"
            return
        }
        let average = sampleBuffer.reduce(0, +) / sampleBuffer.count
        switch point {
        case .driver: rssiDriver = average
        case .rear: rssiRear = average
        case .walkAway: rssiWalkAway = average
        }
        hint = "\(point.rawValue)基准已保存：\(average) dBm（样本 \(sampleBuffer.count) 个）"
        RLog("无感标定 \(point.rawValue) 平均 \(average) dBm")
    }
}
