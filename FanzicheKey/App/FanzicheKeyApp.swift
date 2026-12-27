import SwiftUI

@main
struct FanzicheKeyApp: App {
    @StateObject private var session = AppSession()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .preferredColorScheme(.dark)
        }
    }
}

/// 全局会话：登录态、当前车辆、BLE 钥匙状态
@MainActor
final class AppSession: ObservableObject {
    @Published var isLoggedIn = false
    @Published var currentVin: String?
    @Published var bleState: String = "未连接"

    func bootstrap() {
        // 阶段一：恢复本地令牌，失败则跳登录
    }
}
