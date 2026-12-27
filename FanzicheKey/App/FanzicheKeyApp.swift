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

    // MARK: 登录页状态

    @Published var phone: String = ""
    @Published var code: String = ""
    @Published var vehicles: [LoginVehicle] = []
    @Published var userPhone: String = ""
    @Published var isSendingCode = false
    @Published var isLoggingIn = false
    @Published var errorText: String?
    /// 验证码重发倒计时（秒）
    @Published var cooldown = 0

    private let login = LoginService()
    private var cooldownTask: Task<Void, Never>?

    init() {
        bootstrap()
    }

    var currentVehicle: LoginVehicle? {
        vehicles.first(where: { $0.vin == currentVin }) ?? vehicles.first
    }

    // MARK: 会话恢复

    func bootstrap() {
        phone = login.lastPhone
        guard let saved = login.restore() else { return }
        login.apply(saved)
        apply(saved)
        isLoggedIn = true
        RLog("恢复登录态 vin=\(saved.vin) userId=\(saved.userId)")
        Task { [weak self] in
            await self?.validateToken()
        }
    }

    private func apply(_ session: LoginSession) {
        userPhone = session.phone
        vehicles = session.vehicles
        currentVin = session.vin
        phone = session.phone
    }

    /// 用 TSP 车辆列表校验 token 是否还有效；失效则回登录页
    private func validateToken() async {
        do {
            let list: [VehicleInfo] = try await TspAPI(client: .shared).getCurrentVehicles()
            RLog("token 校验通过，车辆数=\(list.count)")
            if let vin = list.first(where: { $0.currentVehicleFlag == true })?.vin,
               !vin.isEmpty {
                currentVin = vin
                var credentials = APIClient.shared.credentials
                credentials.vin = vin
                APIClient.shared.credentials = credentials
            }
        } catch {
            RLog("token 校验失败: \(error.localizedDescription)")
            if let apiError = error as? APIError, apiError.isTokenExpired {
                logout()
            }
        }
    }

    // MARK: 发码 / 登录

    func sendCode() async {
        guard cooldown == 0, !isSendingCode, !isLoggingIn else { return }
        errorText = nil
        isSendingCode = true
        defer { isSendingCode = false }
        do {
            try await login.sendCode(phone: phone)
            RLog("验证码已发送 \(phone)")
            startCooldown(60)
        } catch {
            errorText = error.localizedDescription
            RLog("发码失败: \(error.localizedDescription)")
        }
    }

    func loginWithCode() async {
        guard !isLoggingIn, !isSendingCode else { return }
        errorText = nil
        isLoggingIn = true
        defer { isLoggingIn = false }
        do {
            let session = try await login.login(phone: phone, code: code)
            apply(session)
            isLoggedIn = true
            code = ""
            RLog("登录成功 vin=\(session.vin) userId=\(session.userId) tokenLen=\(session.tspToken.count)")
        } catch {
            errorText = error.localizedDescription
            RLog("登录失败: \(error.localizedDescription)")
        }
    }

    func logout() {
        login.clear()
        cooldownTask?.cancel()
        cooldown = 0
        isLoggedIn = false
        code = ""
        vehicles = []
        currentVin = nil
        APIClient.shared.credentials = APICredentials()
        RLog("已退出登录")
    }

    private func startCooldown(_ seconds: Int) {
        cooldownTask?.cancel()
        cooldown = seconds
        cooldownTask = Task { [weak self] in
            while let strongSelf = self, strongSelf.cooldown > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                strongSelf.cooldown -= 1
            }
        }
    }
}
