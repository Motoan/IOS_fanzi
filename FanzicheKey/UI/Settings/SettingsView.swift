import SwiftUI

// MARK: - 设置页
//
// 基准：`ios_shots\v160\03_settings.png` + `03_settings.xml`
// 文案逐字取自 XML dump，一字不改。

enum AppearanceTheme: String, CaseIterable, Identifiable {
    case pure = "纯净白"
    case ambient = "氛围光"
    case graphite = "石墨黑"

    var id: String { rawValue }

    /// 缩略预览的底色
    var previewColors: [Color] {
        switch self {
        case .pure: return [Color(hex: 0xFFFFFF), Color(hex: 0xF2F4F6)]
        case .ambient: return [Color(hex: 0x8C99A5), Color(hex: 0xC9D2D9), Color(hex: 0xFFFFFF)]
        case .graphite: return [Color(hex: 0x1C1F24), Color(hex: 0x3A3F46)]
        }
    }

    /// 预览里三点指示器的颜色
    var dotColor: Color {
        switch self {
        case .pure: return Color(hex: 0x1F262E)
        case .ambient: return Color.white.opacity(0.9)
        case .graphite: return Color.white.opacity(0.9)
        }
    }

    /// 右上角当前值文案
    var caption: String { rawValue }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("appearanceTheme") private var themeRaw: String = AppearanceTheme.ambient.rawValue
    @AppStorage("carColorMode") private var carColorMode: String = "自动跟随车辆颜色"
    @AppStorage("keepAliveNotification") private var keepAlive: Bool = false

    @State private var showCarColorMenu = false
    @State private var refreshTick = 0

    private var theme: AppearanceTheme {
        AppearanceTheme(rawValue: themeRaw) ?? .ambient
    }

    var body: some View {
        LightScreen(
            title: "设置",
            trailingSymbol: "arrow.triangle.2.circlepath",
            onTrailingTap: { refreshTick += 1 },
            onBack: { dismiss() }
        ) {
            appearanceCard
            carColorCard
            vipCard
            GroupLabel(text: "钥匙与服务")
            keyServicesCard
        }
    }

    // MARK: 外观主题

    private var appearanceCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("外观主题")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Light.title)
                        Text("柔和车展渐变 · 镜面倒影毛玻璃")
                            .font(.system(size: 12))
                            .foregroundColor(Light.caption)
                    }
                    Spacer(minLength: 8)
                    Text(theme.caption)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Light.blue)
                }

                HStack(spacing: 10) {
                    ForEach(AppearanceTheme.allCases) { option in
                        themeTile(option)
                    }
                }
            }
        }
    }

    private func themeTile(_ option: AppearanceTheme) -> some View {
        let selected = option == theme
        return Button {
            themeRaw = option.rawValue
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: option.previewColors,
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: 68)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.black.opacity(0.06), lineWidth: 1)
                        )
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { _ in
                            Circle()
                                .fill(option.dotColor)
                                .frame(width: 5, height: 5)
                        }
                    }
                }
                .padding(5)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(selected ? Color.black : Color.clear, lineWidth: 2)
                )

                Text(option.rawValue)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundColor(Light.title)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: 车模车身色

    private var carColorCard: some View {
        CardBox(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("车模车身色")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Light.title)
                        Text("同步首页与桌面小组件")
                            .font(.system(size: 12))
                            .foregroundColor(Light.caption)
                    }
                    Spacer(minLength: 8)
                    CarThumbnail()
                        .frame(width: 96, height: 44)
                }

                Button {
                    showCarColorMenu.toggle()
                } label: {
                    HStack {
                        Text(carColorMode)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Light.title)
                        Spacer()
                        Image(systemName: "triangle.fill")
                            .font(.system(size: 9))
                            .rotationEffect(.degrees(180))
                            .foregroundColor(Light.caption)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(Color(hex: 0xE2E6EA), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .confirmationDialog("车模车身色", isPresented: $showCarColorMenu, titleVisibility: .hidden) {
                    ForEach(["自动跟随车辆颜色", "极地白", "星际灰", "苍穹蓝", "珠光黑"], id: \.self) { item in
                        Button(item) { carColorMode = item }
                    }
                    Button("取消", role: .cancel) {}
                }
            }
        }
    }

    // MARK: VIP 授权卡

    private var vipCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.55), lineWidth: 1.5)
                            .frame(width: 40, height: 40)
                        Image(systemName: "lock.fill")
                            .font(.system(size: 14))
                            .foregroundColor(Color(hex: 0xF4E7C9))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("凡凡车控 尊享车主")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                        Text("账号 15927288790")
                            .font(.system(size: 12))
                            .foregroundColor(Color.white.opacity(0.78))
                    }
                }
                Spacer(minLength: 8)
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color(hex: 0xE8D9B4))
                        .frame(width: 5, height: 5)
                    Text("永久尊享 VIP")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(hex: 0x3A2C10))
                }
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(Capsule().fill(Color(hex: 0xE8DCC0)))
            }

            VStack(spacing: 0) {
                vipRow("付费状态", "已付费 · 尊享会员")
                vipRow("有效期（绑定车架号）", "永久有效")
                vipRow("绑定车架号", "LSJWM4093PS066382", valueColor: Color.white.opacity(0.82))
            }
            .padding(.top, 18)

            HStack {
                Spacer()
                Button {
                    refreshTick += 1
                } label: {
                    Text("刷新授权状态")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Color(hex: 0x2A2010))
                        .padding(.horizontal, 18)
                        .frame(height: 40)
                        .background(Capsule().fill(Color.white))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 14)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Light.goldGradient)
        )
    }

    private func vipRow(_ key: String, _ value: String, valueColor: Color = .white) -> some View {
        HStack {
            Text(key)
                .font(.system(size: 13))
                .foregroundColor(Color.white.opacity(0.62))
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(valueColor)
        }
        .padding(.vertical, 7)
    }

    // MARK: 钥匙与服务

    private var keyServicesCard: some View {
        CardBox(padding: 16) {
            VStack(spacing: 0) {
                NavigationLink {
                    BleKeyConsoleView()
                } label: {
                    SettingRow(
                        symbol: "antenna.radiowaves.left.and.right",
                        symbolTint: Light.blue,
                        symbolFill: Light.blue.opacity(0.10),
                        title: "蓝牙数字钥匙控制台",
                        subtitle: "BLE 扫描配对、直连解锁与靠近无感校准"
                    ) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Light.caption.opacity(0.7))
                    }
                }
                .buttonStyle(.plain)

                HairLine()

                SettingRow(
                    symbol: "shield",
                    symbolTint: Light.title,
                    symbolFill: Light.softFill,
                    title: "通知栏常驻保活",
                    subtitle: "常驻显示电量、续航、联网与蓝牙状态，支持快捷锁车解锁"
                ) {
                    Toggle("", isOn: $keepAlive)
                        .labelsHidden()
                        .tint(Light.green)
                }
            }
        }
    }
}

/// 设置页右下角的小车缩略图（服务端下发车模未就位时的本地占位）
struct CarThumbnail: View {
    var body: some View {
        ZStack {
            Image(systemName: "car.side.fill")
                .resizable()
                .scaledToFit()
                .foregroundColor(Color(hex: 0xC9B49A))
            Ellipse()
                .fill(Color.black.opacity(0.08))
                .frame(height: 5)
                .offset(y: 18)
        }
    }
}

#Preview {
    NavigationStack { SettingsView() }
}
