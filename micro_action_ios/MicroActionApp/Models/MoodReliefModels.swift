import Foundation

// MARK: - 坏心情情绪手记与福格 4 招化解模型（零兜底、无违禁符号、严格兼容 Swift 5.9 / iOS 16.0）

/// 情绪卡壳或心情晴朗的常见生活诱因标签
enum MoodReasonTag: String, CaseIterable, Identifiable, Codable, Sendable {
    case overwhelmed
    case rushedOrWronged
    case scrollingLoop
    case selfBlame
    case drained
    case vagueHeavy
    // Build 25 正向情绪原因标签
    case smallWin
    case warmConnection
    case tinyPleasure
    case goodFlow
    case restfulPause
    case justBright

    var id: String { rawValue }

    var isPositive: Bool {
        switch self {
        case .smallWin, .warmConnection, .tinyPleasure, .goodFlow, .restfulPause, .justBright:
            return true
        case .overwhelmed, .rushedOrWronged, .scrollingLoop, .selfBlame, .drained, .vagueHeavy:
            return false
        }
    }

    static var negativeCases: [MoodReasonTag] {
        [.overwhelmed, .rushedOrWronged, .scrollingLoop, .selfBlame, .drained, .vagueHeavy]
    }

    static var positiveCases: [MoodReasonTag] {
        [.smallWin, .warmConnection, .tinyPleasure, .goodFlow, .restfulPause, .justBright]
    }

    static func tags(for emotion: SmartEmotionCheckIn) -> [MoodReasonTag] {
        emotion.isPositive ? positiveCases : negativeCases
    }

    var title: String {
        switch self {
        case .overwhelmed: return "事情压得慌"
        case .rushedOrWronged: return "被人催/委屈"
        case .scrollingLoop: return "停不下来刷屏"
        case .selfBlame: return "自责没做好"
        case .drained: return "累到没电了"
        case .vagueHeavy: return "说不清就是沉"
        case .smallWin: return "做成件小事"
        case .warmConnection: return "被善待/聊得来"
        case .tinyPleasure: return "美食/小确幸"
        case .goodFlow: return "状态顺手在线"
        case .restfulPause: return "好好歇了一会"
        case .justBright: return "莫名心情很好"
        }
    }

    var iconName: String {
        switch self {
        case .overwhelmed: return "tray.full"
        case .rushedOrWronged: return "exclamationmark.bubble"
        case .scrollingLoop: return "iphone.gen3"
        case .selfBlame: return "heart.slash"
        case .drained: return "battery.25"
        case .vagueHeavy: return "cloud.fog"
        case .smallWin: return "checkmark.circle.fill"
        case .warmConnection: return "heart.circle"
        case .tinyPleasure: return "cup.and.saucer.fill"
        case .goodFlow: return "bolt.circle"
        case .restfulPause: return "moon.stars"
        case .justBright: return "sun.max"
        }
    }

    var defaultStrategy: MoodFoggStrategy {
        switch self {
        case .overwhelmed: return .tinyMicroStep
        case .rushedOrWronged: return .pearlHabit
        case .scrollingLoop: return .untanglePrompt
        case .selfBlame: return .pearlHabit
        case .drained: return .gentleRest
        case .vagueHeavy: return .gentleRest
        case .smallWin, .warmConnection, .goodFlow, .justBright: return .pearlHabit
        case .tinyPleasure, .restfulPause: return .gentleRest
        }
    }
}

/// 基于福格行为模型的 4 招轻量化解策略
enum MoodFoggStrategy: Int, CaseIterable, Identifiable, Codable, Sendable {
    case pearlHabit = 1
    case tinyMicroStep = 2
    case untanglePrompt = 3
    case gentleRest = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .pearlHabit: return "酿颗情绪珍珠"
        case .tinyMicroStep: return "缩成 30 秒起步"
        case .untanglePrompt: return "隔开烦心诱因"
        case .gentleRest: return "低电量先安顿"
        }
    }

    var subtitle: String {
        switch self {
        case .pearlHabit: return "把烦躁时刻变成顺手照顾自己的提示锚点"
        case .tinyMicroStep: return "把压头的大事缩成 30 秒就能动一下的小步"
        case .untanglePrompt: return "把耗神提醒或环境诱因轻轻挪出视线"
        case .gentleRest: return "先允许电量回血，不强迫自己现在硬撑"
        }
    }

    var iconName: String {
        switch self {
        case .pearlHabit: return "drop.circle"
        case .tinyMicroStep: return "arrow.down.right.circle"
        case .untanglePrompt: return "eye.slash"
        case .gentleRest: return "moon.zzz"
        }
    }

    var foggPrincipleHint: String {
        switch self {
        case .pearlHabit:
            return "福格珍珠习惯：用触发情绪的瞬间作提示，接 1 个 30 秒微步与即时肯定"
        case .tinyMicroStep:
            return "福格能力链：把门槛降到几乎不费力，低动机也能跨过行动线"
        case .untanglePrompt:
            return "福格提示移除：减少内耗最省力的办法，是把触发分心的提示先隔开"
        case .gentleRest:
            return "福格温和节律：身体或心力见底时先停下充电，安顿本身就是稳住后续"
        }
    }
}

/// 情绪手记最终关联落地的真实资产类型
enum MoodLinkedAssetKind: String, Codable, Sendable {
    case pearlAnchor
    case plan
    case subPlan
    case oldKnot
    case immediateMicroStepDone
    case celebrationOnly
    case recordOnly
}

/// AI 第 13 项：情绪手记福格化解结构化建议（零兜底，字段由真实响应解析）
struct AiMoodFoggReliefResult: Codable, Equatable, Sendable {
    let empathy: String
    let recommendedStrategy: MoodFoggStrategy
    let anchorCue: String?
    let tinyBehavior: String
    let celebrationCue: String
    let alternativeSteps: [String]
}

/// 私密情绪手记单条记录（加密落盘，绝不混入主备份）
struct MoodReliefJournalEntry: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var createdAtMs: Int64
    var dayKey: String
    var emotion: SmartEmotionCheckIn
    var reasonTags: [MoodReasonTag]
    var reasonText: String
    var chosenStrategy: MoodFoggStrategy?
    var anchorCue: String?
    var tinyAction: String?
    var celebrationCue: String?
    var aiResult: AiMoodFoggReliefResult?
    var linkedAssetKind: MoodLinkedAssetKind
    var linkedAssetId: String?
    var afterMood: SmartEmotionCheckIn?
    var afterUpdatedAtMs: Int64?

    init(
        id: String = UUID().uuidString,
        createdAtMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        dayKey: String? = nil,
        emotion: SmartEmotionCheckIn,
        reasonTags: [MoodReasonTag] = [],
        reasonText: String = "",
        chosenStrategy: MoodFoggStrategy? = nil,
        anchorCue: String? = nil,
        tinyAction: String? = nil,
        celebrationCue: String? = nil,
        aiResult: AiMoodFoggReliefResult? = nil,
        linkedAssetKind: MoodLinkedAssetKind,
        linkedAssetId: String? = nil,
        afterMood: SmartEmotionCheckIn? = nil,
        afterUpdatedAtMs: Int64? = nil
    ) {
        self.id = id
        self.createdAtMs = createdAtMs
        self.dayKey = dayKey ?? GentleCompanionEngine.formatLocalDayKey(createdAtMs)
        self.emotion = emotion
        self.reasonTags = reasonTags
        self.reasonText = reasonText
        self.chosenStrategy = chosenStrategy
        self.anchorCue = anchorCue
        self.tinyAction = tinyAction
        self.celebrationCue = celebrationCue
        self.aiResult = aiResult
        self.linkedAssetKind = linkedAssetKind
        self.linkedAssetId = linkedAssetId
        self.afterMood = afterMood
        self.afterUpdatedAtMs = afterUpdatedAtMs
    }
}

/// 纯本地情绪手记引导文案与推荐引擎（提供点选启发胶囊与占位提示，绝不作为预填假值）
enum MoodFoggLocalGuideEngine {
    static func recommendedStrategy(
        emotion: SmartEmotionCheckIn,
        reasonTags: [MoodReasonTag]
    ) -> MoodFoggStrategy {
        if reasonTags.isEmpty {
            switch emotion {
            case .joyful: return .pearlHabit
            case .tired: return .gentleRest
            case .sad: return .pearlHabit
            case .anxious: return .tinyMicroStep
            case .tense: return .untanglePrompt
            case .calm: return .pearlHabit
            }
        }
        if emotion == .tired && reasonTags.contains(.drained) {
            return .gentleRest
        }
        if let first = reasonTags.first {
            return first.defaultStrategy
        }
        return .gentleRest
    }

    static func localGuideCopy(
        for strategy: MoodFoggStrategy,
        emotion: SmartEmotionCheckIn
    ) -> (
        anchorPlaceholder: String,
        actionPlaceholder: String,
        celebrationPlaceholder: String,
        quickActionChips: [String],
        quickCelebrationChips: [String]
    ) {
        switch strategy {
        case .pearlHabit:
            let anchorHint: String = {
                switch emotion {
                case .joyful:
                    return "例：刚做成一件小事，或心里突然泛起轻快时"
                case .tense, .anxious:
                    return "例：突然收到催促消息或心里一紧时"
                case .sad:
                    return "例：感到委屈想责怪自己的那一刻"
                case .tired:
                    return "例：盯着屏幕走神发沉的时候"
                case .calm:
                    return "例：察觉到一点小波动出现时"
                }
            }()
            return (
                anchorPlaceholder: anchorHint,
                actionPlaceholder: "例：双脚踩实地面，慢呼气 3 次",
                celebrationPlaceholder: "例：轻按胸口告诉自己「我稳稳接住这一刻了」",
                quickActionChips: [
                    "合上电脑 30 秒看窗外",
                    "慢慢喝两口温水",
                    "把手放在胸口呼气 3 次",
                    "站起来松一松肩膀"
                ],
                quickCelebrationChips: [
                    "摸摸胸口长舒一口气",
                    "悄悄点头肯定自己没硬扛",
                    "嘴角轻轻翘起 2 秒"
                ]
            )

        case .tinyMicroStep:
            return (
                anchorPlaceholder: "例：正准备拖延或不敢打开这件事时",
                actionPlaceholder: "例：只打开文件写下第 1 行标题",
                celebrationPlaceholder: "例：悄悄竖起大拇指「破冰这一步很棒」",
                quickActionChips: [
                    "只打开相关页面看一眼",
                    "在草稿纸写 3 个关键词",
                    "只回 1 句简短确认",
                    "先收拾桌面 1 样东西"
                ],
                quickCelebrationChips: [
                    "轻握拳再松开为自己喝彩",
                    "默念「动起来就算赢」",
                    "喝一口水当做小仪式"
                ]
            )

        case .untanglePrompt:
            return (
                anchorPlaceholder: "例：刷不停的视频软件 / 反复弹出的消息角标",
                actionPlaceholder: "例：把手机反扣放到手臂够不着的一侧",
                celebrationPlaceholder: "例：深呼一口气「耳朵和眼睛清净多了」",
                quickActionChips: [
                    "把手机放到客厅充一会儿电",
                    "先静音群聊 1 小时",
                    "退出信息流只留空白桌面",
                    "关掉不需要的标签页"
                ],
                quickCelebrationChips: [
                    "舒展双臂感觉轻松一截",
                    "轻拍肩膀谢谢自己护住专注",
                    "闭眼安静停 3 秒"
                ]
            )

        case .gentleRest:
            let restAnchor: String = {
                switch emotion {
                case .joyful, .calm:
                    return "例：想把此刻这份轻快或安稳好好留一会儿时"
                case .tired:
                    return "例：觉得眼睛发酸、整个人没电时"
                case .sad:
                    return "例：心里一阵阵发沉想躲起来时"
                default:
                    return "例：发现自己越急越卡住的时候"
                }
            }()
            return (
                anchorPlaceholder: restAnchor,
                actionPlaceholder: "例：去洗把温水脸，或者靠着闭眼歇 3 分钟",
                celebrationPlaceholder: "例：对自己说「先照顾好自己最重要」",
                quickActionChips: [
                    "闭眼靠在椅背歇 3 分钟",
                    "倒一杯温热水捂捂手",
                    "去洗把脸透口气",
                    "换个舒服姿势发呆一会儿"
                ],
                quickCelebrationChips: [
                    "给自己一个温柔的小拥抱",
                    "允许今天先慢半拍",
                    "轻声说「辛苦啦，歇会儿」"
                ]
            )
        }
    }

    /// 正向情绪（晴空暖阳 / 晴朗微风）纯本地温和记录与留存启发
    static func positiveGuideCopy(
        for emotion: SmartEmotionCheckIn
    ) -> (
        headline: String,
        notePlaceholder: String,
        celebrationPlaceholder: String,
        quickNoteChips: [String],
        quickCelebrationChips: [String]
    ) {
        if emotion == .joyful {
            return (
                headline: "把此刻的晴空暖阳存进日记罐，日后起风时能回看微光",
                notePlaceholder: "例：刚刚把放了好久的一件小事收尾了，心里轻松不少",
                celebrationPlaceholder: "例：闭眼感受两秒「今天这一刻真不错」",
                quickNoteChips: [
                    "顺手做成了一件小事",
                    "吃到了合胃口的好东西",
                    "和喜欢的人聊得很舒服",
                    "心里突然松快亮堂起来"
                ],
                quickCelebrationChips: [
                    "嘴角扬起留住这份暖意",
                    "轻拍手心肯定自己",
                    "深呼吸把阳光存进心里"
                ]
            )
        }
        return (
            headline: "记下这份平稳微风，不用刻意兴奋，舒服待着就很好",
            notePlaceholder: "例：今天步调不急不躁，按自己的节奏过得很安心",
            celebrationPlaceholder: "例：对自己点点头「这份安稳很舒服」",
            quickNoteChips: [
                "安安静静歇了一小会儿",
                "按自己的步调稳稳往前",
                "身体和心里都没有紧绷感",
                "窗外光线很柔和"
            ],
            quickCelebrationChips: [
                "舒展肩膀深呼一口气",
                "喝口温水记住此刻安稳",
                "悄悄对今天的自己道声好"
            ]
        )
    }
}

// MARK: - 情绪气象站统计只读模型（100% 源自本机真实手选信号与记录，零兜底）

/// 情绪气象站观测周期
enum MoodAnalyticsPeriod: Int, CaseIterable, Identifiable, Codable, Sendable {
    case week = 7
    case twoWeeks = 14
    case month = 30

    var id: Int { rawValue }

    var dayCount: Int { rawValue }

    var title: String {
        switch self {
        case .week: return "近 7 天"
        case .twoWeeks: return "近 14 天"
        case .month: return "近 30 天"
        }
    }

    var shortTitle: String {
        switch self {
        case .week: return "7 天"
        case .twoWeeks: return "14 天"
        case .month: return "30 天"
        }
    }
}

/// 情绪天气统计独立映射（避免与未合并文件属性名冲突）
extension SmartEmotionCheckIn {
    /// 对应 Assets.xcassets 中的水彩天气艺术图标名
    var analyticsArtIconName: String {
        switch self {
        case .joyful: return "EmotionWeatherIconCalm"
        case .calm: return "EmotionWeatherIconCalm"
        case .tense: return "EmotionWeatherIconTense"
        case .anxious: return "EmotionWeatherIconAnxious"
        case .sad: return "EmotionWeatherIconSad"
        case .tired: return "EmotionWeatherIconTired"
        }
    }

    /// 情绪气象站统一十六进制语义主色（.joyful 使用暖琥珀金 #E5A94C）
    var analyticsAccentHex: UInt {
        switch self {
        case .joyful: return 0xE5A94C
        case .calm: return 0x3D7A5A
        case .tense: return 0xD97B34
        case .anxious: return 0x7A8EA8
        case .sad: return 0x5B86A8
        case .tired: return 0x6F877D
        }
    }

    /// 日历与分布图中的精简气象短词
    var analyticsShortWeatherName: String {
        switch self {
        case .joyful: return "暖阳"
        case .calm: return "晴"
        case .tense: return "风"
        case .anxious: return "云"
        case .sad: return "阵雨"
        case .tired: return "薄雾"
        }
    }

    /// 情绪沉重度阶梯（用于真实判断 afterMood 是否变轻量/转好）
    var analyticsHeavinessRank: Int {
        switch self {
        case .joyful: return 0
        case .calm: return 1
        case .tense, .tired: return 2
        case .anxious, .sad: return 3
        }
    }

    /// 是否属于「阴雨/低落需照顾」状态（sad / tired / anxious）
    var isLowCareMood: Bool {
        switch self {
        case .sad, .tired, .anxious:
            return true
        case .joyful, .calm, .tense:
            return false
        }
    }

    /// 6 态在气象色谱中的固定展示顺序（含暖阳与微风）
    static var analyticsOrderedCases: [SmartEmotionCheckIn] {
        [.joyful, .calm, .tense, .anxious, .sad, .tired]
    }
}

/// 单日真实情绪气象轨迹点（无记录日 latestEmotion 严格为 nil）
struct MoodDailyWeatherPoint: Identifiable, Equatable, Sendable {
    let id: String
    let date: Date
    let dayKey: String
    let latestEmotion: SmartEmotionCheckIn?
    let signalCheckInCount: Int
    let journalCount: Int
    let totalCheckInCount: Int
    let shineSealCount: Int
    let journals: [MoodReliefJournalEntry]

    var hasAnyRecord: Bool {
        latestEmotion != nil || !journals.isEmpty
    }
}

/// 5 态情绪分布统计项
struct MoodDistributionEntry: Identifiable, Equatable, Sendable {
    let id: String
    let emotion: SmartEmotionCheckIn
    let count: Int
    let ratio: Double
    let percentage: Int
}

/// 高频情绪触发原因统计项
struct MoodReasonStatEntry: Identifiable, Equatable, Sendable {
    let id: String
    let tag: MoodReasonTag
    let count: Int
    let ratio: Double
    let percentage: Int
}

/// 福格 4 招化解策略统计项
struct MoodStrategyStatEntry: Identifiable, Equatable, Sendable {
    let id: Int
    let strategy: MoodFoggStrategy
    let chosenCount: Int
    let recordedAfterCount: Int
    let improvedCount: Int
}

/// 情绪气象站周期只读快照
struct MoodAnalyticsSnapshot: Equatable, Sendable {
    let period: MoodAnalyticsPeriod
    let startDate: Date
    let endDate: Date
    let dailyPoints: [MoodDailyWeatherPoint]
    let recordedDaysCount: Int
    let totalEmotionCount: Int
    let distributions: [MoodDistributionEntry]
    let dominantEmotion: SmartEmotionCheckIn?
    let rainToSunTransitions: Int
    let topReasons: [MoodReasonStatEntry]
    let positiveReasons: [MoodReasonStatEntry]
    let negativeReasons: [MoodReasonStatEntry]
    let totalReasonMentions: Int
    let totalPositiveReasonMentions: Int
    let totalNegativeReasonMentions: Int
    let strategyStats: [MoodStrategyStatEntry]
    let totalStrategyChosenCount: Int
    let totalStrategyImprovedCount: Int
    let lowMoodSelfCareSealCount: Int
    let lowMoodDaysCount: Int
    let journalCountInPeriod: Int
    let totalJournalCountAllTime: Int

    var hasAnyData: Bool {
        totalEmotionCount > 0 || journalCountInPeriod > 0
    }
}

