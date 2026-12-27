import SwiftUI

// MARK: - 修改爱车名称
//
// 基准：`ios_shots\v160\04_vehicle_switch.png`

struct RenameVehicleDialog: View {
    @Binding var isPresented: Bool
    @State private var name: String
    var onSave: (String) -> Void

    init(isPresented: Binding<Bool>, initialName: String, onSave: @escaping (String) -> Void) {
        self._isPresented = isPresented
        self._name = State(initialValue: initialName)
        self.onSave = onSave
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.28).ignoresSafeArea()
                .onTapGesture { isPresented = false }

            VStack(alignment: .leading, spacing: 18) {
                Text("修改爱车名称")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundColor(Light.title)
                    .padding(.top, 4)

                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color(hex: 0xE3E7EA), lineWidth: 1)
                        .frame(height: 58)

                    Text("爱车昵称")
                        .font(.system(size: 12))
                        .foregroundColor(Light.caption)
                        .padding(.horizontal, 5)
                        .background(Color.white)
                        .offset(x: 14, y: -8)

                    TextField("", text: $name)
                        .font(.system(size: 16))
                        .foregroundColor(Light.title)
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                }
                .frame(height: 58)

                HStack(spacing: 12) {
                    Spacer()
                    Button {
                        isPresented = false
                    } label: {
                        Text("取消")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(Light.title)
                            .frame(width: 96, height: 46)
                    }
                    .buttonStyle(.plain)

                    Button {
                        onSave(name)
                        isPresented = false
                    } label: {
                        Text("保存")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 116, height: 46)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Light.dark)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 2)
            }
            .padding(22)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.white)
            )
            .padding(.horizontal, 30)
        }
    }
}

// MARK: - 远控二次确认
//
// 基准：`ios_shots\v160\06_ac.png`

struct ConfirmActionDialog: View {
    var title: String = "确认执行操作"
    var message: String
    @Binding var isPresented: Bool
    var onConfirm: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.28).ignoresSafeArea()
                .onTapGesture { isPresented = false }

            VStack(alignment: .leading, spacing: 16) {
                Text(title)
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundColor(Light.title)

                Text(message)
                    .font(.system(size: 14))
                    .foregroundColor(Light.body)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 12) {
                    Spacer()
                    Button {
                        isPresented = false
                    } label: {
                        Text("取消")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(Light.title)
                            .frame(width: 80, height: 46)
                    }
                    .buttonStyle(.plain)

                    Button {
                        isPresented = false
                        onConfirm()
                    } label: {
                        Text("确认执行")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 128, height: 46)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Light.dark)
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 6)
            }
            .padding(22)
            .frame(maxWidth: 340, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.white)
            )
            .padding(.horizontal, 30)
        }
    }
}

#Preview {
    ZStack {
        Color.gray
        ConfirmActionDialog(
            message: "是否执行「开启空调」？确认后本次在线期间同类舒适控车不再重复提醒。",
            isPresented: .constant(true)
        ) {}
    }
}
