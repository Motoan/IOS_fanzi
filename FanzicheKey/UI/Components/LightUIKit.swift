import SwiftUI

// MARK: - 浅色页面设计令牌
//
// 设置 / 电池与能耗 / 里程与电耗 / 智慧出行 / 蓝牙钥匙控制台 共用一套浅色系
// 采样自 `D:\apkwork\ios_shots\v160\*.png`（1080×2400 实机帧）。

enum Light {
    static let bgTop = Color(hex: 0xF1F3F6)
    static let bgBottom = Color(hex: 0xE6EAEF)

    static let card = Color(hex: 0xFBFCFD)
    static let cardPure = Color.white

    static let title = Color(hex: 0x14181D)
    static let body = Color(hex: 0x6D7883)
    static let caption = Color(hex: 0x9AA3AC)

    static let divider = Color(hex: 0xEAEDF0)
    static let softFill = Color(hex: 0xEFF2F5)

    /// 深色主按钮 / 选中芯片（12_smart_travel 采样 RGB 15,23,42）
    static let dark = Color(hex: 0x0F172A)

    static let blue = Color(hex: 0x2F7BF6)
    static let green = Color(hex: 0x3FBE58)
    static let warn = Color(hex: 0xD9822B)

    /// VIP 金卡渐变（03_settings 采样：左 #674B1B → 右 #95743B）
    static let goldStart = Color(hex: 0x5E4520)
    static let goldEnd = Color(hex: 0x9C7C3C)

    static var background: some View {
        LinearGradient(colors: [bgTop, bgBottom], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }

    static var goldGradient: LinearGradient {
        LinearGradient(
            colors: [goldStart, Color(hex: 0x7A5C29), goldEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - 页面骨架

/// 浅色页面容器：渐变底 + 可滚动内容 + 顶部固定导航栏
struct LightScreen<Content: View>: View {
    var title: String
    /// 右侧灰字（如「飞凡汽车 F7」）
    var trailingText: String? = nil
    /// 右上角图标（设置页的刷新圈）
    var trailingSymbol: String? = nil
    /// 标题下方副标题
    var subtitle: String? = nil
    /// 返回按钮是否为白色圆形（蓝牙钥匙页）
    var circleBack: Bool = false
    var onTrailingTap: () -> Void = {}
    var onBack: () -> Void
    private let content: Content

    init(
        title: String,
        trailingText: String? = nil,
        trailingSymbol: String? = nil,
        subtitle: String? = nil,
        circleBack: Bool = false,
        onTrailingTap: @escaping () -> Void = {},
        onBack: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.trailingText = trailingText
        self.trailingSymbol = trailingSymbol
        self.subtitle = subtitle
        self.circleBack = circleBack
        self.onTrailingTap = onTrailingTap
        self.onBack = onBack
        self.content = content()
    }

    var body: some View {
        ZStack {
            Light.background
            VStack(spacing: 0) {
                navBar
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        content
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 40)
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var navBar: some View {
        HStack(alignment: .center, spacing: 12) {
            Button(action: onBack) {
                if circleBack {
                    ZStack {
                        Circle().fill(Color.white).frame(width: 40, height: 40)
                        Image(systemName: "arrow.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Light.title)
                    }
                } else {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(Light.title)
                        .frame(width: 28, height: 32)
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: circleBack ? 26 : 22, weight: .semibold))
                    .foregroundColor(Light.title)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(Light.caption)
                }
            }

            Spacer(minLength: 0)

            if let trailingText {
                Text(trailingText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Light.caption)
            }
            if let trailingSymbol {
                Button(action: onTrailingTap) {
                    Image(systemName: trailingSymbol)
                        .font(.system(size: 17, weight: .regular))
                        .foregroundColor(Light.title)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }
}

// MARK: - 卡片

struct CardBox<Content: View>: View {
    var padding: CGFloat
    var radius: CGFloat
    var fill: Color
    private let content: Content

    init(padding: CGFloat = 16, radius: CGFloat = 20, fill: Color = Light.card, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.radius = radius
        self.fill = fill
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
            )
    }
}

/// 左图标 + 标题（卡片小标题）
struct CardHead: View {
    var symbol: String
    var title: String
    var tint: Color = Light.title
    var badgeFill: Color = Light.softFill

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(badgeFill)
                    .frame(width: 34, height: 34)
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundColor(tint)
            }
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Light.title)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - 行

/// 左标题 + 右值
struct KVRow: View {
    var key: String
    var value: String
    var keyColor: Color = Light.body
    var valueColor: Color = Light.title
    var valueWeight: Font.Weight = .medium
    var showDivider: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(key)
                    .font(.system(size: 14))
                    .foregroundColor(keyColor)
                Spacer(minLength: 12)
                Text(value)
                    .font(.system(size: 15, weight: valueWeight))
                    .foregroundColor(valueColor)
                    .multilineTextAlignment(.trailing)
            }
            .padding(.vertical, 13)

            if showDivider {
                Rectangle()
                    .fill(Light.divider)
                    .frame(height: 1)
            }
        }
    }
}

/// 设置项：左图标 + 标题/副标题 + 右侧内容
struct SettingRow<Trailing: View>: View {
    var symbol: String
    var symbolTint: Color
    var symbolFill: Color
    var title: String
    var subtitle: String?
    private let trailing: Trailing

    init(
        symbol: String,
        symbolTint: Color = Light.title,
        symbolFill: Color = Light.softFill,
        title: String,
        subtitle: String? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.symbol = symbol
        self.symbolTint = symbolTint
        self.symbolFill = symbolFill
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .regular))
                .foregroundColor(symbolTint)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Light.title)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(Light.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.vertical, 14)
    }
}

// MARK: - 芯片 / 按钮

struct SelectChip: View {
    var label: String
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(selected ? .white : Light.title)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(selected ? Light.dark : Light.cardPure)
                )
        }
        .buttonStyle(.plain)
    }
}

struct DarkActionButton: View {
    var title: String
    var symbol: String? = nil
    var enabled: Bool = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let symbol {
                    Image(systemName: symbol).font(.system(size: 13, weight: .bold))
                }
                Text(title).font(.system(size: 15, weight: .semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(enabled ? Light.dark : Light.dark.opacity(0.35))
            )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// 白底描边按钮（蓝牙钥匙页的四枚操作）
struct SoftActionButton: View {
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(Light.title)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white)
                )
        }
        .buttonStyle(.plain)
    }
}

/// 章节小标题（浅色页里的灰色分组名，如「钥匙与服务」）
struct GroupLabel: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundColor(Light.caption)
            .padding(.leading, 4)
            .padding(.top, 4)
    }
}

/// 不定宽芯片行（座椅加热强度等）
struct SmallChip: View {
    var label: String
    var selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(selected ? .white : Light.caption)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(
                    Capsule().fill(selected ? Light.dark : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }
}

/// 虚线/浅底分隔线
struct HairLine: View {
    var body: some View {
        Rectangle().fill(Light.divider).frame(height: 1)
    }
}
