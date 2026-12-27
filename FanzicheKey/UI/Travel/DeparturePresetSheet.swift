import SwiftUI

// MARK: - 一键备车预设
//
// 基准：ANDROID_1.6.2_UI_HIERARCHY.md §5.6.7（确认弹窗）+ §5.5 第 9 块（冬/夏两套预设）
// 安卓：点卡片 → 「是否执行「冬日出行」？」确认弹窗；长按 → 编辑温度与档位。

struct DeparturePreset: Identifiable {
    enum Kind: String, CaseIterable, Identifiable {
        case winter = "冬日出行"
        case summer = "夏日出行"

        var id: String { rawValue }

        /// 夏季走通风，冬季走座椅加热
        var usesVent: Bool { self == .summer }

        var defaultTempC: Int { self == .winter ? 26 : 20 }

        var defaultLevel: Int { self == .winter ? 2 : 3 }
    }

    var kind: Kind
    /// 空调目标温度（源端 coerceIn(18, 32)）
    var tempC: Int
    /// 档位 1/2/3（低/中/高）
    var level: Int
    /// 副驾档位（安卓预设里主驾与副驾分别可调）
    var passengerLevel: Int

    var id: String { kind.rawValue }

    var detailText: String {
        let mode = kind.usesVent ? "通风" : "加热"
        return "\(tempC)°C · 主驾\(mode)\(level)档 · 副驾\(mode)\(passengerLevel)档"
    }

    // MARK: 持久化（UserDefaults）

    private var tempKey: String { "departure.\(kind.rawValue).temp" }
    private var levelKey: String { "departure.\(kind.rawValue).level" }
    private var passengerKey: String { "departure.\(kind.rawValue).passengerLevel" }

    static func load(_ kind: Kind) -> DeparturePreset {
        let defaults = UserDefaults.standard
        let temp = defaults.object(forKey: "departure.\(kind.rawValue).temp") as? Int ?? kind.defaultTempC
        let level = defaults.object(forKey: "departure.\(kind.rawValue).level") as? Int ?? kind.defaultLevel
        let passenger = defaults.object(forKey: "departure.\(kind.rawValue).passengerLevel") as? Int ?? level
        return DeparturePreset(kind: kind, tempC: temp, level: level, passengerLevel: passenger)
    }

    func save() {
        let defaults = UserDefaults.standard
        defaults.set(tempC, forKey: tempKey)
        defaults.set(level, forKey: levelKey)
        defaults.set(passengerLevel, forKey: passengerKey)
    }
}

// MARK: - 长按编辑弹窗

struct DeparturePresetEditor: View {
    var kind: DeparturePreset.Kind
    var onSave: (DeparturePreset) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var tempC: Int
    @State private var level: Int
    @State private var passengerLevel: Int

    private let levels = ["低档", "中档", "高档"]

    private func levelRow(title: String, value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14))
                .foregroundColor(Light.body)
            HStack(spacing: 10) {
                ForEach(0..<levels.count, id: \.self) { index in
                    SelectChip(label: levels[index], selected: value.wrappedValue == index + 1) {
                        value.wrappedValue = index + 1
                    }
                }
            }
        }
    }

    init(kind: DeparturePreset.Kind = .winter,
         onSave: @escaping (DeparturePreset) -> Void) {
        self.kind = kind
        self.onSave = onSave
        let preset = DeparturePreset.load(kind)
        _tempC = State(initialValue: preset.tempC)
        _level = State(initialValue: preset.level)
        _passengerLevel = State(initialValue: preset.passengerLevel)
    }

    var body: some View {
        ZStack {
            Color(hex: 0xF4F6F8).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 20) {
                Capsule()
                    .fill(Color(hex: 0xC9CFD6))
                    .frame(width: 44, height: 5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)

                Text("编辑\(kind.rawValue)预设")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(Light.title)

                HStack {
                    Text("空调目标温度")
                        .font(.system(size: 14))
                        .foregroundColor(Light.body)
                    Spacer()
                    HStack(spacing: 14) {
                        Button {
                            if tempC > 16 { tempC -= 1 }
                        } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(Light.title)
                        }
                        .buttonStyle(.plain)
                        Text("\(tempC)°C")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Light.title)
                            .frame(minWidth: 52)
                        Button {
                            if tempC < 32 { tempC += 1 }
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(Light.title)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white)
                )

                levelRow(title: "主驾座椅\(kind.usesVent ? "通风" : "加热")", value: $level)
                levelRow(title: "副驾座椅\(kind.usesVent ? "通风" : "加热")", value: $passengerLevel)

                Text("方向盘加热固定开启；确认执行时按顺序下发空调 → 方向盘 → 主副驾座椅。")
                    .font(.system(size: 11.5))
                    .foregroundColor(Light.caption)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                HStack(spacing: 12) {
                    Button {
                        dismiss()
                    } label: {
                        Text("取消")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(Light.title)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(Color.white)
                            )
                    }
                    .buttonStyle(.plain)

                    DarkActionButton(title: "保存") {
                        let preset = DeparturePreset(kind: kind, tempC: tempC,
                                                     level: level, passengerLevel: passengerLevel)
                        onSave(preset)
                        dismiss()
                    }
                }
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 20)
        }
    }
}

#Preview {
    DeparturePresetEditor { _ in }
}
