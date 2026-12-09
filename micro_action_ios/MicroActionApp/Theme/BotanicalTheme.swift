import SwiftUI
import UIKit

/// 森系翡翠绿 + iOS 液态玻璃双模视觉设计系统（清晨森雾 Light / 深森月夜 Dark 自适应）
enum BotanicalTheme {
    private static func adaptive(light: UInt, dark: UInt, alpha: Double = 1.0) -> Color {
        Color(UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            let r = CGFloat((hex >> 16) & 0xFF) / 255.0
            let g = CGFloat((hex >> 8) & 0xFF) / 255.0
            let b = CGFloat(hex & 0xFF) / 255.0
            return UIColor(red: r, green: g, blue: b, alpha: CGFloat(alpha))
        })
    }

    private static func adaptiveAlpha(light: UInt, lightAlpha: Double, dark: UInt, darkAlpha: Double) -> Color {
        Color(UIColor { trait in
            let isDark = trait.userInterfaceStyle == .dark
            let hex = isDark ? dark : light
            let alpha = isDark ? darkAlpha : lightAlpha
            let r = CGFloat((hex >> 16) & 0xFF) / 255.0
            let g = CGFloat((hex >> 8) & 0xFF) / 255.0
            let b = CGFloat(hex & 0xFF) / 255.0
            return UIColor(red: r, green: g, blue: b, alpha: CGFloat(alpha))
        })
    }

    // MARK: - 主色调（清晨翡翠 / 深森嫩芽）
    static let primary = adaptive(light: 0x2D6A4F, dark: 0x52B788)
    static let primaryLight = adaptive(light: 0x52B788, dark: 0x74C69D)
    static let primaryDark = adaptive(light: 0x1B4332, dark: 0x95D5B2)
    static let primarySoft = adaptive(light: 0xE5F4EB, dark: 0x1A3427)

    // MARK: - 次要色（清翠鼠尾草与浅薄荷）
    static let secondary = adaptive(light: 0x40916C, dark: 0x67C599)
    static let secondaryLight = adaptive(light: 0x74C69D, dark: 0x95D5B2)
    static let secondaryDark = adaptive(light: 0x245842, dark: 0xB7E4C7)

    // MARK: - 功能色（柔和自然语义色）
    static let success = adaptive(light: 0x2D936C, dark: 0x4ADE80)
    static let warning = adaptive(light: 0xE28743, dark: 0xF4A261)
    static let accentWarm = adaptive(light: 0xE76F51, dark: 0xF28466)
    static let gold = adaptive(light: 0xE9B959, dark: 0xF3CA6C)
    static let danger = adaptive(light: 0xD95B5B, dark: 0xF07171)
    static let info = adaptive(light: 0x3D84A8, dark: 0x5CA8CE)

    // MARK: - 语义化卡片主题色（双模自适应浅雾白底 / 深翠夜底）
    static let planCardTint = adaptive(light: 0xF6FCF8, dark: 0x15251D)
    static let planAccent = adaptive(light: 0x2D6A4F, dark: 0x52B788)

    static let habitCardTint = adaptive(light: 0xF3FAF6, dark: 0x14241D)
    static let habitAccent = adaptive(light: 0x40916C, dark: 0x67C599)

    static let anchorCardTint = adaptive(light: 0xFFFBF5, dark: 0x221E18)
    static let anchorAccent = adaptive(light: 0xE07A47, dark: 0xF2996B)

    // MARK: - 中性色（清晨森雾空气感画布 / 深森月夜表面与细边框）
    static let backgroundTop = adaptive(light: 0xE4F2EA, dark: 0x0A130F)
    static let backgroundBottom = adaptive(light: 0xF7FBF8, dark: 0x0D1813)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x16241D)
    static let surfaceMuted = adaptive(light: 0xF1F7F3, dark: 0x1E3128)
    static let border = adaptive(light: 0xD8E7DE, dark: 0x294135)
    static let divider = adaptive(light: 0xE6F0EA, dark: 0x23382D)

    // MARK: - 卡片内嵌托盘色
    static let trayBackground = adaptive(light: 0xEFF7F2, dark: 0x1A2C23)
    static let trayBorder = adaptive(light: 0xD5E8DC, dark: 0x2C4739)
    static let habitTrayBackground = adaptive(light: 0xEDF6F1, dark: 0x192A22)
    static let habitTrayBorder = adaptive(light: 0xD1E6DA, dark: 0x294436)

    // MARK: - 文字颜色（双模 WCAG 高对比深松墨绿 / 柔月白）
    static let textPrimary = adaptive(light: 0x16261E, dark: 0xEDF6F0)
    static let textSecondary = adaptive(light: 0x586E62, dark: 0xA8BEB2)
    static let textHint = adaptive(light: 0x8FA398, dark: 0x6F877A)

    // MARK: - 柔和弥散阴影色
    static let shadowLight = adaptiveAlpha(light: 0x1B4332, lightAlpha: 0.06, dark: 0x000000, darkAlpha: 0.28)
    static let shadowMedium = adaptiveAlpha(light: 0x1B4332, lightAlpha: 0.11, dark: 0x000000, darkAlpha: 0.42)

    // MARK: - 渐变体系
    static let backgroundGradient = LinearGradient(
        stops: [
            .init(color: backgroundTop, location: 0.0),
            .init(color: surfaceMuted, location: 0.48),
            .init(color: backgroundBottom, location: 1.0)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    static let primaryGradient = LinearGradient(
        colors: [Color(hex: 0x40916C), Color(hex: 0x2D6A4F)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let secondaryGradient = LinearGradient(
        colors: [Color(hex: 0x52B788), Color(hex: 0x2D6A4F)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let activePillGradient = LinearGradient(
        colors: [Color(hex: 0x40916C), Color(hex: 0x245842)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// 森系柔雾翡翠液态玻璃横幅渐变
    static let tiimoBannerGradient = LinearGradient(
        stops: [
            .init(color: primarySoft.opacity(0.92), location: 0.0),
            .init(color: surfaceMuted.opacity(0.90), location: 0.55),
            .init(color: primarySoft.opacity(0.94), location: 1.0)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let planCardGradient = LinearGradient(
        colors: [surface, planCardTint],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let habitCardGradient = LinearGradient(
        colors: [surface, habitCardTint],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let anchorCardGradient = LinearGradient(
        colors: [surface, anchorCardTint],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: - 分组标签色（自然植物系 8 色）
    static let groupColors: [Color] = [
        Color(hex: 0x2D6A4F), // 翡翠深绿
        Color(hex: 0x40916C), // 苍翠薄荷
        Color(hex: 0xE07A47), // 暖杏珊瑚
        Color(hex: 0x3D84A8), // 溪涧晴蓝
        Color(hex: 0xC97A63), // 陶土暖棕
        Color(hex: 0x749F55), // 嫩芽橄榄
        Color(hex: 0xD49A3A), // 晨光琥珀
        Color(hex: 0x627D75)  // 雾霭青灰
    ]

    static func groupColor(for index: Int) -> Color {
        guard index >= 0 else { return primary }
        return groupColors[index % groupColors.count]
    }

    // MARK: - 相对日期格式化（对齐原版 今天 / 昨天 / N天前 / yyyy/MM/dd）
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy/MM/dd"
        return f
    }()

    static func formatRelativeDate(epochMs: Int64) -> String {
        guard epochMs > 0 else { return "从未" }
        let date = Date(timeIntervalSince1970: Double(epochMs) / 1000.0)
        let diffDays = Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: date),
            to: Calendar.current.startOfDay(for: Date())
        ).day ?? 0
        if diffDays <= 0 { return "今天" }
        if diffDays == 1 { return "昨天" }
        if diffDays < 7 { return "\(diffDays)天前" }
        return dateFormatter.string(from: date)
    }
}

/// Apple HIG 语义化动态排版阶梯（支持系统 Dynamic Type 缩放）
enum BotanicalTypography {
    static let cardTitle: Font = .system(.callout, design: .default)
    static let sectionTitle: Font = .system(.headline, design: .rounded)
    static let emptyTitle: Font = .system(.title3, design: .rounded)
    static let subheadline: Font = .system(.subheadline, design: .default)
    static let footnote: Font = .system(.footnote, design: .default)
}

/// 统一物理动效曲线（源自 Apple Fluid Interfaces 规范：优先采用高阻尼/临界阻尼曲线，避免廉价晃动）
enum BotanicalMotion {
    static let fluidSwitch: Animation = .spring(response: 0.30, dampingFraction: 0.88)
    static let pressSpring: Animation = .spring(response: 0.22, dampingFraction: 0.86)
    static let cardSettle: Animation = .spring(response: 0.36, dampingFraction: 0.84)
    static let gentleFade: Animation = .easeInOut(duration: 0.20)
}

/// 精致按压缩放按钮样式（提供细腻的物理回弹触感，兼容系统减少动态效果设置）
struct ScaleBounceButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.94
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1.0 : (configuration.isPressed ? scale : 1.0))
            .opacity(configuration.isPressed ? 0.78 : 1.0)
            .animation(
                reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.pressSpring,
                value: configuration.isPressed
            )
    }
}

extension UIApplication {
    func dismissKeyboard() {
        sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
