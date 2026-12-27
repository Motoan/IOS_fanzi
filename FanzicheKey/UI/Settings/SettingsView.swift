import SwiftUI
import UIKit

// MARK: - 设置页
//
// 基准：`ios_shots\v160\03_settings.png` + `03_settings.xml`
// 文案逐字取自 XML dump，一字不改。

enum AppearanceTheme: String, CaseIterable, Identifiable {
    case pure = "纯净白"
    case ambient = "氛围光"
    case graphite = "石墨黑"

    var id: String { rawValue }

    /// 缩略预览的底色
    var previewColors: [Color] {
        switch self {
        case .pure: return [Color(hex: 0xFFFFFF), Color(hex: 0xF2F4F6)]
        case .ambient: return [Color(hex: 0x8C99A5), Color(hex: 0xC9D2D9), Color(hex: 0xFFFFFF)]
        case .graphite: return [Color(hex: 0x1C1F24), Color(hex: 0x3A3F46)]
        }
    }

    /// 预览里三点指示器的颜色
    var dotColor: Color {
        switch self {
        case .pure: return Color(hex: 0x1F262E)
        case .ambient: return Color.white.opacity(0.9)
        case .graphite: return Color.white.opacity(0.9)
        }
    }

    /// 右上角当前值文案
    var caption: String { rawValue }

    /// 副标题随选中项变化（对齐安卓实机 §10.9）
    var subtitle: String {
        switch self {
        case .pure: return "理想风极简纯白 · 零边框浅灰浮岛"
        case .ambient: return "氛围光渐变 · 镜面倒影毛玻璃"
        case .graphite: return "特斯拉风纯黑灰 · 无框极简列表"
        }
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: AppSession

    @AppStorage("appearanceTheme") private var themeRaw: String = AppearanceTheme.pure.rawValue
    @AppStorage("carColorMode") private var carColorMode: String = "自动跟随车辆颜色"
    @AppStorage("keepAliveNotification") private var keepAlive: Bool = false

    @State private var showCarColorMenu = false
    @State private var refreshTick = 0

    private var theme: AppearanceTheme {
        AppearanceTheme(rawValue: themeRaw) ?? .ambient
    }

    var body: some View {
        LightScreen(
            title: "设置",
            trailingSymbol: "arrow.triangle.2.circlepath",
            onTrailingTap: { refreshTick += 1 },
            onBack: { dismiss() }
        ) {
            // 与安卓实机设置页同构（§5.6.1）：外观主题 → 车模车身色 → 车主卡 → 钥匙与服务。
            // iOS 多出的偏好/服务/诊断收进「更多设置」，默认收起，避免设置页比安卓多一大截。
            appearanceCard
            carColorCard
            vipCard
            GroupLabel(text: "钥匙与服务")
            keyServicesCard
            wakeWidgetCard
            guideCard
            vehiclesCard
            moreSection
        }
        .task { await loadLicense() }
        .confirmationDialog("切换车辆", isPresented: $showVehiclePicker, titleVisibility: .hidden) {
            ForEach(session.vehicles) { vehicle in
                Button(vehicle.displayName + " · " + String(vehicle.vin.suffix(6))) {
                    Task { await session.switchVehicle(vehicle.vin) }
                }
            }
            Button("取消", role: .cancel) {}
        }
        .sheet(isPresented: $showTokenImport) {
            DebugTokenSheet().environmentObject(session)
        }
        .sheet(isPresented: $showBindGuide) {
            FirstBindGuideSheet(onBind: { showBindGuide = false })
        }
    }

    // MARK: 更多设置（安卓设置页没有的 iOS 扩展项，默认收起）

    @State private var showAdvanced = false

    private var moreSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { showAdvanced.toggle() }
            } label: {
                HStack {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17))
                        .foregroundColor(Light.caption)
                        .frame(width: 26)
                    Text("更多设置")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Light.title)
                    Spacer()
                    Image(systemName: showAdvanced ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Light.caption)
                }
                .padding(.horizontal, 16)
                .frame(height: 56)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Light.card)
                )
            }
            .buttonStyle(.plain)

            if showAdvanced {
                GroupLabel(text: "车辆与偏好")
                preferenceCard
                GroupLabel(text: "车控与增值")
                servicesCard
                GroupLabel(text: "诊断")
                diagCard
            }
        }
    }

    // MARK: 自动唤醒 / 桌面小组件（安卓实机设置页底部两项）

    private var wakeWidgetCard: some View {
        CardBox(padding: 16) {
            VStack(spacing: 0) {
                SettingRow(symbol: "sunrise", symbolTint: Light.warn,
                           title: "进入 App 自动唤醒车辆",
                           subtitle: "开启后打开或切回 App 时自动唤醒休眠车辆拉取最新车况；关闭则仅下拉刷新时唤醒") {
                    Toggle("", isOn: $autoWake)
                        .labelsHidden()
                        .tint(Light.green)
                }
                HairLine()
                SettingRow(symbol: "square.grid.2x2", symbolTint: Light.title,
                           title: "桌面小组件定时刷新",
                           subtitle: "4×2 桌面小组件自动跟随当前皮肤，夜间 0:00–7:00 非充电时静默省电") {
                    Menu(widgetRefresh) {
                        ForEach(["关闭", "15分", "30分", "60分"], id: \.self) { option in
                            Button(option) { widgetRefresh = option }
                        }
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Light.blue)
                }
            }
        }
    }

    // MARK: 新手使用与配对指引（安卓 §10.9 第 7 组）

    @State private var showBindGuide = false

    private var guideCard: some View {
        Button {
            showBindGuide = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Light.softFill)
                        .frame(width: 38, height: 38)
                    Image(systemName: "book.closed")
                        .font(.system(size: 16))
                        .foregroundColor(Light.blue)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("新手使用与配对指引")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Light.title)
                    Text("蓝牙配对步骤与常见问题说明")
                        .font(.system(size: 12))
                        .foregroundColor(Light.caption)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Light.caption)
            }
            .padding(.horizontal, 16)
            .frame(height: 72)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Light.card)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: 账号绑定车辆（安卓 §10.9 第 8 组）

    private var vehiclesCard: some View {
        CardBox(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("账号绑定车辆（\(session.vehicles.count) 辆）")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Light.title)
                    Spacer()
                }

                if session.vehicles.isEmpty {
                    Text("当前会话未返回车辆列表，下拉刷新或重新登录后再试。")
                        .font(.system(size: 12))
                        .foregroundColor(Light.caption)
                } else {
                    ForEach(session.vehicles) { vehicle in
                        Button {
                            Task { await session.switchVehicle(vehicle.vin) }
                        } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(vehicle.displayName)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundColor(Light.title)
                                    Text("\(vehicle.licensePlate ?? "—") · \(maskedVin(vehicle.vin))")
                                        .font(.system(size: 12))
                                        .foregroundColor(Light.caption)
                                }
                                Spacer(minLength: 8)
                                if vehicle.vin == session.currentVin {
                                    Text("当前车辆")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(Light.blue)
                                        .padding(.horizontal, 8)
                                        .frame(height: 22)
                                        .background(Capsule().fill(Light.blue.opacity(0.12)))
                                } else {
                                    Text(vehicle.roleName ?? "owner")
                                        .font(.system(size: 11))
                                        .foregroundColor(Light.caption)
                                }
                            }
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)

                        if vehicle.vin != session.vehicles.last?.vin {
                            HairLine()
                        }
                    }
                }
            }
        }
    }

    private func maskedVin(_ vin: String) -> String {
        guard vin.count > 8 else { return vin }
        return vin.prefix(4) + "****" + vin.suffix(4)
    }

    // MARK: 偏好设置

    @AppStorage("autoWakeOnLaunch") private var autoWake = true
    @AppStorage("mapAppChoice") private var mapApp = "标准地图"
    @AppStorage("widgetRefreshMinutes") private var widgetRefresh = "30分"

    @State private var license: LicenseStatus?
    @State private var showVehiclePicker = false
    @State private var showTokenImport = false
    @State private var licenseLoaded = false

    private var preferenceCard: some View {
        CardBox(padding: 16) {
            VStack(spacing: 0) {
                SettingRow(symbol: "map", symbolTint: Light.blue,
                           title: "导航地图应用",
                           subtitle: "车辆位置页「步行寻车 / 驾车前往」使用的默认地图") {
                    Button(mapApp) { cycleMapApp() }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Light.blue)
                }
            }
        }
    }

    private func cycleMapApp() {
        let options = ["标准地图", "高德地图", "百度地图"]
        let index = options.firstIndex(of: mapApp) ?? 0
        mapApp = options[(index + 1) % options.count]
    }

    private func cycleWidgetRefresh() {
        let options = ["15分", "30分", "60分"]
        let index = options.firstIndex(of: widgetRefresh) ?? 1
        widgetRefresh = options[(index + 1) % options.count]
    }

    private func loadLicense() async {
        guard !licenseLoaded, let vin = session.currentVin else { return }
        licenseLoaded = true
        let body = LicenseReportRequest(phone: session.userPhone,
                                        vin: vin,
                                        vehicleName: session.currentVehicle?.displayName,
                                        deviceId: APIClient.shared.credentials.deviceId,
                                        deviceModel: "iPhone",
                                        androidVersion: nil,
                                        appVersion: "1.6.2",
                                        bleKeySynced: nil,
                                        bleBonded: nil,
                                        bleAuthenticated: nil,
                                        companionAssociated: nil,
                                        batteryOptIgnored: nil,
                                        bleLastStatus: session.bleState,
                                        modelId: session.currentVehicle?.modelId,
                                        paintColor: session.paintColor,
                                        paintColorCode: nil,
                                        customNickname: nil,
                                        bleCalibrated: (UserDefaults.standard.integer(forKey: "rssiDriver") != 0),
                                        bleDriverRssi: nil,
                                        bleRearRssi: nil,
                                        bleWalkAwayRssi: nil,
                                        bleUnlockLevel: UserDefaults.standard.integer(forKey: "unlockLevel"),
                                        bleLockLevel: UserDefaults.standard.integer(forKey: "lockLevel"),
                                        bleCloseThresholdDbm: nil,
                                        bleLockThresholdDbm: nil,
                                        bleLastRssi: nil,
                                        blePersonalizedBits: nil,
                                        event: "settings")
        license = try? await KeyGateway.shared.report(body)
    }

    // MARK: 车控与增值入口

    private var servicesCard: some View {
        CardBox(padding: 16) {
            VStack(spacing: 0) {
                NavigationLink { PassiveEntryView() } label: {
                    linkRow(symbol: "figure.walk.motion", tint: Light.green,
                            title: "无感解锁与距离标定",
                            subtitle: "靠近自动解锁 / 离开自动锁车 / 三点 RSSI 采集 5 档")
                }
                .buttonStyle(.plain)
                HairLine()
                NavigationLink { RemotePanelView() } label: {
                    linkRow(symbol: "slider.horizontal.3", tint: Light.blue,
                            title: "远程控车面板",
                            subtitle: "空调、座椅、方向盘、遮阳帘、车窗四态")
                }
                .buttonStyle(.plain)
                HairLine()
                NavigationLink { VehicleLocationView() } label: {
                    linkRow(symbol: "map", tint: Light.blue,
                            title: "车辆位置与导航",
                            subtitle: "步行寻车 / 驾车前往")
                }
                .buttonStyle(.plain)
                HairLine()
                NavigationLink { CommunityView() } label: {
                    linkRow(symbol: "list.bullet.rectangle", tint: Light.title,
                            title: "升级计划与需求投票",
                            subtitle: "提交需求、为车友投票")
                }
                .buttonStyle(.plain)
                HairLine()
                NavigationLink { FeedbackView() } label: {
                    linkRow(symbol: "bubble.left.and.bubble.right", tint: Light.warn,
                            title: "反馈与作者沟通",
                            subtitle: "一对一留言、Bug 反馈")
                }
                .buttonStyle(.plain)
                HairLine()
                NavigationLink { LicenseView() } label: {
                    linkRow(symbol: "checkmark.seal", tint: Light.goldEnd,
                            title: "授权与付费",
                            subtitle: "试用期、过渡期领取、付款核对")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func linkRow(symbol: String, tint: Color, title: String, subtitle: String) -> some View {
        SettingRow(symbol: symbol, symbolTint: tint, symbolFill: tint.opacity(0.10),
                   title: title, subtitle: subtitle) {
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Light.caption.opacity(0.7))
        }
    }

    // MARK: 诊断

    private var diagCard: some View {
        CardBox(padding: 16) {
            VStack(spacing: 0) {
                SettingRow(symbol: "stethoscope", symbolTint: Light.title,
                           title: "诊断日志",
                           subtitle: diagHint) {
                    Button("上传") { Task { await uploadDiag() } }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Light.blue)
                }
                HairLine()
                SettingRow(symbol: "key.horizontal", symbolTint: Light.green,
                           title: "调试 Token",
                           subtitle: "调试期免短信登录：查看当前 Token，或直接导入已有 Token") {
                    Button("导入") { showTokenImport = true }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Light.blue)
                }
                HairLine()
                SettingRow(symbol: "rectangle.portrait.and.arrow.right", symbolTint: Light.warn,
                           title: "退出登录",
                           subtitle: "退出后将清除本地加密保存的 Token 与当前车辆选择") {
                    Button("退出") { session.logout(); dismiss() }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Light.warn)
                }
            }
        }
    }

    @State private var diagHint: String = "加密上报到作者后台，便于定位问题"

    private func uploadDiag() async {
        guard let vin = session.currentVin else {
            diagHint = "尚未选择车辆"
            return
        }
        diagHint = "上传中…"
        let body = DiagLogRequest(phone: session.userPhone,
                                  vin: vin,
                                  deviceId: APIClient.shared.credentials.deviceId,
                                  deviceModel: "iPhone",
                                  androidVersion: nil,
                                  appVersion: "1.6.2",
                                  trigger: "manual",
                                  bleKeySynced: nil,
                                  bleBonded: nil,
                                  bleAuthenticated: nil,
                                  companionAssociated: nil,
                                  batteryOptIgnored: nil,
                                  statusSummary: "\(session.snapshot.lockStateText) · \(session.snapshot.batteryPercent)% · \(session.bleState)",
                                  logText: RemoteLog.shared.exportText(),
                                  privilegeCodes: nil,
                                  modelId: session.currentVehicle?.modelId,
                                  paintColor: session.paintColor,
                                  paintColorCode: nil,
                                  customNickname: nil)
        do {
            _ = try await KeyGateway.shared.diagLog(body)
            diagHint = "诊断日志已加密上传到后台"
        } catch {
            diagHint = "上传失败：\(error.localizedDescription)"
        }
    }

    // MARK: 外观主题

    private var appearanceCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("外观主题")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Light.title)
                        Text(theme.subtitle)
                            .font(.system(size: 12))
                            .foregroundColor(Light.caption)
                    }
                    Spacer(minLength: 8)
                    Text(theme.caption)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Light.blue)
                }

                HStack(spacing: 10) {
                    ForEach(AppearanceTheme.allCases) { option in
                        themeTile(option)
                    }
                }
            }
        }
    }

    private func themeTile(_ option: AppearanceTheme) -> some View {
        let selected = option == theme
        return Button {
            themeRaw = option.rawValue
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: option.previewColors,
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: 68)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.black.opacity(0.06), lineWidth: 1)
                        )
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { _ in
                            Circle()
                                .fill(option.dotColor)
                                .frame(width: 5, height: 5)
                        }
                    }
                }
                .padding(5)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(selected ? Color.black : Color.clear, lineWidth: 2)
                )

                Text(option.rawValue)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundColor(Light.title)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: 车模车身色

    private var carColorCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("车模车身色")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Light.title)
                        Text("同步首页与桌面小组件")
                            .font(.system(size: 12))
                            .foregroundColor(Light.caption)
                    }
                    Spacer(minLength: 8)
                    CarThumbnail(assetName: session.vehicleAssetName)
                        .frame(width: 96, height: 44)
                }

                Button {
                    showCarColorMenu.toggle()
                } label: {
                    HStack {
                        Text(carColorMode)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Light.title)
                        Spacer()
                        Image(systemName: "triangle.fill")
                            .font(.system(size: 9))
                            .rotationEffect(.degrees(180))
                            .foregroundColor(Light.caption)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(Color(hex: 0xE2E6EA), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .confirmationDialog("车模车身色", isPresented: $showCarColorMenu, titleVisibility: .hidden) {
                    Button("自动跟随车辆颜色") { session.setPaintColor("") }
                    ForEach(VehicleSkin.colorOptions(modelName: session.currentVehicle?.saleModelName), id: \.asset) { item in
                        Button(item.label) { session.setPaintColor(item.label) }
                    }
                    Button("取消", role: .cancel) {}
                }
            }
        }
    }

    // MARK: VIP 授权卡

    private var vipCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.55), lineWidth: 1.5)
                            .frame(width: 40, height: 40)
                        Image(systemName: "lock.fill")
                            .font(.system(size: 14))
                            .foregroundColor(Color(hex: 0xF4E7C9))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("凡凡车控 尊享车主")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                        Text("账号 \(session.userPhone.isEmpty ? "未绑定" : session.userPhone)")
                            .font(.system(size: 12))
                            .foregroundColor(Color.white.opacity(0.78))
                    }
                }
                Spacer(minLength: 8)
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color(hex: 0xE8D9B4))
                        .frame(width: 5, height: 5)
                    Text(vipBadgeText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(hex: 0x3A2C10))
                }
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(Capsule().fill(Color(hex: 0xE8DCC0)))
            }

            VStack(spacing: 0) {
                vipRow("付费状态", vipPaidText)
                vipRow("有效期（绑定车架号）", vipExpiryText)
                vipRow("绑定车架号", session.currentVin ?? "未绑定", valueColor: Color.white.opacity(0.82))
            }
            .padding(.top, 18)

            HStack(spacing: 10) {
                Spacer()
                Button {
                    showVehiclePicker = true
                } label: {
                    Text("切换车辆")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Color(hex: 0x2A2010))
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(Capsule().fill(Color.white.opacity(0.86)))
                }
                .buttonStyle(.plain)

                Button {
                    refreshTick += 1
                } label: {
                    Text("刷新授权状态")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Color(hex: 0x2A2010))
                        .padding(.horizontal, 18)
                        .frame(height: 40)
                        .background(Capsule().fill(Color.white))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 14)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Light.goldGradient)
        )
    }

    /// 授权徽标（右上角胶囊）
    private var vipBadgeText: String {
        if license?.isPaid == true { return "永久尊享 VIP" }
        if license?.allowed == true { return "体验试用中" }
        return "未付费（试用版）"
    }

    private var vipPaidText: String {
        if license?.isPaid == true { return license?.status ?? "已付费 · 尊享会员" }
        if license?.allowed == true { return "体验试用中" }
        return "未付费（试用版）"
    }

    private var vipExpiryText: String {
        guard let expires = license?.expiresAt, expires > 0 else {
            return license == nil ? "未查询" : "永久有效"
        }
        let date = Date(timeIntervalSince1970: TimeInterval(expires) / 1000)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return formatter.string(from: date)
    }

    private func vipRow(_ key: String, _ value: String, valueColor: Color = .white) -> some View {        HStack {
            Text(key)
                .font(.system(size: 13))
                .foregroundColor(Color.white.opacity(0.62))
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(valueColor)
        }
        .padding(.vertical, 7)
    }

    // MARK: 钥匙与服务

    private var keyServicesCard: some View {
        CardBox(padding: 16) {
            VStack(spacing: 0) {
                NavigationLink {
                    BleKeyConsoleView()
                } label: {
                    SettingRow(
                        symbol: "antenna.radiowaves.left.and.right",
                        symbolTint: Light.blue,
                        symbolFill: Light.blue.opacity(0.10),
                        title: "蓝牙数字钥匙控制台",
                        subtitle: "BLE 扫描配对、直连解锁与靠近无感校准"
                    ) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Light.caption.opacity(0.7))
                    }
                }
                .buttonStyle(.plain)

                HairLine()

                SettingRow(
                    symbol: "shield",
                    symbolTint: Light.title,
                    symbolFill: Light.softFill,
                    title: "通知栏常驻保活",
                    subtitle: "常驻显示电量、续航、联网与蓝牙状态，支持快捷锁车解锁"
                ) {
                    Toggle("", isOn: $keepAlive)
                        .labelsHidden()
                        .tint(Light.green)
                }
            }
        }
    }
}

/// 设置页右下角的小车缩略图（真实车模资源，来自 APK drawable-nodpi）
struct CarThumbnail: View {
    var assetName: String = "car_f7_white"

    var body: some View {
        ZStack {
            if UIImage(named: assetName) != nil {
                Image(assetName)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "car.side.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(Color(hex: 0xC9B49A))
            }
            Ellipse()
                .fill(Color.black.opacity(0.08))
                .frame(height: 5)
                .offset(y: 18)
        }
    }
}

#Preview {
    NavigationStack { SettingsView() }
}
