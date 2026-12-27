import SwiftUI

// MARK: - 前排座椅加热与通风 Sheet
//
// 基准：`ios_shots\v160\05_seat.png` + `05_seat.xml`

struct SeatSheetView: View {
    @Environment(\.dismiss) private var dismiss

    /// 0 关闭 / 1..3 档位
    @State private var driverHeat = 0
    @State private var driverVent = 0
    @State private var passengerHeat = 0
    @State private var passengerVent = 0

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                Capsule()
                    .fill(Color(hex: 0x1F262E).opacity(0.55))
                    .frame(width: 52, height: 5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)

                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(Color(hex: 0xF6D9A8))
                            .frame(width: 34, height: 34)
                        Image(systemName: "carseat.left.fill")
                            .font(.system(size: 15))
                            .foregroundColor(Light.warn)
                    }
                    Text("前排座椅加热与通风")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(Light.title)
                    Spacer(minLength: 8)
                    Text("点击图标选择档位")
                        .font(.system(size: 12))
                        .foregroundColor(Light.caption)
                }
                .padding(.horizontal, 20)

                interiorPanel
                    .padding(.horizontal, 16)

                Spacer(minLength: 0)
            }
        }
    }

    private var interiorPanel: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x39414A), Color(hex: 0x232A32)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: 300)

            HStack(spacing: 26) {
                seatColumn(heat: $driverHeat, vent: $driverVent)
                seatColumn(heat: $passengerHeat, vent: $passengerVent)
            }
        }
    }

    private func seatColumn(heat: Binding<Int>, vent: Binding<Int>) -> some View {
        VStack(spacing: 14) {
            seatBack
            seatButton(symbol: "flame.fill", level: heat)
            seatButton(symbol: "wind", level: vent)
        }
        .frame(maxWidth: .infinity)
    }

    private var seatBack: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color(hex: 0x8E939A).opacity(0.35))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
            .frame(height: 96)
    }

    private func seatButton(symbol: String, level: Binding<Int>) -> some View {
        Button {
            level.wrappedValue = (level.wrappedValue + 1) % 4
        } label: {
            ZStack {
                Circle()
                    .fill(Color(hex: 0x1B222B))
                    .frame(width: 44, height: 44)
                Circle()
                    .stroke(Color.white.opacity(level.wrappedValue == 0 ? 0.14 : 0.85),
                            lineWidth: level.wrappedValue == 0 ? 1 : 2)
                    .frame(width: 44, height: 44)
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .regular))
                    .foregroundColor(level.wrappedValue == 0
                                     ? Color.white.opacity(0.45)
                                     : Color.white)
            }
            .overlay(alignment: .bottomTrailing) {
                if level.wrappedValue > 0 {
                    Text("\(level.wrappedValue)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Light.title)
                        .frame(width: 16, height: 16)
                        .background(Circle().fill(Color.white))
                        .offset(x: 4, y: 4)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SeatSheetView()
}
