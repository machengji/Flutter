import SwiftUI
import UIKit

/// 1B+ 莫兰迪干笔水粉 + iOS 液态玻璃双模视觉设计系统（清晨森雾 Light / 深森月夜 Dark 自适应）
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

    // MARK: - 主色调（1B+ 翡翠林荫 / 深森月雾嫩芽）
    static let primary = adaptive(light: 0x1B5E42, dark: 0x6ECC9E)
    static let primaryLight = adaptive(light: 0x3B8D6A, dark: 0x8FDCB6)
    static let primaryDark = adaptive(light: 0x134530, dark: 0x9BE3BF)
    static let primarySoft = adaptiveAlpha(light: 0x1B5E42, lightAlpha: 0.095, dark: 0x6ECC9E, darkAlpha: 0.15)
    static let primaryGlow = adaptiveAlpha(light: 0x1B5E42, lightAlpha: 0.22, dark: 0x6ECC9E, darkAlpha: 0.28)
    static let onPrimary = adaptive(light: 0xFFFFFF, dark: 0x091710)

    // MARK: - 次要色（清翠鼠尾草与浅薄荷）
    static let secondary = adaptive(light: 0x347C5D, dark: 0x6ECC9E)
    static let secondaryLight = adaptive(light: 0x74C69D, dark: 0x8FDCB6)
    static let secondaryDark = adaptive(light: 0x1B5E42, dark: 0x9BE3BF)

    // MARK: - 功能色（柔和自然语义色）
    static let success = adaptive(light: 0x1B5E42, dark: 0x6ECC9E)
    static let warning = adaptive(light: 0xB05315, dark: 0xF2A863)
    static let accentWarm = adaptive(light: 0xB05315, dark: 0xF2A863)
    static let signal = adaptive(light: 0xB05315, dark: 0xF2A863)
    static let signalSoft = adaptiveAlpha(light: 0xB05315, lightAlpha: 0.10, dark: 0xF2A863, darkAlpha: 0.16)
    static let warmBg = adaptive(light: 0xFCF7EE, dark: 0x201B14)
    static let warmBorder = adaptiveAlpha(light: 0xB05315, lightAlpha: 0.19, dark: 0xF2A863, darkAlpha: 0.26)
    static let warmInk = adaptive(light: 0x7D3C0E, dark: 0xF4BE84)
    static let gold = adaptive(light: 0xC98D2B, dark: 0xF0C25C)
    /// 符合 WCAG AA（浅色白底 4.78:1 / 深色暗底 >10:1）的可读琥珀前景文字与图标色
    static let goldInk = adaptive(light: 0x996515, dark: 0xF5CE6E)
    static let danger = adaptive(light: 0xC63D3D, dark: 0xF07D7D)
    static let info = adaptive(light: 0x1E4E79, dark: 0x92C8F7)

    // MARK: - 语义化卡片主题色（双模自适应浅雾白底 / 深翠夜底）
    static let planCardTint = adaptive(light: 0xF5F9F5, dark: 0x141F1A)
    static let planAccent = adaptive(light: 0x1B5E42, dark: 0x6ECC9E)

    static let habitCardTint = adaptive(light: 0xF2F8F3, dark: 0x131D18)
    static let habitAccent = adaptive(light: 0x347C5D, dark: 0x6ECC9E)

    static let anchorCardTint = adaptive(light: 0xFCF7EE, dark: 0x201B14)
    static let anchorAccent = adaptive(light: 0xB05315, dark: 0xF2A863)

    // MARK: - 中性色（1B+ 莫兰迪棉纸画布 / 深森月夜表面与细边框）
    static let canvas = adaptive(light: 0xF0F4EF, dark: 0x0A100D)
    static let backgroundTop = adaptive(light: 0xF0F4EF, dark: 0x0A100D)
    static let backgroundBottom = adaptive(light: 0xE9F0E8, dark: 0x070C09)
    static let surface = adaptive(light: 0xFFFFFF, dark: 0x141F1A)
    static let surfaceElevated = adaptiveAlpha(light: 0xFFFFFF, lightAlpha: 0.96, dark: 0x18251E, darkAlpha: 0.94)
    static let surfaceMuted = adaptive(light: 0xEBF1EB, dark: 0x1A2922)
    static let border = adaptiveAlpha(light: 0x184E38, lightAlpha: 0.10, dark: 0x7CD4A8, darkAlpha: 0.15)
    static let borderStrong = adaptiveAlpha(light: 0x184E38, lightAlpha: 0.19, dark: 0x7CD4A8, darkAlpha: 0.28)
    static let divider = adaptiveAlpha(light: 0x184E38, lightAlpha: 0.075, dark: 0x7CD4A8, darkAlpha: 0.095)

    // MARK: - 卡片内嵌托盘色
    static let trayBackground = adaptive(light: 0xE8F0E9, dark: 0x17241D)
    static let trayBorder = adaptiveAlpha(light: 0x184E38, lightAlpha: 0.12, dark: 0x7CD4A8, darkAlpha: 0.18)
    static let habitTrayBackground = adaptive(light: 0xE8F0E9, dark: 0x17241D)
    static let habitTrayBorder = adaptiveAlpha(light: 0x184E38, lightAlpha: 0.12, dark: 0x7CD4A8, darkAlpha: 0.18)

    // MARK: - 文字颜色（双模 WCAG AA/AAA 高对比深松墨绿 / 柔月白）
    static let textPrimary = adaptive(light: 0x15241C, dark: 0xEFF5F1)
    static let textSecondary = adaptive(light: 0x485B51, dark: 0x9FB2A7)
    static let textHint = adaptive(light: 0x5D7066, dark: 0x7F9689)

    // MARK: - 柔和弥散阴影色
    static let shadowLight = adaptiveAlpha(light: 0x13271D, lightAlpha: 0.055, dark: 0x000000, darkAlpha: 0.34)
    static let shadowMedium = adaptiveAlpha(light: 0x13271D, lightAlpha: 0.125, dark: 0x000000, darkAlpha: 0.54)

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
        colors: [primaryLight, primary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let secondaryGradient = LinearGradient(
        colors: [secondary, primary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let activePillGradient = LinearGradient(
        colors: [secondary, primaryDark],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// 森系柔雾翡翠液态玻璃横幅渐变
    static let tiimoBannerGradient = LinearGradient(
        stops: [
            .init(color: surfaceElevated, location: 0.0),
            .init(color: surfaceMuted.opacity(0.92), location: 0.55),
            .init(color: surfaceElevated, location: 1.0)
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

    // MARK: - 分组标签色（双模自适应自然植物系 8 色）
    static let groupColors: [Color] = [
        adaptive(light: 0x1B5E42, dark: 0x6ECC9E), // 翡翠深绿
        adaptive(light: 0x347C5D, dark: 0x7ED8AC), // 苍翠鼠尾草
        adaptive(light: 0xB05315, dark: 0xF2A863), // 暖陶琥珀
        adaptive(light: 0x2F6E91, dark: 0x8CC7E8), // 溪涧晴蓝
        adaptive(light: 0x9F4F3B, dark: 0xEE9D88), // 陶土暖棕
        adaptive(light: 0x52733A, dark: 0xA8CE88), // 嫩芽橄榄
        adaptive(light: 0x996515, dark: 0xF5CE6E), // 晨光琥珀
        adaptive(light: 0x4E665E, dark: 0xA6BDB5)  // 雾霭青灰
    ]

    static func groupColor(for index: Int) -> Color {
        guard index >= 0 else { return primary }
        return groupColors[index % groupColors.count]
    }

    // MARK: - 相对日期格式化（静态复用全站 DateFormatter + 缓存当天午夜边界时间戳，消除列表滚动期反复分配）
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy/MM/dd"
        return f
    }()

    static let shortMonthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M/d"
        return f
    }()

    static let monthDayCNFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()

    static let timeHHmmFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    static let weekdayShortFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "E"
        return f
    }()

    static let dayNumberFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f
    }()

    static let dottedDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy.MM.dd"
        return f
    }()

    static let compactYMDFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd"
        return f
    }()

    static let backupFileTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd_HHmm"
        return f
    }()

    static let isoDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static let monthDayTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return f
    }()

    private static var cachedDayStartSec: TimeInterval = 0
    private static var cachedNextDayStartSec: TimeInterval = 0

    static func currentDayStartSeconds(now: Date = Date()) -> TimeInterval {
        let nowSec = now.timeIntervalSince1970
        if nowSec >= cachedDayStartSec && nowSec < cachedNextDayStartSec {
            return cachedDayStartSec
        }
        let cal = Calendar.current
        let start = cal.startOfDay(for: now)
        let next = cal.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        cachedDayStartSec = start.timeIntervalSince1970
        cachedNextDayStartSec = next.timeIntervalSince1970
        return cachedDayStartSec
    }

    static func formatDueDateLabel(epochMs: Int64) -> (text: String, isPast: Bool) {
        let sec = Double(epochMs) / 1000.0
        let todayStart = currentDayStartSeconds()
        let tomorrowStart = todayStart + 86_400
        let dayAfterTomorrow = tomorrowStart + 86_400
        if sec >= todayStart && sec < tomorrowStart {
            return ("今天", false)
        }
        if sec >= tomorrowStart && sec < dayAfterTomorrow {
            return ("明天", false)
        }
        let dateStr = shortMonthDayFormatter.string(from: Date(timeIntervalSince1970: sec))
        if sec < todayStart {
            return ("原定 \(dateStr)", true)
        }
        return (dateStr, false)
    }

    static func formatRelativeDate(epochMs: Int64) -> String {
        guard epochMs > 0 else { return "随时开启" }
        let sec = Double(epochMs) / 1000.0
        let todayStart = currentDayStartSeconds()
        if sec >= todayStart {
            return "今天"
        }
        let diffDays = Int(ceil((todayStart - sec) / 86_400.0))
        if diffDays <= 1 { return "昨天" }
        if diffDays < 7 { return "\(diffDays)天前" }
        return dateFormatter.string(from: Date(timeIntervalSince1970: sec))
    }
}

/// Apple HIG 语义化圆角阶梯（收敛碎片圆角，建立统一视觉语言）
enum BotanicalRadius {
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 28
    static let sheet: CGFloat = 34
}

/// Apple HIG 语义化动态排版阶梯（支持系统 Dynamic Type 缩放）
enum BotanicalTypography {
    static let cardTitle: Font = .system(.callout, design: .default)
    static let sectionTitle: Font = .system(.headline, design: .rounded)
    static let emptyTitle: Font = .system(.title3, design: .rounded)
    static let subheadline: Font = .system(.subheadline, design: .default)
    static let footnote: Font = .system(.footnote, design: .default)
    static let caption: Font = .system(.caption, design: .default)
    static let caption2: Font = .system(.caption2, design: .default)
    static let metric: Font = .system(.title3, design: .rounded).monospacedDigit()
    static let badge: Font = .system(.caption2, design: .rounded)
}

/// 统一物理动效曲线（Apple Fluid Interfaces 高阻尼/临界阻尼曲线）
enum BotanicalMotion {
    static let fluidSwitch: Animation = .spring(response: 0.30, dampingFraction: 0.88)
    static let pressSpring: Animation = .spring(response: 0.22, dampingFraction: 0.86)
    static let cardSettle: Animation = .spring(response: 0.36, dampingFraction: 0.84)
    static let gentleFade: Animation = .easeInOut(duration: 0.20)
}

/// 精致按压缩放按钮样式（兼容系统减少动态效果设置）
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

/// 卡片与胶囊轻压按钮样式（按 Touch-Down 即刻响应，克制微缩 0.98）
struct CardPressButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.98
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1.0 : (configuration.isPressed ? scale : 1.0))
            .opacity(configuration.isPressed ? 0.92 : 1.0)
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
