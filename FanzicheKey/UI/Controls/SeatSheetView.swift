import SwiftUI

/// 前排座椅加热与通风（对齐安卓 1.6.2 §10.2）
/// 四行：主驾/副驾 × 加热/通风，每行 关闭 / 1档 / 2档 / 3档，选档即下发，底部取消。
struct SeatSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var session: AppSession

    @State private var driverHeat = 0
    @State private var driverVent = 0
    @State private var passengerHeat = 0
    @State private var passengerVent = 0

    private let levels = ["关闭", "1档", "2档", "3档"]

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 14) {
                    seatRow(title: "主驾 · 座椅加热", level: $driverHeat) { level in
                        await session.run(.seatHeating(level: level, seats: [.driver]))
                    }
                    seatRow(title: "主驾 · 座椅通风", level: $driverVent) { level in
                        await session.run(.seatVent(level: level, seats: [.driver]))
                    }
                    seatRow(title: "副驾 · 座椅加热", level: $passengerHeat) { level in
                        await session.run(.seatHeating(level: level, seats: [.passenger]))
                    }
                    seatRow(title: "副驾 · 座椅通风", level: $passengerVent) { level in
                        await session.run(.seatVent(level: level, seats: [.passenger]))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
            }

            Button {
                dismiss()
            } label: {
                Text("取消")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Light.title)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Light.softFill)
                    )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 18)
        }
        .background(Color.white.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color(hex: 0xF6D9A8))
                        .frame(width: 34, height: 34)
                    QuickActionIcon(action: .seat, size: 19, color: Light.warn)
                }
                Text("前排座椅加热与通风")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(Light.title)
                Spacer(minLength: 8)
            }
            Text("点击图标选择档位")
                .font(.system(size: 12))
                .foregroundColor(Light.caption)
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }

    private func seatRow(title: String,
                         level: Binding<Int>,
                         send: @escaping (Int) async -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(Light.title)

            HStack(spacing: 8) {
                ForEach(Array(levels.enumerated()), id: \.offset) { index, text in
                    SelectChip(label: text, selected: level.wrappedValue == index) {
                        level.wrappedValue = index
                        Task { await send(index) }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Light.softFill)
        )
    }
}

#Preview {
    SeatSheetView()
        .environmentObject(AppSession())
}
