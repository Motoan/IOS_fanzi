import SwiftUI

// MARK: - 里程与电耗数据

struct TripRecord: Identifiable {
    let id = UUID()
    var date: String
    var distanceKm: Double
    var avgConsumption: Double
}

struct MileageScreenSnapshot {
    var todayKm: Double = 0.0
    var todayAvgConsumption: String = "--"
    var totalOdometerKm: Int = 31166
    var estimatedConsumption: String = "--"
    var chargeSessions: Int = 0
    /// 近 7 日柱状图（日期标签 + 里程）
    var weekdays: [(String, Double)] = [
        ("12/21", 0), ("12/22", 0), ("12/23", 0),
        ("12/24", 0), ("12/25", 0), ("12/26", 0), ("今天", 0)
    ]
    var trips: [TripRecord] = []

    static let mock = MileageScreenSnapshot()
}

// MARK: - 里程与电耗页
//
// 基准：`ios_shots\v160\10_mileage.png`

struct MileageView: View {
    @Environment(\.dismiss) private var dismiss
    @State var snapshot: MileageScreenSnapshot = .mock
    var vehicleName: String = "飞凡汽车 F7"

    @State private var tab: Int = 0          // 0 里程与电耗 / 1 充电统计
    @State private var period: Int = 0       // 0 按天 / 1 按周 / 2 按月

    private let periods = ["按天", "按周", "按月"]

    var body: some View {
        LightScreen(
            title: "里程与电耗",
            trailingText: vehicleName,
            onBack: { dismiss() }
        ) {
            topTabs
            periodTabs
            summaryCard
            tripListCard
        }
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

    private var summaryCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 16) {
                CardHead(symbol: "chart.line.uptrend.xyaxis", title: "今日里程 与 周期平均电耗")

                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        metricTile("今日里程", String(format: "%.1f km", snapshot.todayKm))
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
        let maxValue = max(snapshot.weekdays.map { $0.1 }.max() ?? 0, 1)
        return VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(snapshot.weekdays.enumerated()), id: \.offset) { _, item in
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
}
