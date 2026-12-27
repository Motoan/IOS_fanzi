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
    @State private var path: [AppRoute] = []

    var body: some View {
        // 1.6.0 首页底部没有 TabBar（整屏纵向流，底部止于电池体检卡），
        // 全部二级页面走 push 栈。
        NavigationStack(path: $path) {
            HomeDashboardView(
                onOpenSettings: { path.append(.settings) },
                onOpenBleKey: { path.append(.bleKeyConsole) },
                onOpenBattery: { path.append(.battery) },
                onOpenMileage: { path.append(.mileage) },
                onOpenSmartTravel: { path.append(.smartTravel) }
            )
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
