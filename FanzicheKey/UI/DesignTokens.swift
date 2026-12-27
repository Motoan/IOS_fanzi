import SwiftUI

/// 1.6.0 设计令牌 —— 全部取自 `D:\apkwork\ios_shots\s00_launch.png` 实机采样
/// 采样方法：区域平均色 / 全图条件筛选（见 ios_shots\palette*.ps1）
enum Theme {

    // MARK: 颜色

    enum Palette {
        /// 背景渐变两端（顶部偏亮灰蓝 → 中部更深）
        static let bgGradientTop = Color(hex: 0x677685)
        static let bgGradientMid = Color(hex: 0x555F69)
        static let bgGradientBottom = Color(hex: 0x4A545E)

        /// 强调绿（电池 70%、已锁圆点、无感已开图标）—— 全图绿色像素均值 #4EC75F
        static let accentGreen = Color(hex: 0x4EC75F)

        /// 主文字（近黑）—— 全图深色像素均值 #171C22
        static let textPrimary = Color(hex: 0x171C22)
        static let textSecondary = Color(hex: 0x6B7580)

        /// 深色背景上的文字
        static let textOnDark = Color.white
        static let textOnDarkSecondary = Color.white.opacity(0.72)

        /// 卡片
        static let cardFill = Color(hex: 0xF6F8F9)
        static let cardFillAlt = Color(hex: 0xF4F6F8)

        /// 快捷控车圆形按钮的白色底（叠在背景上的 92% 白）
        static let circleButtonFill = Color.white.opacity(0.92)
        static let circleButtonIcon = Color(hex: 0x1F262E)

        /// 药丸（4G / 蓝牙）
        static let pillFill = Color.white.opacity(0.72)
        static let pillText = Color(hex: 0x1F262E)

        /// 空调温度步进器
        static let stepperFill = Color(hex: 0xE8ECEF)

        /// 分隔线
        static let separator = Color(hex: 0xE3E7EA)
    }

    // MARK: 圆角

    enum Radius {
        static let card: CGFloat = 24
        static let smallCard: CGFloat = 20
        static let pill: CGFloat = 14
        static let circle: CGFloat = 999
    }

    // MARK: 间距

    enum Spacing {
        static let screenH: CGFloat = 20
        static let cardGap: CGFloat = 12
        static let sectionGap: CGFloat = 18
    }

    // MARK: 字体

    enum Fonts {
        static let screenTitle = Font.system(size: 22, weight: .semibold)
        static let bigNumber = Font.system(size: 56, weight: .bold)
        static let bigNumberUnit = Font.system(size: 15, weight: .medium)
        static let sectionTitle = Font.system(size: 15, weight: .semibold)
        static let statusLine = Font.system(size: 13, weight: .regular)
        static let quickActionLabel = Font.system(size: 11, weight: .regular)
        static let cardTitle = Font.system(size: 15, weight: .semibold)
        static let cardBody = Font.system(size: 12, weight: .regular)
        static let pill = Font.system(size: 12, weight: .medium)
    }

    // MARK: 背景

    /// 全局背景：自上而下的灰蓝渐变，底部略微提亮以承接白色卡片
    static var background: some View {
        LinearGradient(
            stops: [
                .init(color: Palette.bgGradientTop, location: 0.0),
                .init(color: Palette.bgGradientMid, location: 0.45),
                .init(color: Palette.bgGradientBottom, location: 0.78),
                .init(color: Color(hex: 0x6E7A87), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

extension Color {
    /// 0xRRGGBB
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
