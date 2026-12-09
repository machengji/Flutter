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

    /// 场景类别键（避免相邻提示机械重复同一主题）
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

    /// 原生自然意象 SF Symbol（严格禁用闪光/星芒类图标）
    var symbolName: String {
        switch self {
        case .returningAfterGap: return "leaf.fill"
        case .frequentReopen: return "wind"
        case .lateEvening: return "moon.fill"
        case .highIntensityStreak: return "cup.and.saucer.fill"
        case .afternoonLowCompletion: return "sun.horizon.fill"
        case .backlogPressure: return "tray.full.fill"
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

/// 放松轻提示条的交互闭环结果（驱动自适应退避学习）
enum RelaxationDismissOutcome: Equatable {
    case acknowledged(dwellSeconds: TimeInterval)
    case swipedAway(dwellSeconds: TimeInterval)
    case autoExpired
    case mutedByUser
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

/// 智能温柔放松守护引擎：
/// - 多维压力评分模型（0–100）：切屏犹豫（>=3 次才计分）、深夜疲劳、高强度连打与常规积压协同加权，彻底避免常规切屏误报
/// - 自适应动态阈值与指数退避：每日硬上限 1 次 + 18 小时基础冷却；秒关/上滑/超时忽略自动抬高门槛并指数延长冷却（至多 7 天）
final class RelaxationGuardService {
    static let shared = RelaxationGuardService()

    private static let lastActiveDateKey = "micro_relax_last_active_date_v3"
    private static let recentOpenTimestampsKey = "micro_relax_recent_opens_v3"
    private static let lastOpenShineCountKey = "micro_relax_last_open_shine_v3"

    private static let dailyPromptDateKey = "micro_relax_daily_prompt_date_v3"
    private static let dailyPromptCountKey = "micro_relax_daily_prompt_count_v3"
    private static let nextEligibleTimeKey = "micro_relax_next_eligible_ts_v3"
    private static let lastCategoryKey = "micro_relax_last_category_v3"

    private static let enabledKey = "micro_relax_enabled_v3"
    private static let annoyanceLevelKey = "micro_relax_annoyance_level_v3"
    private static let lastPromptTimeKey = "micro_relax_last_prompt_ts_v3"

    private let maxPromptsPerDay = 1
    private let baseCooldownSeconds: TimeInterval = 18 * 60 * 60
    private let maxCooldownSeconds: TimeInterval = 168 * 60 * 60
    private let baseScoreThreshold = 65
    private let maxAnnoyanceLevel = 4
    private let naturalDecaySeconds: TimeInterval = 7 * 24 * 60 * 60

    private let defaults: UserDefaults

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isEnabled: Bool {
        get {
            defaults.object(forKey: Self.enabledKey) as? Bool ?? true
        }
        set {
            defaults.set(newValue, forKey: Self.enabledKey)
        }
    }

    var annoyanceLevel: Int {
        let raw = defaults.integer(forKey: Self.annoyanceLevelKey)
        return min(maxAnnoyanceLevel, max(0, raw))
    }

    var currentDynamicThreshold: Int {
        baseScoreThreshold + annoyanceLevel * 8
    }

    /// 恢复默认灵敏度（清除退避等级与冷却计时）
    func resetAdaptiveState() {
        defaults.set(0, forKey: Self.annoyanceLevelKey)
        defaults.removeObject(forKey: Self.nextEligibleTimeKey)
        defaults.removeObject(forKey: Self.dailyPromptCountKey)
        defaults.removeObject(forKey: Self.dailyPromptDateKey)
        defaults.removeObject(forKey: Self.lastCategoryKey)
        defaults.removeObject(forKey: Self.recentOpenTimestampsKey)
    }

    /// 在 App 启动或回到前台时，通过多维行为加权评分决定是否需要轻柔提醒
    func evaluateOnForeground(context: RelaxationBehaviorContext, now: Date = Date()) -> StressSignalReason? {
        guard isEnabled else { return nil }

        let todayStr = Self.dayFormatter.string(from: now)
        let nowTs = now.timeIntervalSince1970
        let lastActiveStr = defaults.string(forKey: Self.lastActiveDateKey)

        // 1. 维护近 10 分钟内无新增打卡的打开时间戳窗口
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

        // 2. 每日硬上限（<= 1 次）与自适应指数退避冷却校验
        if defaults.string(forKey: Self.dailyPromptDateKey) != todayStr {
            defaults.set(todayStr, forKey: Self.dailyPromptDateKey)
            defaults.set(0, forKey: Self.dailyPromptCountKey)
        }
        let todayPromptCount = defaults.integer(forKey: Self.dailyPromptCountKey)
        guard todayPromptCount < maxPromptsPerDay else { return nil }

        let nextEligibleTs = defaults.double(forKey: Self.nextEligibleTimeKey)
        guard nowTs >= nextEligibleTs else { return nil }

        // 超过 7 天未打扰，则自然回落 1 级安静退避
        let lastPromptTs = defaults.double(forKey: Self.lastPromptTimeKey)
        if lastPromptTs > 0 && (nowTs - lastPromptTs) >= naturalDecaySeconds && annoyanceLevel > 0 {
            defaults.set(annoyanceLevel - 1, forKey: Self.annoyanceLevelKey)
        }

        // 3. 多维压力评分模型（主信号 + 辅助放大器，总分需 >= currentDynamicThreshold）
        var primaryContributors: [(reason: StressSignalReason, score: Int)] = []

        // 3a. 久违无压回归（有历史且间隔 >= 3 天）
        if context.hasHistory, let prevStr = lastActiveStr, prevStr != todayStr,
           let prevDate = Self.dayFormatter.date(from: prevStr),
           let todayDate = Self.dayFormatter.date(from: todayStr) {
            let days = Calendar.current.dateComponents([.day], from: prevDate, to: todayDate).day ?? 0
            if days >= 3 {
                primaryContributors.append((.returningAfterGap(days: days), 72))
            }
        }

        // 3b. 短时反复徘徊（1–2 次切屏计 0 分；3 次 +32；4 次 +58；>= 5 次 +78）
        let openCount = recentOpens.count
        let reopenScore: Int
        if openCount >= 5 {
            reopenScore = 78
        } else if openCount == 4 {
            reopenScore = 58
        } else if openCount == 3 {
            reopenScore = 32
        } else {
            reopenScore = 0
        }
        if reopenScore > 0 {
            primaryContributors.append((.frequentReopen, reopenScore))
        }

        // 3c. 深夜疲劳（22:00-22:59 +28；23:00-04:59 +50）
        let hour = Calendar.current.component(.hour, from: now)
        let eveningScore: Int
        if hour >= 23 || hour < 5 {
            eveningScore = 50
        } else if hour == 22 {
            eveningScore = 28
        } else {
            eveningScore = 0
        }
        if eveningScore > 0 {
            primaryContributors.append((.lateEvening, eveningScore))
        }

        // 3d. 高强度连打防过劳（8–9 次 +36；10–12 次 +56；>= 13 次 +74）
        let intensityScore: Int
        if context.todayShineCount >= 13 {
            intensityScore = 74
        } else if context.todayShineCount >= 10 {
            intensityScore = 56
        } else if context.todayShineCount >= 8 {
            intensityScore = 36
        } else {
            intensityScore = 0
        }
        if intensityScore > 0 {
            primaryContributors.append((.highIntensityStreak(count: context.todayShineCount), intensityScore))
        }

        // 3e. 常规积压与午后未完成仅作辅助放大器（上限 +42，永远无法单独触发）
        var amplifierRaw = 0
        if context.ongoingTopPlanCount >= 8 {
            amplifierRaw += 20
        }
        if context.stalePlanCount >= 3 {
            amplifierRaw += 22
        }
        if hour >= 16 && context.totalActiveHabitCount >= 4 {
            let remaining = max(0, context.totalActiveHabitCount - context.completedHabitCountToday)
            let rate = Double(context.completedHabitCountToday) / Double(context.totalActiveHabitCount)
            if remaining >= 4 && rate < 0.30 {
                amplifierRaw += 20
            }
        }
        let amplifierScore = min(42, amplifierRaw)
        let primaryScore = primaryContributors.reduce(0) { $0 + $1.score }
        let totalScore = min(100, primaryScore + amplifierScore)

        guard !primaryContributors.isEmpty, totalScore >= currentDynamicThreshold else {
            return nil
        }

        // 挑选分数最高且尽量不与上次同类的触发理由
        let lastCategory = defaults.string(forKey: Self.lastCategoryKey)
        let sorted = primaryContributors.sorted { $0.score > $1.score }
        let chosen = sorted.first(where: { $0.reason.categoryKey != lastCategory })?.reason ?? sorted[0].reason

        defaults.set(todayPromptCount + 1, forKey: Self.dailyPromptCountKey)
        defaults.set(chosen.categoryKey, forKey: Self.lastCategoryKey)
        defaults.set(nowTs, forKey: Self.lastPromptTimeKey)
        defaults.set(nowTs + baseCooldownSeconds, forKey: Self.nextEligibleTimeKey)
        return chosen
    }

    /// 根据用户交互反馈更新自适应阈值与指数退避冷却时间
    func recordFeedback(_ outcome: RelaxationDismissOutcome, now: Date = Date()) {
        let nowTs = now.timeIntervalSince1970
        switch outcome {
        case .acknowledged(let dwellSeconds):
            if dwellSeconds >= 3.0 {
                let nextLevel = max(0, annoyanceLevel - 1)
                defaults.set(nextLevel, forKey: Self.annoyanceLevelKey)
                defaults.set(nowTs + baseCooldownSeconds, forKey: Self.nextEligibleTimeKey)
            } else {
                escalateBackoff(nowTs: nowTs)
            }
        case .swipedAway, .autoExpired:
            escalateBackoff(nowTs: nowTs)
        case .mutedByUser:
            isEnabled = false
        }
    }

    private func escalateBackoff(nowTs: TimeInterval) {
        let nextLevel = min(maxAnnoyanceLevel, annoyanceLevel + 1)
        defaults.set(nextLevel, forKey: Self.annoyanceLevelKey)
        let multiplied = baseCooldownSeconds * pow(2.0, Double(nextLevel))
        let cooldown = min(maxCooldownSeconds, multiplied)
        defaults.set(nowTs + cooldown, forKey: Self.nextEligibleTimeKey)
    }
}
