import SwiftUI

/// 首次绑定引导（对齐安卓 1.6.2 §10.14）
struct FirstBindGuideSheet: View {
    var onBind: () -> Void
    @Environment(\.dismiss) private var dismiss

    private let points: [(String, String)] = [
        ("在车旁绑定", "首次使用蓝牙钥匙需在爱车旁完成绑定。"),
        ("前提条件", "当前手机号需已在官方飞凡 App 开通数字钥匙。"),
        ("暂不在车旁", "可先点「稍后绑定」，远控功能不受影响。"),
        ("绑定后", "请关闭官方飞凡 App 后台，避免抢占蓝牙连接。"),
        ("补齐伴随设备", "建议在蓝牙钥匙页关联系统伴随设备，提升息屏唤醒。"),
        ("自动唤醒", "首页下拉或切回前台会自动唤醒车辆拉取最新车况。")
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Light.blue.opacity(0.12))
                            .frame(width: 38, height: 38)
                        Image(systemName: "key.horizontal")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundColor(Light.blue)
                    }
                    Text("欢迎使用凡凡车控")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Light.title)
                    Spacer(minLength: 8)
                }
                Text("蓝牙钥匙指引")
                    .font(.system(size: 13))
                    .foregroundColor(Light.caption)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 14)

            ScrollView {
                VStack(spacing: 12) {
                    ForEach(Array(points.enumerated()), id: \.offset) { index, item in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(index + 1)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 20, height: 20)
                                .background(Circle().fill(Light.blue))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.0)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(Light.title)
                                Text(item.1)
                                    .font(.system(size: 12))
                                    .foregroundColor(Light.body)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Light.softFill)
                        )
                    }
                }
                .padding(.horizontal, 18)
            }

            VStack(spacing: 10) {
                Button {
                    onBind()
                    dismiss()
                } label: {
                    Text("去绑定蓝牙钥匙")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Light.blue))
                }
                .buttonStyle(.plain)

                Button {
                    dismiss()
                } label: {
                    Text("暂不在车旁，稍后绑定")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Light.title)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Light.softFill)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
        .background(Color.white.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}
