import Foundation

/// 6 大真实行为智能感知压力/疲劳信号（兼容既有 RelaxationGuardTests 与 6 维反焦虑陪伴引擎）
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
        case .returningAfterGap: return "欢迎回来，不用补任何欠账"
        case .frequentReopen: return "不一定要现在完成任务"
        case .lateEvening: return "今晚可以放下清单了"
        case .highIntensityStreak: return "今天已经做得够好了"
        case .afternoonLowCompletion: return "没全部做完，也完全没关系"
        case .backlogPressure: return "清单不是考卷，不必全勾完"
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

/// 兼容旧接口的真实行为上下文
struct RelaxationBehaviorContext {
    let todayShineCount: Int
    let hasHistory: Bool
    let ongoingTopPlanCount: Int
    let stalePlanCount: Int
    let totalActiveHabitCount: Int
    let completedHabitCountToday: Int
}

// MARK: - 8 维智能反焦虑与自我关怀算法 + 3 档无压力拆小步（严格零兜底）

enum CompanionSignalKind: String, Codable, CaseIterable, Sendable {
    case overloadAnxiety
    case needsShrinkStep
    case celebrateSmallWin
    case hesitationLoop
    case lateEveningUnload
    case highIntensityAffirm
    case gentleReturnSoftReset
    case selfCompassionBreak

    var shortLabel: String {
        switch self {
        case .overloadAnxiety: return "不必全做完"
        case .needsShrinkStep: return "再拆小一点"
        case .celebrateSmallWin: return "小事也庆祝"
        case .hesitationLoop: return "走在路上"
        case .lateEveningUnload: return "晚间卸压"
        case .highIntensityAffirm: return "已经很棒"
        case .gentleReturnSoftReset: return "欢迎回家"
        case .selfCompassionBreak: return "温柔抱抱"
        }
    }

    var symbolName: String {
        switch self {
        case .overloadAnxiety: return "tray.full.fill"
        case .needsShrinkStep: return "scissors"
        case .celebrateSmallWin: return "leaf.fill"
        case .hesitationLoop: return "wind"
        case .lateEveningUnload: return "moon.fill"
        case .highIntensityAffirm: return "cup.and.saucer.fill"
        case .gentleReturnSoftReset: return "sunrise.fill"
        case .selfCompassionBreak: return "heart.circle.fill"
        }
    }
}

enum CompanionPrimaryIntent: String, Codable, Sendable {
    case shrink
    case celebrate
    case breathe
    case softReset
    case compassionBreak
}

enum CompanionDismissOutcome: String, Sendable {
    case actedShrink
    case actedCelebrate
    case acknowledged
    case dismissedAfterRead
    case dismissedQuickly
    case autoExpired
    case mutedByUser
}

/// 3 档无压力拆小步颗粒度
enum MicroBreakdownLevel: String, CaseIterable, Identifiable, Sendable {
    case twoMinute
    case thirtySecond
    case zeroPressure

    var id: String { rawValue }

    var title: String {
        switch self {
        case .twoMinute: return "2 分钟起步"
        case .thirtySecond: return "30 秒顺手"
        case .zeroPressure: return "零压力起手"
        }
    }

    var subtitle: String {
        switch self {
        case .twoMinute: return "轻快拉开序幕，不求一口气做完"
        case .thirtySecond: return "哪怕很累也能动一下手就停"
        case .zeroPressure: return "允许只看一眼或把工具放到手边"
        }
    }
}

struct CompanionTargetPlan: Equatable, Sendable {
    let id: String
    let name: String
    let stepCount: Int
    let isStaleHint: Bool
}

struct CompanionSignalDetail: Identifiable, Equatable, Sendable {
    var id: String { kind.rawValue }
    let kind: CompanionSignalKind
    let label: String
    let score: Int
    let summary: String
}

struct CompanionGuidance: Identifiable, Equatable, Sendable {
    let id: String
    let kind: CompanionSignalKind
    let badge: String
    let headline: String
    let subline: String
    let message: String
    let suggestions: [String]
    let primaryIntent: CompanionPrimaryIntent
    let targetPlan: CompanionTargetPlan?
    let celebrateTitle: String?
    let score: Int
}

struct CompanionPlanFriction: Equatable, Sendable {
    let score: Int
    let reason: String
}

enum CompanionBlockReason: String, Equatable, Sendable {
    case disabled
    case dailyLimitReached
    case allSignalsPromptedToday
    case cooldownActive
    case belowThreshold
    case noSignal
}

struct CompanionAssessment: Equatable, Sendable {
    let totalScore: Int
    let threshold: Int
    let dailyLimit: Int
    let promptedKindsToday: [CompanionSignalKind]
    let eligible: Bool
    let blockReason: CompanionBlockReason?
    let primarySignal: CompanionSignalDetail?
    let signals: [CompanionSignalDetail]
    let guidance: CompanionGuidance?
    let targetPlan: CompanionTargetPlan?
    let celebrateTitle: String?
    let activePlanCount: Int
    let staleOrUnbrokenPlanCount: Int
    let cooldownRemainingMinutes: Int
}

struct CompanionEngineState: Codable, Equatable, Sendable {
    var enabled: Bool = true
    var quietLevel: Int = 0
    var dailyPromptDate: String? = nil
    var dailyPromptCount: Int = 0
    var dailyPromptedKinds: [CompanionSignalKind] = []
    var nextEligibleAtMs: Int64 = 0
    var lastPromptAtMs: Int64 = 0
    var lastKind: CompanionSignalKind? = nil
    var recentHesitationTimestamps: [Int64] = []
}

struct CompanionBehaviorSnapshot: Sendable {
    let plans: [PlanItem]
    let directSubsByParentId: [String: [PlanItem]]
    let habits: [HabitItem]
    let todayShineCount: Int
    let currentMinutes: Int
    let completedSubStepTitlesToday: [String]
    let lastCelebratedAtMs: Int64?
    let nowMs: Int64
    var daysSinceLastAction: Int = 0
    var energyLevel: DailyEnergyLevel = .light
}

enum GentleCompanionEngine {
    static let baseMaxPromptsPerDay = 4
    static let baseCooldownMs: Int64 = 20 * 60 * 1000
    static let maxCooldownMs: Int64 = 24 * 60 * 60 * 1000
    static let baseThreshold = 60
    static let quietLevelThresholdStep = 8
    static let maxQuietLevel = 4
    static let naturalDecayMs: Int64 = 7 * 24 * 60 * 60 * 1000
    static let hesitationWindowMs: Int64 = 10 * 60 * 1000
    static let meaningfulDwellMs: Int64 = 2500
    private static let staleAgeMs: Int64 = 3 * 24 * 60 * 60 * 1000

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func formatLocalDayKey(_ timestampMs: Int64) -> String {
        dayFormatter.string(from: Date(timeIntervalSince1970: Double(timestampMs) / 1000.0))
    }

    static func clampQuietLevel(_ level: Int) -> Int {
        min(maxQuietLevel, max(0, level))
    }

    static func dynamicThreshold(quietLevel: Int) -> Int {
        baseThreshold + clampQuietLevel(quietLevel) * quietLevelThresholdStep
    }

    static func dailyPromptLimit(quietLevel: Int) -> Int {
        max(1, baseMaxPromptsPerDay - clampQuietLevel(quietLevel))
    }

    static func cooldownMs(quietLevel: Int) -> Int64 {
        let level = clampQuietLevel(quietLevel)
        let scaled = Int64(Double(baseCooldownMs) * pow(2.0, Double(level)))
        return min(maxCooldownMs, scaled)
    }

    static func isPlanStale(_ plan: PlanItem, nowMs: Int64) -> Bool {
        guard plan.status == .ongoing, !plan.skipStaleHint else { return false }
        return nowMs - plan.createTime >= staleAgeMs
    }

    static func isPlanDueToday(_ plan: PlanItem, nowMs: Int64) -> Bool {
        guard let dueMs = plan.dueDateMs else { return false }
        let nowDate = Date(timeIntervalSince1970: Double(nowMs) / 1000.0)
        let dueDate = Date(timeIntervalSince1970: Double(dueMs) / 1000.0)
        return Calendar.current.isDate(dueDate, inSameDayAs: nowDate)
    }

    /// 严格基于真实愿望列表评估最需要「再拆小一步」的目标愿望；无真实候选如实返回 nil（绝不兜底）
    static func findBestPlanToShrink(
        plans: [PlanItem],
        directSubsByParentId: [String: [PlanItem]],
        nowMs: Int64
    ) -> CompanionTargetPlan? {
        let activeTop = plans.filter { $0.parentId == nil && $0.status == .ongoing && !$0.skipStaleHint }
        var ranked: [(plan: PlanItem, stepCount: Int, isStale: Bool, priority: Int)] = []

        for plan in activeTop {
            let subs = directSubsByParentId[plan.id] ?? []
            let doneSubs = subs.filter { $0.status == .completed }.count
            let undoneSubs = subs.count - doneSubs
            let stale = isPlanStale(plan, nowMs: nowMs)
            var priority = 0

            if stale && subs.isEmpty { priority += 42 }
            else if stale { priority += 18 }
            if subs.isEmpty && !plan.isEasyToHandle { priority += 36 }
            if subs.isEmpty && plan.name.trimmingCharacters(in: .whitespacesAndNewlines).count >= 8 { priority += 18 }
            if plan.isMainContradiction && subs.isEmpty { priority += 16 }
            if !subs.isEmpty && doneSubs == 0 && undoneSubs >= 2 { priority += 14 }
            if subs.isEmpty && plan.isEasyToHandle && stale { priority += 8 }

            if priority > 0 {
                ranked.append((plan, subs.count, stale, priority))
            }
        }

        ranked.sort { $0.priority > $1.priority }
        guard let top = ranked.first else { return nil }
        return CompanionTargetPlan(
            id: top.plan.id,
            name: top.plan.name,
            stepCount: top.stepCount,
            isStaleHint: top.isStale
        )
    }

    /// 严格基于真实已完成行为挑选值得庆祝的小事标题；今日无真实完成项如实返回 nil（绝不造假）
    static func pickRealSmallWinTitle(snapshot: CompanionBehaviorSnapshot) -> String? {
        if let latest = snapshot.completedSubStepTitlesToday.last?.trimmingCharacters(in: .whitespacesAndNewlines),
           !latest.isEmpty {
            return latest
        }
        let nowDate = Date(timeIntervalSince1970: Double(snapshot.nowMs) / 1000.0)
        if let donePlan = snapshot.plans.first(where: { $0.status == .completed }) {
            return donePlan.name
        }
        if let checkedHabit = snapshot.habits.first(where: { $0.status == .active && $0.todayCheckCount(referenceDate: nowDate) > 0 }) {
            return checkedHabit.name
        }
        return nil
    }

    /// 基于真实愿望属性计算起步阻力分（1..10）与诊断说明
    static func evaluatePlanFriction(
        plan: PlanItem,
        directSubs: [PlanItem],
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) -> CompanionPlanFriction {
        let totalSteps = directSubs.count
        let doneSteps = directSubs.filter { $0.status == .completed }.count
        let undoneSteps = totalSteps - doneSteps
        let isStale = isPlanStale(plan, nowMs: nowMs)

        if plan.status == .completed {
            return CompanionPlanFriction(
                score: 1,
                reason: "这件事已经完成了，值得认真肯定一下刚刚的自己。"
            )
        }

        var friction = 2
        if isStale { friction += 3 }
        if totalSteps == 0 {
            friction += plan.isEasyToHandle ? 1 : 3
            if plan.name.trimmingCharacters(in: .whitespacesAndNewlines).count >= 10 { friction += 1 }
            if plan.isMainContradiction { friction += 1 }
        } else {
            if doneSteps == 0 && undoneSteps >= 2 { friction += 2 }
            else if undoneSteps > 0 { friction += 1 }
        }

        let score = min(10, max(1, friction))
        if totalSteps == 0 && isStale {
            return CompanionPlanFriction(
                score: score,
                reason: "这项愿望停滞了一段时间且还没拆出小步。卡住不是你不够努力，只是这一步画太大了——先缩到 30 秒就能顺手开始的大小。"
            )
        }
        if totalSteps == 0 {
            return CompanionPlanFriction(
                score: score,
                reason: plan.isEasyToHandle
                    ? "这是一件相对轻巧的小事，但拆出一句极简起手动作依然能让开始更顺滑。"
                    : "目前还没有子步骤，起步前容易发怵。像照顾小孩一样把门槛降到 30 秒，动起来就算数。"
            )
        }
        if doneSteps > 0 && undoneSteps > 0 {
            return CompanionPlanFriction(
                score: score,
                reason: "你已经完成了 \(doneSteps)/\(totalSteps) 步，已经在路上了。如果剩下的步骤觉得略重，可以切到更轻的一档继续拆小。"
            )
        }
        return CompanionPlanFriction(
            score: score,
            reason: "已拆出 \(totalSteps) 条子微步，起步门槛低了很多。觉得还是有点沉，就随时再拆小一点。"
        )
    }

    /// 基于真实习惯名生成 30 秒极简起步微步；空白输入如实返回空字符串（严格零兜底）
    static func generateHabitTinyStarter(habitName: String) -> String {
        let clean = habitName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "" }
        return "只做「\(clean)」最轻松的开头 30 秒"
    }

    /// 本地确定性 3 档无压力拆小步（空白输入如实返回空数组，绝不兜底）
    static func generateMicroBreakdownSteps(planName: String, level: MicroBreakdownLevel) -> [String] {
        let clean = planName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }
        switch level {
        case .zeroPressure:
            return [
                "先只看一眼「\(clean)」，允许自己不一口气做完",
                "把「\(clean)」要用到的东西放到手边，放下就可以停",
                "花 10 秒写出一个最不想费力的小开头"
            ]
        case .thirtySecond:
            return [
                "打开与「\(clean)」相关的界面或拿出一件工具",
                "只做「\(clean)」最开头 30 秒，时间一到就停下夸夸自己",
                "记下此刻已经迈出的这一小步，剩下的晚点再说"
            ]
        case .twoMinute:
            return [
                "为「\(clean)」清理出眼前一小块空间或页面",
                "定 2 分钟轻量计时，只推进「\(clean)」里最容易的一点",
                "做完这一小段先深呼吸，把成果算进今天的进步里"
            ]
        }
    }

    private static func truncate(_ text: String, maxLen: Int = 12) -> String {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count > maxLen else { return clean }
        return "\(clean.prefix(maxLen))…"
    }

    private static func pruneHesitations(_ timestamps: [Int64], nowMs: Int64) -> [Int64] {
        timestamps.filter { nowMs - $0 >= 0 && nowMs - $0 <= hesitationWindowMs }
    }

    private static func effectiveQuietLevel(state: CompanionEngineState, nowMs: Int64) -> Int {
        var level = clampQuietLevel(state.quietLevel)
        if state.lastPromptAtMs > 0 && (nowMs - state.lastPromptAtMs) >= naturalDecayMs && level > 0 {
            level = max(0, level - 1)
        }
        return level
    }

    static func assessCompanionNeed(
        snapshot: CompanionBehaviorSnapshot,
        state: CompanionEngineState,
        ignoreGuards: Bool = false
    ) -> CompanionAssessment {
        let effQuiet = effectiveQuietLevel(state: state, nowMs: snapshot.nowMs)
        let threshold = dynamicThreshold(quietLevel: effQuiet)
        let nowDate = Date(timeIntervalSince1970: Double(snapshot.nowMs) / 1000.0)

        let activePlans = snapshot.plans.filter { $0.parentId == nil && $0.status == .ongoing && !$0.skipStaleHint }
        let activePlanCount = activePlans.count
        let majorFocusCount = activePlans.filter { $0.isMainContradiction }.count
        let todayPendingCount = activePlans.filter { isPlanDueToday($0, nowMs: snapshot.nowMs) }.count

        let stalePlans = activePlans.filter { isPlanStale($0, nowMs: snapshot.nowMs) }
        let unbrokenNonEasy = activePlans.filter { (snapshot.directSubsByParentId[$0.id] ?? []).isEmpty && !$0.isEasyToHandle }
        let unbrokenLong = activePlans.filter {
            (snapshot.directSubsByParentId[$0.id] ?? []).isEmpty && $0.name.trimmingCharacters(in: .whitespacesAndNewlines).count >= 8
        }
        let staleOrUnbrokenSet = Set(stalePlans.map(\.id) + unbrokenNonEasy.map(\.id) + unbrokenLong.map(\.id))
        let staleOrUnbrokenCount = staleOrUnbrokenSet.count

        let activeHabits = snapshot.habits.filter { $0.status == .active }
        let uncheckedHabitsCount = activeHabits.filter { $0.todayCheckCount(referenceDate: nowDate) == 0 }.count
        let missingStarterCount = activeHabits.filter {
            $0.todayCheckCount(referenceDate: nowDate) == 0 && !$0.isCoreHabit && ($0.starterStep ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.count

        let targetPlan = findBestPlanToShrink(
            plans: snapshot.plans,
            directSubsByParentId: snapshot.directSubsByParentId,
            nowMs: snapshot.nowMs
        )
        let celebrateTitle = pickRealSmallWinTitle(snapshot: snapshot)

        var signals: [CompanionSignalDetail] = []

        // 1. 任务积压与焦虑风险
        var overloadScore = 0
        if activePlanCount >= 6 { overloadScore += 52 }
        else if activePlanCount >= 4 { overloadScore += 36 }
        else if activePlanCount == 3 && todayPendingCount >= 2 { overloadScore += 18 }
        if majorFocusCount >= 2 { overloadScore += 22 }
        if todayPendingCount >= 4 { overloadScore += 16 }
        if uncheckedHabitsCount >= 4 { overloadScore += 14 }
        if overloadScore > 0 {
            let focusPart = majorFocusCount >= 2 ? "、\(majorFocusCount) 项重点同时压着" : ""
            signals.append(CompanionSignalDetail(
                kind: .overloadAnxiety,
                label: "任务积压感",
                score: min(82, overloadScore),
                summary: "当前有 \(activePlanCount) 项进行中愿望\(focusPart)"
            ))
        }

        // 2. 步骤偏大 / 卡壳待拆小
        var shrinkScore = 0
        if let tp = targetPlan {
            if stalePlans.count >= 2 { shrinkScore += 52 }
            else if stalePlans.count == 1 { shrinkScore += 34 }
            if unbrokenNonEasy.count >= 2 { shrinkScore += 28 }
            else if unbrokenNonEasy.count == 1 { shrinkScore += 20 }
            if unbrokenLong.count >= 1 { shrinkScore += 14 }
            if missingStarterCount >= 1 { shrinkScore += 8 }
            if shrinkScore > 0 {
                signals.append(CompanionSignalDetail(
                    kind: .needsShrinkStep,
                    label: "步骤偏大待拆小",
                    score: min(80, shrinkScore),
                    summary: "「\(truncate(tp.name))」等 \(staleOrUnbrokenCount) 项可以再拆小一点"
                ))
            }
        }

        // 3. 小事已推进但久未自我庆祝
        var celebrateScore = 0
        let subStepWins = snapshot.completedSubStepTitlesToday.count
        let recentlyCelebrated: Bool = {
            guard let lastMs = snapshot.lastCelebratedAtMs else { return false }
            return Double(max(0, snapshot.nowMs - lastMs)) / 60_000.0 < 15.0
        }()
        if !recentlyCelebrated {
            if subStepWins >= 2 { celebrateScore += 66 }
            else if subStepWins == 1 { celebrateScore += 46 }
            else if snapshot.todayShineCount == 0 && (activePlanCount > 0 || !activeHabits.isEmpty) && snapshot.currentMinutes >= 13 * 60 {
                celebrateScore += 42
            }
        }
        if celebrateScore > 0 {
            signals.append(CompanionSignalDetail(
                kind: .celebrateSmallWin,
                label: "小事待肯定",
                score: min(76, celebrateScore),
                summary: subStepWins > 0 ? "刚推进了 \(subStepWins) 个小步骤，还没给自己庆祝" : "今天已经打开清单在走了，值得先肯定一件小事"
            ))
        }

        // 4. 短时反复切屏/徘徊犹豫
        let recentHesitations = pruneHesitations(state.recentHesitationTimestamps, nowMs: snapshot.nowMs)
        let hCount = recentHesitations.count
        let hesitationScore: Int = hCount >= 5 ? 76 : (hCount == 4 ? 60 : (hCount == 3 ? 36 : 0))
        if hesitationScore > 0 {
            signals.append(CompanionSignalDetail(
                kind: .hesitationLoop,
                label: "反复徘徊犹豫",
                score: hesitationScore,
                summary: "近 10 分钟内来回查看了 \(hCount) 次"
            ))
        }

        // 5. 晚间未完成卸压（21:30 - 04:59）
        let isLateEvening = snapshot.currentMinutes >= 21 * 60 + 30 || snapshot.currentMinutes < 5 * 60
        if isLateEvening && (activePlanCount > 0 || uncheckedHabitsCount > 0) {
            let eveningScore = (snapshot.currentMinutes >= 22 * 60 + 30 || snapshot.currentMinutes < 5 * 60) ? 58 : 42
            signals.append(CompanionSignalDetail(
                kind: .lateEveningUnload,
                label: "晚间卸压守护",
                score: eveningScore,
                summary: "夜色已深且清单仍有待办，提醒安心留给明天"
            ))
        }

        // 6. 高强度连续行动自我肯定（今日 >= 6 次）
        let intensityScore = snapshot.todayShineCount >= 9 ? 74 : (snapshot.todayShineCount >= 6 ? 54 : 0)
        if intensityScore > 0 {
            signals.append(CompanionSignalDetail(
                kind: .highIntensityAffirm,
                label: "连续行动歇息",
                score: intensityScore,
                summary: "今日已点亮 \(snapshot.todayShineCount) 次，已足够棒"
            ))
        }

        // 7. 久别温柔软重启（>= 2 天未行动后回归，零欠账欢迎回家）
        if snapshot.daysSinceLastAction >= 2 && snapshot.todayShineCount == 0 {
            let returnScore = snapshot.daysSinceLastAction >= 5 ? 84 : 72
            signals.append(CompanionSignalDetail(
                kind: .gentleReturnSoftReset,
                label: "久别零欠账回归",
                score: returnScore,
                summary: "隔了 \(snapshot.daysSinceLastAction) 天重新回来，成长树一直稳稳等你"
            ))
        }

        // 8. 自我关怀三步安抚（低电量徘徊 / 反复取消或犹豫 / 深夜未动手）
        var compassionScore = 0
        if snapshot.energyLevel == .low && snapshot.todayShineCount == 0 {
            compassionScore += 62
        }
        if hCount >= 4 {
            compassionScore += 62
        } else if hCount >= 3 && snapshot.todayShineCount == 0 {
            compassionScore += 32
        }
        if isLateEvening && snapshot.todayShineCount == 0 && (activePlanCount > 0 || snapshot.energyLevel == .low) {
            compassionScore += 28
        }
        if compassionScore >= 60 {
            signals.append(CompanionSignalDetail(
                kind: .selfCompassionBreak,
                label: "自我关怀三步安抚",
                score: min(86, compassionScore),
                summary: snapshot.energyLevel == .low
                    ? "今天电量偏低，先给自己 60 秒温柔抱抱"
                    : "察觉到一点疲惫与反复犹豫，先停下来安抚内在小孩"
            ))
        }

        let sortedSignals = signals.sorted { $0.score > $1.score }
        let todayKey = formatLocalDayKey(snapshot.nowMs)
        let isSameDay = state.dailyPromptDate == todayKey
        let effectiveDailyCount = isSameDay ? state.dailyPromptCount : 0
        let promptedKindsToday = isSameDay ? state.dailyPromptedKinds : []
        let dailyLimit = dailyPromptLimit(quietLevel: effQuiet)

        let unprompted = sortedSignals.filter { !promptedKindsToday.contains($0.kind) }
        let candidatePool = ignoreGuards ? (unprompted.isEmpty ? sortedSignals : unprompted) : unprompted

        let topScore = candidatePool.first?.score ?? sortedSignals.first?.score ?? 0
        let primaryKind = candidatePool.first?.kind ?? sortedSignals.first?.kind
        let secondaryBoost = sortedSignals
            .filter { $0.kind != primaryKind }
            .reduce(0) { $0 + Int(round(Double($1.score) * 0.45)) }
        let totalScore = sortedSignals.isEmpty ? 0 : min(100, topScore + min(35, secondaryBoost))

        var chosenSignal = candidatePool.first
        if let cur = chosenSignal, let lastKind = state.lastKind, cur.kind == lastKind, candidatePool.count > 1 {
            if let alt = candidatePool.first(where: { $0.kind != lastKind && cur.score - $0.score <= 12 }) {
                chosenSignal = alt
            }
        }

        let cooldownRemMs = max(0, state.nextEligibleAtMs - snapshot.nowMs)
        let cooldownRemMin = Int(ceil(Double(cooldownRemMs) / 60_000.0))

        var blockReason: CompanionBlockReason? = nil
        if !ignoreGuards {
            if !state.enabled { blockReason = .disabled }
            else if effectiveDailyCount >= dailyLimit { blockReason = .dailyLimitReached }
            else if cooldownRemMs > 0 { blockReason = .cooldownActive }
        }
        if blockReason == nil {
            if sortedSignals.isEmpty || totalScore == 0 { blockReason = .noSignal }
            else if !ignoreGuards && chosenSignal == nil { blockReason = .allSignalsPromptedToday }
            else if !ignoreGuards && totalScore < threshold { blockReason = .belowThreshold }
        }

        let eligible = blockReason == nil && chosenSignal != nil
        let guidance: CompanionGuidance?
        if let chosen = chosenSignal, (eligible || (ignoreGuards && totalScore >= 25)) {
            guidance = buildGuidance(
                kind: chosen.kind,
                score: totalScore,
                snapshot: snapshot,
                targetPlan: targetPlan,
                celebrateTitle: celebrateTitle,
                activePlanCount: activePlanCount,
                staleOrUnbrokenCount: staleOrUnbrokenCount
            )
        } else {
            guidance = nil
        }

        return CompanionAssessment(
            totalScore: totalScore,
            threshold: threshold,
            dailyLimit: dailyLimit,
            promptedKindsToday: promptedKindsToday,
            eligible: eligible,
            blockReason: blockReason,
            primarySignal: chosenSignal ?? sortedSignals.first,
            signals: sortedSignals,
            guidance: guidance,
            targetPlan: targetPlan,
            celebrateTitle: celebrateTitle,
            activePlanCount: activePlanCount,
            staleOrUnbrokenPlanCount: staleOrUnbrokenCount,
            cooldownRemainingMinutes: cooldownRemMin
        )
    }

    private static func buildGuidance(
        kind: CompanionSignalKind,
        score: Int,
        snapshot: CompanionBehaviorSnapshot,
        targetPlan: CompanionTargetPlan?,
        celebrateTitle: String?,
        activePlanCount: Int,
        staleOrUnbrokenCount: Int
    ) -> CompanionGuidance {
        let id = "\(kind.rawValue)-\(snapshot.nowMs)"
        switch kind {
        case .overloadAnxiety:
            let planHint = targetPlan.map { "把「\(truncate($0.name))」拆成 2 分钟就能开头的小步" }
                ?? "从列表里挑一件最不费劲的小事，其余的先放一边"
            return CompanionGuidance(
                id: id, kind: kind, badge: "不必全做完",
                headline: "任务看着多，不用今天全勾完",
                subline: "轻点缓一缓，挑最小的一步就行",
                message: "现在手头有 \(activePlanCount) 件想做的事，看着容易发紧。把自己当成一个小孩来看待吧——不必苛求全部完成，你已经在路上了。",
                suggestions: [planHint, "先把「必须全都做完」的念头放下，做完一件小事就值得给自己鼓掌"],
                primaryIntent: targetPlan != nil ? .shrink : .celebrate,
                targetPlan: targetPlan, celebrateTitle: celebrateTitle, score: score
            )
        case .needsShrinkStep:
            let focusName = targetPlan.map { truncate($0.name, maxLen: 14) } ?? "眼前这件事"
            return CompanionGuidance(
                id: id, kind: kind, badge: "再拆小一点",
                headline: targetPlan != nil ? "「\(focusName)」可以先再拆小一步" : "觉得难开始，就把任务再拆小一点",
                subline: "卡住不是你的错，是这一步画太大了",
                message: staleOrUnbrokenCount >= 2
                    ? "有 \(staleOrUnbrokenCount) 件事还没拆成顺手的小步，停在原地别责怪自己。像照顾小孩一样降低门槛，缩到 30 秒就能动起来就算数。"
                    : "卡住不是因为你不够努力，只是这一步跨度有点大。把它拆小到哪怕很累也能顺手做 30 秒，走出去就算数。",
                suggestions: [
                    targetPlan.map { "给「\(truncate($0.name))」添一条 30 秒起手小步" } ?? "只写下最容易开头的一个极小动作",
                    "把大任务拆小本身就是很棒的行动，拆完就先夸夸自己"
                ],
                primaryIntent: .shrink,
                targetPlan: targetPlan, celebrateTitle: celebrateTitle, score: score
            )
        case .celebrateSmallWin:
            let winLabel = celebrateTitle.map { truncate($0, maxLen: 14) }
            let hasSubWin = !snapshot.completedSubStepTitlesToday.isEmpty
            return CompanionGuidance(
                id: id, kind: kind, badge: "小事也庆祝",
                headline: hasSubWin ? "刚完成一小步，先认真夸夸自己" : "不管多小的事，都值得先庆祝一下",
                subline: "不用等到干成大事才允许开心",
                message: (hasSubWin && winLabel != nil)
                    ? "你刚刚已经推进了「\(winLabel!)」。别觉得它太小就不算数——像鼓励小孩一样肯定自己，每一小步都在把你往前带。"
                    : "今天不用急着批评自己做得不够多。只要你还愿意打开清单、还走在路上，每一件微小的照顾都值得被认真庆祝。",
                suggestions: [
                    winLabel.map { "现在就为「\($0)」盖一枚小小的肯定印记" } ?? "现在就为此刻仍在路上的自己盖一枚肯定印记",
                    "嘴角轻轻上扬两秒，告诉自己：我今天已经很努力在走了"
                ],
                primaryIntent: .celebrate,
                targetPlan: targetPlan, celebrateTitle: celebrateTitle, score: score
            )
        case .hesitationLoop:
            return CompanionGuidance(
                id: id, kind: kind, badge: "走在路上",
                headline: "反复看了几次，先别急着否定自己",
                subline: "允许慢慢来，选一件极小的事就好",
                message: "察觉你刚刚来回翻了几次清单。犹豫的时候最容易暗暗批评自己，先停下来抱抱内心的那个小孩——不动也没关系，只要还在路上就行。",
                suggestions: [
                    targetPlan.map { "或者只把「\(truncate($0.name))」拆成更小的一步" } ?? "喝一口温水，把肩膀往下沉两秒",
                    "哪怕今天只庆祝一件很小的事，也是真正的前进"
                ],
                primaryIntent: targetPlan != nil ? .shrink : .celebrate,
                targetPlan: targetPlan, celebrateTitle: celebrateTitle, score: score
            )
        case .lateEveningUnload:
            return CompanionGuidance(
                id: id, kind: kind, badge: "晚间卸压",
                headline: "夜深了，剩下的任务留给明天吧",
                subline: "别带着没做完的愧疚去休息",
                message: "天色已经晚了，清单不是考卷，没勾完也完全没关系。像哄小孩睡觉那样安抚今天的自己：你今天已经走了一段路，可以安心松一口气了。",
                suggestions: [
                    "把今天做过哪怕最小的一件事拿出来肯定一下自己",
                    "把还没开始的事先留到明天，今晚先好好休息"
                ],
                primaryIntent: .celebrate,
                targetPlan: targetPlan, celebrateTitle: celebrateTitle, score: score
            )
        case .highIntensityAffirm:
            return CompanionGuidance(
                id: id, kind: kind, badge: "已经很棒",
                headline: "今天已经点亮 \(snapshot.todayShineCount) 次，歇一歇吧",
                subline: "不必把清单清空才算圆满",
                message: "你今天已经一步步走了这么远，真的很稳。别再催自己继续赶路了，像夸奖认真走路的小孩一样，给自己留一点安心松弛的空白。",
                suggestions: [
                    "站起来伸个懒腰，喝半杯温水感受此刻的轻快",
                    "再给自己补一次小小的肯定，然后理直气壮地歇会儿"
                ],
                primaryIntent: .breathe,
                targetPlan: nil, celebrateTitle: celebrateTitle, score: score
            )
        case .gentleReturnSoftReset:
            return CompanionGuidance(
                id: id, kind: kind, badge: "欢迎回家",
                headline: "隔了 \(max(2, snapshot.daysSinceLastAction)) 天回来，这里零欠账",
                subline: "成长树一片叶子都没掉，轻装重新开始就行",
                message: "前几天去忙或休息了，完全不需要补任何作业。你的成长树一片叶子都没枯萎，可以把旧清单轻轻放进“以后再说”，或者只挑 1 件 30 秒小事重启。",
                suggestions: [
                    "打开「零欠账软重启卡」，把不急的旧愿望先温柔收纳",
                    "不用赶进度，今天只盖一枚“我回来了”的印章也完全算数"
                ],
                primaryIntent: .softReset,
                targetPlan: targetPlan, celebrateTitle: celebrateTitle, score: score
            )
        case .selfCompassionBreak:
            return CompanionGuidance(
                id: id, kind: kind, badge: "温柔抱抱",
                headline: "此刻有点累或卡住，先别责怪自己",
                subline: "花 60 秒做一次三步自我关怀安抚",
                message: "状态低落或反复徘徊时，最容易悄悄批评自己不够好。我们先停下来，像安慰最好的朋友和心里的小孩一样，陪自己缓一口气。",
                suggestions: [
                    "进入 60 秒三步自我关怀安抚卡，先看见并接纳此刻的感受",
                    "哪怕今天只撑过来了，也完全值得为自己盖一枚印章"
                ],
                primaryIntent: .compassionBreak,
                targetPlan: targetPlan, celebrateTitle: celebrateTitle, score: score
            )
        }
    }

    static func evaluateAndTrigger(
        snapshot: CompanionBehaviorSnapshot,
        state: CompanionEngineState
    ) -> (assessment: CompanionAssessment, nextState: CompanionEngineState) {
        let decayedQuiet = effectiveQuietLevel(state: state, nowMs: snapshot.nowMs)
        let pruned = pruneHesitations(state.recentHesitationTimestamps, nowMs: snapshot.nowMs)
        var evalState = state
        evalState.recentHesitationTimestamps = pruned
        let assessment = assessCompanionNeed(snapshot: snapshot, state: evalState, ignoreGuards: false)

        var normalized = state
        normalized.quietLevel = decayedQuiet
        normalized.recentHesitationTimestamps = pruned

        guard assessment.eligible, let guidance = assessment.guidance else {
            return (assessment, normalized)
        }

        let todayKey = formatLocalDayKey(snapshot.nowMs)
        let isSameDay = normalized.dailyPromptDate == todayKey
        let prevCount = isSameDay ? normalized.dailyPromptCount : 0
        let prevKinds = isSameDay ? normalized.dailyPromptedKinds : []
        var nextKinds = prevKinds
        if !nextKinds.contains(guidance.kind) {
            nextKinds.append(guidance.kind)
        }

        normalized.dailyPromptDate = todayKey
        normalized.dailyPromptCount = prevCount + 1
        normalized.dailyPromptedKinds = nextKinds
        normalized.lastPromptAtMs = snapshot.nowMs
        normalized.nextEligibleAtMs = snapshot.nowMs + cooldownMs(quietLevel: normalized.quietLevel)
        normalized.lastKind = guidance.kind
        return (assessment, normalized)
    }

    static func applyFeedback(
        state: CompanionEngineState,
        outcome: CompanionDismissOutcome,
        dwellMs: Int64,
        nowMs: Int64
    ) -> CompanionEngineState {
        var next = state
        switch outcome {
        case .mutedByUser:
            next.enabled = false
            next.lastPromptAtMs = nowMs
            next.nextEligibleAtMs = nowMs + maxCooldownMs
        case .actedShrink, .actedCelebrate:
            next.quietLevel = clampQuietLevel(state.quietLevel - 1)
            next.lastPromptAtMs = nowMs
            next.nextEligibleAtMs = nowMs + cooldownMs(quietLevel: next.quietLevel)
            next.recentHesitationTimestamps = []
        case .acknowledged:
            if dwellMs >= meaningfulDwellMs {
                next.quietLevel = clampQuietLevel(state.quietLevel - 1)
                next.recentHesitationTimestamps = []
            }
            next.lastPromptAtMs = nowMs
            next.nextEligibleAtMs = nowMs + cooldownMs(quietLevel: next.quietLevel)
        case .dismissedAfterRead:
            next.lastPromptAtMs = nowMs
            next.nextEligibleAtMs = nowMs + cooldownMs(quietLevel: next.quietLevel)
        case .dismissedQuickly, .autoExpired:
            next.quietLevel = clampQuietLevel(state.quietLevel + 1)
            next.lastPromptAtMs = nowMs
            next.nextEligibleAtMs = nowMs + cooldownMs(quietLevel: next.quietLevel)
        }
        return next
    }
}

/// 智能温柔放松守护服务（同时服务旧版 Foreground Guard 单测契约 + 6 维反焦虑引擎持久化）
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
    private static let companionStateKey = "micro_gentle_companion_state_v4"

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
        get { defaults.object(forKey: Self.enabledKey) as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: Self.enabledKey)
            var st = loadCompanionState()
            st.enabled = newValue
            saveCompanionState(st)
        }
    }

    var annoyanceLevel: Int {
        let raw = defaults.integer(forKey: Self.annoyanceLevelKey)
        return min(maxAnnoyanceLevel, max(0, raw))
    }

    var currentDynamicThreshold: Int {
        baseScoreThreshold + annoyanceLevel * 8
    }

    func loadCompanionState() -> CompanionEngineState {
        if let data = defaults.data(forKey: Self.companionStateKey),
           var decoded = try? JSONDecoder().decode(CompanionEngineState.self, from: data) {
            decoded.enabled = isEnabled
            return decoded
        }
        var fresh = CompanionEngineState()
        fresh.enabled = isEnabled
        return fresh
    }

    func saveCompanionState(_ state: CompanionEngineState) {
        defaults.set(state.enabled, forKey: Self.enabledKey)
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: Self.companionStateKey)
        }
    }

    func resetAdaptiveState() {
        defaults.set(0, forKey: Self.annoyanceLevelKey)
        defaults.removeObject(forKey: Self.nextEligibleTimeKey)
        defaults.removeObject(forKey: Self.dailyPromptCountKey)
        defaults.removeObject(forKey: Self.dailyPromptDateKey)
        defaults.removeObject(forKey: Self.lastCategoryKey)
        defaults.removeObject(forKey: Self.recentOpenTimestampsKey)
        var st = loadCompanionState()
        st.quietLevel = 0
        st.dailyPromptDate = nil
        st.dailyPromptCount = 0
        st.dailyPromptedKinds = []
        st.nextEligibleAtMs = 0
        st.lastKind = nil
        st.recentHesitationTimestamps = []
        saveCompanionState(st)
    }

    func recordHesitation(nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        var st = loadCompanionState()
        st.recentHesitationTimestamps = st.recentHesitationTimestamps.filter {
            nowMs - $0 >= 0 && nowMs - $0 <= GentleCompanionEngine.hesitationWindowMs
        }
        st.recentHesitationTimestamps.append(nowMs)
        saveCompanionState(st)
    }

    func clearHesitationOnProgress() {
        var st = loadCompanionState()
        guard !st.recentHesitationTimestamps.isEmpty else { return }
        st.recentHesitationTimestamps = []
        saveCompanionState(st)
    }

    func evaluateCompanionAuto(snapshot: CompanionBehaviorSnapshot) -> CompanionAssessment {
        let state = loadCompanionState()
        let result = GentleCompanionEngine.evaluateAndTrigger(snapshot: snapshot, state: state)
        saveCompanionState(result.nextState)
        return result.assessment
    }

    func evaluateCompanionManual(snapshot: CompanionBehaviorSnapshot) -> CompanionAssessment {
        GentleCompanionEngine.assessCompanionNeed(snapshot: snapshot, state: loadCompanionState(), ignoreGuards: true)
    }

    func recordCompanionFeedback(outcome: CompanionDismissOutcome, dwellMs: Int64, nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        let next = GentleCompanionEngine.applyFeedback(state: loadCompanionState(), outcome: outcome, dwellMs: dwellMs, nowMs: nowMs)
        saveCompanionState(next)
    }

    /// 既有前台压力评估方法（100% 兼容 RelaxationGuardTests）
    func evaluateOnForeground(context: RelaxationBehaviorContext, now: Date = Date()) -> StressSignalReason? {
        guard isEnabled else { return nil }

        let todayStr = Self.dayFormatter.string(from: now)
        let nowTs = now.timeIntervalSince1970
        let lastActiveStr = defaults.string(forKey: Self.lastActiveDateKey)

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

        if defaults.string(forKey: Self.dailyPromptDateKey) != todayStr {
            defaults.set(todayStr, forKey: Self.dailyPromptDateKey)
            defaults.set(0, forKey: Self.dailyPromptCountKey)
        }
        let todayPromptCount = defaults.integer(forKey: Self.dailyPromptCountKey)
        guard todayPromptCount < maxPromptsPerDay else { return nil }

        let nextEligibleTs = defaults.double(forKey: Self.nextEligibleTimeKey)
        guard nowTs >= nextEligibleTs else { return nil }

        let lastPromptTs = defaults.double(forKey: Self.lastPromptTimeKey)
        if lastPromptTs > 0 && (nowTs - lastPromptTs) >= naturalDecaySeconds && annoyanceLevel > 0 {
            defaults.set(annoyanceLevel - 1, forKey: Self.annoyanceLevelKey)
        }

        var primaryContributors: [(reason: StressSignalReason, score: Int)] = []

        if context.hasHistory, let prevStr = lastActiveStr, prevStr != todayStr,
           let prevDate = Self.dayFormatter.date(from: prevStr),
           let todayDate = Self.dayFormatter.date(from: todayStr) {
            let days = Calendar.current.dateComponents([.day], from: prevDate, to: todayDate).day ?? 0
            if days >= 3 {
                primaryContributors.append((.returningAfterGap(days: days), 72))
            }
        }

        let openCount = recentOpens.count
        let reopenScore = openCount >= 5 ? 78 : (openCount == 4 ? 58 : (openCount == 3 ? 32 : 0))
        if reopenScore > 0 {
            primaryContributors.append((.frequentReopen, reopenScore))
        }

        let hour = Calendar.current.component(.hour, from: now)
        let eveningScore = (hour >= 23 || hour < 5) ? 50 : (hour == 22 ? 28 : 0)
        if eveningScore > 0 {
            primaryContributors.append((.lateEvening, eveningScore))
        }

        let intensityScore = context.todayShineCount >= 13 ? 74 : (context.todayShineCount >= 10 ? 56 : (context.todayShineCount >= 8 ? 36 : 0))
        if intensityScore > 0 {
            primaryContributors.append((.highIntensityStreak(count: context.todayShineCount), intensityScore))
        }

        var amplifierRaw = 0
        if context.ongoingTopPlanCount >= 8 { amplifierRaw += 20 }
        if context.stalePlanCount >= 3 { amplifierRaw += 22 }
        if hour >= 16 && context.totalActiveHabitCount >= 4 {
            let remaining = max(0, context.totalActiveHabitCount - context.completedHabitCountToday)
            let rate = Double(context.completedHabitCountToday) / Double(context.totalActiveHabitCount)
            if remaining >= 4 && rate < 0.30 { amplifierRaw += 20 }
        }
        let amplifierScore = min(42, amplifierRaw)
        let primaryScore = primaryContributors.reduce(0) { $0 + $1.score }
        let totalScore = min(100, primaryScore + amplifierScore)

        guard !primaryContributors.isEmpty, totalScore >= currentDynamicThreshold else { return nil }

        let lastCategory = defaults.string(forKey: Self.lastCategoryKey)
        let sorted = primaryContributors.sorted { $0.score > $1.score }
        let chosen = sorted.first(where: { $0.reason.categoryKey != lastCategory })?.reason ?? sorted[0].reason

        defaults.set(todayPromptCount + 1, forKey: Self.dailyPromptCountKey)
        defaults.set(chosen.categoryKey, forKey: Self.lastCategoryKey)
        defaults.set(nowTs, forKey: Self.lastPromptTimeKey)
        defaults.set(nowTs + baseCooldownSeconds, forKey: Self.nextEligibleTimeKey)
        return chosen
    }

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
