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
            return "察觉你刚刚反复打开看了几次，如果现在不太想动，就允许自己先不完成任何任务。挑一件下面 10 秒的小事，先让身体松下来。"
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
    var todayDeskCount: Int = 0
    var yesterdayCarryoverCount: Int = 0
    var greenhouseCount: Int = 0
    var recent7dCreatedPlansCount: Int = 0
    var recent7dCompletedPlansCount: Int = 0
    var smartMood: SmartNowMood? = nil
    var adaptiveLateNightStartMinute: Int? = nil
    var hesitationCalibrationWeight: Double = 1.0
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

    /// 严格基于今日小木盘愿望评估最需要「再拆小一步」的目标愿望（严格隔离灵感温室与明日预约）；无真实候选如实返回 nil（绝不兜底）
    static func findBestPlanToShrink(
        plans: [PlanItem],
        directSubsByParentId: [String: [PlanItem]],
        nowMs: Int64
    ) -> CompanionTargetPlan? {
        let todayKey = formatLocalDayKey(nowMs)
        let activeTop = plans.filter {
            $0.parentId == nil && $0.status == .ongoing && !$0.skipStaleHint && $0.deskDateKey == todayKey
        }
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

    private enum TaskDomainKind {
        case writingReport
        case tidyingHome
        case studyReading
        case fitnessHealth
        case outreachReply
        case codingWork
        case restSleep
        case errandAdmin
        case general
    }

    private static func textContainsAny(_ text: String, _ keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }

    private static func classifyTaskDomain(_ text: String) -> TaskDomainKind {
        let lower = text.lowercased()
        if textContainsAny(lower, ["写", "文档", "报告", "周报", "总结", "ppt", "邮件", "方案", "文章", "笔记"]) {
            return .writingReport
        }
        if textContainsAny(lower, ["收拾", "整理", "打扫", "洗", "刷", "收纳", "桌面", "衣服", "快递", "垃圾", "厨房", "房间"]) {
            return .tidyingHome
        }
        if textContainsAny(lower, ["学", "读", "背", "单词", "英语", "看书", "书", "课", "练习", "刷题", "复习"]) {
            return .studyReading
        }
        if textContainsAny(lower, ["跑", "走", "运动", "健身", "拉伸", "喝水", "睡觉", "散步", "瑜伽", "俯卧撑", "呼吸"]) {
            return .fitnessHealth
        }
        if textContainsAny(lower, ["联系", "回复", "问", "发微信", "打电话", "沟通", "确认", "约", "发给"]) {
            return .outreachReply
        }
        if textContainsAny(lower, ["修", "改", "写代码", "bug", "部署", "测试", "编译", "开发", "界面", "设计", "需求"]) {
            return .codingWork
        }
        if textContainsAny(lower, ["睡", "休息", "放松", "断网", "早点", "发呆", "躺"]) {
            return .restSleep
        }
        if textContainsAny(lower, ["挂号", "看病", "缴费", "办理", "取", "买", "报销", "预约"]) {
            return .errandAdmin
        }
        return .general
    }

    /// 基于真实习惯名生成场景适配的 30 秒极简起步微步；空白输入如实返回空字符串（严格零兜底）
    static func generateHabitTinyStarter(habitName: String) -> String {
        let clean = habitName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "" }
        switch classifyTaskDomain(clean) {
        case .writingReport: return "打开文档，先打下「\(clean)」的 1 句开头"
        case .tidyingHome: return "只站起来处理「\(clean)」眼前的第 1 小块"
        case .studyReading: return "翻开「\(clean)」并只看前 3 行，看完就算数"
        case .fitnessHealth: return "原地深呼吸 2 次，只做「\(clean)」的起手 30 秒"
        case .outreachReply: return "打开对话窗，先把想说的打成 1 句草稿"
        case .codingWork: return "只定位到「\(clean)」需要打开的那个文件或页面"
        case .restSleep: return "把手机放远半臂，先闭眼休息 30 秒"
        case .errandAdmin: return "先搜出「\(clean)」的入口页面看一眼，不急着马上办完"
        case .general: return "只做「\(clean)」最轻松的开头 30 秒，停下也完全算数"
        }
    }

    /// 本地场景化 3 档无压力拆小步（根据真实动词场景生成具体起手步骤；空白输入如实返回空数组）
    static func generateMicroBreakdownSteps(planName: String, level: MicroBreakdownLevel) -> [String] {
        let clean = planName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }
        let short = truncate(clean, maxLen: 14)
        let domain = classifyTaskDomain(clean)

        switch (domain, level) {
        case (.writingReport, .zeroPressure):
            return [
                "新建或打开空白页面，只写出「\(short)」的标题",
                "随便敲 3 个关键词大纲，不需要语句通顺",
                "把资料链接贴到文档底部就可以先歇一会"
            ]
        case (.writingReport, .thirtySecond):
            return [
                "打开对应文档并定 30 秒计时，先写最不用思考的第一句",
                "只列 2 个小点把轮廓搭出来，好不好看后面再改",
                "顺手点一次保存，已经完成最难的空白页起步"
            ]
        case (.writingReport, .twoMinute):
            return [
                "关闭多余标签页，只留下「\(short)」要用的一页",
                "花 2 分钟一口气写完第一小段草稿（允许写得很粗糙）",
                "读一遍刚才写下的内容，为自己点亮进度"
            ]

        case (.tidyingHome, .zeroPressure):
            return [
                "先站起来走近「\(short)」的地方看一眼就好",
                "只拿起手边最顺手的一样东西归位或扔掉",
                "做完这 1 件就可以拍拍手休息"
            ]
        case (.tidyingHome, .thirtySecond):
            return [
                "挑出「\(short)」里只需要 30 秒能清理完的掌心大小区域",
                "把散落的 3 件小物件先放进同一个托盘或袋子里",
                "停下来看看清出来的小角落，感受一点呼吸空间"
            ]
        case (.tidyingHome, .twoMinute):
            return [
                "定 2 分钟轻量计时，专注处理「\(short)」里最显眼的一处",
                "不用追求一尘不染，只要腾出顺眼的一块空地就算完成",
                "擦手喝口温水，好好肯定刚才动起来的自己"
            ]

        case (.studyReading, .zeroPressure):
            return [
                "把要看的内容翻到当前那一页并放在手边",
                "只读 1 小段或看 1 个例题，读不懂也没关系",
                "做个小折角或书签记号，今天就够棒了"
            ]
        case (.studyReading, .thirtySecond):
            return [
                "打开「\(short)」材料，只花 30 秒快速扫一遍小标题",
                "划出自己今天唯一想搞懂的 1 句话或 1 个词",
                "合上书闭眼复述 5 秒，算作完整走了一小步"
            ]
        case (.studyReading, .twoMinute):
            return [
                "把手机扣在旁边，给「\(short)」留出安静的 2 分钟",
                "专注推进眼前 1 小节或 3 道题，不在意进度条长短",
                "写下一句今天看懂的小收获，然后起身放松肩颈"
            ]

        case (.fitnessHealth, .zeroPressure):
            return [
                "先原地转两下脖子、喝两口温水",
                "换上轻松姿势或看一眼准备动作，不想多动就随时停",
                "承认今天愿意照顾身体的念头本身就很珍贵"
            ]
        case (.fitnessHealth, .thirtySecond):
            return [
                "先做「\(short)」的热身或最舒服的前 30 秒",
                "微微感受到一点暖意或舒展感就可以停下",
                "记住这会儿身体的放松感，完全不强制加量"
            ]
        case (.fitnessHealth, .twoMinute):
            return [
                "放下手里事，给自己 2 分钟温柔动一动「\(short)」",
                "节奏保持在还能轻松说话的呼吸幅度",
                "完成后慢呼一口气，立刻为这次照顾自己盖枚章"
            ]

        case (.outreachReply, .zeroPressure):
            return [
                "打开要联系人的对话框或页面，不用急着发送",
                "在备忘或输入框随便敲出想问的 1 句大白话",
                "哪怕先存成草稿，也已经卸下一半心事"
            ]
        case (.outreachReply, .thirtySecond):
            return [
                "告诉自己“只需要发 1 句说清件事就行，不追求完美措辞”",
                "打好简短的一两句并检查核心时间或问题点",
                "深吸一口气按下发送，剩下的交由时间去流转"
            ]
        case (.outreachReply, .twoMinute):
            return [
                "用 2 分钟整理出对方最需要知道的 1–2 个要点",
                "直接发出这封简短消息，不用反复琢磨语气词",
                "发完把窗口关掉，奖励自己脱离等待焦虑"
            ]

        case (.codingWork, .zeroPressure):
            return [
                "只打开「\(short)」对应的项目工程或文档看一眼结构",
                "写下一条TODO注释说明下一步要看哪一行",
                "做完这个标记就允许自己先喝口水休息"
            ]
        case (.codingWork, .thirtySecond):
            return [
                "把「\(short)」拆成眼下只需改 1 个小函数或 1 个样式的点",
                "先跑起相关最小检查，先看到当前状态",
                "改完这一处极小节点就及时留念"
            ]
        case (.codingWork, .twoMinute):
            return [
                "选出「\(short)」里耦合最低的 1 处小问题集中处理 2 分钟",
                "不求一次全部重构完，只让这一小块比刚才更清晰",
                "写下简短进展记录，给自己一点正反馈"
            ]

        case (.errandAdmin, .zeroPressure):
            return [
                "搜一下或打开「\(short)」的办事入口确认需要什么材料",
                "把证件或截图提前收到手边一个小文件夹",
                "只要搞清楚第一步入口，最难的部分已经过去了"
            ]
        case (.errandAdmin, .thirtySecond):
            return [
                "打开「\(short)」页面先填好最基础的 2 项信息",
                "卡在复杂项时先截图留存，不必当场一次搞定",
                "完成准备动作立刻停下来夸夸有耐心的自己"
            ]
        case (.errandAdmin, .twoMinute):
            return [
                "核对完「\(short)」需要的关键条件，花 2 分钟递交或预约",
                "把回执号或时间挂进微步锚点，免得脑子一直惦记",
                "长舒一口气，这种琐事也能稳稳落袋啦"
            ]

        case (.restSleep, .zeroPressure), (.restSleep, .thirtySecond), (.restSleep, .twoMinute):
            return [
                "允许自己今天到此为止，先调暗一点屏幕或放低音量",
                "平缓呼气 3 次，把刚才没做完的事温柔交给明天",
                "像照顾疲惫的小朋友那样对自己说一句“今天已经够好了”"
            ]

        case (.general, .zeroPressure):
            return [
                "先只看一眼「\(short)」要用到的页面或物品，允许不立刻做完",
                "把开头 1 件工具或资料放到手边，放下就可以停",
                "随便写 1 个只有你自己看得懂的起手关键词"
            ]
        case (.general, .thirtySecond):
            return [
                "打开「\(short)」的入口，只做最开头 30 秒",
                "时间一到无论做多少都停下来夸夸自己",
                "先记下已经迈出的这一小步，剩下的晚点再说"
            ]
        case (.general, .twoMinute):
            return [
                "为「\(short)」留出不受打扰的 2 分钟小窗口",
                "只推进其中看起来最容易的那一小块",
                "做完先深呼吸停两秒，把这步算进今天的发光"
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
        let todayKey = formatLocalDayKey(snapshot.nowMs)

        // 严格池隔离：仅看「今日小木盘」与「今日到期核心习惯」，彻底剥离灵感温室长期愿望与明日预约
        let activePlans = snapshot.plans.filter {
            $0.parentId == nil && $0.status == .ongoing && !$0.skipStaleHint && $0.deskDateKey == todayKey
        }
        let activePlanCount = activePlans.count
        let majorFocusOnDeskCount = activePlans.filter { $0.isMainContradiction }.count

        let hasExplicitDualPool = snapshot.todayDeskCount > 0 || snapshot.yesterdayCarryoverCount > 0 || snapshot.greenhouseCount > 0
        let todayDeskCount = hasExplicitDualPool
            ? snapshot.todayDeskCount
            : activePlanCount
        let yesterdayCarryoverCount = hasExplicitDualPool
            ? snapshot.yesterdayCarryoverCount
            : snapshot.plans.filter {
                $0.parentId == nil && $0.status == .ongoing && ($0.deskDateKey ?? todayKey) < todayKey
            }.count

        let stalePlans = activePlans.filter { isPlanStale($0, nowMs: snapshot.nowMs) }
        let unbrokenNonEasy = activePlans.filter { (snapshot.directSubsByParentId[$0.id] ?? []).isEmpty && !$0.isEasyToHandle }
        let unbrokenLong = activePlans.filter {
            (snapshot.directSubsByParentId[$0.id] ?? []).isEmpty && $0.name.trimmingCharacters(in: .whitespacesAndNewlines).count >= 8
        }
        let staleOrUnbrokenSet = Set(stalePlans.map(\.id) + unbrokenNonEasy.map(\.id) + unbrokenLong.map(\.id))
        let staleOrUnbrokenCount = staleOrUnbrokenSet.count

        let activeHabits = snapshot.habits.filter { $0.status == .active }
        let availableCoreHabitsToday = activeHabits.filter { $0.isCoreHabit && $0.dailyState(on: nowDate) == .availableToday }
        let uncheckedHabitsCount = availableCoreHabitsToday.count
        let missingStarterCount = availableCoreHabitsToday.filter {
            ($0.starterStep ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }.count

        let targetPlan = findBestPlanToShrink(
            plans: snapshot.plans,
            directSubsByParentId: snapshot.directSubsByParentId,
            nowMs: snapshot.nowMs
        )
        let celebrateTitle = pickRealSmallWinTitle(snapshot: snapshot)

        var signals: [CompanionSignalDetail] = []

        // 1. 双池真实过载与跨日堆积检测（严格隔离灵感温室长期愿望）
        var overloadScore = 0
        var overloadReasons: [String] = []
        if todayDeskCount > snapshot.energyLevel.deskCapacity {
            overloadScore += 44
            overloadReasons.append("今日小木盘已摆了 \(todayDeskCount) 件（超出\(snapshot.energyLevel.shortLabel)节奏 \(snapshot.energyLevel.deskCapacity) 槽位）")
        }
        if yesterdayCarryoverCount >= 3 {
            overloadScore += 38
            overloadReasons.append("昨日余温还有 \(yesterdayCarryoverCount) 件留在桌上")
        } else if yesterdayCarryoverCount >= 1 {
            overloadScore += 18
            overloadReasons.append("昨日余温留了 \(yesterdayCarryoverCount) 件待选")
        }
        if majorFocusOnDeskCount >= 2 {
            overloadScore += 22
            overloadReasons.append("\(majorFocusOnDeskCount) 项主要矛盾同时压在桌上")
        }
        if overloadScore > 0 {
            signals.append(CompanionSignalDetail(
                kind: .overloadAnxiety,
                label: "小木盘轻盈守护",
                score: min(86, overloadScore),
                summary: overloadReasons.first ?? "今日小木盘略满，可把不急的放回愿望池"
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
            else if snapshot.todayShineCount == 0 && (activePlanCount > 0 || !availableCoreHabitsToday.isEmpty) && snapshot.currentMinutes >= 13 * 60 {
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

        // 4. 短时反复切屏/徘徊犹豫（同步主感知校准权重）
        let recentHesitations = pruneHesitations(state.recentHesitationTimestamps, nowMs: snapshot.nowMs)
        let hCount = recentHesitations.count
        let rawHesitationScore: Int = hCount >= 5 ? 76 : (hCount == 4 ? 60 : (hCount == 3 ? 36 : 0))
        let hesitationScore = Int(round(Double(rawHesitationScore) * max(0.35, snapshot.hesitationCalibrationWeight)))
        if hesitationScore >= 24 {
            signals.append(CompanionSignalDetail(
                kind: .hesitationLoop,
                label: "反复徘徊犹豫",
                score: hesitationScore,
                summary: "近 10 分钟内来回折返了 \(hCount) 次"
            ))
        }

        // 5. 晚间未完成卸压（尊重个人自适应晚间起算点，无基线默认 21:30 - 04:59）
        let adaptiveEveningStart = snapshot.adaptiveLateNightStartMinute.map { max(21 * 60 + 30, $0 - 60) } ?? (21 * 60 + 30)
        let isLateEvening: Bool = {
            if adaptiveEveningStart >= 24 * 60 {
                let postMidnight = adaptiveEveningStart - 24 * 60
                return snapshot.currentMinutes < 5 * 60 && snapshot.currentMinutes >= postMidnight
            }
            return snapshot.currentMinutes >= adaptiveEveningStart || snapshot.currentMinutes < 5 * 60
        }()
        if isLateEvening && (activePlanCount > 0 || uncheckedHabitsCount > 0) {
            let deepNightStart = min(25 * 60, adaptiveEveningStart + 60)
            let isDeepNight: Bool = {
                if deepNightStart >= 24 * 60 {
                    return snapshot.currentMinutes < 5 * 60 && snapshot.currentMinutes >= (deepNightStart - 24 * 60)
                }
                return snapshot.currentMinutes >= deepNightStart || snapshot.currentMinutes < 5 * 60
            }()
            let eveningScore = isDeepNight ? 58 : 42
            signals.append(CompanionSignalDetail(
                kind: .lateEveningUnload,
                label: "晚间卸压守护",
                score: eveningScore,
                summary: "夜色已深且今日仍有待办，提醒安心留给明天"
            ))
        }

        // 6. 正负解耦：今日已完成次数只代表正向心流进展，严禁计入负面压力分！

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

        // 8. 自我关怀三步安抚（低电量徘徊 / 反复取消或犹豫 / 深夜未动手；若主评估已被手动“还好”覆盖为平稳且非低电量则不逆向触发）
        var compassionScore = 0
        if snapshot.energyLevel == .low && snapshot.todayShineCount == 0 {
            compassionScore += 62
        }
        if hCount >= 4 && snapshot.hesitationCalibrationWeight >= 0.7 {
            compassionScore += 62
        } else if hCount >= 3 && snapshot.todayShineCount == 0 && snapshot.hesitationCalibrationWeight >= 0.7 {
            compassionScore += 32
        }
        if isLateEvening && snapshot.todayShineCount == 0 && (activePlanCount > 0 || snapshot.energyLevel == .low) {
            compassionScore += 28
        }
        if snapshot.smartMood == .sad {
            compassionScore = max(compassionScore, 68)
        } else if snapshot.smartMood == .tense && snapshot.energyLevel != .low {
            compassionScore = max(compassionScore, 62)
        }
        if compassionScore >= 60 {
            let compassionSummary: String = {
                if snapshot.smartMood == .sad {
                    return "心里像阵雨路过，先给自己 60 秒温柔抱抱"
                }
                return snapshot.energyLevel == .low
                    ? "今天电量偏低，先给自己 60 秒温柔抱抱"
                    : "察觉到一点疲惫与反复犹豫，先停下来安抚内在小孩"
            }()
            signals.append(CompanionSignalDetail(
                kind: .selfCompassionBreak,
                label: "自我关怀三步安抚",
                score: min(86, compassionScore),
                summary: compassionSummary
            ))
        }

        let sortedSignals = signals.sorted { $0.score > $1.score }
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

        // 保证主选标签与展示列表首项严格对齐，消除错位
        let resolvedPrimary = chosenSignal ?? sortedSignals.first
        var alignedSignals = sortedSignals
        if let primary = resolvedPrimary,
           let idx = alignedSignals.firstIndex(where: { $0.kind == primary.kind }),
           idx != 0 {
            let moved = alignedSignals.remove(at: idx)
            alignedSignals.insert(moved, at: 0)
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
            primarySignal: resolvedPrimary,
            signals: alignedSignals,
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
            let planHint = targetPlan.map { "只留「\(truncate($0.name))」在今日小木盘，其余先放回温室" }
                ?? "只留眼前最顺手的一两件在今日小木盘，其余安心养在温室"
            return CompanionGuidance(
                id: id, kind: kind, badge: "不必全做完",
                headline: "小木盘不用摆太满，挑最轻的先动",
                subline: "把不急的放回灵感温室，同样很棒",
                message: "把太多心愿同时摆上今日小木盘容易喘不过气。根据今天状态留 \(snapshot.energyLevel.deskCapacity) 件在桌上就好，其余安心养在温室或去轻装整理台放手。",
                suggestions: [planHint, "主动放下一件不合时宜的旧愿望，也值得给自己盖枚庆祝章"],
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
                    winLabel.map { "现在就为「\($0)」盖一枚小小的肯定印记" } ?? "现在就为还在路上的自己盖一枚肯定印记",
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
                    "站起来伸个懒腰，喝半杯温水感受这会儿的轻快",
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
            let isSad = (snapshot.smartMood == .sad)
            return CompanionGuidance(
                id: id, kind: kind, badge: "温柔抱抱",
                headline: isSad ? "心里像下起阵雨，先别急着扛" : "现在有点累或卡住，先别责怪自己",
                subline: "花 60 秒做一次三步自我关怀安抚",
                message: isSad
                    ? "难过的时候什么都不用强撑。我们先停下来，像陪一位淋了雨的老朋友一样，安静抱抱自己、等这阵雨慢慢飘走。"
                    : "状态低落或反复徘徊时，最容易悄悄批评自己不够好。我们先停下来，像安慰最好的朋友和心里的小孩一样，陪自己缓一口气。",
                suggestions: [
                    "进入 60 秒三步自我关怀安抚卡，先看见并接纳现在的感受",
                    "哪怕今天只照顾好自己，也完全值得为自己盖一枚印章"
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

    func setQuietLevel(_ level: Int) {
        let clamped = GentleCompanionEngine.clampQuietLevel(level)
        defaults.set(clamped, forKey: Self.annoyanceLevelKey)
        var st = loadCompanionState()
        st.quietLevel = clamped
        saveCompanionState(st)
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

        // 正负解耦：严禁将今日完成次数（todayShineCount）计入负面压力分

        var amplifierRaw = 0
        if context.ongoingTopPlanCount >= 8 { amplifierRaw += 20 }
        if context.stalePlanCount >= 3 { amplifierRaw += 22 }
        // 废除全量习惯完成率 < 30% 的下午四点焦虑放大器，避免对非每日/留白习惯产生催促压力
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
