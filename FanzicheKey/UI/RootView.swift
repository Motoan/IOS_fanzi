import SwiftUI

/// 根视图：登录态分流。页面结构待实机截图到位后按 1.6.0 逐屏复刻。
struct RootView: View {
    @EnvironmentObject private var session: AppSession

    var body: some View {
        Group {
            if session.isLoggedIn {
                MainTabView()
            } else {
                LoginPlaceholderView()
            }
        }
    }
}

struct LoginPlaceholderView: View {
    @EnvironmentObject private var session: AppSession
    @State private var phone = ""
    @State private var code = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 18) {
                Text("凡子车控")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)
                Text("飞凡汽车 · 数字钥匙")
                    .font(.footnote)
                    .foregroundStyle(.gray)
                TextField("手机号", text: $phone)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numberPad)
                TextField("短信验证码", text: $code)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numberPad)
                Button("登录") {
                    RLog("login tapped, entering main view")
                    session.isLoggedIn = true
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(28)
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
