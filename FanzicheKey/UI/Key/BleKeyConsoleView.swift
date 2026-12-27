import SwiftUI
import UIKit
import CoreBluetooth

// MARK: - 蓝牙数字钥匙控制台
//
// 基准：`ios_shots\v160\13_ble_console.png` + `13_ble_console.xml`
// 逻辑对齐 Android `o0.o0oOoI0l`（Compose 控制台）+ com.uaes.key.ble.DigitalKeyService

struct BleKeyConsoleView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var ble = DigitalKeyPeripheral.shared

    @AppStorage("bleTargetMAC") private var targetMAC: String = "6C:B2:FD:14:8A:06"
    @AppStorage("blePaired") private var paired: Bool = false
    @AppStorage("passiveEntryEnabled") private var passiveEntry: Bool = true

    /// 页面内联日志（对应 Android 端 qr23/qr26… 的 Snackbar 值）
    @State private var toast: String = ""
    @State private var hasVIN = true
    @State private var showBindGuide = false

    private var shortMAC: String {
        let parts = targetMAC.split(separator: ":")
        return parts.count == 6 ? "\(parts[4]):\(parts[5])" : "未配对"
    }

    var body: some View {
        LightScreen(
            title: "蓝牙数字钥匙",
            subtitle: "连接后首页锁车/解锁将自动优先走蓝牙",
            circleBack: true,
            onBack: { dismiss() }
        ) {
            connectionCard
            healthCheckCard
            passiveEntryCard

            if !toast.isEmpty {
                Text(toast)
                    .font(.system(size: 12))
                    .foregroundColor(Light.warn)
                    .padding(.horizontal, 6)
            }
        }
        .onAppear {
            ble.configure(mac: targetMAC, iv: [], key: [])
            // 首次进入蓝牙钥匙页弹一次绑定引导（对齐安卓 §10.14）
            if !UserDefaults.standard.bool(forKey: "bleBindGuideShown") {
                showBindGuide = true
                UserDefaults.standard.set(true, forKey: "bleBindGuideShown")
            }
        }
        .sheet(isPresented: $showBindGuide) {
            FirstBindGuideSheet(onBind: {})
        }
    }

    // MARK: 连接状态卡

    private var connectionCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                CardHead(symbol: "antenna.radiowaves.left.and.right", title: "连接状态")

                HStack {
                    HStack(spacing: 6) {
                        Circle().fill(Light.caption.opacity(0.5)).frame(width: 6, height: 6)
                        Text(ble.state.rawValue)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Light.body)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(Capsule().fill(Light.softFill))

                    Spacer()
                    Text(paired ? "已配对 · \(shortMAC)" : "未配对 · \(shortMAC)")
                        .font(.system(size: 12))
                        .foregroundColor(Light.caption)
                }

                Text("蓝牙钥匙已就绪（\(targetMAC)）")
                    .font(.system(size: 13))
                    .foregroundColor(Light.body)

                Text("首次配对指引（前提：需已在官方飞凡 App 开通数字钥匙）：请站在爱车旁打开蓝牙 → 点击下方「蓝牙配对」→ 顶部大字与系统横幅会弹出 6 位配对码（并自动复制）→ 在系统蓝牙弹窗粘贴/输入即可完成绑定。")
                    .font(.system(size: 12.5))
                    .foregroundColor(Light.warn)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    SoftActionButton(title: "同步云端钥匙") { syncCloudKey() }
                    SoftActionButton(title: "蓝牙配对") { startPairing() }
                }

                SoftActionButton(
                    title: ble.state == .ready || ble.state == .authenticated
                        ? "重置连接并重新认证"
                        : "一键连接蓝牙钥匙"
                ) {
                    connect()
                }

                SoftActionButton(title: "重置本地钥匙") { resetLocalKey() }
            }
        }
    }

    // MARK: 无感唤醒体检

    private var healthCheckCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(Color(hex: 0xF3C98A).opacity(0.45))
                            .frame(width: 34, height: 34)
                        Image(systemName: "checkmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Light.warn)
                    }
                    Text("无感唤醒体检（防被关门外）")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Light.title)
                    Spacer(minLength: 0)
                }
                .padding(.bottom, 10)

                checkRow(index: "1", text: "蓝牙与附近设备权限", status: "已就绪", ok: true)
                checkRow(index: "2", text: "车辆系统蓝牙配对", status: "去配对", ok: false) {
                    openSystemBluetoothSettings()
                }
                checkRow(index: "3", text: "系统伴随设备硬件唤醒", status: "去关联", ok: false) {
                    openAppSettings()
                }
                checkRow(index: "4", text: "关闭系统省电优化（防息屏杀进程）", status: "去设置", ok: false) {
                    openAppSettings()
                }

                Text("国产手机贴士（vivo / 小米 / OPPO / 华为）：建议在系统应用管理中为「凡凡车控」开启「允许自启动 / 关联启动」，防止手动清理后台后系统拦截硬件自动唤醒。")
                    .font(.system(size: 12))
                    .foregroundColor(Light.caption)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
        }
    }

    private func checkRow(
        index: String,
        text: String,
        status: String,
        ok: Bool,
        action: (() -> Void)? = nil
    ) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(ok ? "✓" : "•")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(ok ? Light.green : Light.caption)
                .frame(width: 12)
            Text("\(index). \(text)")
                .font(.system(size: 13.5, weight: ok ? .semibold : .regular))
                .foregroundColor(ok ? Light.green : Light.title)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let action {
                Button(action: action) {
                    Text(status)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Light.title)
                }
                .buttonStyle(.plain)
            } else {
                Text(status)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Light.green)
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: 无感靠近

    private var passiveEntryCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("无感靠近解锁 / 离开锁车")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Light.title)

                Toggle(isOn: $passiveEntry) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("靠近自动解锁")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Light.title)
                        Text("依 RSSI 距离判定，离开后自动上锁")
                            .font(.system(size: 12))
                            .foregroundColor(Light.caption)
                    }
                }
                .tint(Light.green)
            }
        }
    }

    // MARK: - 动作

    private func connect() {
        guard hasVIN else {
            toast = "尚未选择车辆 VIN，无法连接蓝牙钥匙"
            return
        }
        ble.startScan()
        toast = ""
    }

    private func startPairing() {
        guard hasVIN else {
            toast = "尚未选择车辆 VIN，无法配对"
            return
        }
        ble.startScan()
    }

    private func syncCloudKey() {
        // 走 TSP 数字钥匙下发接口（DigitalKey.downloadKey），落地后替换
        toast = "云端钥匙同步中…"
    }

    private func resetLocalKey() {
        guard hasVIN else {
            toast = "尚未选择车辆 VIN，无法重置本地钥匙"
            return
        }
        ble.disconnect()
        paired = false
        toast = "本地钥匙已重置"
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func openSystemBluetoothSettings() {
        guard let url = URL(string: "App-Prefs:Bluetooth") else { return }
        UIApplication.shared.open(url)
    }
}

#Preview {
    NavigationStack { BleKeyConsoleView() }
}
