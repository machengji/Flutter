import Foundation

/// 6 大真实行为智能感知压力/疲劳信号（围绕「不一定要完成所有任务 · 累了先放松」温柔提醒）
enum StressSignalReason: Equatable, Identifiable {
    case returningAfterGap(days: Int)
    case frequentReopen
    case lateEvening
    case highIntensityStreak(count: Int)
    case afternoonLowCompletion(remaining: Int)
    case backlogPressure(ongoingCount: Int, staleCount: Int)

    var id: String {
        switch self {
        case .returningAfterGap(let days): return "returning-\(days)"
        case .frequentReopen: return "frequentReopen"
        case .lateEvening: return "lateEvening"
        case .highIntensityStreak(let count): return "highIntensity-\(count)"
        case .afternoonLowCompletion(let remaining): return "afternoonLow-\(remaining)"
        case .backlogPressure(let ongoing, let stale): return "backlog-\(ongoing)-\(stale)"
        }
    }

    /// 场景类别键（避免同一天连续重复弹出同一种原因）
    var categoryKey: String {
        switch self {
        case .returningAfterGap: return "returning"
        case .frequentReopen: return "frequentReopen"
        case .lateEvening: return "lateEvening"
        case .highIntensityStreak: return "highIntensity"
        case .afternoonLowCompletion: return "afternoonLow"
        case .backlogPressure: return "backlog"
        }
    }

    var badgeText: String {
        switch self {
        case .returningAfterGap: return "无压回归"
        case .frequentReopen: return "允许留白"
        case .lateEvening: return "晚间卸压"
        case .highIntensityStreak: return "歇一歇"
        case .afternoonLowCompletion: return "拒绝内耗"
        case .backlogPressure: return "减负提醒"
        }
    }

    var headline: String {
        switch self {
        case .returningAfterGap:
            return "欢迎回来，不用补任何欠账"
        case .frequentReopen:
            return "不一定要现在完成任务"
        case .lateEvening:
            return "今晚可以放下清单了"
        case .highIntensityStreak:
            return "今天已经做得够好了"
        case .afternoonLowCompletion:
            return "没全部做完，也完全没关系"
        case .backlogPressure:
            return "清单不是考卷，不必全勾完"
        }
    }

    var gentleMessage: String {
        switch self {
        case .returningAfterGap(let days):
            return "隔了 \(days) 天重新打开，今天的任务不一定要做完。如果觉得有压力，先松松肩膀，放松本身就是很好的照顾自己。"
        case .frequentReopen:
            return "察觉你刚刚反复打开看了几次，如果此刻不太想动，就允许自己先不完成任何任务。挑一件下面 10 秒的小事，先让身体松下来。"
        case .lateEvening:
            return "夜色已经深了，今天剩下的任务完全可以留给明天，不一定要全部完成。现在关掉清单，好好放松和休息吧。"
        case .highIntensityStreak(let count):
            return "今天已经累计发光 \(count) 次啦！不用把所有待办都清空才算圆满，现在允许自己理直气壮地停下来放松一会儿。"
        case .afternoonLowCompletion(let remaining):
            return "下午还有 \(remaining) 项没打勾也没关系，好习惯是用来滋养生活的，不是用来逼自己的。累了就先去放松，哪怕今天只做一件小事也很棒。"
        case .backlogPressure(let ongoingCount, let staleCount):
            if staleCount >= 2 {
                return "有 \(staleCount) 个愿望停留了一阵子，卡住了不必硬扛，也不一定要今天完成。先放空放松一下，等状态舒服了再挑最小的一步。"
            }
            return "清单里有 \(ongoingCount) 项进行中，看着多的时候容易紧绷。记住：这些任务都不一定要做完，先放松呼吸，照顾好心情更重要。"
        }
    }
}

/// 由 AppState 实时提供的全维度真实行为上下文（严禁假数据）
struct RelaxationBehaviorContext {
    let todayShineCount: Int
    let hasHistory: Bool
    let ongoingTopPlanCount: Int
    let stalePlanCount: Int
    let totalActiveHabitCount: Int
    let completedHabitCountToday: Int
}

/// 智能温柔放松守护引擎：6 大行为场景智能感知 + 每日最多 3 次 + 基础 2 小时冷却 + 秒关自动延长至 4 小时
final class RelaxationGuardService {
    static let shared = RelaxationGuardService()

    private static let lastActiveDateKey = "micro_relax_last_active_date_v2"
    private static let recentOpenTimestampsKey = "micro_relax_recent_opens_v2"
    private static let lastOpenShineCountKey = "micro_relax_last_open_shine_v2"

    private static let dailyPromptDateKey = "micro_relax_daily_prompt_date_v2"
    private static let dailyPromptCountKey = "micro_relax_daily_prompt_count_v2"
    private static let nextEligibleTimeKey = "micro_relax_next_eligible_ts_v2"
    private static let lastCategoryKey = "micro_relax_last_category_v2"

    private let maxPromptsPerDay = 3
    private let baseCooldownSeconds: TimeInterval = 2 * 60 * 60      // 基础冷却 2 小时
    private let quickDismissCooldownSeconds: TimeInterval = 4 * 60 * 60 // 秒关（<2s）自动延长至 4 小时

    private let defaults = UserDefaults.standard

    private init() {}

    private func dayString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    /// 在 App 启动或回到前台时，结合真实行为上下文智能评估是否弹出放松轻提醒
    func evaluateOnForeground(context: RelaxationBehaviorContext, now: Date = Date()) -> StressSignalReason? {
        let todayStr = dayString(for: now)
        let nowTs = now.timeIntervalSince1970
        let lastActiveStr = defaults.string(forKey: Self.lastActiveDateKey)

        // 1. 维护近 10 分钟内的打开时间戳窗口（捕捉犹豫徘徊）
        let windowSec: TimeInterval = 10 * 60
        var recentOpens = (defaults.array(forKey: Self.recentOpenTimestampsKey) as? [Double] ?? [])
            .filter { nowTs - $0 >= 0 && nowTs - $0 <= windowSec }

        let prevShineCount = defaults.object(forKey: Self.lastOpenShineCountKey) as? Int
        if let prev = prevShineCount, context.todayShineCount > prev {
            recentOpens.removeAll()
        }
        recentOpens.append(nowTs)
        defaults.set(recentOpens, forKey: Self.recentOpenTimestampsKey)
        defaults.set(context.todayShineCount, forKey: Self.lastOpenShineCountKey)
        defaults.set(todayStr, forKey: Self.lastActiveDateKey)

        // 2. 重置跨天计数并检查每日上限（<= 3 次）与自适应冷却时间
        if defaults.string(forKey: Self.dailyPromptDateKey) != todayStr {
            defaults.set(todayStr, forKey: Self.dailyPromptDateKey)
            defaults.set(0, forKey: Self.dailyPromptCountKey)
            defaults.removeObject(forKey: Self.lastCategoryKey)
        }
        let todayPromptCount = defaults.integer(forKey: Self.dailyPromptCountKey)
        guard todayPromptCount < maxPromptsPerDay else { return nil }

        let nextEligibleTs = defaults.double(forKey: Self.nextEligibleTimeKey)
        guard nowTs >= nextEligibleTs else { return nil }

        let lastCategory = defaults.string(forKey: Self.lastCategoryKey)

        // 3. 按真实心理优先级评估 6 大行为场景
        var candidates: [StressSignalReason] = []

        // 3a. 久违回归（间隔 >= 2 天且有历史记录）
        if context.hasHistory, let prevStr = lastActiveStr, prevStr != todayStr {
            let formatter = DateFormatter()
            formatter.calendar = Calendar.current
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            if let prevDate = formatter.date(from: prevStr),
               let todayDate = formatter.date(from: todayStr) {
                let days = Calendar.current.dateComponents([.day], from: prevDate, to: todayDate).day ?? 0
                if days >= 2 {
                    candidates.append(.returningAfterGap(days: days))
                }
            }
        }

        // 3b. 短时反复打开犹豫（10 分钟内打开 >= 2 次且期间无新增打卡）
        if recentOpens.count >= 2 {
            candidates.append(.frequentReopen)
        }

        // 3c. 晚间/深夜卸压（21:30 - 04:59）
        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        let hour = comps.hour ?? 12
        let minute = comps.minute ?? 0
        if (hour == 21 && minute >= 30) || hour >= 22 || hour < 5 {
            candidates.append(.lateEvening)
        }

        // 3d. 高强度连打防过劳（今日已发光 >= 8 次）
        if context.todayShineCount >= 8 {
            candidates.append(.highIntensityStreak(count: context.todayShineCount))
        }

        // 3e. 午后低完成率防挫败（15:00 后未完成习惯 >= 4 项且完成率 < 40%）
        if hour >= 15 && context.totalActiveHabitCount >= 4 {
            let remaining = max(0, context.totalActiveHabitCount - context.completedHabitCountToday)
            let rate = Double(context.completedHabitCountToday) / Double(context.totalActiveHabitCount)
            if remaining >= 4 && rate < 0.40 {
                candidates.append(.afternoonLowCompletion(remaining: remaining))
            }
        }

        // 3f. 待办积压/卡壳卸压（进行中愿望 >= 6 项，或停留 >= 3 天未动 >= 2 项）
        if context.ongoingTopPlanCount >= 6 || context.stalePlanCount >= 2 {
            candidates.append(.backlogPressure(
                ongoingCount: context.ongoingTopPlanCount,
                staleCount: context.stalePlanCount
            ))
        }

        guard !candidates.isEmpty else { return nil }

        // 优先挑选与上次不同类别的场景，让每次关怀更贴合当下且不机械重复
        let chosen = candidates.first(where: { $0.categoryKey != lastCategory }) ?? candidates[0]

        defaults.set(todayPromptCount + 1, forKey: Self.dailyPromptCountKey)
        defaults.set(chosen.categoryKey, forKey: Self.lastCategoryKey)
        defaults.set(nowTs + baseCooldownSeconds, forKey: Self.nextEligibleTimeKey)
        return chosen
    }

    /// 关闭弹窗时根据用户停留时长动态调整冷却（秒关 < 2 秒自动延长冷却至 4 小时，绝不烦人）
    func recordDismiss(dwellSeconds: TimeInterval, now: Date = Date()) {
        let cooldown = dwellSeconds < 2.0 ? quickDismissCooldownSeconds : baseCooldownSeconds
        defaults.set(now.timeIntervalSince1970 + cooldown, forKey: Self.nextEligibleTimeKey)
    }
}
