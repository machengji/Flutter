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
        case .calm: return "还好，挺平静"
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
        case .calm: return "此刻还算平稳"
        case .tense: return "使用节奏有点紧绷"
        case .tired: return "电量偏低，今天只留一件"
        case .overloaded: return "清单有点多，先只看一件"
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
    var suggestAutoLowEnergy: Bool
    var openCount: Int
    var switchCount: Int
    var cancelCount: Int
    var hasRecentManualCalm: Bool

    static let balanced = SmartNowAssessment(
        mood: .calm,
        headline: "此刻还算平稳",
        subline: "按自己的节奏，挑一件顺手的小事，或者只是歇一会儿。",
        reasons: [],
        tensionScore: 0,
        fatigueScore: 0,
        suggestAutoLowEnergy: false,
        openCount: 0,
        switchCount: 0,
        cancelCount: 0,
        hasRecentManualCalm: false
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

    init(
        signals: [SmartNowSignal],
        nowMs: Int64,
        currentEnergy: DailyEnergyLevel = .light,
        unfinishedTopCount: Int = 0,
        staleCount: Int = 0,
        completedTodayCount: Int = 0,
        hour: Int = 12
    ) {
        self.signals = signals
        self.nowMs = nowMs
        self.currentEnergy = currentEnergy
        self.unfinishedTopCount = unfinishedTopCount
        self.staleCount = staleCount
        self.completedTodayCount = completedTodayCount
        self.hour = hour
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
    case declutter = "轻装"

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
}

enum SmartNowEngine {
    static let tenseThreshold = 45
    static let autoLowEnergyThreshold = 50
    static let sevenDaysMs: Int64 = 7 * 24 * 60 * 60 * 1000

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

    private static func hasRecent(
        _ kind: SmartNowSignalKind,
        in signals: [SmartNowSignal],
        nowMs: Int64,
        windowMs: Int64
    ) -> Bool {
        count(kind, in: signals, nowMs: nowMs, windowMs: windowMs) > 0
    }

    static func assess(_ input: SmartNowInput) -> SmartNowAssessment {
        let now = input.nowMs
        let signals = input.signals.filter { $0.timestampMs <= now && now - $0.timestampMs <= sevenDaysMs }

        let openCount = count(.appOpened, in: signals, nowMs: now, windowMs: 30 * 60 * 1000)
        let quickSwitches = count(.quickSwitch, in: signals, nowMs: now, windowMs: 5 * 60 * 1000)
        let cancelCount = count(.cancelledAction, in: signals, nowMs: now, windowMs: 15 * 60 * 1000)
        let browsingCount = count(.browsingWithoutAction, in: signals, nowMs: now, windowMs: 30 * 60 * 1000)
        let uneasyManual = count(.manualTense, in: signals, nowMs: now, windowMs: 25 * 60 * 1000)
        let calmManual = count(.manualCalm, in: signals, nowMs: now, windowMs: 20 * 60 * 1000)
        let tiredManual = count(.manualTired, in: signals, nowMs: now, windowMs: 45 * 60 * 1000)
        let isLateNight = input.hour >= 23 || input.hour < 5
        let hasCalmOverride = calmManual > 0 && calmManual >= uneasyManual

        var tension = 0
        if quickSwitches >= 2 { tension += min(36, quickSwitches * 8) }
        if openCount >= 2 { tension += min(24, (openCount - 1) * 8) }
        if cancelCount >= 1 { tension += min(30, cancelCount * 14) }
        if browsingCount >= 1 { tension += min(16, browsingCount * 6) }
        if uneasyManual > 0 { tension = max(tension, 60) }
        if input.staleCount >= 2 || input.unfinishedTopCount >= 5 { tension += 8 }
        if input.completedTodayCount == 0 && input.hour >= 14 { tension += 4 }
        if hasCalmOverride { tension = max(0, tension - 30) }
        tension = min(100, tension)

        var fatigue = 0
        var fatigueReasons: [String] = []
        if tiredManual > 0 {
            fatigue += 65
            fatigueReasons.append("你刚刚标记了自己有点累")
        }
        if isLateNight {
            fatigue += 50
            fatigueReasons.append("已经过了 23 点还在翻清单")
        }
        if quickSwitches >= 5 {
            fatigue += 15
            fatigueReasons.append("5 分钟内来回切换了 \(quickSwitches) 次页面")
        }
        if cancelCount >= 3 {
            fatigue += 20
            fatigueReasons.append("15 分钟内取消了 \(cancelCount) 次打卡或盖章")
        }
        if browsingCount >= 3 {
            fatigue += 15
            fatigueReasons.append("半小时内停留翻看却没有动手 \(browsingCount) 次")
        }
        if hasCalmOverride { fatigue = max(0, fatigue - 25) }
        fatigue = min(100, max(0, fatigue))

        let suggestAutoLowEnergy = fatigue >= autoLowEnergyThreshold

        var reasons: [String] = []
        if quickSwitches >= 2 { reasons.append("5 分钟内来回切换了 \(quickSwitches) 次页面") }
        if openCount >= 2 { reasons.append("30 分钟内打开了 \(openCount) 次") }
        if cancelCount >= 1 { reasons.append("刚刚取消了 \(cancelCount) 次打卡或盖章") }
        if browsingCount >= 2 { reasons.append("停留翻看但没有动手 \(browsingCount) 次") }
        if isLateNight { reasons.append("已经过了 23 点还在看清单") }
        if uneasyManual > 0 { reasons.append("你刚刚标记了自己有点紧绷或焦虑") }
        if tiredManual > 0 { reasons.append("你刚刚标记了自己有点累") }
        if hasCalmOverride { reasons.append("你刚刚说此刻还好，已优先按你的感受判断") }
        for reason in fatigueReasons where !reasons.contains(reason) {
            reasons.append(reason)
        }
        if input.staleCount >= 2 { reasons.append("有 \(input.staleCount) 件小事停留了一阵子") }
        if input.unfinishedTopCount >= 5 { reasons.append("清单里还有 \(input.unfinishedTopCount) 件未完成") }

        let isTense = tension >= tenseThreshold
        let isOverloaded = input.unfinishedTopCount >= 6 || (input.staleCount >= 3 && input.completedTodayCount == 0)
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
            headline = "此刻还算平稳"
            subline = "按自己的节奏，挑一件顺手的小事，或者只是歇一会儿。"
        case .tense:
            headline = "此刻有点紧绷，先缓一缓"
            subline = "你愿意打开来看看，本身就是在照顾自己。先不用完成任何清单。"
        case .tired:
            headline = "电量偏低，今天只留一件"
            subline = "做完一件就算圆满，不做也完全没事。界面会为你收窄到最小范围。"
        case .overloaded:
            headline = "事情有点多，先只看一件"
            subline = "每件都做不是现在的任务，把眼睛放到最轻的那一步就好。"
        }
        if reasons.isEmpty { reasons.append("最近没有明显的紧绷或疲惫节奏") }

        return SmartNowAssessment(
            mood: mood,
            headline: headline,
            subline: subline,
            reasons: reasons,
            tensionScore: tension,
            fatigueScore: fatigue,
            suggestAutoLowEnergy: suggestAutoLowEnergy,
            openCount: openCount,
            switchCount: quickSwitches,
            cancelCount: cancelCount,
            hasRecentManualCalm: calmManual > 0
        )
    }
}
