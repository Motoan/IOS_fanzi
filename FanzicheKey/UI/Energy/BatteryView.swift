import SwiftUI

// MARK: - 电池与能耗数据

struct BatterySnapshot {
    var soc: Int = 69
    var rangeKm: Int = 280
    var sohPercent: Double = 93.9
    var avgConsumption: String = "--"
    var hvVoltage: Double = 422.3
    var hvCurrent: Double = 0.5
    var instantPowerKW: Double = 0.19
    var chargeLimit: Int = 90
    var chargingState: String = "未插枪"
    var portCover: String = "已关"
    var auxVoltage: Double = 14.76
    var auxSoc: Int = 74

    static let mock = BatterySnapshot()
}

// MARK: - 电池与能耗页
//
// 基准：`ios_shots\v160\11_battery.png` + `11_battery.xml`
// 层级对齐 ANDROID_1.6.2_UI_HIERARCHY.md §5.6.5：动力电池参数 → 充电上限设置 → 充放电与 12V。
// 安卓无独立「充电」页，充电启停与上限设置合并在本页（原 ChargeControlView 已并入）。

struct BatteryView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var confirmStop = false

    private var snapshot: BatterySnapshot {
        session.rawStatus.map(BatterySnapshot.from) ?? .mock
    }

    private var vehicleName: String {
        session.currentVehicle?.displayName ?? "飞凡汽车 F7"
    }

    var body: some View {
        LightScreen(
            title: "电池与能耗",
            trailingText: vehicleName,
            onBack: { dismiss() }
        ) {
            batteryParamsCard
            chargeLimitCard
            chargeActionCard
            dischargeCard
        }
        .refreshable { await session.refreshStatus() }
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

    private var batteryParamsCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 0) {
                CardHead(symbol: "battery.100.bolt", title: "动力电池参数")
                    .padding(.bottom, 4)

                KVRow(key: "剩余电量 SOC", value: "\(snapshot.soc)%", showDivider: true)
                KVRow(key: "剩余续航", value: "\(snapshot.rangeKm) km", showDivider: true)
                KVRow(key: "电池健康度 SOH", value: String(format: "%.1f%%", snapshot.sohPercent), showDivider: true)
                KVRow(key: "百公里电耗（行程估算）", value: snapshot.avgConsumption, showDivider: true)
                KVRow(
                    key: "高压总压 / 电流",
                    value: String(format: "%.1f V / %.1f A", snapshot.hvVoltage, snapshot.hvCurrent),
                    showDivider: true
                )
                KVRow(key: "实时充放电功率", value: String(format: "%.2f kW", snapshot.instantPowerKW))
            }
        }
    }

    private var chargeLimitCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                CardHead(
                    symbol: "bolt.fill",
                    title: "充电上限设置",
                    tint: Light.green,
                    badgeFill: Light.green.opacity(0.14)
                )

                Text("当前充电目标上限：\(snapshot.chargeLimit)%（非充电状态也可直接调整）")
                    .font(.system(size: 12.5))
                    .foregroundColor(Light.body)

                HStack(spacing: 10) {
                    ForEach([80, 90, 100], id: \.self) { value in
                        SelectChip(label: "\(value)%", selected: snapshot.chargeLimit == value) {
                            // 车端只接受 level 5/6/7 → level*10+30
                            Task { await session.run(.chargeTargetSoc(level: (value - 30) / 10)) }
                        }
                    }
                }
            }
        }
    }

    private var chargeActionCard: some View {
        CardBox(padding: 18) {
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
                Text("快充 / 慢充枪插合状态由车端周期上报；开始充电前请确认充电枪已插到位。")
                    .font(.system(size: 11.5))
                    .foregroundColor(Light.caption)
            }
        }
    }

    private var dischargeCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 0) {
                CardHead(
                    symbol: "bolt.car.fill",
                    title: "充放电与 12V 详情",
                    tint: Light.warn,
                    badgeFill: Light.warn.opacity(0.16)
                )
                .padding(.bottom, 4)

                KVRow(key: "充电状态", value: snapshot.chargingState, showDivider: true)
                KVRow(key: "充电口盖", value: snapshot.portCover, showDivider: true)
                KVRow(key: "12V 小电瓶电压", value: String(format: "%.2f V", snapshot.auxVoltage), showDivider: true)
                KVRow(key: "12V 小电瓶电量", value: "\(snapshot.auxSoc)%")
            }
        }
    }
}

#Preview {
    NavigationStack { BatteryView() }
        .environmentObject(AppSession())
}
