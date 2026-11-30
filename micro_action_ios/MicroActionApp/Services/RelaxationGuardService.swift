import Foundation

/// 静默压力信号类型（仅在真实检测到紧绷迹象时温柔浮现，每天最多触发 1 次）
enum StressSignalReason: Equatable, Identifiable {
    case frequentReopen
    case lateNight
    case returningAfterGap(days: Int)

    var id: String {
        switch self {
        case .frequentReopen: return "frequentReopen"
        case .lateNight: return "lateNight"
        case .returningAfterGap(let days): return "returning-\(days)"
        }
    }

    var headline: String {
        switch self {
        case .frequentReopen:
            return "先别急着催自己"
        case .lateNight:
            return "已经很晚了，先歇一歇"
        case .returningAfterGap:
            return "好久不见，欢迎回来"
        }
    }

    var gentleMessage: String {
        switch self {
        case .frequentReopen:
            return "看你这会儿打开了好几次，如果心里有点紧绷，不如先跟着呼吸松一口气，做不做都没关系。"
        case .lateNight:
            return "今天已经做得够多了，夜深了不必再盯着清单焦虑。先放松 30 秒，安心去休息吧。"
        case .returningAfterGap(let days):
            return "隔了 \(days) 天重新打开，完全不用补任何欠账。如果觉得有压力，先松松肩膀，只挑一件最小的事就好。"
        }
    }

    var badgeText: String {
        switch self {
        case .frequentReopen: return "轻柔觉察"
        case .lateNight: return "深夜关怀"
        case .returningAfterGap: return "无压回归"
        }
    }
}

/// 静默压力信号守护服务：平时零打扰，仅在捕捉到真实压力信号时每天最多温柔提醒 1 次
final class RelaxationGuardService {
    static let shared = RelaxationGuardService()

    private static let lastPromptDateKey = "micro_relax_last_prompt_date_v1"
    private static let lastActiveDateKey = "micro_relax_last_active_date_v1"
    private static let recentOpenTimestampsKey = "micro_relax_recent_opens_v1"
    private static let lastOpenShineCountKey = "micro_relax_last_open_shine_v1"

    private let defaults = UserDefaults.standard

    private init() {}

    private func dayString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    /// 在 App 冷启动或从后台回到前台时静默评估压力信号
    func evaluateOnForeground(todayShineCount: Int, hasHistory: Bool, now: Date = Date()) -> StressSignalReason? {
        let todayStr = dayString(for: now)
        let lastPromptStr = defaults.string(forKey: Self.lastPromptDateKey)
        let lastActiveStr = defaults.string(forKey: Self.lastActiveDateKey)

        // 1. 维护近 10 分钟内的打开时间戳窗口
        let nowTs = now.timeIntervalSince1970
        let windowSec: TimeInterval = 10 * 60
        var recentOpens = (defaults.array(forKey: Self.recentOpenTimestampsKey) as? [Double] ?? [])
            .filter { nowTs - $0 >= 0 && nowTs - $0 <= windowSec }

        let prevShineCount = defaults.object(forKey: Self.lastOpenShineCountKey) as? Int
        if let prev = prevShineCount, todayShineCount > prev {
            // 期间已有正向打卡，重置高频未打卡计数
            recentOpens.removeAll()
        }
        recentOpens.append(nowTs)
        defaults.set(recentOpens, forKey: Self.recentOpenTimestampsKey)
        defaults.set(todayShineCount, forKey: Self.lastOpenShineCountKey)
        defaults.set(todayStr, forKey: Self.lastActiveDateKey)

        // 2. 严格限频：每天最多主动提醒 1 次
        guard lastPromptStr != todayStr else { return nil }

        // 3. 按优先级判定真实压力信号
        // 3a. 久违回归（间隔 >= 3 天且有历史使用记录）
        if hasHistory, let prevStr = lastActiveStr, prevStr != todayStr {
            let formatter = DateFormatter()
            formatter.calendar = Calendar.current
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            if let prevDate = formatter.date(from: prevStr),
               let todayDate = formatter.date(from: todayStr) {
                let days = Calendar.current.dateComponents([.day], from: prevDate, to: todayDate).day ?? 0
                if days >= 3 {
                    defaults.set(todayStr, forKey: Self.lastPromptDateKey)
                    return .returningAfterGap(days: days)
                }
            }
        }

        // 3b. 短时间内高频反复打开却未打卡（10 分钟内 >= 3 次）
        if recentOpens.count >= 3 {
            defaults.set(todayStr, forKey: Self.lastPromptDateKey)
            return .frequentReopen
        }

        // 3c. 深夜仍在看清单（23:00 - 04:59）
        let hour = Calendar.current.component(.hour, from: now)
        if hour >= 23 || hour < 5 {
            defaults.set(todayStr, forKey: Self.lastPromptDateKey)
            return .lateNight
        }

        return nil
    }

    func markTodayDismissed(now: Date = Date()) {
        defaults.set(dayString(for: now), forKey: Self.lastPromptDateKey)
    }
}
