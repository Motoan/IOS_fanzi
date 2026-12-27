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
    var acOn: Bool = false
    var rearDefrostOn: Bool = false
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
        acOn = (ac?.acOnOffDspCmd ?? 0) == 1
        rearDefrostOn = (ac?.dfstState ?? 0) == 1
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
//
// 层级对齐 Android 1.6.2 主页（ANDROID_1.6.2_UI_HIERARCHY.md §5.5），11 块自上下：
// 顶栏 → 车况摘要 → 车辆模型 → 快捷控车(4)+展开或收起 → 空调卡 → 位置卡 → 里程卡
// → 车况卡 → 一键备车(冬/夏) → 智慧出行·定时备车 → 电池与整车体检
// 二级页一律「点卡片进入」，不再用 8 宫格把层级摊平。

struct HomeDashboardView: View {
    var snapshot: HomeSnapshot = .mock
    /// 车辆主图画布资源名（APK 内车模图为服务端下发，未就位时退回占位）
    var vehicleImageName: String? = nil
    /// 整车车况（底部工作表数据）
    var health: VehicleHealthSnapshot = .mock

    var onQuickAction: (QuickAction) -> Void = { _ in }
    var onCommand: (VehicleCommand) -> Void = { _ in }
    /// 一键备车需要按顺序下发多条指令（并发会触发 commandBusy 去重丢弃）
    var onRunSequence: ([VehicleCommand]) -> Void = { _ in }
    var onOpenSettings: () -> Void = {}
    var onOpenBleKey: () -> Void = {}
    var onOpenBattery: () -> Void = {}
    var onOpenMileage: () -> Void = {}
    var onOpenSmartTravel: () -> Void = {}
    var onOpenLocation: () -> Void = {}

    /// 实机默认展开 8 项（安卓 dump 实测：锁车/车窗/尾门/寻车 + 解锁/后除霜/座椅/无感已开）
    @State private var showAllQuick = true
    @State private var showHealth = false
    @State private var showSeat = false
    @State private var showRename = false
    @State private var showDepartureEditor = false
    @State private var confirmText: String?
    @State private var pendingDeparture: DeparturePreset?
    @State private var acTemp: Int = 26

    @AppStorage("vehicleNickname") private var savedNickname = ""
    @State private var vehicleName = "飞凡汽车 F7"

    @State private var winterPreset = DeparturePreset.load(.winter)
    @State private var summerPreset = DeparturePreset.load(.summer)
    @State private var editingKind: DeparturePreset.Kind = .winter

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

                    vehicleModel
                        .padding(.top, 6)

                    quickControlHeader
                        .padding(.top, 22)

                    quickControlGrid
                        .padding(.top, 18)

                    collapseToggle
                        .padding(.top, 10)

                    cardsSection
                        .padding(.top, Theme.Spacing.cardGap)

                    locationCard
                        .padding(.top, Theme.Spacing.cardGap)

                    departureRow
                        .padding(.top, Theme.Spacing.cardGap)

                    quickLinksRow
                        .padding(.top, Theme.Spacing.cardGap)

                    batteryHealthCard
                        .padding(.top, Theme.Spacing.cardGap)
                        .padding(.bottom, 28)
                }
                .padding(.horizontal, Theme.Spacing.screenH)
            }
        }
        .onAppear {
            acTemp = snapshot.acSetTempC
        }
        .onChange(of: snapshot.acSetTempC) { acTemp = $0 }
        .sheet(isPresented: $showHealth) {
            VehicleHealthSheet(snapshot: health)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.hidden)
        }
        .sheet(isPresented: $showSeat) {
            SeatSheetView()
                .presentationDetents([.height(420), .large])
                .presentationDragIndicator(.hidden)
        }
        .sheet(isPresented: $showDepartureEditor) {
            DeparturePresetEditor(kind: editingKind) { preset in
                preset.save()
                if preset.kind == .winter { winterPreset = preset } else { summerPreset = preset }
            }
            .presentationDetents([.medium])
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
        .overlay {
            if let preset = pendingDeparture {
                ConfirmActionDialog(
                    title: "确认执行操作",
                    message: "是否执行「\(preset.kind.rawValue)」？确认后本次在线期间同类舒适控车不再重复提醒。",
                    isPresented: Binding(
                        get: { pendingDeparture != nil },
                        set: { if !$0 { pendingDeparture = nil } }
                    )
                ) {
                    let target = preset
                    var commands: [VehicleCommand] = [
                        .acSwitch(turnOn: true),
                        .acTargetTemp(temperature: target.tempC),
                        .steeringWheelHeat(turnOn: true)
                    ]
                    // 冬日走座椅加热，夏日走座椅通风；主驾/副驾档位分别下发
                    if target.kind.usesVent {
                        commands.append(.seatVent(level: target.level, seats: [.driver]))
                        commands.append(.seatVent(level: target.passengerLevel, seats: [.passenger]))
                    } else {
                        commands.append(.seatHeating(level: target.level, seats: [.driver]))
                        commands.append(.seatHeating(level: target.passengerLevel, seats: [.passenger]))
                    }
                    onRunSequence(commands)
                    pendingDeparture = nil
                }
            }
        }
    }

    // MARK: 顶栏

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

    // MARK: 车况摘要（续航 + 电量 + 锁车/在线/车端时间）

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

    private var statusLine: some View {
        HStack(alignment: .top, spacing: 7) {
            Circle()
                .fill(Theme.Palette.accentGreen)
                .frame(width: 7, height: 7)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(snapshot.lockStateText) · \(snapshot.onlineText) · 总里程 \(formattedMileage) km")
                Text("车端 \(snapshot.vehicleClock) · \(snapshot.passiveEntryHint)")
            }
            .font(Theme.Fonts.statusLine)
            .foregroundStyle(Theme.Palette.textOnDark.opacity(0.82))
            Spacer(minLength: 0)
        }
    }

    // MARK: 车辆模型（点击进电池与能耗）

    private var vehicleModel: some View {
        Button(action: onOpenBattery) {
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
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 210)
        }
        .buttonStyle(.plain)
    }

    // MARK: 快捷控车（8 项 + 收起/展开）

    private var quickControlHeader: some View {
        HStack(spacing: 0) {
            Text("快捷控车")
                .font(Theme.Fonts.sectionTitle)
                .foregroundStyle(Theme.Palette.textOnDark)
            Spacer()
            HStack(spacing: 8) {
                pill(icon: "antenna.radiowaves.left.and.right", text: "4G")
                pill(icon: "dot.radiowaves.left.and.right", text: "蓝牙")
            }
        }
    }

    private func pill(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
            Text(text)
                .font(Theme.Fonts.pill)
        }
        .foregroundStyle(Theme.Palette.pillText)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Capsule().fill(Theme.Palette.pillFill))
    }

    private var visibleQuickActions: [QuickAction] {
        let primary: [QuickAction] = [.lock, .window, .tailgate, .findCar]
        guard showAllQuick else { return primary }
        return primary + [.unlock, .rearDefrost, .seat, .passiveEntry]
    }

    private var quickControlGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 4)
        return LazyVGrid(columns: columns, spacing: 22) {
            ForEach(visibleQuickActions) { action in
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
                            QuickActionIcon(
                                action: action,
                                size: 30,
                                color: action.isActive ? Theme.Palette.accentGreen : Theme.Palette.circleButtonIcon
                            )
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

    private var collapseToggle: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { showAllQuick.toggle() }
        } label: {
            Image(systemName: showAllQuick ? "chevron.up" : "chevron.down")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.Palette.textOnDark.opacity(0.55))
                .frame(maxWidth: .infinity)
                .frame(height: 20)
        }
        .buttonStyle(.plain)
    }

    // MARK: 空调卡（车内温度 / 目标 / 除霜 / 开关 / −+）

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
                    AndroidVectorIcon(paths: AndroidIconPaths.fan,
                                      color: Theme.Palette.textSecondary)
                        .frame(width: 20, height: 20)
                }
            }

            Text(String(format: "车内 %.1f°", snapshot.cabinTempC))
                .font(Theme.Fonts.cardBody)
                .foregroundStyle(Theme.Palette.textSecondary)
                .padding(.top, 6)

            Spacer(minLength: 14)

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
            Button {
                guard acTemp > 18 else { return }
                acTemp -= 1
                onCommand(.acTargetTemp(temperature: acTemp))
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 38, height: 34)
            }
            Text("\(acTemp)°")
                .font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: .infinity)
            Button {
                guard acTemp < 32 else { return }
                acTemp += 1
                onCommand(.acTargetTemp(temperature: acTemp))
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 38, height: 34)
            }
        }
        .foregroundStyle(Theme.Palette.textPrimary)
        .background(
            Capsule().fill(Theme.Palette.stepperFill)
        )
    }

    // MARK: 位置卡

    private var locationCard: some View {
        Button(action: onOpenLocation) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(snapshot.locationTitle)
                        .font(Theme.Fonts.cardTitle)
                        .foregroundStyle(Theme.Palette.textPrimary)
                    Text("车辆位置地图 · 点击寻车导航")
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
        .buttonStyle(.plain)
    }

    // MARK: 空调 + 座椅 / 车况 双列小卡（实机布局）

    private var cardsSection: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.cardGap) {
            airConditioningCard
                .frame(maxWidth: .infinity)

            VStack(spacing: Theme.Spacing.cardGap) {
                seatComfortCard
                healthSmallCard
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var seatComfortCard: some View {
        Button {
            showSeat = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Theme.Palette.stepperFill)
                        .frame(width: 36, height: 36)
                    QuickActionIcon(action: .seat, size: 19,
                                    color: Theme.Palette.textSecondary)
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
        .buttonStyle(.plain)
    }

    private var formattedMileage: String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: snapshot.totalMileageKm)) ?? "\(snapshot.totalMileageKm)"
    }

    // MARK: 车况小卡（点击弹底部工作表）

    private var healthSmallCard: some View {
        Button {
            showHealth = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Theme.Palette.accentGreen.opacity(0.18))
                        .frame(width: 36, height: 36)
                    ShieldCheckShape()
                        .stroke(Theme.Palette.accentGreen,
                                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                        .frame(width: 19, height: 19)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("车况正常")
                        .font(Theme.Fonts.cardTitle)
                        .foregroundStyle(Theme.Palette.textPrimary)
                    Text(String(format: "%.1f bar · %@",
                                snapshot.tirePressureBar,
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
        .buttonStyle(.plain)
    }

    // MARK: 一键备车（冬日 / 夏日，长按编辑）

    private var departureRow: some View {
        HStack(spacing: Theme.Spacing.cardGap) {
            departureCard(winterPreset)
            departureCard(summerPreset)
        }
    }

    private func departureCard(_ preset: DeparturePreset) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(preset.kind.rawValue)
                .font(Theme.Fonts.cardTitle)
                .foregroundStyle(Theme.Palette.textPrimary)
            Text(preset.detailText)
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
        .contentShape(Rectangle())
        .onTapGesture { pendingDeparture = preset }
        .onLongPressGesture(minimumDuration: 0.45) {
            editingKind = preset.kind
            showDepartureEditor = true
        }
    }

    // MARK: 里程统计 / 智慧出行（实机为两枚并排纯文字卡）

    private var quickLinksRow: some View {
        HStack(spacing: Theme.Spacing.cardGap) {
            plainLink(title: "里程统计", action: onOpenMileage)
            plainLink(title: "智慧出行", action: onOpenSmartTravel)
        }
    }

    private func plainLink(title: String, action: @escaping () -> Void) -> some View {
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

    // MARK: 电池与整车体检

    private var batteryHealthCard: some View {
        Button(action: onOpenBattery) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("电池与整车体检")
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
