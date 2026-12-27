import SwiftUI

/// 远程控车全量面板（安卓「远程控车 / 快捷控车 / 控制与车窗」合并页）
/// 承载 15 类指令中首页放不下的部分：空调、座椅、方向盘、遮阳帘、车窗四态、尾门、除霜、寻车。
struct RemotePanelView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var acOn = false
    @State private var targetTemp = 24
    @State private var seatHeating: [SeatPosition: Int] = [:]
    @State private var seatVent: [SeatPosition: Int] = [:]
    @State private var steeringHeat = false
    @State private var shadeOpen = false
    @State private var rearDefrost = false
    @State private var confirmTrunk = false

    var body: some View {
        LightScreen(title: "远程控车",
                    trailingText: session.currentVehicle?.displayName ?? "飞凡汽车",
                    onBack: { dismiss() }) {

            airConditionCard
            seatCard
            windowCard
            otherCard
            noticeCard
        }
        .onAppear(perform: syncFromSnapshot)
        .overlay {
            if confirmTrunk {
                ConfirmActionDialog(
                    message: "请先确认车尾及上方留有安全空间，再下发后备箱开启指令。",
                    isPresented: $confirmTrunk
                ) {
                    Task { await session.run(.silentUnlockTrunk(value: 1)) }
                }
            }
        }
    }

    // MARK: 空调

    private var airConditionCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    CardHead(symbol: "fanblades", title: "智能空调")
                    Toggle("", isOn: $acOn)
                        .labelsHidden()
                        .tint(Light.green)
                        .onChange(of: acOn) { newValue in
                            Task { await session.run(.acSwitch(turnOn: newValue)) }
                        }
                }

                HStack(spacing: 0) {
                    Button {
                        adjustTemp(-1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 54, height: 48)
                    }
                    VStack(spacing: 2) {
                        Text("\(targetTemp)°C")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundColor(Light.title)
                        Text("空调目标温度")
                            .font(.system(size: 11))
                            .foregroundColor(Light.caption)
                    }
                    .frame(maxWidth: .infinity)
                    Button {
                        adjustTemp(1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 54, height: 48)
                    }
                }
                .foregroundColor(Light.title)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Light.softFill)
                )

                Text("可调范围 18–32°C（与车端 coerceIn 一致）")
                    .font(.system(size: 12))
                    .foregroundColor(Light.caption)
            }
        }
    }

    private func adjustTemp(_ delta: Int) {
        let next = min(max(targetTemp + delta, 18), 32)
        guard next != targetTemp else { return }
        targetTemp = next
        Task { await session.run(.acTargetTemp(temperature: next)) }
    }

    // MARK: 座椅

    private var seatCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 14) {
                CardHead(symbol: "carseat.left", title: "座椅与方向盘")

                ForEach(SeatPosition.allCases, id: \.rawValue) { seat in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(seat.label)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Light.body)
                        HStack(spacing: 8) {
                            levelChips(title: "加热",
                                       level: seatHeating[seat] ?? 0,
                                       color: Light.warn) { level in
                                seatHeating[seat] = level
                                Task { await session.run(.seatHeating(level: level, seats: [seat])) }
                            }
                            levelChips(title: "通风",
                                       level: seatVent[seat] ?? 0,
                                       color: Light.blue) { level in
                                seatVent[seat] = level
                                Task { await session.run(.seatVent(level: level, seats: [seat])) }
                            }
                        }
                    }
                    if seat != .rearRight { HairLine() }
                }

                HStack {
                    Text("方向盘加热")
                        .font(.system(size: 14))
                        .foregroundColor(Light.title)
                    Spacer()
                    Toggle("", isOn: $steeringHeat)
                        .labelsHidden()
                        .tint(Light.warn)
                        .onChange(of: steeringHeat) { newValue in
                            Task { await session.run(.steeringWheelHeat(turnOn: newValue)) }
                        }
                }
            }
        }
    }

    /// 档位选择：0 关 / 1–3 档（车端 4 表示关闭，这里封装掉）
    private func levelChips(title: String,
                            level: Int,
                            color: Color,
                            onSelect: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 11))
                .foregroundColor(Light.caption)
            ForEach(0...3, id: \.self) { value in
                Button {
                    onSelect(value == 0 ? 4 : value)
                } label: {
                    Text(value == 0 ? "关" : "\(value)档")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(level == value ? .white : Light.body)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(
                            Capsule().fill(level == value ? color : Light.softFill)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: 车窗 / 遮阳帘

    private var windowCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 14) {
                CardHead(symbol: "rectangle.split.3x1", title: "车窗远程控制")
                HStack(spacing: 8) {
                    SelectChip(label: "全闭", selected: false) {
                        Task { await session.run(.window(action: .close)) }
                    }
                    SelectChip(label: "全开", selected: false) {
                        Task { await session.run(.window(action: .open)) }
                    }
                    SelectChip(label: "透气", selected: false) {
                        Task { await session.run(.window(action: .vent)) }
                    }
                }
                HStack {
                    Text("天窗遮阳帘")
                        .font(.system(size: 14))
                        .foregroundColor(Light.title)
                    Spacer()
                    Toggle("", isOn: $shadeOpen)
                        .labelsHidden()
                        .tint(Light.blue)
                        .onChange(of: shadeOpen) { newValue in
                            Task { await session.run(.sunShade(open: newValue)) }
                        }
                }
                Text("请确认当前天气与周边环境安全，避免误触打开车窗。")
                    .font(.system(size: 12))
                    .foregroundColor(Light.caption)
            }
        }
    }

    // MARK: 其它

    private var otherCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 4) {
                CardHead(symbol: "sparkles", title: "其它控制")
                HairLine().padding(.vertical, 6)

                SettingRow(symbol: "car.rear.and.tire.marks", title: "后备箱", subtitle: "二次确认后开启") {
                    Button("开启") { confirmTrunk = true }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Light.blue)
                }
                HairLine()
                SettingRow(symbol: "rectangle.dashed", title: "后窗除霜") {
                    Toggle("", isOn: $rearDefrost)
                        .labelsHidden()
                        .tint(Light.warn)
                        .onChange(of: rearDefrost) { newValue in
                            Task { await session.run(.rearWindowHeat(turnOn: newValue)) }
                        }
                }
                HairLine()
                SettingRow(symbol: "speaker.wave.2.fill", title: "闪灯鸣笛寻车", subtitle: "持续 10 秒") {
                    Button("寻车") {
                        Task { await session.run(.seek(start: true, durationSeconds: 10)) }
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Light.blue)
                }
            }
        }
    }

    private var noticeCard: some View {
        CardBox(fill: Light.softFill) {
            Text("指令下发后车端需 3–30 秒响应；若提示车辆休眠，系统会自动唤醒后重试一次。")
                .font(.system(size: 12))
                .foregroundColor(Light.body)
        }
    }

    // MARK: 车况回填

    private func syncFromSnapshot() {
        targetTemp = min(max(session.snapshot.acSetTempC, 18), 32)
        if let state = session.rawStatus?.ac?.acOnOffDspCmd {
            acOn = state != 0
        }
    }
}
