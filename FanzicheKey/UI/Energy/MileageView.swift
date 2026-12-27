import SwiftUI

// MARK: - 里程与电耗数据

struct TripRecord: Identifiable {
    let id = UUID()
    var date: String
    var distanceKm: Double
    var avgConsumption: Double
}

struct MileageScreenSnapshot {
    var todayAvgConsumption: String = "--"
    var totalOdometerKm: Int = 31166
    var estimatedConsumption: String = "--"
    var chargeSessions: Int = 0
    var trips: [TripRecord] = []

    static let mock = MileageScreenSnapshot()
}

// MARK: - 里程与电耗页
//
// 基准：`ios_shots\v160\10_mileage.png`
// 层级对齐 ANDROID_1.6.2_UI_HIERARCHY.md §5.6.4：
// 充电统计（0 次）｜按天/按周/按月 → 今日里程/今日平均电耗 → 总里程/综合估算电耗 → 7 日柱状图 → 行程明细空态

struct MileageView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var tab: Int = 0          // 0 里程与电耗 / 1 充电统计
    @State private var period: Int = 0       // 0 按天 / 1 按周 / 2 按月

    private let periods = ["按天", "按周", "按月"]

    private var vehicleName: String {
        session.currentVehicle?.displayName ?? "飞凡汽车 F7"
    }

    private var snapshot: MileageScreenSnapshot {
        guard let status = session.rawStatus else { return .mock }
        return MileageScreenSnapshot.from(status)
    }

    /// 今日里程：以当日首次刷新到的总里程为基准差分（车端不直发"今日里程"字段）
    private var todayKm: Double {
        let odo = snapshot.totalOdometerKm
        guard odo > 0 else { return 0 }
        let defaults = UserDefaults.standard
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let today = formatter.string(from: Date())
        if defaults.string(forKey: "mileage.day") != today
            || defaults.object(forKey: "mileage.baseOdo") == nil {
            defaults.set(today, forKey: "mileage.day")
            defaults.set(odo, forKey: "mileage.baseOdo")
            return 0
        }
        let base = defaults.integer(forKey: "mileage.baseOdo")
        if odo < base {
            defaults.set(odo, forKey: "mileage.baseOdo")
            return 0
        }
        return Double(odo - base)
    }

    /// 近 7 日柱状图标签（末尾为今天）；历史里程切片由本地缓存累积，暂无记录时为 0
    private var weekBars: [(String, Double)] {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        var bars: [(String, Double)] = []
        for offset in stride(from: 6, through: 0, by: -1) {
            let date = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
            bars.append((offset == 0 ? "今天" : formatter.string(from: date),
                         offset == 0 ? todayKm : 0))
        }
        return bars
    }

    var body: some View {
        LightScreen(
            title: "里程与电耗",
            trailingText: vehicleName,
            onBack: { dismiss() }
        ) {
            topTabs
            if tab == 0 {
                periodTabs
                summaryCard
                tripListCard
            } else {
                chargingCard
            }
        }
        .refreshable { await session.refreshStatus() }
    }

    private var topTabs: some View {
        HStack(spacing: 10) {
            SelectChip(label: "里程与电耗", selected: tab == 0) { tab = 0 }
            SelectChip(label: "充电统计（\(snapshot.chargeSessions)次）", selected: tab == 1) { tab = 1 }
        }
    }

    private var periodTabs: some View {
        HStack(spacing: 10) {
            ForEach(0..<periods.count, id: \.self) { i in
                SelectChip(label: periods[i], selected: period == i) { period = i }
            }
        }
    }

    // MARK: 充电统计（对齐安卓 §10.6）

    @AppStorage("batteryPackKwh") private var packKwh: Int = 77

    private var chargingCard: some View {
        VStack(spacing: 14) {
            CardBox(padding: 18) {
                VStack(alignment: .leading, spacing: 14) {
                    CardHead(symbol: "bolt.car", title: "累计充电统计")

                    HStack(spacing: 10) {
                        metricTile("累计充电量", "0.0 kWh")
                        metricTile("累计充电次数", "\(snapshot.chargeSessions) 次")
                    }
                    HStack(spacing: 10) {
                        metricTile("本月充电量", "0.0 kWh")
                        metricTile("平均每次充电", "--")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("电池包容量（用于换算电量）")
                            .font(.system(size: 13))
                            .foregroundColor(Light.caption)
                        HStack(spacing: 10) {
                            ForEach([64, 77, 90], id: \.self) { value in
                                SelectChip(label: "\(value)度", selected: packKwh == value) {
                                    packKwh = value
                                }
                            }
                        }
                    }
                }
            }

            CardBox {
                VStack(alignment: .leading, spacing: 8) {
                    CardHead(symbol: "list.bullet.rectangle", title: "每次充电明细（共 0 次）")
                    Text("暂无已记录的充电记录。车辆每次充电导致电量上升后，打开 App 刷新车况即可自动记录本次充电量、起止 SOC 与累计电量。")
                        .font(.system(size: 12))
                        .foregroundColor(Light.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var summaryCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                CardHead(symbol: "chart.line.uptrend.xyaxis", title: "今日里程 与 周期平均电耗")

                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        metricTile("今日里程", String(format: "%.1f km", todayKm))
                        metricTile("今日平均电耗", snapshot.todayAvgConsumption)
                    }
                    HStack(spacing: 10) {
                        metricTile("总里程表", formattedOdometer)
                        metricTile("综合估算电耗", snapshot.estimatedConsumption)
                    }
                }

                chart

                Text("数据来源：车端 CAN 里程与 BMS 电量切片，每次用车后自动刷新")
                    .font(.system(size: 11))
                    .foregroundColor(Light.caption)
            }
        }
    }

    private var formattedOdometer: String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return "\(f.string(from: NSNumber(value: snapshot.totalOdometerKm)) ?? "\(snapshot.totalOdometerKm)") km"
    }

    private func metricTile(_ key: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(key)
                .font(.system(size: 12))
                .foregroundColor(Light.caption)
            Text(value)
                .font(.system(size: 19, weight: .semibold))
                .foregroundColor(Light.title)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Light.cardPure)
        )
    }

    private var chart: some View {
        let bars = weekBars
        let maxValue = max(bars.map { $0.1 }.max() ?? 0, 1)
        return VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(bars.enumerated()), id: \.offset) { _, item in
                    VStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(Light.softFill)
                            .frame(height: max(4, CGFloat(item.1 / maxValue) * 78))
                        Text(item.0)
                            .font(.system(size: 10))
                            .foregroundColor(Light.caption)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 110, alignment: .bottom)
            HairLine()
        }
    }

    private var tripListCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                CardHead(symbol: "car.fill", title: "每次行程明细（共 \(snapshot.trips.count) 段）")

                if snapshot.trips.isEmpty {
                    Text("暂无已记录的行程。每次用车后打开 App 刷新车况，系统会自动对比里程与电量变化，记录每次行程里程与单次平均电耗。")
                        .font(.system(size: 12.5))
                        .foregroundColor(Light.body)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(snapshot.trips) { trip in
                        HStack {
                            Text(trip.date)
                                .font(.system(size: 13))
                                .foregroundColor(Light.body)
                            Spacer()
                            Text(String(format: "%.1f km", trip.distanceKm))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(Light.title)
                            Text(String(format: "%.1f kWh/100km", trip.avgConsumption))
                                .font(.system(size: 12))
                                .foregroundColor(Light.caption)
                                .frame(width: 120, alignment: .trailing)
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
        }
    }
}

#Preview {
    NavigationStack { MileageView() }
        .environmentObject(AppSession())
}
