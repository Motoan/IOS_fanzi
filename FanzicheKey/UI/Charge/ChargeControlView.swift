import SwiftUI

/// 充电控制（安卓「充电 / 充电上限设置 / 充电统计」）
struct ChargeControlView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var targetSoc = 90
    @State private var confirmStop = false

    /// 车端 IM CUChrgTrgtSOCDspCmd 只能取 80 / 90 / 100（level 5–7 → level*10+30）
    private let socOptions = [80, 90, 100]

    var body: some View {
        LightScreen(title: "充电",
                    trailingText: session.snapshot.onlineText,
                    onBack: { dismiss() }) {

            statusCard
            targetCard
            actionCard
            noteCard
        }
        .onAppear {
            if let value = session.rawStatus?.imcuCharge?.imcuChrgTrgtSocDspCmd,
               socOptions.contains(value) {
                targetSoc = value
            }
        }
        .overlay {
            if confirmStop {
                ConfirmActionDialog(
                    message: "将向车辆发送远程停止充电指令，确认继续？",
                    isPresented: $confirmStop
                ) {
                    Task { await session.run(.chargeStartStop(start: false)) }
                }
            }
        }
    }

    private var statusCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                CardHead(symbol: "bolt.car.fill", title: "充电状态")

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(session.snapshot.batteryPercent)")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundColor(Light.title)
                    Text("%")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(Light.body)
                    Spacer()
                    Text("续航 \(session.snapshot.rangeKm) km")
                        .font(.system(size: 13))
                        .foregroundColor(Light.body)
                }

                ProgressView(value: Double(session.snapshot.batteryPercent), total: 100)
                    .tint(Light.green)

                KVRow(key: "充电目标上限",
                      value: session.rawStatus?.imcuCharge?.imcuChrgTrgtSocDspCmd.map { "\($0)%" } ?? "等待车端上报",
                      showDivider: true)
                KVRow(key: "车辆状态", value: session.snapshot.lockStateText)
            }
        }
    }

    private var targetCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                CardHead(symbol: "slider.horizontal.3", title: "充电上限设置")
                HStack(spacing: 8) {
                    ForEach(socOptions, id: \.self) { value in
                        SelectChip(label: "\(value)%", selected: targetSoc == value) {
                            targetSoc = value
                            Task {
                                // level = (soc - 30) / 10 → 5/6/7
                                await session.run(.chargeTargetSoc(level: (value - 30) / 10))
                            }
                        }
                    }
                }
                Text("（非充电状态也可直接调整）")
                    .font(.system(size: 12))
                    .foregroundColor(Light.caption)
            }
        }
    }

    private var actionCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                CardHead(symbol: "power", title: "充电启停")
                HStack(spacing: 10) {
                    DarkActionButton(title: "开始充电", symbol: "bolt.fill") {
                        Task { await session.run(.chargeStartStop(start: true)) }
                    }
                    Button {
                        confirmStop = true
                    } label: {
                        Text("停止充电")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Light.title)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(Color.white)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var noteCard: some View {
        CardBox(fill: Light.softFill) {
            Text("快充 / 慢充枪插合状态由车端周期上报；开始充电前请确认充电枪已插到位。")
                .font(.system(size: 12))
                .foregroundColor(Light.body)
        }
    }
}
