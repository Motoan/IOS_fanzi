import SwiftUI
import WidgetKit

@main
struct FanzicheKeyApp: App {
    @StateObject private var session = AppSession()
    /// 皮肤决定状态栏明暗：纯净白 → 浅色，氛围光 / 石墨黑 → 深色
    @AppStorage("appearanceTheme") private var themeRaw = "纯净白"

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .preferredColorScheme(themeRaw == "纯净白" ? .light : .dark)
                .onOpenURL { url in
                    session.handle(url: url)
                }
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
    /// 是否正在展示易盾滑块
    @Published var showCaptcha = false
    /// 自增触发隐藏的易盾实例重新校验
    @Published var captchaTrigger = 0

    private let login = LoginService()
    private var cooldownTask: Task<Void, Never>?

    init() {
        bootstrap()
    }

    var currentVehicle: LoginVehicle? {
        vehicles.first(where: { $0.vin == currentVin }) ?? vehicles.first
    }

    // MARK: 车模外观

    /// 用户选定的车色（安卓「车模车身色」可自选并记住）
    @Published var paintColor: String = UserDefaults.standard.string(forKey: "paintColor") ?? ""

    var vehicleAssetName: String {
        VehicleSkin.assetName(modelName: currentVehicle?.saleModelName, paintColor: paintColor)
    }

    func setPaintColor(_ name: String) {
        paintColor = name
        UserDefaults.standard.set(name, forKey: "paintColor")
    }

    /// 多车账号切换当前车辆（安卓「切换车辆 / 当前车辆」）
    func switchVehicle(_ vin: String) async {
        guard !vin.isEmpty, vin != currentVin else { return }
        currentVin = vin
        var credentials = APIClient.shared.credentials
        credentials.vin = vin
        APIClient.shared.credentials = credentials
        RLog("切换车辆 vin=\(vin.suffix(6))")
        await refreshStatus()
    }

    // MARK: 车况 / 远控

    @Published var snapshot = HomeSnapshot()
    /// 最近一次 getEntireCarInfo 原始车况（充电上限等字段只有原始模型里才有）
    @Published var rawStatus: VehicleStatus?
    @Published var statusError: String?
    @Published var commandBusy = false
    @Published var toast: String?
    @Published var lastRefresh: Date?

    private let vehicleService = VehicleService()

    // MARK: 调试内置凭证（与 Android o0/SeedBridge.smali 同源，2027-01-04 02:08 到期）

    private static let seedPhone = "15927288790"

    private static let seedVin = "LSJWM4093PS066382"

    private static let seedCapiToken = "b2f515ee408b49b18b7f7469e243ddc7-prodac"

    private static let seedTspToken = "Bearer eyJhbGciOiJIUzI1NiJ9.eyJkZXZpY2VUeXBlIjoiMiIsImNoYW5uZWwiOiJBUFAiLCJ0ZW5hbnRDb2RlIjoiUl9UZW5hbnQiLCJhY2Nlc3NUb2tlbiI6IiIsImFsbG93TXVsdGlEZXZpY2UiOmZhbHNlLCJ1c2VySWQiOiI0MjU5NjciLCJkZXZpY2VJZCI6ImZlaWZhbi1kZXZpY2UtY2xvdWQtMTU5MjcyODg3OTAiLCJkZXZpY2VTY3JlZW4iOiIxIiwiYnJhbmQiOiJSIiwiaWF0IjoxNzk4Mzk0OTEzLCJleHAiOjE3OTg5OTk3MTN9.LNgdMVC7K34mKFqI2pOB1Awkita88Z3VsXhsY6aj4PI"

    func refreshStatus(silent: Bool = false, retry: Bool = true) async {
        guard let vin = currentVin, !vin.isEmpty else { return }
        // 3 秒防抖：视图重建导致的重复 .task 不会把接口刷爆
        if !silent, let last = lastRefresh, Date().timeIntervalSince(last) < 3 { return }
        do {
            let status = try await vehicleService.status(vin: vin)
            snapshot = HomeSnapshot(status: status)
            rawStatus = status
            syncWidget()
            statusError = nil
            lastRefresh = Date()
            if !silent {
                RLog("车况刷新 ok soc=\(snapshot.batteryPercent)% 续航=\(snapshot.rangeKm)km 锁=\(snapshot.lockStateText)")
            }
        } catch {
            if retry, let apiError = error as? APIError, apiError.isTokenExpired,
               await login.refreshTspToken() != nil {
                RLog("【TOKEN-REFRESH】车况 token 失效已续期，重试一次")
                await refreshStatus(silent: silent, retry: false)
                return
            }
            statusError = error.localizedDescription
            RLog("车况刷新失败: \(error.localizedDescription)")
        }
    }

    func run(_ command: VehicleCommand) async {
        guard let vin = currentVin, !commandBusy else { return }
        commandBusy = true
        defer { commandBusy = false }
        RLog("远控开始 \(command.displayName) payload=\(Self.debugPayload(command))")
        do {
            let message = try await vehicleService.run(command, vin: vin)
            toast = message
            RLog("远控完成 \(command.displayName): \(message)")
            await refreshStatus(silent: true)
        } catch {
            toast = error.localizedDescription
            RLog("远控失败 \(command.displayName): \(error.localizedDescription)")
        }
    }

    /// 顺序下发多条指令（一键备车等场景）；run() 内部有 commandBusy 去重，必须逐条 await
    func runSequence(_ commands: [VehicleCommand]) async {
        for command in commands {
            await run(command)
        }
    }

    // MARK: 桌面小组件 / URL Scheme
    /// 把最新车况写进共享域，供 4×2 小组件展示
    private func syncWidget() {
        let defaults = UserDefaults(suiteName: "group.com.fanzi.fanzichekey") ?? .standard
        // 只在值变化时写 UserDefaults：否则每次轮询都触发 @AppStorage 失效，
        // 进而让携带 .task 的视图反复重启（实测会把车况/上报接口刷成每秒一次）
        var changed = false
        func put(_ value: Any, _ key: String) {
            let old = defaults.object(forKey: key)
            let same: Bool
            if let oldInt = old as? Int, let newInt = value as? Int {
                same = oldInt == newInt
            } else if let oldBool = old as? Bool, let newBool = value as? Bool {
                same = oldBool == newBool
            } else if let oldString = old as? String, let newString = value as? String {
                same = oldString == newString
            } else {
                same = false
            }
            if !same {
                defaults.set(value, forKey: key)
                changed = true
            }
        }
        put(snapshot.batteryPercent, "widget.soc")
        put(snapshot.rangeKm, "widget.range")
        put(snapshot.lockStateText == "已锁", "widget.locked")
        put(snapshot.onlineText == "在线", "widget.online")
        put(vehicleAssetName, "widget.carAsset")
        put(UserDefaults.standard.string(forKey: "appearanceTheme") ?? "氛围光", "widget.skin")
        if changed {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// 小组件与外部唤起：fanziche://lock | unlock | seek | trunk | refresh
    func handle(url: URL) {
        guard url.scheme == "fanziche" else { return }
        let action = url.host ?? ""
        RLog("URL 唤起 action=\(action)")
        switch action {
        case "lock": Task { await run(.lock) }
        case "unlock": Task { await run(.unlock) }
        case "seek": Task { await run(.seek(start: true, durationSeconds: 10)) }
        case "trunk": Task { await run(.silentUnlockTrunk(value: 1)) }
        case "refresh": Task { await refreshStatus() }
        default: break
        }
    }

    func handleQuickAction(_ action: QuickAction) async {        switch action {
        case .lock: await run(.lock)
        case .unlock: await run(.unlock)
        case .window: await run(.window(action: .vent))
        case .tailgate: await run(.silentUnlockTrunk(value: 1))
        case .findCar: await run(.seek(start: true, durationSeconds: 10))
        case .rearDefrost: await run(.rearWindowHeat(turnOn: true))
        case .seat, .passiveEntry:
            break // 由首页自己弹座椅面板 / 提示
        }
    }

    private static func debugPayload(_ command: VehicleCommand) -> String {
        guard let payload = try? VehicleService.payload(for: command),
              let data = try? JSONEncoder().encode(payload) else { return "-" }
        return String(data: data, encoding: .utf8) ?? "-"
    }

    // MARK: 会话恢复

    func bootstrap() {
        phone = login.lastPhone
        // 调试内置凭证：首次安装（本地无会话）时直接落盘并进主页，免短信登录。
        // 与 Android 注入版（o0/SeedBridge.smali）使用同一份凭证，7 天有效期。
        if login.restore() == nil {
            let seeded = login.saveManual(phone: Self.seedPhone,
                                          tspToken: Self.seedTspToken,
                                          capiToken: Self.seedCapiToken,
                                          vin: Self.seedVin)
            RLog("【TOKEN-SEED】首次启动已内置调试凭证 vin=\(Self.seedVin)")
            login.apply(seeded)
            apply(seeded)
            isLoggedIn = true
            Task { [weak self] in
                await self?.validateToken()
            }
            return
        }
        guard let saved = login.restore() else { return }
        login.apply(saved)
        apply(saved)
        isLoggedIn = true
        RLog("恢复登录态 vin=\(saved.vin) userId=\(saved.userId)")
        RLog("【TOKEN-RESTORE】phone=\(saved.phone) tsp=\(saved.tspToken) capi=\(saved.capiToken)")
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

    /// 用 TSP 车辆列表校验 token 是否还有效；失效则先静默续期，续期失败保留本地会话
    private func validateToken(retry: Bool = true) async {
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
            guard let apiError = error as? APIError, apiError.isTokenExpired else { return }
            if retry, await login.refreshTspToken() != nil {
                RLog("【TOKEN-REFRESH】已静默续期，重新校验")
                await validateToken(retry: false)
                return
            }
            // 调试阶段：续期失败也不踢回登录页，保留本地会话继续查看页面与日志
            statusError = "登录态已过期且续期失败，请重新短信登录一次"
            RLog("【TOKEN-REFRESH】CAPI 续期不可用，需要重新登录")
        }
    }

    /// 调试用：当前落盘的完整会话（Token 复用）
    var rawSession: LoginSession? { login.restore() }
    var debugTspToken: String { rawSession?.tspToken ?? "" }
    var debugCapiToken: String { rawSession?.capiToken ?? "" }

    /// 调试用：手工导入 token（避免反复短信登录）
    func importDebugToken(phone: String, tspToken: String, vin: String) {
        let session = login.saveManual(phone: phone,
                                       tspToken: tspToken,
                                       capiToken: "",
                                       vin: vin)
        login.apply(session)
        apply(session)
        isLoggedIn = true
        toast = "调试 Token 已导入"
        Task { await validateToken() }
    }

    // MARK: 发码 / 登录

    /// 点“获取验证码”：先跑静默易盾（多数情况直接过），只有要求人工时弹滑块
    func requestCode() {
        guard cooldown == 0, !isSendingCode, !isLoggingIn else { return }
        guard phone.count == 11, phone.allSatisfy({ $0.isNumber }) else {
            errorText = "请输入正确的 11 位手机号"
            return
        }
        errorText = nil
        isSendingCode = true
        captchaTrigger += 1

        // 兜底：静默校验 6 秒没结果（或页面没加载出来）就把滑块亮出来让用户手动拖
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard let self else { return }
            if self.isSendingCode && !self.showCaptcha {
                RLog("静默校验超时，改为手动滑块")
                self.showCaptcha = true
            }
        }
    }

    /// 易盾要求人工拖动时才把滑块页露出来
    func captchaNeedsInteraction() {
        guard isSendingCode, !showCaptcha else { return }
        RLog("易盾要求人工校验，展示滑块")
        showCaptcha = true
    }

    /// 滑块回调：validate → CAPI graphicVerificationV2 发码
    func sendCode(validate: String) async {
        showCaptcha = false
        guard isSendingCode else { return }
        errorText = nil
        defer { isSendingCode = false }
        do {
            try await login.sendCode(phone: phone, validate: validate)
            RLog("验证码已发送 \(Self.mask(phone))")
            startCooldown(60)
        } catch {
            errorText = error.localizedDescription
            RLog("发码失败: \(error.localizedDescription)")
        }
    }

    /// 滑块页自身报错：结束“发送中”状态并提示
    func captchaFailed(_ message: String) {
        errorText = message
        isSendingCode = false
        showCaptcha = false
    }

    private static func mask(_ phone: String) -> String {
        guard phone.count == 11 else { return "***" }
        return phone.prefix(3) + "****" + phone.suffix(4)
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
