import SwiftUI

// MARK: - 车况体检数据

struct TireReading: Identifiable {
    let id = UUID()
    var corner: String       // 左前 / 右前 / 左后 / 右后
    var bar: Double
    var tempC: Int
}

struct VehicleHealthSnapshot {
    var tires: [TireReading] = [
        .init(corner: "左前", bar: 2.16, tempC: 6),
        .init(corner: "右前", bar: 2.12, tempC: 6),
        .init(corner: "左后", bar: 2.16, tempC: 8),
        .init(corner: "右后", bar: 2.12, tempC: 8)
    ]
    var doorText: String = "全闭"
    var doorSub: String = "已落锁"
    var windowText: String = "已关闭"
    var windowSub: String = "全窗密闭"
    var alarmText: String = "正常"
    var alarmSub: String = "布防正常"

    static let mock = VehicleHealthSnapshot()

    var pressureDelta: Double {
        guard let lo = tires.map(\.bar).min(), let hi = tires.map(\.bar).max() else { return 0 }
        return (hi - lo)
    }

    /// 结论三行（与 1.6.0 文案一致）
    var conclusions: [String] {
        [
            String(format: "胎压：四轮胎压均衡（压差 %.2f bar），状态正常", pressureDelta),
            "门窗：四门、后备箱与四窗均已完全关闭",
            "防盗：系统布防正常，无异常触发"
        ]
    }
}

// MARK: - 车况体检 Sheet
//
// 基准：`ios_shots\v160\07_health.png` + `07_health.xml`

struct HealthSheetView: View {
    var snapshot: VehicleHealthSnapshot = .mock
    @Environment(\.dismiss) private var dismiss

    private var frontLeft: TireReading? { snapshot.tires.first { $0.corner == "左前" } }
    private var frontRight: TireReading? { snapshot.tires.first { $0.corner == "右前" } }
    private var rearLeft: TireReading? { snapshot.tires.first { $0.corner == "左后" } }
    private var rearRight: TireReading? { snapshot.tires.first { $0.corner == "右后" } }

    var body: some View {
        ZStack {
            Color(hex: 0xF4F6F8).ignoresSafeArea()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    grabber

                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Light.softFill)
                                .frame(width: 34, height: 34)
                            Image(systemName: "car.fill")
                                .font(.system(size: 15))
                                .foregroundColor(Light.title)
                        }
                        Text("整车车况体检结论")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Light.title)
                        Spacer(minLength: 0)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(snapshot.conclusions, id: \.self) { line in
                            HStack(alignment: .top, spacing: 8) {
                                Text("•")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(Light.green)
                                Text(line)
                                    .font(.system(size: 13.5))
                                    .foregroundColor(Light.title)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Light.softFill)
                                .frame(width: 34, height: 34)
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 15))
                                .foregroundColor(Light.body)
                        }
                        Text("四轮胎压与车身状态")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Light.title)
                        Spacer(minLength: 0)
                    }

                    tireDiagram

                    HairLine()

                    HStack(spacing: 0) {
                        statusColumn("车门与门锁", snapshot.doorText, snapshot.doorSub)
                        statusColumn("四窗状态", snapshot.windowText, snapshot.windowSub)
                        statusColumn("防盗状态", snapshot.alarmText, snapshot.alarmSub)
                    }
                    .padding(.bottom, 30)
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
            }
        }
    }

    private var grabber: some View {
        Capsule()
            .fill(Color(hex: 0xC9CFD6))
            .frame(width: 44, height: 5)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 6)
    }

    // MARK: 四轮胎压俯视图

    private var tireDiagram: some View {
        ZStack {
            CarTopShape()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0xFFFFFF), Color(hex: 0xE7EBEF)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    CarTopShape()
                        .stroke(Color(hex: 0xCFD6DC), lineWidth: 1)
                )
                .frame(width: 168, height: 300)

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                // 前轴
                HStack(alignment: .top, spacing: 78) {
                    tireLabel(frontLeft)
                    Spacer(minLength: 0)
                    tireLabel(frontRight)
                }
                Spacer(minLength: 90)
                // 后轴
                HStack(alignment: .top, spacing: 78) {
                    tireLabel(rearLeft)
                    Spacer(minLength: 0)
                    tireLabel(rearRight)
                }
                Spacer(minLength: 0)
            }
            .frame(width: 320, height: 290)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 310)
    }

    private func tireLabel(_ tire: TireReading?) -> some View {
        VStack(spacing: 2) {
            Text(tire?.corner ?? "--")
                .font(.system(size: 12))
                .foregroundColor(Light.caption)
            Text(String(format: "%.2f bar", tire?.bar ?? 0))
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Light.title)
            Text("\(tire?.tempC ?? 0)°C")
                .font(.system(size: 12))
                .foregroundColor(Light.caption)
        }
        .frame(width: 84)
    }

    private func statusColumn(_ title: String, _ value: String, _ sub: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 12))
                .foregroundColor(Light.caption)
            Text(value)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Light.title)
            Text(sub)
                .font(.system(size: 11.5))
                .foregroundColor(Light.caption)
        }
        .frame(maxWidth: .infinity)
    }
}

/// 车身俯视轮廓：圆角车身 + 前后轮眉
struct CarTopShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        // 车身
        p.addRoundedRect(
            in: CGRect(x: rect.minX + w * 0.10, y: rect.minY + h * 0.02,
                       width: w * 0.80, height: h * 0.96),
            cornerSize: CGSize(width: w * 0.22, height: h * 0.11)
        )
        // 前风挡
        p.addRoundedRect(
            in: CGRect(x: rect.minX + w * 0.18, y: rect.minY + h * 0.15,
                       width: w * 0.64, height: h * 0.10),
            cornerSize: CGSize(width: 12, height: 12)
        )
        // 后窗
        p.addRoundedRect(
            in: CGRect(x: rect.minX + w * 0.20, y: rect.minY + h * 0.74,
                       width: w * 0.60, height: h * 0.09),
            cornerSize: CGSize(width: 12, height: 12)
        )
        return p
    }
}

#Preview {
    HealthSheetView()
}
