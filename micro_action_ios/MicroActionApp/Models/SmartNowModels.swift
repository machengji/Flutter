import Foundation

// MARK: - Build 15：此刻 · 智能融合（纯本地行为节奏观测，绝不上传、不做医学诊断）

/// 仅记录「使用节奏」的轻量操作信号，不保存任何聊天、输入内容或健康数据
enum SmartNowSignalKind: String, Codable, Equatable, Sendable {
    case appOpened
    case quickSwitch
    case cancelledAction
    case browsingWithoutAction
    case actionCompleted
    case manualTense
    case manualCalm
    case manualTired
    case energyTurnedOff
    case autoLowEnergy
}

struct SmartNowSignal: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var kind: SmartNowSignalKind
    var timestampMs: Int64
    var note: String?

    init(
        id: String = UUID().uuidString,
        kind: SmartNowSignalKind,
        timestampMs: Int64,
        note: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.timestampMs = timestampMs
        self.note = note
    }
}

/// 用户可在「此刻」面板里一键纠正状态，随时覆盖系统的节奏推测
enum SmartEmotionCheckIn: String, CaseIterable, Identifiable, Sendable {
    case calm
    case tense
    case anxious
    case tired

    var id: String { rawValue }

    var title: String {
        switch self {
        case .calm: return "还好"
        case .tense: return "有点紧绷"
        case .anxious: return "有些焦虑"
        case .tired: return "有点累"
        }
    }

    var shortTitle: String {
        switch self {
        case .calm: return "平静"
        case .tense: return "紧绷"
        case .anxious: return "焦虑"
        case .tired: return "累了"
        }
    }

    var symbolName: String {
        switch self {
        case .calm: return "leaf.fill"
        case .tense: return "wind"
        case .anxious: return "heart.circle.fill"
        case .tired: return "moon.fill"
        }
    }

    /// 归类为紧绷/焦虑类信号（用于影响紧张度判断）
    var isUneasy: Bool {
        self == .tense || self == .anxious
    }
}

enum SmartNowMood: String, Equatable, Sendable {
    case calm
    case tense
    case tired
    case overloaded

    var title: String {
        switch self {
        case .calm: return "此刻平稳"
        case .tense: return "有点紧绷，先缓一缓"
        case .tired: return "有点累，先只留一件"
        case .overloaded: return "事情较多，先只看一件"
        }
    }

    var shortLabel: String {
        switch self {
        case .calm: return "平稳"
        case .tense: return "紧绷"
        case .tired: return "低电量"
        case .overloaded: return "有点多"
        }
    }

    var symbolName: String {
        switch self {
        case .calm: return "leaf.fill"
        case .tense: return "wind"
        case .tired: return "moon.fill"
        case .overloaded: return "tray.full.fill"
        }
    }
}

struct SmartNowAssessment: Equatable, Sendable {
    var mood: SmartNowMood
    var headline: String
    var subline: String
    var reasons: [String]
    var tensionScore: Int
    var fatigueScore: Int
    var momentumScore: Int = 0
    var suggestAutoLowEnergy: Bool
    var openCount: Int
    var switchCount: Int
    var cancelCount: Int
    var hasRecentManualCalm: Bool
    var personalDailyBaseline: Double? = nil
    var calmOverrideUntilMs: Int64? = nil

    static let balanced = SmartNowAssessment(
        mood: .calm,
        headline: "此刻平稳",
        subline: "挑一件顺手小事，或歇一会儿。",
        reasons: [],
        tensionScore: 0,
        fatigueScore: 0,
        momentumScore: 0,
        suggestAutoLowEnergy: false,
        openCount: 0,
        switchCount: 0,
        cancelCount: 0,
        hasRecentManualCalm: false,
        personalDailyBaseline: nil,
        calmOverrideUntilMs: nil
    )
}

struct SmartNowInput: Equatable, Sendable {
    var signals: [SmartNowSignal]
    var nowMs: Int64
    var currentEnergy: DailyEnergyLevel
    var unfinishedTopCount: Int
    var staleCount: Int
    var completedTodayCount: Int
    var hour: Int
    var coreHabitDueCount: Int
    var personalDailyBaseline: Double?
    var calmOverrideUntilMs: Int64?

    init(
        signals: [SmartNowSignal],
        nowMs: Int64,
        currentEnergy: DailyEnergyLevel = .light,
        unfinishedTopCount: Int = 0,
        staleCount: Int = 0,
        completedTodayCount: Int = 0,
        hour: Int = 12,
        coreHabitDueCount: Int = 0,
        personalDailyBaseline: Double? = nil,
        calmOverrideUntilMs: Int64? = nil
    ) {
        self.signals = signals
        self.nowMs = nowMs
        self.currentEnergy = currentEnergy
        self.unfinishedTopCount = unfinishedTopCount
        self.staleCount = staleCount
        self.completedTodayCount = completedTodayCount
        self.hour = hour
        self.coreHabitDueCount = coreHabitDueCount
        self.personalDailyBaseline = personalDailyBaseline
        self.calmOverrideUntilMs = calmOverrideUntilMs
    }
}

/// 下一次可以立刻做的唯一一件小事（只从真实习惯/真实今日愿望中挑选，零兜底虚构）
enum SmartNextActionKind: String, Equatable, Sendable {
    case habit
    case plan
    case breathe

    var actionLabel: String {
        switch self {
        case .habit: return "习惯"
        case .plan: return "今日愿望"
        case .breathe: return "缓一缓"
        }
    }
}

enum FusedNowChannel: String, CaseIterable, Identifiable, Sendable {
    case now = "此刻"
    case declutter = "整理"

    var id: String { rawValue }
}

enum FusedNowDeckFilter: String, CaseIterable, Identifiable, Sendable {
    case recommended = "此刻推荐"
    case plans = "今日愿望"
    case habits = "待做习惯"

    var id: String { rawValue }
}

struct SmartNextAction: Identifiable, Equatable, Sendable {
    let id: String
    let kind: SmartNextActionKind
    let targetId: String?
    let title: String
    let tinyStep: String?
    let contextLine: String
    let buttonTitle: String
    let reasonBadge: String?
    let relevanceScore: Int

    init(
        id: String,
        kind: SmartNextActionKind,
        targetId: String?,
        title: String,
        tinyStep: String?,
        contextLine: String,
        buttonTitle: String,
        reasonBadge: String? = nil,
        relevanceScore: Int = 0
    ) {
        self.id = id
        self.kind = kind
        self.targetId = targetId
        self.title = title
        self.tinyStep = tinyStep
        self.contextLine = contextLine
        self.buttonTitle = buttonTitle
        self.reasonBadge = reasonBadge
        self.relevanceScore = relevanceScore
    }
}

struct SmartNowNudge: Identifiable, Equatable, Sendable {
    let id: String
    let mood: SmartNowMood
    let title: String
    let message: String
    let actionTitle: String
}

enum SmartNowStore {
    static let signalsKey = "smart_now_signals_v1"
    static let seenKey = "smart_now_nudge_seen_v1"
    static let nudgeSeenKey = "smart_now_nudge_seen_v1"
    static let autoLowEnergyKey = "smart_now_auto_low_enabled_v1"
    static let nudgeEnabledKey = "smart_now_nudge_enabled_v1"
    static let autoLowEnergyDateKey = "smart_now_auto_low_date_v1"
    static let autoLowEnergyFlagKey = "smart_now_auto_low_flag_v1"
    static let manualLightDayKey = "smart_now_manual_light_day_v1"
    static let systemNudgeDateKey = "smart_now_system_nudge_date_v1"
    static let calmOverrideUntilMsKey = "smart_now_calm_override_until_ms_v1"
    static let deferredIdsKey = "smart_now_deferred_ids_v1"
    static let deferredDayKey = "smart_now_deferred_day_v1"

    static let calmOverrideDurationMs: Int64 = 30 * 60 * 1000
    static let maxStoredSignals = 300
    static let maxSeenNudges = 100
    static let maxSignalAgeMs: Int64 = 7 * 24 * 60 * 60 * 1000

    static func loadSignals(from defaults: UserDefaults) -> [SmartNowSignal] {
        guard let data = defaults.data(forKey: signalsKey),
              let decoded = try? JSONDecoder().decode([SmartNowSignal].self, from: data) else {
            return []
        }
        let cutoff = Int64(Date().timeIntervalSince1970 * 1000) - maxSignalAgeMs
        return decoded.filter { $0.timestampMs >= cutoff }
    }

    static func saveSignals(_ signals: [SmartNowSignal], to defaults: UserDefaults) {
        let cutoff = Int64(Date().timeIntervalSince1970 * 1000) - maxSignalAgeMs
        let trimmed = Array(signals.filter { $0.timestampMs >= cutoff }.suffix(maxStoredSignals))
        if let data = try? JSONEncoder().encode(trimmed) {
            defaults.set(data, forKey: signalsKey)
        }
    }

    static func loadCalmOverrideUntilMs(from defaults: UserDefaults) -> Int64? {
        let raw = defaults.object(forKey: calmOverrideUntilMsKey) as? Int64
            ?? (defaults.object(forKey: calmOverrideUntilMsKey) as? NSNumber)?.int64Value
        guard let raw, raw > 0 else { return nil }
        return raw
    }

    static func saveCalmOverrideUntilMs(_ untilMs: Int64?, to defaults: UserDefaults) {
        if let untilMs, untilMs > 0 {
            defaults.set(untilMs, forKey: calmOverrideUntilMsKey)
        } else {
            defaults.removeObject(forKey: calmOverrideUntilMsKey)
        }
    }
}

enum SmartNowEngine {
    static let tenseThreshold = 45
    static let autoLowEnergyThreshold = 50
    static let sevenDaysMs: Int64 = 7 * 24 * 60 * 60 * 1000
    static let quickSwitchHalfLifeMs: Double = 3 * 60 * 1000
    static let cancelHalfLifeMs: Double = 8 * 60 * 1000
    static let appOpenHalfLifeMs: Double = 10 * 60 * 1000
    static let completionReliefHalfLifeMs: Double = 20 * 60 * 1000
    static let calmOverrideMs: Int64 = 30 * 60 * 1000
    static let tenseManualWindowMs: Int64 = 25 * 60 * 1000
    static let tiredManualWindowMs: Int64 = 45 * 60 * 1000

    /// 基于本机近 7 天真实完成记录计算个人日均基线；无历史如实返回 nil（严格零兜底）
    static func compute7DayDailyBaseline(shineRecords: [ShineRecord], nowMs: Int64) -> Double? {
        let nowDate = Date(timeIntervalSince1970: TimeInterval(nowMs) / 1000.0)
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: nowDate)
        guard let sevenDaysAgo = cal.date(byAdding: .day, value: -7, to: todayStart) else { return nil }
        let startMs = Int64(sevenDaysAgo.timeIntervalSince1970 * 1000)
        let endMs = Int64(todayStart.timeIntervalSince1970 * 1000)
        let past7d = shineRecords.filter { $0.timestamp >= startMs && $0.timestamp < endMs }
        guard !past7d.isEmpty else { return nil }
        let weightedTotal = past7d.reduce(0) { $0 + $1.effectiveWeight }
        return Double(weightedTotal) / 7.0
    }

    private static func count(
        _ kind: SmartNowSignalKind,
        in signals: [SmartNowSignal],
        nowMs: Int64,
        windowMs: Int64
    ) -> Int {
        signals.reduce(0) { partial, signal in
            guard signal.kind == kind else { return partial }
            let delta = nowMs - signal.timestampMs
            return (delta >= 0 && delta <= windowMs) ? partial + 1 : partial
        }
    }

    private static func decayedWeight(
        _ kind: SmartNowSignalKind,
        in signals: [SmartNowSignal],
        nowMs: Int64,
        halfLifeMs: Double,
        maxAgeMs: Int64
    ) -> Double {
        signals.reduce(0.0) { partial, signal in
            guard signal.kind == kind else { return partial }
            let delta = nowMs - signal.timestampMs
            guard delta >= 0, delta <= maxAgeMs else { return partial }
            return partial + pow(0.5, Double(delta) / halfLifeMs)
        }
    }

    private static func latestActiveManualSignal(
        in signals: [SmartNowSignal],
        nowMs: Int64
    ) -> SmartNowSignal? {
        let activeManual = signals.enumerated().filter { _, signal in
            let delta = nowMs - signal.timestampMs
            guard delta >= 0 else { return false }
            switch signal.kind {
            case .manualCalm: return delta < calmOverrideMs
            case .manualTense: return delta <= tenseManualWindowMs
            case .manualTired: return delta <= tiredManualWindowMs
            default: return false
            }
        }
        return activeManual.max(by: { lhs, rhs in
            if lhs.element.timestampMs != rhs.element.timestampMs {
                return lhs.element.timestampMs < rhs.element.timestampMs
            }
            return lhs.offset < rhs.offset
        })?.element
    }

    static func assess(_ input: SmartNowInput) -> SmartNowAssessment {
        let now = input.nowMs
        let signals = input.signals.filter { $0.timestampMs <= now && now - $0.timestampMs <= sevenDaysMs }

        let openCount = count(.appOpened, in: signals, nowMs: now, windowMs: 30 * 60 * 1000)
        let quickSwitches = count(.quickSwitch, in: signals, nowMs: now, windowMs: 15 * 60 * 1000)
        let cancelCount = count(.cancelledAction, in: signals, nowMs: now, windowMs: 30 * 60 * 1000)
        let isLateNight = input.hour >= 23 || input.hour < 5

        // 正向心流通道（独立于压力通道，绝不计入负面压力分）
        let allCompletionWeight = decayedWeight(
            .actionCompleted,
            in: signals,
            nowMs: now,
            halfLifeMs: completionReliefHalfLifeMs,
            maxAgeMs: 4 * 60 * 60 * 1000
        )
        let momentumScore = min(100, Int(round(allCompletionWeight * 24.0)) + input.completedTodayCount * 12)

        // 用户自述 Last-Write-Wins：按最后一次手动自述的时间戳判定
        let latestManual = latestActiveManualSignal(in: signals, nowMs: now)
        let explicitCalmUntil: Int64? = {
            if let inputUntil = input.calmOverrideUntilMs, inputUntil > now {
                if let latestManual, latestManual.kind != .manualCalm,
                   latestManual.timestampMs > (inputUntil - calmOverrideMs) {
                    return nil
                }
                return inputUntil
            }
            if let latestManual, latestManual.kind == .manualCalm {
                return latestManual.timestampMs + calmOverrideMs
            }
            return nil
        }()
        let hasCalmOverride = explicitCalmUntil != nil

        if hasCalmOverride {
            return SmartNowAssessment(
                mood: .calm,
                headline: "此刻平稳",
                subline: "挑一件顺手小事，或歇一会儿。",
                reasons: ["你刚刚说此刻还好，已按你的感受保持平稳"],
                tensionScore: 0,
                fatigueScore: 0,
                momentumScore: momentumScore,
                suggestAutoLowEnergy: false,
                openCount: openCount,
                switchCount: quickSwitches,
                cancelCount: cancelCount,
                hasRecentManualCalm: true,
                personalDailyBaseline: input.personalDailyBaseline,
                calmOverrideUntilMs: explicitCalmUntil
            )
        }

        // 仅消费最近一次完成之后（或无手动紧绷覆盖时）的负荷信号，完成动作注入 20 分钟半衰期正向减压
        let switchWeight = decayedWeight(
            .quickSwitch,
            in: signals,
            nowMs: now,
            halfLifeMs: quickSwitchHalfLifeMs,
            maxAgeMs: 30 * 60 * 1000
        )
        let cancelWeight = decayedWeight(
            .cancelledAction,
            in: signals,
            nowMs: now,
            halfLifeMs: cancelHalfLifeMs,
            maxAgeMs: 60 * 60 * 1000
        )
        let openWeight = decayedWeight(
            .appOpened,
            in: signals,
            nowMs: now,
            halfLifeMs: appOpenHalfLifeMs,
            maxAgeMs: 60 * 60 * 1000
        )

        let manualTenseActive = (latestManual?.kind == .manualTense)
        let manualTiredActive = (latestManual?.kind == .manualTired)
        let effectiveReliefSignals: [SmartNowSignal]
        if let manual = latestManual, (manual.kind == .manualTense || manual.kind == .manualTired) {
            effectiveReliefSignals = signals.filter { $0.kind == .actionCompleted && $0.timestampMs > manual.timestampMs }
        } else {
            effectiveReliefSignals = signals
        }
        let reliefWeight = decayedWeight(
            .actionCompleted,
            in: effectiveReliefSignals,
            nowMs: now,
            halfLifeMs: completionReliefHalfLifeMs,
            maxAgeMs: 4 * 60 * 60 * 1000
        )
        let reliefPenaltyCut = reliefWeight * 22.0

        var rawTension = 0.0
        if switchWeight >= 0.6 { rawTension += min(44.0, switchWeight * 15.0) }
        if openWeight >= 1.5 { rawTension += min(24.0, (openWeight - 1.0) * 10.0) }
        if cancelWeight >= 0.5 { rawTension += min(34.0, cancelWeight * 16.0) }
        if manualTenseActive {
            rawTension = max(rawTension, 60.0)
        }
        let tension = min(100, max(0, Int(round(rawTension - reliefPenaltyCut))))

        var rawFatigue = 0.0
        var fatigueReasons: [String] = []
        if manualTiredActive {
            rawFatigue += 65.0
            fatigueReasons.append("你刚刚标记了自己有点累")
        }
        if isLateNight {
            rawFatigue += 50.0
            fatigueReasons.append("已经过了 23 点还在看清单")
        }
        if switchWeight >= 4.0 {
            rawFatigue += 15.0
            fatigueReasons.append("短时间内来回折返了多次")
        }
        if cancelWeight >= 2.5 {
            rawFatigue += 20.0
            fatigueReasons.append("短时间内取消了多次操作")
        }
        let fatigue = min(100, max(0, Int(round(rawFatigue - reliefPenaltyCut * 0.6))))
        let suggestAutoLowEnergy = fatigue >= autoLowEnergyThreshold

        var reasons: [String] = []
        if switchWeight >= 1.2 { reasons.append("刚才在页面间来回折返了几次") }
        if openCount >= 3 { reasons.append("短时间内打开了 \(openCount) 次") }
        if cancelWeight >= 0.7 { reasons.append("刚刚放下了 \(cancelCount) 次动作") }
        if isLateNight { reasons.append("已经过了 23 点还在看清单") }
        if manualTenseActive { reasons.append("你刚刚标记了自己有点紧绷或焦虑") }
        if manualTiredActive { reasons.append("你刚刚标记了自己有点累") }
        for reason in fatigueReasons where !reasons.contains(reason) {
            reasons.append(reason)
        }
        if input.staleCount >= 2 && input.unfinishedTopCount > 0 {
            reasons.append("今日桌上有 \(input.staleCount) 件小事停留了一阵子")
        }

        let overloadFloor = input.personalDailyBaseline.map { max(6, Int(ceil($0 * 1.6))) } ?? 6
        let isTense = tension >= tenseThreshold
        let isOverloaded = input.unfinishedTopCount >= overloadFloor
            || (input.staleCount >= 3 && input.unfinishedTopCount >= 3 && input.completedTodayCount == 0)

        let mood: SmartNowMood
        if isTense {
            mood = .tense
        } else if input.currentEnergy == .low || suggestAutoLowEnergy {
            mood = .tired
        } else if isOverloaded {
            mood = .overloaded
        } else {
            mood = .calm
        }

        let headline: String
        let subline: String
        switch mood {
        case .calm:
            headline = "此刻平稳"
            subline = "挑一件顺手小事，或歇一会儿。"
        case .tense:
            headline = "有点紧绷，先缓一缓"
            subline = "不必完成任何清单。"
        case .tired:
            headline = "有点累，先只留一件"
            subline = "做完一件就好，不做也没事。"
        case .overloaded:
            headline = "事情较多，先只看一件"
            subline = "先看眼前这一步就行。"
        }
        if reasons.isEmpty { reasons.append("最近节奏平稳") }

        return SmartNowAssessment(
            mood: mood,
            headline: headline,
            subline: subline,
            reasons: reasons,
            tensionScore: tension,
            fatigueScore: fatigue,
            momentumScore: momentumScore,
            suggestAutoLowEnergy: suggestAutoLowEnergy,
            openCount: openCount,
            switchCount: quickSwitches,
            cancelCount: cancelCount,
            hasRecentManualCalm: false,
            personalDailyBaseline: input.personalDailyBaseline,
            calmOverrideUntilMs: nil
        )
    }
}
