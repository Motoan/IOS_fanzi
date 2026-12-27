import SwiftUI
import UIKit

// MARK: - 首页数据快照（先用 mock，接入 TSP 车况后替换）

struct HomeSnapshot {
    var brandLine: String = "飞凡汽车 F7"
    var rangeKm: Int = 280
    var batteryPercent: Int = 70
    var lockStateText: String = "已锁"
    var onlineText: String = "在线"
    var totalMileageKm: Int = 31166
    var vehicleClock: String = "17:33"
    var passiveEntryHint: String = "无感运行中"
    var cabinTempC: Double = 3.5
    var acSetTempC: Int = 26
    var tirePressureBar: Double = 2.1
    var doorsClosed: Bool = true
    var todayTripKm: Double = 0.0
    var locationTitle: String = "嘉定区阜康西路"

    static let mock = HomeSnapshot()
}

extension HomeSnapshot {
    /// 用 TSP 车况填快照（字段→源：Period / Lock / AC / Door）
    init(status: VehicleStatus) {
        self.init()
        let period = status.period
        let lock = status.lock
        let ac = status.ac
        let door = status.door

        if let soc = period?.bmsPackSocDsp ?? period?.bmsPackSoc {
            batteryPercent = Int(soc.rounded())
        }
        if let range = period?.imcuVehElecRng {
            rangeKm = Int(range.rounded())
        }
        if let odo = period?.vehOdo {
            totalMileageKm = Int(odo.rounded())
        }
        if let cabin = period?.acInCarTemperature {
            cabinTempC = cabin
        }
        if let temp = ac?.acLTemDspCmd {
            acSetTempC = Int(temp.rounded())
        }
        if let pressure = period?.frontLeftTirePressure, pressure > 0 {
            tirePressureBar = Double(pressure) / 100
        }
        // 源端 VehicleStatus.isLocked：VehLockingState 0/1 = 未锁，2/3/4 = 已锁
        switch lock?.vehLockingState {
        case 2, 3, 4: lockStateText = "已锁"
        case 0, 1: lockStateText = "未锁"
        default: lockStateText = "未知"
        }
        onlineText = status.isOnLine == 1 ? "在线" : "离线"

        let doors = [door?.frontLeftDoorStatus, door?.frontRightDoorStatus,
                     door?.rearLeftDoorOpenStatus, door?.rearRightDoorOpenStatus]
        doorsClosed = doors.allSatisfy { ($0 ?? 0) == 0 } && (door?.trunkOpenStatus ?? 0) == 0

        if let lat = period?.latitude, let lon = period?.longitude,
           lat != 0 || lon != 0 {
            locationTitle = String(format: "%.4f, %.4f", lat, lon)
        }
        if let eventTime = period?.eventTime, eventTime > 0 {
            let date = Date(timeIntervalSince1970: TimeInterval(eventTime) / 1000)
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
            vehicleClock = formatter.string(from: date)
        }
    }
}

// MARK: - 首页

/// 1.6.0 首页车况页，逐像素对照 `ios_shots\s00_launch.png`
struct HomeDashboardView: View {
    var snapshot: HomeSnapshot = .mock
    /// 车辆主图画布资源名（APK 内车模图为服务端下发，未就位时退回占位）
    var vehicleImageName: String? = nil
    var onQuickAction: (QuickAction) -> Void = { _ in }
    var onOpenSettings: () -> Void = {}
    var onOpenBleKey: () -> Void = {}
    var onOpenBattery: () -> Void = {}
    var onOpenMileage: () -> Void = {}
    var onOpenSmartTravel: () -> Void = {}
    var onOpenRemotePanel: () -> Void = {}
    var onOpenCharge: () -> Void = {}
    var onOpenLocation: () -> Void = {}
    var onOpenCommunity: () -> Void = {}
    var onOpenFeedback: () -> Void = {}
    var onOpenLicense: () -> Void = {}

    @State private var showMoreCards = true
    @State private var showHealth = false
    @State private var showSeat = false
    @State private var showRename = false
    @State private var confirmText: String?
    @AppStorage("vehicleNickname") private var savedNickname = ""
    @State private var vehicleName = "飞凡汽车 F7"

    var body: some View {
        ZStack {
            Theme.background

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.top, 8)

                    rangeBlock
                        .padding(.top, 18)

                    statusLine
                        .padding(.top, 10)

                    vehicleHero
                        .padding(.top, 6)

                    vehicleClockLine
                        .padding(.top, 2)

                    quickControlHeader
                        .padding(.top, 26)

                    quickControlGrid
                        .padding(.top, 18)

                    collapseArrow
                        .padding(.top, 10)

                    if showMoreCards {
                        cardsSection
                            .padding(.top, 12)

                        mapCard
                            .padding(.top, Theme.Spacing.cardGap)

                        travelPresetRow
                            .padding(.top, Theme.Spacing.cardGap)

                        quickLinksRow
                            .padding(.top, Theme.Spacing.cardGap)

                        batteryHealthCard
                            .padding(.top, Theme.Spacing.cardGap)
                            .padding(.bottom, 28)
                    }
                }
                .padding(.horizontal, Theme.Spacing.screenH)
            }
        }
        .sheet(isPresented: $showHealth) {
            HealthSheetView()
        }
        .sheet(isPresented: $showSeat) {
            SeatSheetView()
                .presentationDetents([.height(420), .large])
                .presentationDragIndicator(.hidden)
        }
        .overlay {
            if showRename {
                RenameVehicleDialog(
                    isPresented: $showRename,
                    initialName: vehicleName
                ) { newName in
                    if !newName.isEmpty {
                        vehicleName = newName
                        savedNickname = newName
                    }
                }
            }
        }
        .overlay {
            if let text = confirmText {
                ConfirmActionDialog(
                    message: text,
                    isPresented: Binding(
                        get: { confirmText != nil },
                        set: { if !$0 { confirmText = nil } }
                    )
                ) { }
            }
        }
    }

    // MARK: 顶部品牌行

    private var header: some View {
        HStack(spacing: 0) {
            Button {
                showRename = true
            } label: {
                HStack(spacing: 6) {
                    Text(vehicleName)
                        .font(Theme.Fonts.screenTitle)
                        .foregroundStyle(Theme.Palette.textOnDark)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.Palette.textOnDark.opacity(0.9))
                }
            }
            .buttonStyle(.plain)

            Spacer()
            HStack(spacing: 18) {
                Button(action: onOpenBleKey) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 19, weight: .light))
                }
                .buttonStyle(.plain)
                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 19, weight: .light))
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(Theme.Palette.textOnDark)
        }
        .onAppear {
            vehicleName = savedNickname.isEmpty ? snapshot.brandLine : savedNickname
        }
    }

    // MARK: 续航 + 电量

    private var rangeBlock: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(snapshot.rangeKm)")
                .font(Theme.Fonts.bigNumber)
                .foregroundStyle(Theme.Palette.textOnDark)
            Text("km")
                .font(Theme.Fonts.bigNumberUnit)
                .foregroundStyle(Theme.Palette.textOnDark.opacity(0.95))
                .padding(.leading, -2)

            batteryCapsule
                .padding(.leading, 6)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 6 }

            Spacer()
        }
    }

    private var batteryCapsule: some View {
        Button(action: onOpenBattery) {
            HStack(spacing: 5) {
                Image(systemName: "battery.100")
                    .font(.system(size: 13, weight: .semibold))
                Text("\(snapshot.batteryPercent)%")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(Theme.Palette.accentGreen)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: 状态行

    private var statusLine: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Theme.Palette.accentGreen)
                .frame(width: 7, height: 7)
            Text("\(snapshot.lockStateText) · \(snapshot.onlineText) · 总里程 \(formattedMileage) km")
                .font(Theme.Fonts.statusLine)
                .foregroundStyle(Theme.Palette.textOnDark.opacity(0.82))
            Spacer()
        }
    }

    private var formattedMileage: String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: snapshot.totalMileageKm)) ?? "\(snapshot.totalMileageKm)"
    }

    // MARK: 车辆主图

    private var vehicleHero: some View {
        ZStack {
            if let name = vehicleImageName, UIImage(named: name) != nil {
                Image(name)
                    .resizable()
                    .scaledToFit()
            } else {
                // 占位：车模 PNG 由服务端 open/cmda/picture 下发，落地前用剪影占位
                VStack(spacing: 2) {
                    Image(systemName: "car.side.fill")
                        .font(.system(size: 96, weight: .regular))
                        .foregroundStyle(.white.opacity(0.92))
                        .overlay(alignment: .bottom) {
                            LinearGradient(
                                colors: [.clear, .white.opacity(0.18)],
                                startPoint: .top, endPoint: .bottom
                            )
                            .frame(height: 22)
                            .offset(y: 26)
                            .mask(Image(systemName: "car.side.fill").font(.system(size: 96)))
                        }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 210)
    }

    private var vehicleClockLine: some View {
        Text("车端 \(snapshot.vehicleClock) · \(snapshot.passiveEntryHint)")
            .font(.system(size: 12))
            .foregroundStyle(Theme.Palette.textOnDark.opacity(0.68))
            .frame(maxWidth: .infinity, alignment: .center)
    }

    // MARK: 快捷控车

    private var quickControlHeader: some View {
        HStack(spacing: 0) {
            Text("快捷控车")
                .font(Theme.Fonts.sectionTitle)
                .foregroundStyle(Theme.Palette.textOnDark)
            Spacer()
            HStack(spacing: 8) {
                pill(icon: "4g", text: "4G")
                pill(icon: "dot.radiowaves.left.and.right", text: "蓝牙")
            }
        }
    }

    private func pill(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon == "4g" ? "antenna.radiowaves.left.and.right" : icon)
                .font(.system(size: 10, weight: .semibold))
            Text(text)
                .font(Theme.Fonts.pill)
        }
        .foregroundStyle(Theme.Palette.pillText)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Capsule().fill(Theme.Palette.pillFill))
    }

    private var quickControlGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 4)
        return LazyVGrid(columns: columns, spacing: 22) {
            ForEach(QuickAction.allCases) { action in
                Button {
                    onQuickAction(action)
                    switch action {
                    case .seat:
                        showSeat = true
                    case .passiveEntry:
                        break
                    default:
                        confirmText = "是否执行「\(action.title)」？确认后本次在线期间同类舒适控车不再重复提醒。"
                    }
                } label: {
                    VStack(spacing: 9) {
                        ZStack {
                            Circle()
                                .fill(Theme.Palette.circleButtonFill)
                                .frame(width: 74, height: 74)
                            Image(systemName: action.symbol)
                                .font(.system(size: 23, weight: .regular))
                                .foregroundStyle(action.isActive ? Theme.Palette.accentGreen : Theme.Palette.circleButtonIcon)
                        }
                        Text(action.title)
                            .font(Theme.Fonts.quickActionLabel)
                            .foregroundStyle(Theme.Palette.textOnDark.opacity(0.9))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var collapseArrow: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { showMoreCards.toggle() }
        } label: {
            Image(systemName: showMoreCards ? "chevron.up" : "chevron.down")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.Palette.textOnDark.opacity(0.55))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    // MARK: 卡片区

    private var cardsSection: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.cardGap) {
            airConditioningCard
                .frame(maxWidth: .infinity)

            VStack(spacing: Theme.Spacing.cardGap) {
                seatComfortCard
                    .onTapGesture { showSeat = true }
                vehicleHealthCard
                    .onTapGesture { showHealth = true }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var airConditioningCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text("智能空调")
                    .font(Theme.Fonts.cardTitle)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Spacer()
                ZStack {
                    Circle()
                        .fill(Theme.Palette.stepperFill)
                        .frame(width: 34, height: 34)
                    Image(systemName: "fanblades")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
            }
            Text(String(format: "车内 %.1f°", snapshot.cabinTempC))
                .font(Theme.Fonts.cardBody)
                .foregroundStyle(Theme.Palette.textSecondary)
                .padding(.top, 6)

            Spacer(minLength: 18)

            temperatureStepper
        }
        .padding(16)
        .frame(height: 196, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.Palette.cardFill)
        )
    }

    private var temperatureStepper: some View {
        HStack(spacing: 0) {
            Button {} label: {
                Image(systemName: "minus")
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 40, height: 40)
            }
            Text("\(snapshot.acSetTempC)°")
                .font(.system(size: 19, weight: .semibold))
                .frame(maxWidth: .infinity)
            Button {} label: {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 40, height: 40)
            }
        }
        .foregroundStyle(Theme.Palette.textPrimary)
        .background(
            Capsule().fill(Theme.Palette.stepperFill)
        )
    }

    private var seatComfortCard: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.Palette.stepperFill)
                    .frame(width: 36, height: 36)
                Image(systemName: "carseat.left")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("座椅舒适")
                    .font(Theme.Fonts.cardTitle)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Text("加热/通风")
                    .font(Theme.Fonts.cardBody)
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(height: 92)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.smallCard, style: .continuous)
                .fill(Theme.Palette.cardFillAlt)
        )
    }

    private var vehicleHealthCard: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.Palette.accentGreen.opacity(0.18))
                    .frame(width: 36, height: 36)
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(Theme.Palette.accentGreen)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("车况正常")
                    .font(Theme.Fonts.cardTitle)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Text(String(format: "%.1f bar · %@", snapshot.tirePressureBar,
                            snapshot.doorsClosed ? "门窗已关" : "门窗未关"))
                    .font(Theme.Fonts.cardBody)
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(height: 92)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.smallCard, style: .continuous)
                .fill(Theme.Palette.cardFillAlt)
        )
    }

    private var mapCard: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text(snapshot.locationTitle)
                    .font(Theme.Fonts.cardTitle)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Text(String(format: "今日行驶 %.1f km · 点击寻车导航", snapshot.todayTripKm))
                    .font(Theme.Fonts.cardBody)
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.Palette.textSecondary.opacity(0.7))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Color.white)
        )
    }

    // MARK: 冬日 / 夏日出行

    private var travelPresetRow: some View {
        HStack(spacing: Theme.Spacing.cardGap) {
            travelPresetCard(title: "冬日出行", detail: "26°C · 加热2档")
            travelPresetCard(title: "夏日出行", detail: "20°C · 通风3档")
        }
    }

    private func travelPresetCard(title: String, detail: String) -> some View {
        Button(action: onOpenSmartTravel) {
            VStack(alignment: .leading, spacing: 7) {
                Text(title)
                    .font(Theme.Fonts.cardTitle)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Text(detail)
                    .font(Theme.Fonts.cardBody)
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Color.white)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: 里程统计 / 智慧出行

    private var quickLinksRow: some View {
        let columns = [GridItem(.flexible(), spacing: Theme.Spacing.cardGap),
                       GridItem(.flexible(), spacing: Theme.Spacing.cardGap),
                       GridItem(.flexible(), spacing: Theme.Spacing.cardGap)]
        let entries: [QuickLinkEntry] = [
            QuickLinkEntry(id: 0, title: "远程控车", action: onOpenRemotePanel),
            QuickLinkEntry(id: 1, title: "充电", action: onOpenCharge),
            QuickLinkEntry(id: 2, title: "车辆位置", action: onOpenLocation),
            QuickLinkEntry(id: 3, title: "里程统计", action: onOpenMileage),
            QuickLinkEntry(id: 4, title: "智慧出行", action: onOpenSmartTravel),
            QuickLinkEntry(id: 5, title: "升级计划", action: onOpenCommunity),
            QuickLinkEntry(id: 6, title: "反馈沟通", action: onOpenFeedback),
            QuickLinkEntry(id: 7, title: "授权状态", action: onOpenLicense)
        ]
        return LazyVGrid(columns: columns, spacing: Theme.Spacing.cardGap) {
            ForEach(entries) { entry in
                quickLink(title: entry.title, action: entry.action)
            }
        }
    }

    private func quickLink(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.Palette.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.white)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: 电池与能耗体检

    private var batteryHealthCard: some View {
        Button(action: onOpenBattery) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("电池与能耗体检")
                        .font(Theme.Fonts.cardTitle)
                        .foregroundStyle(Theme.Palette.textPrimary)
                    Text("电池健康与综合能耗")
                        .font(Theme.Fonts.cardBody)
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.Palette.textSecondary.opacity(0.7))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 快捷控车动作

/// 首页底部功能入口（远程控车/充电/位置/里程/出行/社区/反馈/授权）
struct QuickLinkEntry: Identifiable {
    let id: Int
    let title: String
    let action: () -> Void
}

enum QuickAction: String, CaseIterable, Identifiable {
    case lock, window, tailgate, findCar, unlock, rearDefrost, seat, passiveEntry

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lock: return "锁车"
        case .window: return "车窗"
        case .tailgate: return "尾门"
        case .findCar: return "寻车"
        case .unlock: return "解锁"
        case .rearDefrost: return "后除霜"
        case .seat: return "座椅"
        case .passiveEntry: return "无感已开"
        }
    }

    /// 图标对照 1.6.0 首页 2×4 宫格
    var symbol: String {
        switch self {
        case .lock: return "lock.fill"
        case .window: return "rectangle.split.3x1"
        case .tailgate: return "car.rear.and.tire.marks"
        case .findCar: return "speaker.wave.2.fill"
        case .unlock: return "lock.open.fill"
        case .rearDefrost: return "rectangle.dashed"
        case .seat: return "carseat.left"
        case .passiveEntry: return "wifi"
        }
    }

    /// 「无感已开」在截图中是绿色高亮态
    var isActive: Bool { self == .passiveEntry }
}

#Preview {
    HomeDashboardView()
}
