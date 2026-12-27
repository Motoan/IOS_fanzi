import SwiftUI

/// 根视图：登录态分流
struct RootView: View {
    @EnvironmentObject private var session: AppSession

    var body: some View {
        Group {
            if session.isLoggedIn {
                MainTabView()
            } else {
                LoginView()
            }
        }
    }
}

enum AppRoute: Hashable {
    case settings
    case bleKeyConsole
    case battery
    case mileage
    case smartTravel
}

struct MainTabView: View {
    @EnvironmentObject private var session: AppSession
    @State private var path: [AppRoute] = []

    var body: some View {
        // 1.6.0 首页底部没有 TabBar（整屏纵向流，底部止于电池体检卡），
        // 全部二级页面走 push 栈。
        NavigationStack(path: $path) {
            HomeDashboardView(
                snapshot: session.snapshot,
                onQuickAction: { action in
                    Task { await session.handleQuickAction(action) }
                },
                onOpenSettings: { path.append(.settings) },
                onOpenBleKey: { path.append(.bleKeyConsole) },
                onOpenBattery: { path.append(.battery) },
                onOpenMileage: { path.append(.mileage) },
                onOpenSmartTravel: { path.append(.smartTravel) }
            )
            .refreshable { await session.refreshStatus() }
            .task {
                await session.refreshStatus()
                while !Task.isCancelled {
                    // 官方 App 每 50 秒拉一次 getEntireCarInfo（抓包实测 13:59:55 → 14:00:45 → 14:01:35）
                    try? await Task.sleep(nanoseconds: 50_000_000_000)
                    if Task.isCancelled { break }
                    await session.refreshStatus(silent: true)
                }
            }
            .overlay(alignment: .bottom) { toastView }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .settings: SettingsView()
                case .bleKeyConsole: BleKeyConsoleView()
                case .battery: BatteryView()
                case .mileage: MileageView()
                case .smartTravel: SmartTravelView()
                }
            }
        }
    }

    @ViewBuilder
    private var toastView: some View {
        if let toast = session.toast {
            Text(toast)
                .font(.footnote)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: toast) {
                    try? await Task.sleep(nanoseconds: 2_500_000_000)
                    session.toast = nil
                }
        } else if session.commandBusy {
            HStack(spacing: 8) {
                ProgressView()
                Text("指令下发中…").font(.footnote)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(.bottom, 24)
        } else if let error = session.statusError {
            Text(error)
                .font(.footnote)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.red.opacity(0.2), in: Capsule())
                .padding(.bottom, 24)
        }
    }
}

struct HomePlaceholderView: View {
    @EnvironmentObject private var session: AppSession
    @StateObject private var ble = DigitalKeyPeripheral()

    var body: some View {
        NavigationStack {
            List {
                Section("车辆状态") {
                    LabeledContent("VIN", value: session.currentVin ?? "未绑定")
                    LabeledContent("蓝牙", value: ble.state.rawValue)
                    LabeledContent("RSSI", value: ble.lastRSSI == 0 ? "-" : "\(ble.lastRSSI) dBm")
                }
                Section("数字钥匙") {
                    Button("开始扫描车辆") { ble.startScan() }
                    Button("断开") { ble.disconnect() }
                    Text(ble.lastMessage).font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("凡凡车控")
        }
    }
}
