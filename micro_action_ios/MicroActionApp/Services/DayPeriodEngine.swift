import Foundation

/// 一天中的自然三时段标识（与 web_preview_studio/src/utils/dayPeriod.ts 严格对齐）
enum DayPeriodId: String, CaseIterable, Sendable {
    case morning
    case noon
    case dusk

    var label: String {
        switch self {
        case .morning: return "清晨"
        case .noon: return "午后"
        case .dusk: return "暮色"
        }
    }
}

/// 清晨 / 午后 / 暮色三层 L1 原画的平滑混合权重（三者之和恒为 1.0）
struct DayPeriodWeights: Equatable, Sendable {
    let morning: Double
    let noon: Double
    let dusk: Double
}

/// 三时段动态光影与中文自然作息问候引擎（全天 22 小时纯净单景稳态 + 两个 1 小时平滑交叉窗）
enum DayPeriodEngine {
    private static let morningToNoonStart: Double = 0.35
    private static let morningToNoonEnd: Double = 0.65
    private static let noonToDuskStart: Double = 1.35
    private static let noonToDuskEnd: Double = 1.65

    private static func smoothstep01(_ t: Double) -> Double {
        let c = max(0.0, min(1.0, t))
        return c * c * (3.0 - 2.0 * c)
    }

    static func clampBlend(_ blend: Double) -> Double {
        guard blend.isFinite else { return 0.0 }
        return max(0.0, min(2.0, blend))
    }

    /// 将本地真实时间连续映射至 [0, 2] 时段融合值：
    /// - 05:00 ~ 10:30 -> [0.00, 0.35] 纯清晨稳态
    /// - 10:30 ~ 11:30 -> [0.35, 0.65] 上午转正午 1 小时平滑过渡
    /// - 11:30 ~ 16:45 -> [0.65, 1.35] 纯午后稳态
    /// - 16:45 ~ 17:45 -> [1.35, 1.65] 午后转黄昏 1 小时平滑过渡
    /// - 17:45 ~ 20:00 -> [1.65, 2.00] 纯暮色稳态
    /// - 20:00 ~ 05:00 -> 2.00 暮夜稳态
    static func periodBlend(for date: Date = Date(), calendar: Calendar = .current) -> Double {
        let hours: Double
        #if DEBUG
        if let fixedHour = UISnapshotLaunchConfig.overrideHour {
            hours = fixedHour
        } else {
            let comps = calendar.dateComponents([.hour, .minute], from: date)
            hours = Double(comps.hour ?? 8) + Double(comps.minute ?? 0) / 60.0
        }
        #else
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        hours = Double(comps.hour ?? 8) + Double(comps.minute ?? 0) / 60.0
        #endif
        if hours >= 5.0 && hours < 10.5 {
            return ((hours - 5.0) / 5.5) * morningToNoonStart
        }
        if hours >= 10.5 && hours < 11.5 {
            return morningToNoonStart + (hours - 10.5) * (morningToNoonEnd - morningToNoonStart)
        }
        if hours >= 11.5 && hours < 16.75 {
            return morningToNoonEnd + ((hours - 11.5) / 5.25) * (noonToDuskStart - morningToNoonEnd)
        }
        if hours >= 16.75 && hours < 17.75 {
            return noonToDuskStart + (hours - 16.75) * (noonToDuskEnd - noonToDuskStart)
        }
        if hours >= 17.75 && hours < 20.0 {
            return noonToDuskEnd + ((hours - 17.75) / 2.25) * (2.0 - noonToDuskEnd)
        }
        return 2.0
    }

    static func weights(for periodBlend: Double) -> DayPeriodWeights {
        let b = clampBlend(periodBlend)
        if b <= morningToNoonStart {
            return DayPeriodWeights(morning: 1, noon: 0, dusk: 0)
        }
        if b < morningToNoonEnd {
            let t = smoothstep01((b - morningToNoonStart) / (morningToNoonEnd - morningToNoonStart))
            return DayPeriodWeights(morning: 1.0 - t, noon: t, dusk: 0)
        }
        if b <= noonToDuskStart {
            return DayPeriodWeights(morning: 0, noon: 1, dusk: 0)
        }
        if b < noonToDuskEnd {
            let t = smoothstep01((b - noonToDuskStart) / (noonToDuskEnd - noonToDuskStart))
            return DayPeriodWeights(morning: 0, noon: 1.0 - t, dusk: t)
        }
        return DayPeriodWeights(morning: 0, noon: 0, dusk: 1)
    }

    static func periodId(for periodBlend: Double) -> DayPeriodId {
        let b = clampBlend(periodBlend)
        if b < 0.5 { return .morning }
        if b < 1.5 { return .noon }
        return .dusk
    }

    static func periodId(for date: Date = Date(), calendar: Calendar = .current) -> DayPeriodId {
        periodId(for: periodBlend(for: date, calendar: calendar))
    }

    static func currentPeriod(for date: Date = Date(), calendar: Calendar = .current) -> DayPeriodId {
        periodId(for: date, calendar: calendar)
    }

    /// 四段中文自然作息问候语（彻底避免下午 4 点多提示「晚安」）：
    /// - 05:00 ~ 11:29 -> 早安
    /// - 11:30 ~ 16:59 -> 午后好
    /// - 17:00 ~ 19:59 -> 傍晚好
    /// - 20:00 ~ 04:59 -> 晚安
    static func greetingPrefix(for date: Date = Date(), calendar: Calendar = .current) -> String {
        #if DEBUG
        if let fixedHour = UISnapshotLaunchConfig.overrideHour {
            let totalMinutes = Int((fixedHour * 60.0).rounded())
            return greetingPrefix(totalMinutes: totalMinutes)
        }
        #endif
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let totalMinutes = (comps.hour ?? 8) * 60 + (comps.minute ?? 0)
        return greetingPrefix(totalMinutes: totalMinutes)
    }

    static func greetingPrefix(totalMinutes: Int) -> String {
        let clamped = ((totalMinutes % 1440) + 1440) % 1440
        if clamped >= 5 * 60 && clamped < 11 * 60 + 30 { return "早安" }
        if clamped >= 11 * 60 + 30 && clamped < 17 * 60 { return "午后好" }
        if clamped >= 17 * 60 && clamped < 20 * 60 { return "傍晚好" }
        return "晚安"
    }

    /// 固定构图 L2/L3 前景枝叶在深/浅模式与不同时段下的亮度偏移量（用于 SwiftUI `.brightness()`）
    static func foregroundBrightnessOffset(periodBlend: Double, isDark: Bool) -> Double {
        let w = weights(for: periodBlend)
        if isDark {
            return -0.18 + w.noon * 0.04 - w.dusk * 0.02
        }
        return w.noon * 0.02 - w.dusk * 0.03
    }

    static func foregroundSaturation(periodBlend: Double, isDark: Bool) -> Double {
        let w = weights(for: periodBlend)
        if isDark {
            return 0.92 + w.noon * 0.04 + w.dusk * 0.04
        }
        return 1.0 + w.noon * 0.03 + w.dusk * 0.04
    }
}
