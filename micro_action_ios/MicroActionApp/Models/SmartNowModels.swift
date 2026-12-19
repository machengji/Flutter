import Foundation

// MARK: - Build 15：行动 · 智能融合（纯本地行为节奏观测，绝不上传、不做医学诊断）

/// 仅记录「使用节奏」的轻量操作信号，不保存任何聊天、输入内容或健康数据
enum SmartNowSignalKind: String, Codable, Equatable, Sendable {
    case appOpened
    case quickSwitch
    case cancelledAction
    case browsingWithoutAction
    case actionCompleted
    case manualJoyful
    case manualTense
    case manualCalm
    case manualTired
    case manualSad
    case energyTurnedOff
    case autoLowEnergy
    // Build 19 下一代自适应感知真实信号（零兜底）
    case emptyReopen
    case deckSkipBurst
    case editAbandoned
    case planReopened
    case agencyFlow
}

/// 独立状态感知维度（用于多维交叉印证、个人权重自学习与按贡献度排序的主因文案）
enum SmartSensingDimension: String, Codable, CaseIterable, Equatable, Sendable {
    case tabPingPong
    case emptyReopen
    case deckSkipBurst
    case cancelledAction
    case editAbandoned
    case planReopened
    case lateNight

    var shortLabel: String {
        switch self {
        case .tabPingPong: return "页面折返"
        case .emptyReopen: return "反复回看"
        case .deckSkipBurst: return "连跳任务"
        case .cancelledAction: return "临时放下"
        case .editAbandoned: return "编辑放弃"
        case .planReopened: return "撤回重开"
        case .lateNight: return "晚间停留"
        }
    }
}

/// 近 7~14 天纯本机个人节律基线（样本不足 3 个自然日严格返回 nil，绝不造假）
struct PersonalRhythmBaseline: Codable, Equatable, Sendable {
    let sampleDays: Int
    let normalEveningHour: Double?
    let adaptiveLateNightStartMinute: Int?
    let dailyMedianQuickSwitches: Double
    let dailyMedianEmptyReopens: Double
    let updatedAtMs: Int64
}

/// 一键纠正触发的纯本机在线权重/门槛自学习校准状态（清空本机记录可一键重置）
struct SmartSensingCalibration: Codable, Equatable, Sendable {
    var featureWeights: [String: Double] = [:]
    var personalThresholdOffset: Int = 0
    var lastFalsePositiveAtMs: Int64 = 0
    var lastFalsePositiveFeature: SmartSensingDimension? = nil
    var falsePositiveCount: Int = 0
    var truePositiveCount: Int = 0
    var lastDecayAtMs: Int64 = 0

    static let minWeight: Double = 0.35
    static let maxWeight: Double = 1.35
    static let maxThresholdOffset: Int = 27 // 45 + 27 = 72
    static let minThresholdOffset: Int = -5
    static let falsePositiveFactor: Double = 0.78
    static let falsePositiveStep: Int = 4
    static let truePositiveBoostFactor: Double = 1.12
    static let naturalDecayIntervalMs: Int64 = 7 * 24 * 60 * 60 * 1000

    func weight(for dimension: SmartSensingDimension) -> Double {
        let raw = featureWeights[dimension.rawValue] ?? 1.0
        return min(Self.maxWeight, max(Self.minWeight, raw))
    }

    mutating func setWeight(_ value: Double, for dimension: SmartSensingDimension) {
        featureWeights[dimension.rawValue] = min(Self.maxWeight, max(Self.minWeight, value))
    }

    /// 若 7 天无新纠偏，被调低的权重缓慢向 1.0 回弹、个人门槛偏移温和回落
    mutating func applyNaturalDecayIfNeeded(nowMs: Int64) {
        let anchor = max(lastFalsePositiveAtMs, lastDecayAtMs)
        guard anchor > 0 else { return }
        let elapsed = nowMs - anchor
        guard elapsed >= Self.naturalDecayIntervalMs else { return }
        let steps = Int(elapsed / Self.naturalDecayIntervalMs)
        guard steps > 0 else { return }
        for dim in SmartSensingDimension.allCases {
            let current = weight(for: dim)
            if current < 1.0 {
                let recovered = min(1.0, current + 0.08 * Double(steps))
                setWeight(recovered, for: dim)
            } else if current > 1.0 {
                let cooled = max(1.0, current - 0.05 * Double(steps))
                setWeight(cooled, for: dim)
            }
        }
        if personalThresholdOffset > 0 {
            personalThresholdOffset = max(0, personalThresholdOffset - 2 * steps)
        } else if personalThresholdOffset < 0 {
            personalThresholdOffset = min(0, personalThresholdOffset + steps)
        }
        lastDecayAtMs = nowMs
    }

    mutating func recordFalsePositive(dominantFeature: SmartSensingDimension?, nowMs: Int64) {
        if let feature = dominantFeature {
            setWeight(weight(for: feature) * Self.falsePositiveFactor, for: feature)
            lastFalsePositiveFeature = feature
        }
        personalThresholdOffset = min(Self.maxThresholdOffset, personalThresholdOffset + Self.falsePositiveStep)
        lastFalsePositiveAtMs = nowMs
        falsePositiveCount += 1
    }

    mutating func recordMissedPositive(mildFeatures: [SmartSensingDimension], nowMs: Int64) {
        for feature in mildFeatures {
            setWeight(weight(for: feature) * Self.truePositiveBoostFactor, for: feature)
        }
        if personalThresholdOffset > Self.minThresholdOffset {
            personalThresholdOffset = max(Self.minThresholdOffset, personalThresholdOffset - 2)
        }
        truePositiveCount += 1
        lastDecayAtMs = nowMs
    }

    /// 返回当前被显著下调过敏感度的维度（权重 <= 0.85），用于设置页诚实透明展示
    var attenuatedDimensions: [SmartSensingDimension] {
        SmartSensingDimension.allCases.filter { weight(for: $0) <= 0.85 }
    }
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

/// 用户可在「行动」面板里一键纠正状态，随时覆盖系统的节奏推测
enum SmartEmotionCheckIn: String, CaseIterable, Identifiable, Codable, Sendable {
    case joyful
    case calm
    case tense
    case anxious
    case sad
    case tired

    var id: String { rawValue }

    var title: String {
        switch self {
        case .joyful: return "心情不错"
        case .calm: return "还好"
        case .tense: return "有点紧绷"
        case .anxious: return "有些焦虑"
        case .sad: return "心里难过"
        case .tired: return "有点累"
        }
    }

    var shortTitle: String {
        switch self {
        case .joyful: return "开心"
        case .calm: return "平静"
        case .tense: return "紧绷"
        case .anxious: return "焦虑"
        case .sad: return "难过"
        case .tired: return "累了"
        }
    }

    var symbolName: String {
        switch self {
        case .joyful: return "sun.max.fill"
        case .calm: return "leaf.fill"
        case .tense: return "wind"
        case .anxious: return "heart.circle.fill"
        case .sad: return "cloud.drizzle.fill"
        case .tired: return "moon.fill"
        }
    }

    var weatherLabel: String {
        switch self {
        case .joyful: return "晴空暖阳"
        case .calm: return "晴朗微风"
        case .tense: return "林间起风"
        case .anxious: return "云层偏厚"
        case .sad: return "阵雨路过"
        case .tired: return "薄雾漫来"
        }
    }

    var weatherSymbol: String {
        switch self {
        case .joyful: return "sun.max.fill"
        case .calm: return "sun.max.fill"
        case .tense: return "wind"
        case .anxious: return "cloud.fill"
        case .sad: return "cloud.drizzle.fill"
        case .tired: return "cloud.fog.fill"
        }
    }

    var weatherArtIconName: String {
        switch self {
        case .joyful: return "EmotionWeatherIconCalm"
        case .calm: return "EmotionWeatherIconCalm"
        case .tense: return "EmotionWeatherIconTense"
        case .anxious: return "EmotionWeatherIconAnxious"
        case .sad: return "EmotionWeatherIconSad"
        case .tired: return "EmotionWeatherIconTired"
        }
    }

    var weatherSceneAssetName: String {
        switch self {
        case .joyful: return "EmotionWeatherSceneCalm"
        case .calm: return "EmotionWeatherSceneCalm"
        case .tense: return "EmotionWeatherSceneTense"
        case .anxious: return "EmotionWeatherSceneAnxious"
        case .sad: return "EmotionWeatherSceneSad"
        case .tired: return "EmotionWeatherSceneTired"
        }
    }

    /// 两段式共情第 1 句：先接住感受本身的重量
    var validationWeightLine: String {
        switch self {
        case .joyful: return "这份轻快和舒展很珍贵，值得好好接住。"
        case .calm: return "心里的天窗亮着，慢慢走就好。"
        case .tense: return "感觉到那股拧紧的劲儿了，先不必着急。"
        case .anxious: return "心头被事情压得有点厚重，先把手头放轻一点。"
        case .sad: return "心里突然沉甸甸的、有点委屈，没关系，先不用振作。"
        case .tired: return "电量真的见底了，身体在认真提醒你歇会儿。"
        }
    }

    /// 两段式共情第 2 句：自然引出情绪像天气一样流动
    var weatherFlowLine: String {
        switch self {
        case .joyful: return "晴空暖阳的时刻不用急着赶路，记下来就是日后回温的微光。"
        case .calm: return "就像一阵晴朗微风，顺着自己的步调留住这份舒展。"
        case .tense: return "就像林间突然起风，吹过一阵很快会过去，不必硬扛。"
        case .anxious: return "云层偏厚只是暂时的天气波动，不需要一口气拨开整片天。"
        case .sad: return "坏心情就像一阵路过的阵雨，淋湿了也没关系，雨云自己会慢慢飘走。"
        case .tired: return "薄雾漫过来的时候，允许自己停在屋檐下什么都不赶。"
        }
    }

    var celebrationActionTitle: String {
        switch self {
        case .joyful: return "盖一枚章：留住此刻的晴空暖阳"
        case .calm: return "盖一枚章：今天也好好接住自己"
        case .tense: return "盖一枚章：起风天也稳稳停了一下"
        case .anxious: return "盖一枚章：云层偏厚也允许放轻一点"
        case .sad: return "盖一枚章：阵雨天也接住了自己"
        case .tired: return "盖一枚章：累了也允许自己歇会儿"
        }
    }

    /// 正向明亮情绪（晴空暖阳 / 晴朗微风）
    var isPositive: Bool {
        self == .joyful || self == .calm
    }

    /// 归类为紧绷/焦虑类信号（用于影响紧张度判断）
    var isUneasy: Bool {
        self == .tense || self == .anxious
    }
}

enum SmartNowMood: String, Equatable, Sendable {
    case calm
    case tense
    case sad
    case tired
    case overloaded

    var title: String {
        switch self {
        case .calm: return "状态平稳"
        case .tense: return "有点紧绷，先缓一缓"
        case .sad: return "阵雨路过，先陪自己待会儿"
        case .tired: return "有点累，先只留一件"
        case .overloaded: return "事情较多，先只看一件"
        }
    }

    var shortLabel: String {
        switch self {
        case .calm: return "平稳"
        case .tense: return "紧绷"
        case .sad: return "阵雨"
        case .tired: return "低电量"
        case .overloaded: return "有点多"
        }
    }

    var symbolName: String {
        switch self {
        case .calm: return "leaf.fill"
        case .tense: return "wind"
        case .sad: return "cloud.drizzle.fill"
        case .tired: return "moon.fill"
        case .overloaded: return "tray.full.fill"
        }
    }
}

/// Build 26 AI 静默低频行为状态联合研判结果（仅用于后台抗误报与自然轻语，绝不展示工程标签）
struct AiBehaviorStateVerdict: Codable, Equatable, Sendable {
    /// 合法取值："calm" / "tense" / "tired"
    let mood: String
    let headline: String
    let subline: String
    let suppressBanner: Bool
    let evaluatedAtMs: Int64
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
    var dominantFeature: SmartSensingDimension? = nil
    var activeDimensions: [SmartSensingDimension] = []
    var effectiveTenseThreshold: Int = SmartNowEngine.tenseThreshold
    var rhythmBaseline: PersonalRhythmBaseline? = nil
    var aiVerdict: AiBehaviorStateVerdict? = nil
    var suppressBannerByAi: Bool = false

    static let balanced = SmartNowAssessment(
        mood: .calm,
        headline: "状态平稳",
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
        calmOverrideUntilMs: nil,
        dominantFeature: nil,
        activeDimensions: [],
        effectiveTenseThreshold: SmartNowEngine.tenseThreshold,
        rhythmBaseline: nil,
        aiVerdict: nil,
        suppressBannerByAi: false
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
    var minute: Int
    var coreHabitDueCount: Int
    var personalDailyBaseline: Double?
    var calmOverrideUntilMs: Int64?
    var calibration: SmartSensingCalibration
    var rhythmBaseline: PersonalRhythmBaseline?
    var quietLevel: Int
    var smartNudgeEnabled: Bool
    var aiVerdict: AiBehaviorStateVerdict?

    init(
        signals: [SmartNowSignal],
        nowMs: Int64,
        currentEnergy: DailyEnergyLevel = .light,
        unfinishedTopCount: Int = 0,
        staleCount: Int = 0,
        completedTodayCount: Int = 0,
        hour: Int = 12,
        minute: Int = 0,
        coreHabitDueCount: Int = 0,
        personalDailyBaseline: Double? = nil,
        calmOverrideUntilMs: Int64? = nil,
        calibration: SmartSensingCalibration = SmartSensingCalibration(),
        rhythmBaseline: PersonalRhythmBaseline? = nil,
        quietLevel: Int = 0,
        smartNudgeEnabled: Bool = true,
        aiVerdict: AiBehaviorStateVerdict? = nil
    ) {
        self.signals = signals
        self.nowMs = nowMs
        self.currentEnergy = currentEnergy
        self.unfinishedTopCount = unfinishedTopCount
        self.staleCount = staleCount
        self.completedTodayCount = completedTodayCount
        self.hour = hour
        self.minute = minute
        self.coreHabitDueCount = coreHabitDueCount
        self.personalDailyBaseline = personalDailyBaseline
        self.calmOverrideUntilMs = calmOverrideUntilMs
        self.calibration = calibration
        self.rhythmBaseline = rhythmBaseline
        self.quietLevel = quietLevel
        self.smartNudgeEnabled = smartNudgeEnabled
        self.aiVerdict = aiVerdict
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
    case now = "顺手做"
    case declutter = "整理"

    var id: String { rawValue }
}

enum FusedNowDeckFilter: String, CaseIterable, Identifiable, Sendable {
    case recommended = "顺手推荐"
    case plans = "今日愿望"
    case habits = "待做习惯"

    var id: String { rawValue }
}

/// 单日情绪天气手选聚合条目（仅基于本机真实手选信号，绝不造假）
struct MoodWeatherDayEntry: Identifiable, Equatable, Sendable {
    var id: String { dayKey }
    let dayKey: String
    let checkIn: SmartEmotionCheckIn
    let count: Int
}

/// 近 N 天本机情绪天气轨迹摘要
struct MoodWeatherSummary: Equatable, Sendable {
    let entries: [MoodWeatherDayEntry]
    let hasRainToSunTransition: Bool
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
    static let calibrationKey = "smart_now_calibration_v1"
    static let aiBehaviorVerdictKey = "smart_now_ai_behavior_verdict_v1"
    static let aiBehaviorLastEvalMsKey = "smart_now_ai_behavior_last_eval_ms_v1"

    static let calmOverrideDurationMs: Int64 = 30 * 60 * 1000
    static let aiBehaviorCooldownMs: Int64 = 2 * 60 * 60 * 1000
    static let aiBehaviorVerdictTtlMs: Int64 = 45 * 60 * 1000
    static let maxStoredSignals = 500
    static let maxSeenNudges = 100
    static let maxSignalAgeMs: Int64 = 14 * 24 * 60 * 60 * 1000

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

    static func loadCalibration(from defaults: UserDefaults) -> SmartSensingCalibration {
        guard let data = defaults.data(forKey: calibrationKey),
              let decoded = try? JSONDecoder().decode(SmartSensingCalibration.self, from: data) else {
            return SmartSensingCalibration()
        }
        return decoded
    }

    static func saveCalibration(_ calibration: SmartSensingCalibration, to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(calibration) {
            defaults.set(data, forKey: calibrationKey)
        }
    }

    static func loadAiBehaviorVerdict(from defaults: UserDefaults, nowMs: Int64) -> AiBehaviorStateVerdict? {
        guard let data = defaults.data(forKey: aiBehaviorVerdictKey),
              let decoded = try? JSONDecoder().decode(AiBehaviorStateVerdict.self, from: data) else {
            return nil
        }
        let age = nowMs - decoded.evaluatedAtMs
        guard age >= 0, age <= aiBehaviorVerdictTtlMs else {
            return nil
        }
        return decoded
    }

    static func saveAiBehaviorVerdict(_ verdict: AiBehaviorStateVerdict?, to defaults: UserDefaults) {
        if let verdict, let data = try? JSONEncoder().encode(verdict) {
            defaults.set(data, forKey: aiBehaviorVerdictKey)
        } else {
            defaults.removeObject(forKey: aiBehaviorVerdictKey)
        }
    }

    static func loadAiBehaviorLastEvalMs(from defaults: UserDefaults) -> Int64 {
        (defaults.object(forKey: aiBehaviorLastEvalMsKey) as? NSNumber)?.int64Value ?? 0
    }

    static func saveAiBehaviorLastEvalMs(_ ms: Int64, to defaults: UserDefaults) {
        if ms > 0 {
            defaults.set(ms, forKey: aiBehaviorLastEvalMsKey)
        } else {
            defaults.removeObject(forKey: aiBehaviorLastEvalMsKey)
        }
    }

    static func clearSmartSignals(from defaults: UserDefaults) {
        defaults.removeObject(forKey: signalsKey)
        defaults.removeObject(forKey: "smart_now_context_signals_v1")
        defaults.removeObject(forKey: "smart_now_last_signal_at_v1")
        defaults.removeObject(forKey: calmOverrideUntilMsKey)
        defaults.removeObject(forKey: aiBehaviorVerdictKey)
        defaults.removeObject(forKey: aiBehaviorLastEvalMsKey)
        clearCalibration(from: defaults)
    }

    static func clearCalibration(from defaults: UserDefaults) {
        defaults.removeObject(forKey: calibrationKey)
    }
}

enum SmartNowEngine {
    static let tenseThreshold = 45
    static let autoLowEnergyThreshold = 50
    static let sevenDaysMs: Int64 = 7 * 24 * 60 * 60 * 1000
    static let fourteenDaysMs: Int64 = 14 * 24 * 60 * 60 * 1000
    static let quickSwitchHalfLifeMs: Double = 3 * 60 * 1000
    static let emptyReopenHalfLifeMs: Double = 8 * 60 * 1000
    static let deckSkipHalfLifeMs: Double = 6 * 60 * 1000
    static let cancelHalfLifeMs: Double = 8 * 60 * 1000
    static let editAbandonedHalfLifeMs: Double = 10 * 60 * 1000
    static let planReopenedHalfLifeMs: Double = 12 * 60 * 1000
    static let appOpenHalfLifeMs: Double = 10 * 60 * 1000
    static let completionReliefHalfLifeMs: Double = 20 * 60 * 1000
    static let agencyReliefHalfLifeMs: Double = 15 * 60 * 1000
    static let calmOverrideMs: Int64 = 30 * 60 * 1000
    static let tenseManualWindowMs: Int64 = 25 * 60 * 1000
    static let tiredManualWindowMs: Int64 = 45 * 60 * 1000
    static let sadManualWindowMs: Int64 = 45 * 60 * 1000
    static let maxSingleWeakDimensionCap = 36.0 // 严格 < tenseThreshold(45) - 6 = 39，单一弱信号永不击穿紧绷

    /// 基于近 7~14 天本机真实行为与发光记录推导个人作息节律基线；样本不足 3 个自然日严格返回 nil（零兜底）
    static func computePersonalRhythmBaseline(
        signals: [SmartNowSignal],
        shineRecords: [ShineRecord],
        nowMs: Int64
    ) -> PersonalRhythmBaseline? {
        let cutoff = nowMs - fourteenDaysMs
        let cal = Calendar.current
        let todayStartMs = Int64(cal.startOfDay(for: Date(timeIntervalSince1970: TimeInterval(nowMs) / 1000.0)).timeIntervalSince1970 * 1000)

        let recentSignals = signals.filter { $0.timestampMs >= cutoff && $0.timestampMs < todayStartMs }
        let recentShines = shineRecords.filter { $0.timestamp >= cutoff && $0.timestamp < todayStartMs }

        var activeDays: Set<String> = []
        var eveningHoursByDay: [String: Double] = [:]
        var quickSwitchByDay: [String: Int] = [:]
        var emptyReopenByDay: [String: Int] = [:]

        for sig in recentSignals {
            let dayKey = GentleCompanionEngine.formatLocalDayKey(sig.timestampMs)
            activeDays.insert(dayKey)
            let date = Date(timeIntervalSince1970: TimeInterval(sig.timestampMs) / 1000.0)
            let h = cal.component(.hour, from: date)
            let m = cal.component(.minute, from: date)
            let fractionalHour: Double? = {
                if h >= 19 && h <= 23 { return Double(h) + Double(m) / 60.0 }
                if h >= 0 && h < 3 { return 24.0 + Double(h) + Double(m) / 60.0 }
                return nil
            }()
            if let fh = fractionalHour,
               sig.kind == .appOpened || sig.kind == .actionCompleted || sig.kind == .agencyFlow {
                eveningHoursByDay[dayKey] = max(eveningHoursByDay[dayKey] ?? 0.0, fh)
            }
            if sig.kind == .quickSwitch {
                quickSwitchByDay[dayKey, default: 0] += 1
            } else if sig.kind == .emptyReopen {
                emptyReopenByDay[dayKey, default: 0] += 1
            }
        }

        for rec in recentShines {
            let dayKey = GentleCompanionEngine.formatLocalDayKey(rec.timestamp)
            activeDays.insert(dayKey)
            let date = Date(timeIntervalSince1970: TimeInterval(rec.timestamp) / 1000.0)
            let h = cal.component(.hour, from: date)
            let m = cal.component(.minute, from: date)
            let fh: Double? = {
                if h >= 19 && h <= 23 { return Double(h) + Double(m) / 60.0 }
                if h >= 0 && h < 3 { return 24.0 + Double(h) + Double(m) / 60.0 }
                return nil
            }()
            if let fh {
                eveningHoursByDay[dayKey] = max(eveningHoursByDay[dayKey] ?? 0.0, fh)
            }
        }

        // 严格门禁：不足 3 个自然日样本绝不捏造基线
        guard activeDays.count >= 3 else { return nil }

        let normalEveningHour: Double? = {
            let values = Array(eveningHoursByDay.values).sorted()
            guard values.count >= 3 else { return nil }
            let mid = values.count / 2
            return values.count % 2 == 0 ? (values[mid - 1] + values[mid]) / 2.0 : values[mid]
        }()

        // 若个人常态晚间活跃 >= 22:30 且无频繁自述疲惫，晚间疲劳起算点自适应顺延（上限 01:00 = 25*60 = 1500 分钟）
        let adaptiveLateMinute: Int? = {
            guard let evHour = normalEveningHour else { return nil }
            let tiredEveningCount = recentSignals.filter { sig in
                guard sig.kind == .manualTired else { return false }
                let h = cal.component(.hour, from: Date(timeIntervalSince1970: TimeInterval(sig.timestampMs) / 1000.0))
                return h >= 22 || h < 4
            }.count
            if tiredEveningCount >= 2 {
                return 23 * 60
            }
            if evHour >= 22.5 {
                let shiftedMinutes = Int(round((evHour + 0.75) * 60.0))
                return min(25 * 60, max(23 * 60, shiftedMinutes))
            }
            return 23 * 60
        }()

        func medianDaily(counts: [String: Int]) -> Double {
            let arr = activeDays.map { Double(counts[$0] ?? 0) }.sorted()
            guard !arr.isEmpty else { return 0.0 }
            let mid = arr.count / 2
            return arr.count % 2 == 0 ? (arr[mid - 1] + arr[mid]) / 2.0 : arr[mid]
        }

        return PersonalRhythmBaseline(
            sampleDays: activeDays.count,
            normalEveningHour: normalEveningHour,
            adaptiveLateNightStartMinute: adaptiveLateMinute,
            dailyMedianQuickSwitches: medianDaily(counts: quickSwitchByDay),
            dailyMedianEmptyReopens: medianDaily(counts: emptyReopenByDay),
            updatedAtMs: nowMs
        )
    }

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
            case .manualCalm, .manualJoyful: return delta < calmOverrideMs
            case .manualTense: return delta <= tenseManualWindowMs
            case .manualTired: return delta <= tiredManualWindowMs
            case .manualSad: return delta <= sadManualWindowMs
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
        let signals = input.signals.filter { $0.timestampMs <= now && now - $0.timestampMs <= fourteenDaysMs }

        var calibration = input.calibration
        calibration.applyNaturalDecayIfNeeded(nowMs: now)

        let openCount = count(.appOpened, in: signals, nowMs: now, windowMs: 30 * 60 * 1000)
        let quickSwitches = count(.quickSwitch, in: signals, nowMs: now, windowMs: 15 * 60 * 1000)
        let cancelCount = count(.cancelledAction, in: signals, nowMs: now, windowMs: 30 * 60 * 1000)

        // 个人作息自适应晚间起点：有 >=3 天真实样本则按个人常活跃延后（上限 01:00）；无基线严格走保守 23:00
        let minuteOfDay = input.hour * 60 + max(0, min(59, input.minute))
        let lateStartMinute = input.rhythmBaseline?.adaptiveLateNightStartMinute ?? (23 * 60)
        let isLateNight: Bool = {
            if lateStartMinute >= 24 * 60 {
                let postMidnightThreshold = lateStartMinute - 24 * 60
                return input.hour < 5 && minuteOfDay >= postMidnightThreshold
            } else {
                return minuteOfDay >= lateStartMinute || input.hour < 5
            }
        }()

        // 正向心流通道（独立于压力通道，绝不计入负面压力分）
        let allCompletionWeight = decayedWeight(
            .actionCompleted,
            in: signals,
            nowMs: now,
            halfLifeMs: completionReliefHalfLifeMs,
            maxAgeMs: 4 * 60 * 60 * 1000
        )
        let agencyFlowWeight = decayedWeight(
            .agencyFlow,
            in: signals,
            nowMs: now,
            halfLifeMs: agencyReliefHalfLifeMs,
            maxAgeMs: 2 * 60 * 60 * 1000
        )
        let momentumScore = min(
            100,
            Int(round(allCompletionWeight * 24.0 + agencyFlowWeight * 8.0)) + input.completedTodayCount * 12
        )

        // 打扰偏好直接联动状态感知阈值：0(轻柔) -> +0，2(仅关键时) -> +14，4/关闭(保持安静) -> 仅响应用户手动自述
        let quietOffset: Int = {
            if !input.smartNudgeEnabled || input.quietLevel >= 4 {
                return 999
            }
            if input.quietLevel >= 2 {
                return 14
            }
            return 0
        }()
        let baseDynamicThreshold = min(72, max(40, tenseThreshold + calibration.personalThresholdOffset))
        let effectiveTenseThreshold = (quietOffset >= 999)
            ? 999
            : min(86, baseDynamicThreshold + quietOffset)

        // 用户自述 Last-Write-Wins：按最后一次手动自述的时间戳判定（同毫秒内数组后者优先）
        let latestManual = latestActiveManualSignal(in: signals, nowMs: now)
        let explicitCalmUntil: Int64? = {
            if let inputUntil = input.calmOverrideUntilMs, inputUntil > now {
                let calmStartMs = inputUntil - calmOverrideMs
                if let latestManual, latestManual.kind != .manualCalm && latestManual.kind != .manualJoyful {
                    if latestManual.timestampMs > calmStartMs {
                        return nil
                    }
                    if latestManual.timestampMs == calmStartMs,
                       signals.contains(where: { ($0.kind == .manualCalm || $0.kind == .manualJoyful) && $0.timestampMs == calmStartMs }) {
                        return nil
                    }
                }
                return inputUntil
            }
            if let latestManual, (latestManual.kind == .manualCalm || latestManual.kind == .manualJoyful) {
                return latestManual.timestampMs + calmOverrideMs
            }
            return nil
        }()
        let hasCalmOverride = explicitCalmUntil != nil

        if hasCalmOverride {
            let calmReason = latestManual?.kind == .manualJoyful
                ? "你刚刚说心情不错，顺着这份轻快慢慢走"
                : "你刚刚说还好，已按你的感受保持平稳"
            return SmartNowAssessment(
                mood: .calm,
                headline: "状态平稳",
                subline: "挑一件顺手小事，或歇一会儿。",
                reasons: [calmReason],
                tensionScore: 0,
                fatigueScore: 0,
                momentumScore: momentumScore,
                suggestAutoLowEnergy: false,
                openCount: openCount,
                switchCount: quickSwitches,
                cancelCount: cancelCount,
                hasRecentManualCalm: true,
                personalDailyBaseline: input.personalDailyBaseline,
                calmOverrideUntilMs: explicitCalmUntil,
                dominantFeature: nil,
                activeDimensions: [],
                effectiveTenseThreshold: effectiveTenseThreshold,
                rhythmBaseline: input.rhythmBaseline
            )
        }

        let manualTenseActive = (latestManual?.kind == .manualTense)
        let manualTiredActive = (latestManual?.kind == .manualTired)
        let manualSadActive = (latestManual?.kind == .manualSad)
        let effectiveReliefSignals: [SmartNowSignal]
        if let manual = latestManual, (manual.kind == .manualTense || manual.kind == .manualTired || manual.kind == .manualSad) {
            effectiveReliefSignals = signals.filter {
                ($0.kind == .actionCompleted || $0.kind == .agencyFlow) && $0.timestampMs > manual.timestampMs
            }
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
        let agencyRelief = decayedWeight(
            .agencyFlow,
            in: effectiveReliefSignals,
            nowMs: now,
            halfLifeMs: agencyReliefHalfLifeMs,
            maxAgeMs: 2 * 60 * 60 * 1000
        )
        let reliefPenaltyCut = reliefWeight * 22.0 + min(18.0, agencyRelief * 9.0)

        // 保持安静模式：不从后台行为推断紧绷或自动降电量，仅响应手动自述与明确过载
        let switchWeight = decayedWeight(
            .quickSwitch,
            in: signals,
            nowMs: now,
            halfLifeMs: quickSwitchHalfLifeMs,
            maxAgeMs: 30 * 60 * 1000
        )
        let emptyReopenWeight = decayedWeight(
            .emptyReopen,
            in: signals,
            nowMs: now,
            halfLifeMs: emptyReopenHalfLifeMs,
            maxAgeMs: 45 * 60 * 1000
        )
        let deckSkipWeight = decayedWeight(
            .deckSkipBurst,
            in: signals,
            nowMs: now,
            halfLifeMs: deckSkipHalfLifeMs,
            maxAgeMs: 30 * 60 * 1000
        )
        let cancelWeight = decayedWeight(
            .cancelledAction,
            in: signals,
            nowMs: now,
            halfLifeMs: cancelHalfLifeMs,
            maxAgeMs: 60 * 60 * 1000
        )
        let editAbandonedWeight = decayedWeight(
            .editAbandoned,
            in: signals,
            nowMs: now,
            halfLifeMs: editAbandonedHalfLifeMs,
            maxAgeMs: 45 * 60 * 1000
        )
        let planReopenedWeight = decayedWeight(
            .planReopened,
            in: signals,
            nowMs: now,
            halfLifeMs: planReopenedHalfLifeMs,
            maxAgeMs: 60 * 60 * 1000
        )
        let openWeight = decayedWeight(
            .appOpened,
            in: signals,
            nowMs: now,
            halfLifeMs: appOpenHalfLifeMs,
            maxAgeMs: 60 * 60 * 1000
        )

        var contributions: [(dim: SmartSensingDimension, score: Double, reason: String, isStrongHighConfidence: Bool)] = []

        if quietOffset < 999 {
            // 1. 页面乒乓折返（抗误报：switchWeight >= 1.4 才计分，单维严格封顶 <= 24，切两三次 Tab 绝不误报紧绷）
            if switchWeight >= 1.4 {
                let baselineTol = (input.rhythmBaseline?.dailyMedianQuickSwitches ?? 0.0) >= 2.0 ? 0.78 : 1.0
                let raw = min(24.0, switchWeight * 14.0 * baselineTol * calibration.weight(for: .tabPingPong))
                if raw >= 6.0 {
                    contributions.append((.tabPingPong, raw, "刚才在两个页面间连续切了多次", false))
                }
            }

            // 2. 反复无操作空看回退（弱信号：单维封顶 <= 32；有 emptyReopen 优先用空看，否则仅当 appOpened 极其高频 >= 2.8 且无正向动作时轻量计入）
            if emptyReopenWeight >= 0.9 {
                let baselineTol = (input.rhythmBaseline?.dailyMedianEmptyReopens ?? 0.0) >= 2.0 ? 0.80 : 1.0
                let raw = min(32.0, emptyReopenWeight * 15.0 * baselineTol * calibration.weight(for: .emptyReopen))
                if raw >= 6.0 {
                    contributions.append((.emptyReopen, raw, "刚短时间反复打开看了几次", false))
                }
            } else if openWeight >= 2.8 && reliefWeight < 0.3 && agencyRelief < 0.3 {
                let raw = min(22.0, (openWeight - 2.0) * 10.0 * calibration.weight(for: .emptyReopen))
                if raw >= 6.0 {
                    contributions.append((.emptyReopen, raw, "短时间内打开了 \(openCount) 次", false))
                }
            }

            // 3. 「行动」舞台连续跳过（连跳 >= 3 张会记 1 次 deckSkipBurst；单次高置信连跳封顶 36，连发两次以上可达强信号）
            if deckSkipWeight >= 0.85 {
                let isVeryHigh = deckSkipWeight >= 1.85
                let cap = isVeryHigh ? 54.0 : maxSingleWeakDimensionCap
                let raw = min(cap, deckSkipWeight * 28.0 * calibration.weight(for: .deckSkipBurst))
                if raw >= 6.0 {
                    contributions.append((.deckSkipBurst, raw, "刚才在「行动」连跳过了好几张卡片", isVeryHigh))
                }
            }

            // 4. 取消盖章（强信号：单次半衰期内 ~16 分；连续取消 >= 2.2 权重要素才能单维高置信触发）
            if cancelWeight >= 0.7 {
                let isVeryHigh = cancelWeight >= 2.1
                let cap = isVeryHigh ? 52.0 : maxSingleWeakDimensionCap
                let raw = min(cap, cancelWeight * 18.0 * calibration.weight(for: .cancelledAction))
                if raw >= 6.0 {
                    contributions.append((.cancelledAction, raw, "刚刚放下了 \(max(1, cancelCount)) 次动作", isVeryHigh))
                }
            }

            // 5. 编辑/拆步放弃未保存（弱信号：单维封顶 30）
            if editAbandonedWeight >= 0.8 {
                let raw = min(30.0, editAbandonedWeight * 16.0 * calibration.weight(for: .editAbandoned))
                if raw >= 6.0 {
                    contributions.append((.editAbandoned, raw, "刚刚打开编辑又关掉了几回", false))
                }
            }

            // 6. 已完成愿望撤回重开（弱信号：单维封顶 28）
            if planReopenedWeight >= 0.8 {
                let raw = min(28.0, planReopenedWeight * 15.0 * calibration.weight(for: .planReopened))
                if raw >= 6.0 {
                    contributions.append((.planReopened, raw, "刚才又把做好的愿望重新勾回来了", false))
                }
            }
        }

        // 多维交叉印证门禁：非手动自述情况下，单一弱信号即使擦边也不触发 .tense；需要 >= 2 个独立维度印证，或满足高置信强信号
        let activeDimensions = contributions.map(\.dim)
        let hasCrossCorroboration = contributions.count >= 2 || contributions.contains(where: { $0.isStrongHighConfidence })

        var rawTension = contributions.reduce(0.0) { $0 + $1.score }
        if !manualTenseActive && !hasCrossCorroboration {
            rawTension = min(rawTension, Double(effectiveTenseThreshold - 1))
        }
        if manualTenseActive {
            rawTension = max(rawTension, 60.0)
        }
        let tension = min(100, max(0, Int(round(rawTension - reliefPenaltyCut))))

        var rawFatigue = 0.0
        var fatigueReasons: [(score: Double, text: String)] = []
        if manualTiredActive {
            rawFatigue += 65.0
            fatigueReasons.append((65.0, "你刚刚标记了自己有点累"))
        }
        if isLateNight && quietOffset < 999 {
            let lateWeight = calibration.weight(for: .lateNight)
            let lateAdd = 50.0 * lateWeight
            rawFatigue += lateAdd
            let lateHourLabel = lateStartMinute >= 24 * 60 ? "凌晨" : "\(lateStartMinute / 60) 点"
            fatigueReasons.append((lateAdd, "已经过了\(lateHourLabel)还在看清单"))
        }
        if switchWeight >= 4.0 && quietOffset < 999 {
            rawFatigue += 15.0
            fatigueReasons.append((15.0, "短时间内在页面间折返了多次"))
        }
        if cancelWeight >= 2.5 && quietOffset < 999 {
            rawFatigue += 20.0
            fatigueReasons.append((20.0, "短时间内取消了多次操作"))
        }
        let fatigue = min(100, max(0, Int(round(rawFatigue - reliefPenaltyCut * 0.6))))
        let suggestAutoLowEnergy = fatigue >= autoLowEnergyThreshold

        // 按贡献度降序排列生成原因文案，彻底消灭永远显示「页面折返」的错位现象
        var rankedReasons: [(score: Double, text: String)] = []
        if manualSadActive {
            rankedReasons.append((100.0, "你刚刚标记了心里像阵雨路过，先照顾心情最重要"))
        }
        if manualTenseActive {
            rankedReasons.append((100.0, "你刚刚标记了自己有点紧绷或焦虑"))
        }
        for item in contributions {
            rankedReasons.append((item.score, item.reason))
        }
        for fItem in fatigueReasons {
            rankedReasons.append(fItem)
        }
        if input.staleCount >= 2 && input.unfinishedTopCount > 0 {
            rankedReasons.append((12.0, "今日桌上有 \(input.staleCount) 件小事停留了一阵子"))
        }

        rankedReasons.sort { $0.score > $1.score }
        var reasons: [String] = []
        for entry in rankedReasons where !reasons.contains(entry.text) {
            reasons.append(entry.text)
        }

        let dominantFeature: SmartSensingDimension? = {
            if let top = contributions.max(by: { $0.score < $1.score }) {
                return top.dim
            }
            if isLateNight {
                return .lateNight
            }
            return nil
        }()

        let overloadFloor = input.personalDailyBaseline.map { max(6, Int(ceil($0 * 1.6))) } ?? 6
        let isTense = manualTenseActive ? true : (hasCrossCorroboration && tension >= effectiveTenseThreshold)
        let isOverloaded = input.unfinishedTopCount >= overloadFloor
            || (input.staleCount >= 3 && input.unfinishedTopCount >= 3 && input.completedTodayCount == 0)

        var mood: SmartNowMood
        if manualSadActive {
            mood = .sad
        } else if isTense {
            mood = .tense
        } else if input.currentEnergy == .low || suggestAutoLowEnergy {
            mood = .tired
        } else if isOverloaded {
            mood = .overloaded
        } else {
            mood = .calm
        }

        var headline: String
        var subline: String
        switch mood {
        case .calm:
            headline = "状态平稳"
            subline = "挑一件顺手小事，或歇一会儿。"
        case .tense:
            headline = "有点紧绷，先缓一缓"
            subline = "不必完成任何清单。"
        case .sad:
            headline = "阵雨路过，先陪自己待会儿"
            subline = "不必急着赶路，情绪会像天气一样慢慢过去。"
        case .tired:
            headline = "有点累，先只留一件"
            subline = "做完一件就好，不做也没事。"
        case .overloaded:
            headline = "事情较多，先只看一件"
            subline = "先看眼前这一步就行。"
        }

        // Build 26 AI 静默联合研判融入（仅在 45 分钟缓存窗内且无任何手动自述覆盖、非安静模式时生效）
        let hasActiveManualFeeling = manualTenseActive || manualTiredActive || manualSadActive
        var appliedAiVerdict: AiBehaviorStateVerdict? = nil
        var suppressBannerByAi = false

        if !hasActiveManualFeeling,
           quietOffset < 999,
           let verdict = input.aiVerdict,
           now - verdict.evaluatedAtMs >= 0,
           now - verdict.evaluatedAtMs <= SmartNowStore.aiBehaviorVerdictTtlMs {
            appliedAiVerdict = verdict
            let vMood = verdict.mood.lowercased()
            let vHead = verdict.headline.trimmingCharacters(in: .whitespacesAndNewlines)
            let vSub = verdict.subline.trimmingCharacters(in: .whitespacesAndNewlines)

            if verdict.suppressBanner || vMood == "calm" {
                suppressBannerByAi = true
                if mood == .tense {
                    if input.currentEnergy == .low || suggestAutoLowEnergy {
                        mood = .tired
                        headline = "有点累，先只留一件"
                        subline = "做完一件就好，不做也没事。"
                    } else if isOverloaded {
                        mood = .overloaded
                        headline = "事情较多，先只看一件"
                        subline = "先看眼前这一步就行。"
                    } else {
                        mood = .calm
                        headline = vHead.isEmpty ? "状态平稳" : vHead
                        subline = vSub.isEmpty ? "挑一件顺手小事，或歇一会儿。" : vSub
                    }
                }
            } else if vMood == "tense", (mood == .tense || tension >= 32) {
                mood = .tense
                if !vHead.isEmpty { headline = vHead }
                if !vSub.isEmpty { subline = vSub }
            } else if vMood == "tired", (mood == .tired || fatigue >= 36 || tension >= 32) {
                mood = .tired
                if !vHead.isEmpty { headline = vHead }
                if !vSub.isEmpty { subline = vSub }
            }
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
            calmOverrideUntilMs: nil,
            dominantFeature: dominantFeature,
            activeDimensions: activeDimensions,
            effectiveTenseThreshold: effectiveTenseThreshold,
            rhythmBaseline: input.rhythmBaseline,
            aiVerdict: appliedAiVerdict,
            suppressBannerByAi: suppressBannerByAi
        )
    }
}
