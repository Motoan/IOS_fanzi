import SwiftUI

// MARK: - 智慧出行 · 定时空调
//
// 基准：`ios_shots\v160\12_smart_travel.png` + `12_smart_travel.xml`
// 数据面：SceneNew / SceneFunctionNew / SceneParamNew（见 Core/Models/SmartScene.swift）

struct SmartTravelView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    enum Preset: String, CaseIterable { case winter = "冬日出行", summer = "夏日出行" }

    @State private var preset: Preset = .winter
    @State private var acEnabled = true
    @State private var acTemp = 22
    @State private var wheelEnabled = true
    @State private var wheelLevel = 1
    @State private var driverEnabled = true
    @State private var driverLevel = 1
    @State private var passengerEnabled = true
    @State private var passengerLevel = 1
    @State private var rearLeftEnabled = true
    @State private var rearLeftLevel = 1
    @State private var toast: String?

    private let levels = ["低强度", "中强度", "高强度"]

    var body: some View {
        LightScreen(
            title: "智慧出行 · 定时空调",
            subtitle: "直连飞凡云端定时，与官方 App 双向同步",
            onBack: { dismiss() }
        ) {
            presetChips
            actionRow
            functionsCard
            Text("定时任务在飞凡云端保持，App 关闭后仍会按时执行。修改后请点击「立即执行」验证一次。")
                .font(.system(size: 11.5))
                .foregroundColor(Light.caption)
                .padding(.horizontal, 4)
        }
        .alert(toast ?? "", isPresented: Binding(
            get: { toast != nil },
            set: { if !$0 { toast = nil } }
        )) {
            Button("好", role: .cancel) { toast = nil }
        }
    }

    // MARK: 顶部

    private var presetChips: some View {
        HStack(spacing: 10) {
            ForEach(Preset.allCases, id: \.self) { item in
                Button {
                    preset = item
                    if item == .winter { acTemp = 26 } else { acTemp = 20 }
                } label: {
                    Text(item.rawValue)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(preset == item ? .white : Light.title)
                        .padding(.horizontal, 20)
                        .frame(height: 44)
                        .background(
                            Capsule().fill(preset == item ? Light.dark : Light.cardPure)
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }

    private var actionRow: some View {
        HStack(spacing: 14) {
            Button {
                executePreset()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("立即执行")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Light.dark)
                )
            }
            .buttonStyle(.plain)

            Button {
                closePreset()
            } label: {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Light.title)
                        .frame(width: 10, height: 10)
                    Text("关闭场景")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Light.title)
                }
                .padding(.horizontal, 6)
                .frame(height: 48)
            }
            .buttonStyle(.plain)
        }
    }

    /// 立即执行：按「空调 → 方向盘 → 主副驾座椅」顺序下发（与安卓云端场景同序）
    private func executePreset() {
        Task {
            if acEnabled { await session.run(.acSwitch(turnOn: true)) }
            if acEnabled { await session.run(.acTargetTemp(temperature: acTemp)) }
            if wheelEnabled { await session.run(.steeringWheelHeat(turnOn: true)) }
            if driverEnabled || passengerEnabled {
                var seats: [SeatPosition] = []
                if driverEnabled { seats.append(.driver) }
                if passengerEnabled { seats.append(.passenger) }
                if preset == .winter {
                    await session.run(.seatHeating(level: driverLevel + 1, seats: seats))
                } else {
                    await session.run(.seatVent(level: driverLevel + 1, seats: seats))
                }
            }
            if rearLeftEnabled {
                if preset == .winter {
                    await session.run(.seatHeating(level: rearLeftLevel + 1, seats: [.rearLeft]))
                } else {
                    await session.run(.seatVent(level: rearLeftLevel + 1, seats: [.rearLeft]))
                }
            }
            toast = "已下发「\(preset.rawValue)」场景指令"
        }
    }

    /// 关闭场景：空调、方向盘与全部座椅复位
    private func closePreset() {
        Task {
            await session.run(.acSwitch(turnOn: false))
            await session.run(.steeringWheelHeat(turnOn: false))
            // level 4 = 关闭（源端语义）
            await session.run(.seatHeating(level: 4, seats: SeatPosition.allCases))
            await session.run(.seatVent(level: 4, seats: SeatPosition.allCases))
            toast = "已关闭「\(preset.rawValue)」场景"
        }
    }

    // MARK: 功能列表

    private var functionsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("到点自动开启的功能")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(Light.title)
                .padding(.vertical, 10)

            VStack(spacing: 0) {
                toggleRow("空调调温", isOn: $acEnabled)
                if acEnabled {
                    paramRow("温度设置范围") {
                        stepper(value: $acTemp, unit: "℃", range: 16...32)
                    }
                }

                HairLine().padding(.vertical, 4)

                toggleRow("方向盘加热", isOn: $wheelEnabled)
                if wheelEnabled {
                    paramRow("加热强度") { levelChips($wheelLevel) }
                }

                HairLine().padding(.vertical, 4)

                toggleRow("主驾座椅加热", isOn: $driverEnabled)
                if driverEnabled {
                    paramRow("加热强度") { levelChips($driverLevel) }
                }

                HairLine().padding(.vertical, 4)

                toggleRow("副驾座椅加热", isOn: $passengerEnabled)
                if passengerEnabled {
                    paramRow("加热强度") { levelChips($passengerLevel) }
                }

                HairLine().padding(.vertical, 4)

                toggleRow("二排左座椅加热", isOn: $rearLeftEnabled)
                if rearLeftEnabled {
                    paramRow("加热强度") { levelChips($rearLeftLevel) }
                }
            }
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Light.title)
        }
        .tint(Light.green)
        .padding(.vertical, 14)
    }

    private func paramRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(Light.caption)
            Spacer(minLength: 8)
            content()
        }
        .padding(.bottom, 14)
    }

    private func levelChips(_ binding: Binding<Int>) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<levels.count, id: \.self) { i in
                SmallChip(label: levels[i], selected: binding.wrappedValue == i) {
                    binding.wrappedValue = i
                }
            }
        }
    }

    private func stepper(value: Binding<Int>, unit: String, range: ClosedRange<Int>) -> some View {
        HStack(spacing: 14) {
            Button {
                if value.wrappedValue > range.lowerBound { value.wrappedValue -= 1 }
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Light.title)
            }
            .buttonStyle(.plain)

            Text("\(value.wrappedValue)\(unit)")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Light.title)
                .frame(minWidth: 44)

            Button {
                if value.wrappedValue < range.upperBound { value.wrappedValue += 1 }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Light.title)
            }
            .buttonStyle(.plain)
        }
    }
}

#Preview {
    NavigationStack { SmartTravelView() }
        .environmentObject(AppSession())
}
