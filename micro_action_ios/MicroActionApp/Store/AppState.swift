import Foundation
import SwiftUI
@preconcurrency import UserNotifications

enum PlanSmartView: String, CaseIterable, Identifiable {
    case all = "全部"
    case today = "今天"
    case upcoming = "即将"
    case easy = "很好处理"
    var id: String { rawValue }
}

enum PlanSortMode: String, CaseIterable, Identifiable {
    case newest = "最新添加"
    case foggScore = "轻装评分"
    case manual = "手动顺序"
    var id: String { rawValue }
}

enum HabitSortMode: String, CaseIterable, Identifiable {
    case defaultOrder = "默认顺位"
    case foggScore = "轻装评分"
    var id: String { rawValue }
}

struct PlanUndoToast: Equatable {
    enum UndoKind: Equatable {
        case completion(planId: String, shineRecordId: String?)
        case deletion(snapshot: DeletedSubPlanSnapshot)
    }
    let id: Int
    let message: String
    let canCelebrate: Bool
    let celebrateTitle: String?
    let shineRecordId: String?
    let undoKind: UndoKind
}

/// 挂起待确认盖章的庆祝提交（未完成 -> 完成时绝不提前写库，直到用户在庆祝海报上盖章确认）
enum PendingCelebrationCommit: Equatable, Sendable {
    case plan(id: String, isPro: Bool)
    case habit(id: String, isPro: Bool)
    case anchorAll(anchorId: String, isPro: Bool)
    case anchorSelection(anchorId: String, planIds: [String], habitIds: [String], isPro: Bool)
    case anchorNaturalRecall(anchorId: String, planIds: [String], habitIds: [String], isPro: Bool)
    case flashBlitz(planIds: [String], customTitles: [String], summaryTitle: String, isPro: Bool)
    case free(title: String, sourceKind: ShineSourceKind)
}

/// 删除子任务时的轻量撤销快照
struct DeletedSubPlanSnapshot: Equatable {
    let rootSubPlan: PlanItem
    let removedPlans: [PlanItem]
    let removedAnchorBindings: [(anchorId: String, planId: String)]

    static func == (lhs: DeletedSubPlanSnapshot, rhs: DeletedSubPlanSnapshot) -> Bool {
        lhs.rootSubPlan.id == rhs.rootSubPlan.id && lhs.removedPlans == rhs.removedPlans
    }
}

/// 小圆雀情绪状态雷达来源（严格诚实标识：未配 Key 绝不假装 AI）
enum BirdMoodRadarSource: Equatable, Sendable {
    case localPerception
    case aiPerception

    var badgeText: String {
        switch self {
        case .localPerception: return "小圆雀观察 · 本地感知"
        case .aiPerception: return "小圆雀 AI 感知"
        }
    }
}

/// 小圆雀情绪状态雷达快照
struct BirdMoodRadarSnapshot: Equatable, Sendable {
    let statusLabel: String
    let pose: CanopyBirdPose
    let whisper: String
    let actionTitle: String
    let primaryIntent: CompanionPrimaryIntent
    let targetPlanId: String?
    let source: BirdMoodRadarSource
    let updatedAtMs: Int64
}

/// 应用全局核心状态引擎（待盖章延迟落库、统一每步精美庆祝、纯嵌套子任务、8 维智能反焦虑、双模外观、苹果生态与 Widget 同步）
@MainActor
final class AppState: ObservableObject {
    @Published var plans: [PlanItem] = []
    @Published var habits: [HabitItem] = []
    @Published var anchors: [AnchorItem] = []
    @Published var shineRecords: [ShineRecord] = []
    @Published var customAffirmations: [String] = []

    @Published var rainbowRatio: Int = 65
    @Published var fortuneRatio: Int = 25
    @Published var aiRatio: Int = 0
    @Published var soundEnabled: Bool = true
    @Published var aiPersona: AiCelebrationPersona = .sweetBestie
    @Published var themeSkin: CelebrationThemeSkin = .emerald
    @Published var soundPack: CelebrationSoundPack = .crystalBell
    @Published var autoCalendarFootprint: Bool = true
    @Published var twoWayRemindersSync: Bool = false
    @Published var isCelebrationRandomStyle: Bool = false
    @Published var fixedCelebrationStyleIndex: Int = 2
    @Published var enableAiCelebrationPraise: Bool = false
    /// 全站强制走盖章庆祝仪式，禁止跳过庆祝直勾落库（保留字段签名以兼容既有调用）
    @Published var preferInstantPlanComplete: Bool = false
    /// 键盘行内/吸底输入激活状态（激活时自动隐藏底部浮动 TabBar，防止遮挡输入条）
    @Published var isInlineKeyboardEditing: Bool = false
    @Published var planSortMode: PlanSortMode = .newest
    @Published var habitSortMode: HabitSortMode = .defaultOrder
    @Published var activePlanUndoToast: PlanUndoToast? = nil

    /// 外观模式（跟随系统 / 清晨森雾 / 深森月夜）
    @Published var appearanceMode: AppAppearanceMode = .system
    /// 庆祝节奏模式（默认每次小事完成均展开精装手帐收藏卡 2.0）
    @Published var celebrationRhythmMode: CelebrationRhythmMode = .alwaysFull
    /// 庆祝海报布局样式（默认春风花瓣版：上下动静分区 + 92pt 暖陶长按圆印章绽放烟花气泡）
    @Published var celebrationLayoutStyle: CelebrationLayoutStyle = .classicFirework
    /// 庆祝语料来源模式（默认 0ms 直读内置万条四大独立分片）
    @Published var quoteSourceMode: QuoteSourceMode = .localOnly
    /// 非强制「今日电量」2 档柔光自校准（轻盈 3 槽位 / 低电量 1 槽位极简专注）
    @Published var dailyEnergyLevel: DailyEnergyLevel = .light
    /// 提升至全局的小圆雀低电量单事护盾旁路标记（支持跨 Tab 一键切回单事护盾）
    @Published var isLowEnergyShieldBypassed: Bool = false
    /// Build 20 低电量森林庇护所：主动休息态与跨日同步键、低电量点选置顶愿望 ID
    @Published var isLowEnergyResting: Bool = false
    var lowEnergyRestingDayKey: String = ""
    @Published var lowEnergyPinnedPlanId: String? = nil
    /// 首次双池升级引导条显示状态
    @Published var needsDualPoolMigrationGuide: Bool = false

    /// 愿望置入今日小木盘的结果
    enum DeskPlacementResult: Equatable {
        case placed
        case alreadyOnDesk
        case needsStarterStep(plan: PlanItem)
        case deskFull(currentDeskPlans: [PlanItem], capacity: Int)
    }

    /// 愿望预约排入明日小木盘的结果
    enum TomorrowDeskScheduleResult: Equatable {
        case scheduled
        case alreadyScheduled
        case needsStarterStep
        case deskFull(capacity: Int)
        case ineligible
    }

    /// 明日安排候选条目（统一携带透明真实评分、今日未完来源标记与大任务门禁状态）
    struct TomorrowDeskCandidate: Identifiable, Equatable, Sendable {
        let plan: PlanItem
        let score: TomorrowRecommendScore
        let isFromTodayDesk: Bool
        let needsGate: Bool

        var id: String { plan.id }
    }

    /// 明日安排变更前快照（精确记录变更前各受影响任务的原始 deskDateKey，用于一键撤销）
    struct TomorrowDeskSnapshot: Equatable, Sendable {
        let originalDeskDateKeys: [String: String?]
    }

    /// 明日一键智能推荐落盘结果
    struct TomorrowRecommendApplyResult: Equatable, Sendable {
        let appliedIds: [String]
        let addedIds: [String]
        let isBatchSwap: Bool
        let cycledToStart: Bool
        let snapshot: TomorrowDeskSnapshot?
    }

    /// 「今日未完 → 全部挪到明天」批量结果
    struct TomorrowTodayMoveResult: Equatable, Sendable {
        let movedIds: [String]
        let blockedIds: [String]
        let remainingCount: Int
        let snapshot: TomorrowDeskSnapshot?
    }

    /// 内置 18 条全场景高喜悦与防社死/睡前微动作（与 CelebrationRitualScene 完全同源）
    static let defaultCelebrationRituals: [String] = CelebrationRitualScene.all.presetRituals

    @Published var enabledCelebrationRituals: [String] = AppState.defaultCelebrationRituals
    @Published var customCelebrationRituals: [String] = []
    @Published var isCelebrationRitualRandom: Bool = true
    @Published var fixedCelebrationRitual: String = AppState.defaultCelebrationRituals[0]
    @Published var celebrationRitualScene: CelebrationRitualScene = .all
    @Published var previewRitualText: String? = nil
    @Published var oldKnots: [OldKnotRecord] = []
    @Published var focusMaps: [FocusMapSession] = []
    @Published var pendingBirdVentingDraft: String? = nil
    @Published var shouldPresentBirdVenting: Bool = false
    @Published var activeFoggToolSheet: FoggToolSheetRoute? = nil
    @Published var showAiConfigPrompt: Bool = false

    // MARK: - Build 20：情绪天气柔光承接与 AI 智能增强缓存/单飞状态
    @Published var activeEmotionWeatherCare: SmartEmotionCheckIn? = nil
    @Published var aiSmartEnhancementEnabled: Bool = true {
        didSet {
            defaults.set(aiSmartEnhancementEnabled, forKey: Self.aiSmartEnhancementEnabledKey)
            if !aiSmartEnhancementEnabled {
                cancelAndResetAiEnhancements()
            }
        }
    }
    @Published var aiNowRerankMap: [String: AiNowRerankItem] = [:]
    @Published var isLoadingAiNowRerank: Bool = false
    @Published var aiTomorrowPick: AiTomorrowPickResult? = nil
    @Published var isLoadingAiTomorrowPick: Bool = false
    @Published var aiTomorrowError: String? = nil
    @Published var aiGoodnightCare: AiGoodnightCareResult? = nil
    @Published var isLoadingAiGoodnightCare: Bool = false
    @Published var aiEmotionWhisper: String? = nil
    @Published var isLoadingAiEmotionWhisper: Bool = false
    @Published var aiEmotionWhisperError: String? = nil

    var aiNowInFlightFingerprint: String? = nil
    var aiTomorrowInFlightFingerprint: String? = nil
    var aiGoodnightInFlightFingerprint: String? = nil
    var aiEmotionWhisperInFlightKey: String? = nil
    var aiTroubleshootInFlightTasks: [String: Task<Result<AiTroubleshootStepsResult, Error>, Never>] = [:]
    var lastAutoBirdRadarPeriodKey: String? = nil

    // MARK: - 情绪手记与私密化解状态（纯内存 AI 缓存，绝不写入 UserDefaults）
    @Published var moodJournalEntries: [MoodReliefJournalEntry] = []
    @Published var shouldPresentMoodReliefSheet: Bool = false
    @Published var pendingMoodReliefEmotion: SmartEmotionCheckIn? = nil
    @Published var shouldPresentMoodJournalHistory: Bool = false
    var pendingMoodReliefCelebration: (emotion: SmartEmotionCheckIn, title: String)? = nil

    struct AiMoodReliefMemoryEntry {
        let result: AiMoodFoggReliefResult
        let ts: Int64
    }
    var aiMoodReliefMemoryCache: [String: AiMoodReliefMemoryEntry] = [:]
    var aiMoodReliefInFlightTask: Task<Result<AiMoodFoggReliefResult, Error>, Never>? = nil
    var aiMoodReliefInFlightKey: String? = nil

    var todayDeskCapacity: Int {
        dailyEnergyLevel.deskCapacity
    }

    var isAiApiConfigured: Bool {
        deepSeek.isApiConfigured
    }

    @discardableResult
    func requireAiApiConfigured() -> Bool {
        if isAiApiConfigured { return true }
        showAiConfigPrompt = true
        return false
    }

    /// 缓存排序后的列表与父子树索引
    @Published private(set) var ongoingPlans: [PlanItem] = []
    @Published private(set) var topLevelOngoingPlans: [PlanItem] = []
    @Published private(set) var todayDeskPlans: [PlanItem] = []
    @Published private(set) var yesterdayCarryoverPlans: [PlanItem] = []
    @Published private(set) var greenhousePlans: [PlanItem] = []
    @Published private(set) var dueResurfacePlans: [PlanItem] = []
    @Published private(set) var sleepingCapsulePlans: [PlanItem] = []
    @Published private(set) var mainContradictionPlans: [PlanItem] = []
    @Published private(set) var normalOngoingPlans: [PlanItem] = []
    @Published private(set) var completedPlans: [PlanItem] = []
    @Published private(set) var archivedPlans: [PlanItem] = []
    @Published private(set) var activeHabits: [HabitItem] = []
    @Published private(set) var coreHabits: [HabitItem] = []
    @Published private(set) var normalActiveHabits: [HabitItem] = []
    @Published private(set) var stoppedHabits: [HabitItem] = []
    @Published private(set) var todayShineCount: Int = 0
    @Published private(set) var todayShineSteps: Int = 0
    @Published private(set) var todayCheckedHabitsCount: Int = 0
    @Published private(set) var todayDeskCompletedItems: [PlanItem] = []
    @Published private(set) var todayGreenhouseCompletedItems: [PlanItem] = []
    @Published private(set) var nextUpcomingAnchorIdCache: String? = nil
    @Published private(set) var shineMonthIndex: ShineMonthIndex = .empty
    @Published var newlyUnlockedCollectible: EcoCollectibleState? = nil

    var totalShineSteps: Int {
        shineMonthIndex.totalWeightedSteps
    }

    /// 顶层全局庆祝海报载荷与挂起提交（盖章确认才真正完成落库）
    @Published var activeCelebration: CelebrationPayload? = nil
    @Published private(set) var pendingCelebrationCommit: PendingCelebrationCommit? = nil
    /// 底部轻盈 L1 浮条载荷（保留属性兼容旧结构，主路径统一走精美海报）
    @Published var activeMicroToast: MicroShineToastPayload? = nil
    /// 露珠吸收脉动计数（驱动顶部三时段场景 L1/L2/L3 轻盈回弹）
    @Published var dewdropPulseCounter: Int = 0
    /// 最近一次完成或盖章触发的飞行露珠事件
    @Published var dewdropFlightSignal: Int = 0
    /// 本次飞行露珠是否使用暖金高光色（L2/L3 盖章封存瞬间触发暖金露珠，绝不抢跑遮脸）
    @Published var dewdropFlightWarmTone: Bool = false
    /// 今日是否已计过成长树晨光步数（每日至多记 1 步，防无限刷步）
    @Published private(set) var lastMorningLightCreditDayKey: String = ""
    /// 老用户历史 100 步规则已解锁树木保底数量（仅迁移保护，绝不锁回旧树）
    @Published private(set) var legacyUnlockedTreeFloor: Int = 0
    /// 四季松弛签真实集邮记录 ID 集合
    @Published private(set) var collectedFortuneIds: Set<String> = []
    /// 小圆雀当前佩戴信物 ID
    @Published private(set) var equippedBirdTokenId: String? = nil

    /// 8 维智能反焦虑与自我关怀陪伴当前悬浮提示与弹窗状态
    @Published var activeCompanionGuidance: CompanionGuidance? = nil
    @Published private(set) var latestCompanionAssessment: CompanionAssessment? = nil
    @Published private(set) var birdMoodRadar: BirdMoodRadarSnapshot? = nil
    @Published private(set) var isRefreshingBirdRadar: Bool = false
    @Published var birdRadarErrorMessage: String? = nil
    @Published var showSoftResetCard: Bool = false
    @Published var softResetGapDays: Int = 0
    @Published var showSelfCompassionBreak: Bool = false
    @Published var selfCompassionInitialStep: Int = 0

    #if DEBUG
    /// 单进程热切 UI 快照时递增，用于触发根视图无残余刷新
    @Published var snapshotRenderEpoch: Int = 0
    #endif

    /// Pro 会员付费墙及上下文
    @Published var showProPaywall: Bool = false
    @Published var proPaywallContext: ProPaywallContext = .general

    func presentProPaywall(context: ProPaywallContext = .general) {
        proPaywallContext = context
        showProPaywall = true
    }

    @Published var pendingOpenedAnchorId: String? = nil
    @Published var pendingOpenedPlanId: String? = nil
    @Published var lastCreatedAnchorId: String? = nil
    @Published var pendingLocatePlanId: String? = nil
    @Published var pendingLocateHabitId: String? = nil
    @Published var pendingAnalyticsSegment: String? = nil

    // MARK: - Build 15 智能融合「此刻」：本地操作观察、状态推测与自动低电量护盾
    /// 仅保存在本机的近期操作信号（不写入备份、不上传）
    @Published var smartSignals: [SmartNowSignal] = []
    /// 是否允许在检测到明显疲劳/超载信号时自动切入低电量护盾
    @Published var autoLowEnergyEnabled: Bool = true
    /// 今日的低电量是否由自动护盾切入（用户手动切回轻盈后立即清除）
    @Published var autoLowEnergyActivated: Bool = false
    /// 是否允许基于真实状态的本地温柔提醒
    @Published var smartNudgeEnabled: Bool = true
    /// 今日已展示过的本地温柔提醒 ID（换日即清空）
    @Published var smartNudgeSeen: [String] = []
    /// 当前要在主界面顶部轻量呈现的温柔提醒（用户可划走或照做）
    @Published var activeSmartNudge: SmartNowNudge? = nil
    /// 统一融合面板「此刻」的展示状态
    @Published var showFusedNowSheet: Bool = false
    @Published var fusedNowInitialChannel: FusedNowChannel = .now
    @Published var fusedNowInitialDeclutterScope: DeclutterScope = .plans
    @Published var fusedNowInitialDeclutterTab: DeclutterWorkspaceTab? = nil
    @Published var fusedNowInitialPinnedActionId: String? = nil

    func presentFusedNow(
        channel: FusedNowChannel = .now,
        declutterScope: DeclutterScope = .plans,
        declutterTab: DeclutterWorkspaceTab? = nil,
        initialPinnedActionId: String? = nil
    ) {
        fusedNowInitialChannel = channel
        fusedNowInitialDeclutterScope = declutterScope
        fusedNowInitialDeclutterTab = declutterTab
        fusedNowInitialPinnedActionId = initialPinnedActionId
        if channel == .declutter {
            markPlanningExplorationActivity()
        }
        dismissSmartNudge()
        showFusedNowSheet = true
    }
    /// 当前前台会话开始时间（用于判断短促反复打开）
    var smartForegroundAtMs: Int64? = nil
    /// 最近一次记录前台事件的时间（用于 15 秒冷启/切回节流去重）
    var smartLastForegroundRecordedMs: Int64? = nil
    /// 用户点「还好」后的 30 分钟强制平稳保护截止时间
    @Published var calmOverrideUntilMs: Int64? = nil
    /// 当日「稍后再看」跳过沉底的行动 ID 顺序记录（按划走先后追加，跨天自动清空）
    @Published var smartDeferredActionIds: [String] = []
    /// 当日跳过记录对应的本地日期 Key（YYYY-MM-DD）
    var smartDeferredDayKey: String = ""
    /// 底栏 Tab 乒乓折返追踪缓冲区（仅 8 秒内同对页面往返 >= 3 次且无交互才记一次犹豫）
    var smartTabSwitchBuffer: [(from: String, to: String, timestampMs: Int64)] = []
    /// 明日三件事独立容量（默认 3，仅在明日页允许用户主动切 1/3，与今晚今日低电量完全解耦）
    @Published private(set) var tomorrowDeskCapacityValue: Int = 3

    @Published var cachedAnalyticsReport: AiAnalyticsReport? = nil
    @Published var cachedAnalyticsTimestamp: Int64? = nil
    @Published var isAnalyzingOverview: Bool = false
    @Published var analyticsErrorMessage: String? = nil

    private let store: LocalStoreService
    let moodJournalStore: MoodJournalStoreService
    /// 同一模块内的 AppState+SmartNow / AppState+AiEnhancements 扩展需要读取本地偏好键与 AI 服务
    let defaults: UserDefaults
    private let quoteService = QuoteNetworkService()
    let deepSeek = DeepSeekService()
    private var celebrationSeq: Int = 0
    private var toastSeq: Int = 0
    private var anchorNotifObserver: NSObjectProtocol?
    @Published private(set) var lastCelebrationAtMs: Int64? = nil
    private var completedSubStepTitlesToday: [String] = []
    private var recentPraiseTemplateIds: [String] = []
    private var recentFortuneIds: [String] = []

    private var planByIdCache: [String: PlanItem] = [:]
    private var directSubsCache: [String: [PlanItem]] = [:]
    private var subProgressCache: [String: (completed: Int, total: Int)] = [:]
    private var foggScoreCache: [String: PlanFoggScoreBreakdown] = [:]
    private var boundAnchorCountCache: [String: Int] = [:]
    private var habitFoggScoreCache: [String: HabitFoggScoreBreakdown] = [:]
    private var habitBoundAnchorCountCache: [String: Int] = [:]
    private var habitTodayCountCache: [String: Int] = [:]
    private var habitLastCompleteMsCache: [String: Int64] = [:]
    private var planStaleDaysCache: [String: Int] = [:]
    private var todayShineDayKey: String = ""
    var lastBirdAiFetchAtMs: Int64 = 0

    static let birdRadarCacheTtlMs: Int64 = 30 * 60 * 1000
    static let aiSmartEnhancementEnabledKey = "micro_ai_smart_enhancement_enabled_v1"
    private static let analyticsCacheKey = "micro_action_cached_ai_report_v1"
    private static let analyticsTimeKey = "micro_action_cached_ai_report_ts_v1"
    private static let quoteSourceModeKey = "micro_quote_source_mode_v2"
    private static let celebrationLayoutKey = "micro_celebration_layout_style_v1"
    private static let celebrationLayoutMigratedV2Key = "micro_celebration_layout_migrated_v2"
    private static let celebrationRhythmKey = "micro_celebration_rhythm_mode_v2"
    private static let celebrationRhythmLockedV3Key = "micro_celebration_rhythm_locked_v3"
    private static let builtinHabitsSeededV1Key = "micro_builtin_habits_seeded_v1"
    private static let builtinHabitPinUnlockedV1Key = "micro_builtin_habit_pin_unlocked_v1"
    private static let appearanceModeKey = "micro_appearance_mode_v1"
    static let dailyEnergyKey = "micro_daily_energy_level_v1"
    static let dailyEnergyDateKey = "micro_daily_energy_date_v1"
    private static let tomorrowDeskCapacityKey = "micro_tomorrow_desk_capacity_v1"
    private static let tomorrowDeskCapacityDateKey = "micro_tomorrow_desk_capacity_date_v1"
    private static let lastMorningLightCreditDayKeyName = "micro_last_morning_light_credit_day_v1"
    private static let legacyTreeFloorKey = "micro_legacy_unlocked_tree_floor_v1"
    private static let collectedFortuneIdsKey = "micro_collected_fortune_ids_v1"
    private static let equippedBirdTokenKey = "micro_equipped_bird_token_id_v1"
    private static let enableAiCelebrationPraiseKey = "micro_enable_ai_celebration_praise_v2"
    private static let aiPraiseCacheKey = "micro_ai_praise_cache_v1"
    private static let aiPlanDiagnosisCacheKey = "micro_ai_plan_diagnosis_cache_v1"
    static let birdAiRadarCacheKey = "micro_bird_ai_radar_cache_v1"
    private static let analyticsDataHashKey = "micro_ai_report_hash_v1"
    private static let preferInstantPlanCompleteKey = "micro_prefer_instant_plan_complete_v1"
    private static let planSortModeKey = "micro_plan_sort_mode_v2"
    private static let habitSortModeKey = "micro_habit_sort_mode_v1"
    private static let dualPoolMigratedKey = "micro_dual_pool_migrated_v1"
    private static let lastAutoDeskPopulateDateKey = "micro_last_auto_desk_populate_date_v1"
    private static let celebrationRitualsJoyMergedKey = "micro_celebration_rituals_joy_merged_v1"
    private static let celebrationRitualSceneKey = "celebration_ritual_scene_v1"

    private struct CachedPraiseEntry: Codable {
        let text: String
        let ts: Int64
    }

    private struct CachedDiagnosisEntry: Codable {
        let fingerprint: String
        let diagnosis: SinglePlanDiagnosis
        let ts: Int64
    }

    struct PersistedBirdAiCache: Codable {
        let statusLabel: String
        let poseRaw: String
        let whisper: String
        let actionTitle: String
        let intentRaw: String
        let targetPlanId: String?
        let updatedAtMs: Int64
    }

    init(
        store: LocalStoreService = LocalStoreService(),
        defaults: UserDefaults = .standard,
        preloadNetwork: Bool = true,
        moodJournalStore: MoodJournalStoreService = MoodJournalStoreService()
    ) {
        self.store = store
        self.moodJournalStore = moodJournalStore
        self.defaults = defaults
        self.moodJournalEntries = moodJournalStore.load()
        if defaults.object(forKey: Self.aiSmartEnhancementEnabledKey) != nil {
            self.aiSmartEnhancementEnabled = defaults.bool(forKey: Self.aiSmartEnhancementEnabledKey)
        } else {
            self.aiSmartEnhancementEnabled = true
        }
        if let savedFortune = defaults.object(forKey: "celebration_fortune_ratio_v1") as? Int {
            self.fortuneRatio = savedFortune
        }
        if let savedRandStyle = defaults.object(forKey: "celebration_random_style") as? Bool {
            self.isCelebrationRandomStyle = savedRandStyle
        }
        if let savedFixedIdx = defaults.object(forKey: "celebration_fixed_style_idx") as? Int {
            self.fixedCelebrationStyleIndex = savedFixedIdx
        }
        if defaults.object(forKey: Self.enableAiCelebrationPraiseKey) != nil {
            self.enableAiCelebrationPraise = defaults.bool(forKey: Self.enableAiCelebrationPraiseKey)
        }
        self.preferInstantPlanComplete = false
        defaults.set(false, forKey: Self.preferInstantPlanCompleteKey)
        if let rawSort = defaults.string(forKey: Self.planSortModeKey),
           let savedSort = PlanSortMode(rawValue: rawSort) {
            self.planSortMode = savedSort
        }
        if let rawHabitSort = defaults.string(forKey: Self.habitSortModeKey),
           let savedHabitSort = HabitSortMode(rawValue: rawHabitSort) {
            self.habitSortMode = savedHabitSort
        }
        if let savedEnabledRituals = defaults.stringArray(forKey: "celebration_enabled_rituals_v2") {
            var merged = savedEnabledRituals
            if !defaults.bool(forKey: Self.celebrationRitualsJoyMergedKey) {
                let extra = Self.defaultCelebrationRituals.filter { !merged.contains($0) }
                if !extra.isEmpty {
                    merged = extra + merged
                }
                defaults.set(merged, forKey: "celebration_enabled_rituals_v2")
                defaults.set(true, forKey: Self.celebrationRitualsJoyMergedKey)
            }
            self.enabledCelebrationRituals = merged
        } else {
            defaults.set(true, forKey: Self.celebrationRitualsJoyMergedKey)
        }
        if let savedCustomRituals = defaults.stringArray(forKey: "celebration_custom_rituals") {
            self.customCelebrationRituals = savedCustomRituals
        }
        if let savedRitualRand = defaults.object(forKey: "celebration_ritual_random") as? Bool {
            self.isCelebrationRitualRandom = savedRitualRand
        }
        if let savedFixedRitual = defaults.string(forKey: "celebration_fixed_ritual_v2") {
            self.fixedCelebrationRitual = savedFixedRitual
        }
        if let rawScene = defaults.string(forKey: Self.celebrationRitualSceneKey),
           let savedScene = CelebrationRitualScene(rawValue: rawScene) {
            self.celebrationRitualScene = savedScene
        }
        if let rawMode = defaults.string(forKey: Self.quoteSourceModeKey),
           let savedMode = QuoteSourceMode(rawValue: rawMode) {
            self.quoteSourceMode = savedMode
        }
        if let rawLayout = defaults.string(forKey: Self.celebrationLayoutKey) {
            self.celebrationLayoutStyle = CelebrationLayoutStyle(fromRawCompat: rawLayout)
        }
        if let rawRhythm = defaults.string(forKey: Self.celebrationRhythmKey),
           let savedRhythm = CelebrationRhythmMode(rawValue: rawRhythm) {
            self.celebrationRhythmMode = savedRhythm
        }
        if let rawAppearance = defaults.string(forKey: Self.appearanceModeKey),
           let savedAppearance = AppAppearanceMode(rawValue: rawAppearance) {
            self.appearanceMode = savedAppearance
        }
        let todayKey = GentleCompanionEngine.formatLocalDayKey(Int64(Date().timeIntervalSince1970 * 1000))
        if defaults.string(forKey: Self.dailyEnergyDateKey) == todayKey,
           let rawEnergy = defaults.string(forKey: Self.dailyEnergyKey),
           let savedEnergy = DailyEnergyLevel(rawValue: rawEnergy) {
            self.dailyEnergyLevel = savedEnergy
        }
        self.autoLowEnergyEnabled = defaults.object(forKey: SmartNowStore.autoLowEnergyKey) as? Bool ?? true
        self.smartNudgeEnabled = defaults.object(forKey: SmartNowStore.nudgeEnabledKey) as? Bool ?? true
        let rawAutoFlag = defaults.string(forKey: SmartNowStore.autoLowEnergyFlagKey) ?? ""
        self.autoLowEnergyActivated = rawAutoFlag == "\(todayKey)|\(dailyEnergyLevel.rawValue)"
        self.smartSignals = SmartNowStore.loadSignals(from: defaults)
        self.calmOverrideUntilMs = SmartNowStore.loadCalmOverrideUntilMs(from: defaults)
        let tomorrowKey = GentleCompanionEngine.formatLocalDayKey(
            Int64((Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) ?? Date().addingTimeInterval(86_400)).timeIntervalSince1970 * 1000)
        )
        if defaults.string(forKey: Self.tomorrowDeskCapacityDateKey) == tomorrowKey {
            let savedTomorrowCap = defaults.integer(forKey: Self.tomorrowDeskCapacityKey)
            self.tomorrowDeskCapacityValue = (savedTomorrowCap == 1 || savedTomorrowCap == 3) ? savedTomorrowCap : 3
        } else {
            self.tomorrowDeskCapacityValue = 3
        }
        let rawSeen = defaults.stringArray(forKey: SmartNowStore.nudgeSeenKey) ?? []
        self.smartNudgeSeen = rawSeen.filter { $0.hasPrefix(todayKey + "|") }
        let savedDeferredDay = defaults.string(forKey: SmartNowStore.deferredDayKey) ?? ""
        if savedDeferredDay == todayKey {
            self.smartDeferredDayKey = todayKey
            self.smartDeferredActionIds = defaults.stringArray(forKey: SmartNowStore.deferredIdsKey) ?? []
        } else {
            self.smartDeferredDayKey = todayKey
            self.smartDeferredActionIds = []
            if !savedDeferredDay.isEmpty {
                defaults.removeObject(forKey: SmartNowStore.deferredIdsKey)
                defaults.set(todayKey, forKey: SmartNowStore.deferredDayKey)
            }
        }
        loadFromDisk()
        #if DEBUG
        let skipLayoutMigration = UISnapshotLaunchConfig.isEnabled
        #else
        let skipLayoutMigration = false
        #endif
        if !skipLayoutMigration {
            var needsMigrationPersist = false
            if !defaults.bool(forKey: Self.celebrationLayoutMigratedV2Key) {
                self.celebrationLayoutStyle = .classicFirework
                defaults.set(CelebrationLayoutStyle.classicFirework.rawValue, forKey: Self.celebrationLayoutKey)
                defaults.set(true, forKey: Self.celebrationLayoutMigratedV2Key)
                needsMigrationPersist = true
            }
            if !defaults.bool(forKey: Self.celebrationRhythmLockedV3Key) {
                self.celebrationRhythmMode = .alwaysFull
                defaults.set(CelebrationRhythmMode.alwaysFull.rawValue, forKey: Self.celebrationRhythmKey)
                defaults.set(true, forKey: Self.celebrationRhythmLockedV3Key)
                needsMigrationPersist = true
            }
            if !defaults.bool(forKey: Self.builtinHabitPinUnlockedV1Key) {
                for i in habits.indices where HabitItem.isBuiltinLockedId(habits[i].id) && habits[i].isPinned {
                    habits[i].isPinned = false
                    needsMigrationPersist = true
                }
                defaults.set(true, forKey: Self.builtinHabitPinUnlockedV1Key)
            }
            if needsMigrationPersist {
                persist()
            }
        }
        // 统一锁定每步精美庆祝节奏
        self.celebrationRhythmMode = .alwaysFull
        defaults.set(CelebrationRhythmMode.alwaysFull.rawValue, forKey: Self.celebrationRhythmKey)
        self.lastMorningLightCreditDayKey = defaults.string(forKey: Self.lastMorningLightCreditDayKeyName) ?? ""
        if defaults.object(forKey: Self.legacyTreeFloorKey) != nil {
            self.legacyUnlockedTreeFloor = max(0, defaults.integer(forKey: Self.legacyTreeFloorKey))
        } else if shineRecords.count > 100 {
            let legacyTrees = ((shineRecords.count - 1) / 100) + 1
            self.legacyUnlockedTreeFloor = legacyTrees
            defaults.set(legacyTrees, forKey: Self.legacyTreeFloorKey)
        }
        if let savedFortunes = defaults.stringArray(forKey: Self.collectedFortuneIdsKey) {
            self.collectedFortuneIds = Set(savedFortunes)
        }
        self.equippedBirdTokenId = defaults.string(forKey: Self.equippedBirdTokenKey)
        loadCachedAnalytics()
        loadPersistedBirdAiCache()
        #if DEBUG
        let shouldAutoPopulateDesk = !UISnapshotLaunchConfig.isEnabled
        #else
        let shouldAutoPopulateDesk = true
        #endif
        if shouldAutoPopulateDesk {
            _ = autoPopulateTodayDeskIfNeeded()
        }
        syncWidgetSnapshot()
        refreshCompanionAssessment()

        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled {
            if let mode = UISnapshotLaunchConfig.appearanceMode {
                self.appearanceMode = mode
            }
            if let seed = UISnapshotLaunchConfig.seedMode {
                applySnapshotSeed(seed, targetScene: UISnapshotLaunchConfig.scene)
            }
        }
        let effectivePreload = preloadNetwork && !UISnapshotLaunchConfig.isEnabled
        #else
        let effectivePreload = preloadNetwork
        #endif

        if effectivePreload {
            if let pending = AppleEcoService.shared.consumePendingAnchorId() {
                self.pendingOpenedAnchorId = pending
            }
            anchorNotifObserver = NotificationCenter.default.addObserver(
                forName: AppleEcoService.didTapAnchorNotification,
                object: nil,
                queue: .main
            ) { [weak self] notif in
                guard let id = notif.userInfo?["anchorId"] as? String else { return }
                Task { @MainActor in
                    self?.pendingOpenedAnchorId = id
                }
            }
            let preferOnline = (quoteSourceMode == .onlineFirst)
            Task { await quoteService.warmUp(preferOnline: preferOnline) }
            refreshAnchorNotificationsSoon()
            smartRebuildAndReschedule(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
            if twoWayRemindersSync {
                AppleEcoService.shared.startObservingReminderChanges { [weak self] in
                    Task { @MainActor in
                        await self?.syncWithAppleReminders()
                    }
                }
            }
        }
    }

    // MARK: - 持久化

    private func deduplicateById<T: Identifiable>(_ items: [T]) -> [T] {
        var seen = Set<T.ID>()
        var result: [T] = []
        result.reserveCapacity(items.count)
        for item in items {
            if seen.insert(item.id).inserted {
                result.append(item)
            }
        }
        return result
    }

    private func loadFromDisk() {
        let data = store.load()
        plans = deduplicateById(data.plans)
        habits = deduplicateById(data.habits)
        anchors = sortAnchorsByDayTime(deduplicateById(data.anchors))
        shineRecords = data.shineRecords
        shineMonthIndex = ShineMonthIndex.build(from: shineRecords)
        customAffirmations = data.customAffirmations
        aiRatio = 0

        let storedFortune = defaults.object(forKey: "celebration_fortune_ratio_v1") as? Int
        let loadedFortune = max(0, min(100, data.fortuneRatio ?? storedFortune ?? 25))
        let rawRainbow = (data.aiRatio > 0 && data.rainbowRatio == 0) ? 65 : max(0, min(100, data.rainbowRatio))
        fortuneRatio = loadedFortune
        rainbowRatio = min(rawRainbow, 100 - loadedFortune)

        soundEnabled = data.soundEnabled
        SensoryFeedbackService.shared.chargeSoundEnabled = data.soundEnabled

        aiPersona = data.aiPersona
        themeSkin = data.themeSkin
        soundPack = data.soundPack
        autoCalendarFootprint = data.autoCalendarFootprint
        twoWayRemindersSync = data.twoWayRemindersSync

        celebrationRhythmMode = .alwaysFull
        if let layoutRaw = data.celebrationLayoutStyleRaw {
            celebrationLayoutStyle = CelebrationLayoutStyle(fromRawCompat: layoutRaw)
        }
        if let appearRaw = data.appearanceModeRaw, let a = AppAppearanceMode(rawValue: appearRaw) {
            appearanceMode = a
        }
        if let sceneRaw = data.celebrationRitualSceneRaw, let scene = CelebrationRitualScene(rawValue: sceneRaw) {
            celebrationRitualScene = scene
        }
        oldKnots = deduplicateById(data.oldKnots ?? [])
        focusMaps = deduplicateById(data.focusMaps ?? [])

        ensureBuiltinCoreHabits()
        rebuildCaches()
        syncWidgetSnapshot()
    }

    private func ensureBuiltinCoreHabits(forceBuiltin: Bool = false) {
        let builtins: [(id: String, name: String, legacyName: String, starter: String)] = [
            (
                HabitItem.builtinCelebrateId,
                "为自己庆祝一次",
                "每天为自己庆祝一次",
                "做完任何一件小事，立刻微笑或轻呼一口长气"
            ),
            (
                HabitItem.builtinSimplifyId,
                "给太难的事降降难度",
                "每天给太难的事降降难度",
                "挑 1 个卡住没动的愿望或习惯，缩小到 30 秒就能轻松动手的一小步"
            )
        ]

        let alreadySeeded = defaults.bool(forKey: Self.builtinHabitsSeededV1Key)
        for item in builtins.reversed() {
            if let idx = habits.firstIndex(where: { $0.id == item.id }) {
                if habits[idx].name == item.legacyName {
                    habits[idx].name = item.name
                }
            } else if forceBuiltin || !alreadySeeded {
                let habit = HabitItem(
                    id: item.id,
                    name: item.name,
                    status: .active,
                    isPinned: false,
                    isCoreHabit: true,
                    starterStep: item.starter
                )
                habits.insert(habit, at: 0)
            }
        }
        if !forceBuiltin && !alreadySeeded {
            defaults.set(true, forKey: Self.builtinHabitsSeededV1Key)
        }
    }

    private func makeBackupSnapshot() -> AppBackupData {
        AppBackupData(
            plans: plans,
            habits: habits,
            anchors: anchors,
            shineRecords: shineRecords,
            customAffirmations: customAffirmations,
            rainbowRatio: rainbowRatio,
            fortuneRatio: fortuneRatio,
            aiRatio: aiRatio,
            soundEnabled: soundEnabled,
            aiPersona: aiPersona,
            themeSkin: themeSkin,
            soundPack: soundPack,
            autoCalendarFootprint: autoCalendarFootprint,
            twoWayRemindersSync: twoWayRemindersSync,
            isCelebrationRandomStyle: isCelebrationRandomStyle,
            fixedCelebrationStyleIndex: fixedCelebrationStyleIndex,
            enabledCelebrationRituals: enabledCelebrationRituals,
            customCelebrationRituals: customCelebrationRituals,
            isCelebrationRitualRandom: isCelebrationRitualRandom,
            fixedCelebrationRitual: fixedCelebrationRitual,
            hapticProfileRaw: SensoryFeedbackService.shared.currentProfile.rawValue,
            celebrationRhythmModeRaw: celebrationRhythmMode.rawValue,
            celebrationLayoutStyleRaw: celebrationLayoutStyle.rawValue,
            appearanceModeRaw: appearanceMode.rawValue,
            celebrationRitualSceneRaw: celebrationRitualScene.rawValue,
            oldKnots: oldKnots.isEmpty ? nil : oldKnots,
            focusMaps: focusMaps.isEmpty ? nil : focusMaps
        )
    }

    func stagePendingCelebration(_ commit: PendingCelebrationCommit) {
        pendingCelebrationCommit = commit
    }

    func persist(asyncIO: Bool = true) {
        rebuildCaches()
        let snapshot = makeBackupSnapshot()
        if asyncIO {
            store.saveAsync(snapshot)
        } else {
            store.save(snapshot)
        }
        syncWidgetSnapshot()
        refreshCompanionAssessment()
    }

    func exportBackupJSON() throws -> String {
        try store.exportJSONString(makeBackupSnapshot())
    }

    func importBackupJSON(_ raw: String) throws {
        let imported = try store.decodeJSONString(raw)
        plans = deduplicateById(imported.plans)
        habits = deduplicateById(imported.habits)
        anchors = sortAnchorsByDayTime(deduplicateById(imported.anchors))
        shineRecords = imported.shineRecords
        shineMonthIndex = ShineMonthIndex.build(from: shineRecords)
        customAffirmations = imported.customAffirmations
        aiRatio = 0

        let importedFortune = max(0, min(100, imported.fortuneRatio ?? 25))
        fortuneRatio = importedFortune
        defaults.set(importedFortune, forKey: "celebration_fortune_ratio_v1")

        let rawRainbow = (imported.aiRatio > 0 && imported.rainbowRatio == 0) ? 65 : max(0, min(100, imported.rainbowRatio))
        rainbowRatio = min(rawRainbow, 100 - importedFortune)

        soundEnabled = imported.soundEnabled
        SensoryFeedbackService.shared.chargeSoundEnabled = imported.soundEnabled
        aiPersona = imported.aiPersona
        themeSkin = imported.themeSkin
        soundPack = imported.soundPack
        autoCalendarFootprint = imported.autoCalendarFootprint
        twoWayRemindersSync = imported.twoWayRemindersSync

        if let randStyle = imported.isCelebrationRandomStyle {
            isCelebrationRandomStyle = randStyle
            defaults.set(randStyle, forKey: "celebration_random_style")
        }
        if let fixedIdx = imported.fixedCelebrationStyleIndex {
            fixedCelebrationStyleIndex = max(0, min(3, fixedIdx))
            defaults.set(fixedCelebrationStyleIndex, forKey: "celebration_fixed_style_idx")
        }
        if let enabledRituals = imported.enabledCelebrationRituals, !enabledRituals.isEmpty {
            enabledCelebrationRituals = enabledRituals
            defaults.set(enabledRituals, forKey: "celebration_enabled_rituals_v2")
        }
        if let customRituals = imported.customCelebrationRituals {
            customCelebrationRituals = customRituals
            defaults.set(customRituals, forKey: "celebration_custom_rituals")
        }
        if let randRitual = imported.isCelebrationRitualRandom {
            isCelebrationRitualRandom = randRitual
            defaults.set(randRitual, forKey: "celebration_ritual_random")
        }
        if let fixedRitual = imported.fixedCelebrationRitual {
            fixedCelebrationRitual = fixedRitual
            defaults.set(fixedRitual, forKey: "celebration_fixed_ritual_v2")
        }
        if let hapticRaw = imported.hapticProfileRaw, let profile = HapticProfile(rawValue: hapticRaw) {
            SensoryFeedbackService.shared.currentProfile = profile
        }
        if imported.celebrationRhythmModeRaw != nil {
            celebrationRhythmMode = .alwaysFull
            defaults.set(CelebrationRhythmMode.alwaysFull.rawValue, forKey: Self.celebrationRhythmKey)
        }
        if let layoutRaw = imported.celebrationLayoutStyleRaw {
            celebrationLayoutStyle = CelebrationLayoutStyle(fromRawCompat: layoutRaw)
            defaults.set(celebrationLayoutStyle.rawValue, forKey: Self.celebrationLayoutKey)
        }
        if let appearRaw = imported.appearanceModeRaw, let appear = AppAppearanceMode(rawValue: appearRaw) {
            appearanceMode = appear
            defaults.set(appear.rawValue, forKey: Self.appearanceModeKey)
        }
        if let sceneRaw = imported.celebrationRitualSceneRaw, let scene = CelebrationRitualScene(rawValue: sceneRaw) {
            celebrationRitualScene = scene
            defaults.set(scene.rawValue, forKey: Self.celebrationRitualSceneKey)
        }
        oldKnots = deduplicateById(imported.oldKnots ?? [])
        focusMaps = deduplicateById(imported.focusMaps ?? [])

        ensureBuiltinCoreHabits()
        persist()
        refreshAnchorNotificationsSoon()
    }

    func syncWidgetSnapshot() {
        let recentSeeds = Array(shineRecords.prefix(24)).map(\.colorSeed)
        let latestTitle = shineRecords.first?.title ?? "走完一小步，种下今日新叶"

        let deskTopPlans = todayDeskPlans.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned }
            return a.createTime > b.createTime
        }

        let planSummaries: [WidgetPlanSummary] = deskTopPlans.prefix(6).map { plan in
            let presentation = todayDeskPresentation(for: plan)
            let pendingSubs = plans.filter { $0.parentId == plan.id && $0.status == .ongoing }.count
            let displayTitle: String = {
                switch presentation.kind {
                case .singleTiny:
                    return presentation.displayTitle
                case .activeSubStep(let parentName, _, _):
                    return "\(presentation.displayTitle)（\(parentName)）"
                case .readyToCloseParent:
                    return "\(presentation.displayTitle)（可收官）"
                }
            }()
            return WidgetPlanSummary(id: plan.id, title: displayTitle, pendingSubCount: pendingSubs)
        }

        let activeHabits = habits.filter { $0.status == .active }
        let todayDoneHabitsCount = activeHabits.filter { $0.todayCheckCount() > 0 }.count
        // 仅在桌面显示当日真正可滋养或今日已滋养项，排除非计划日、已圆满与今日主动留白项，绝不强行把未打卡顶到最前排
        let visibleWidgetHabits = activeHabits.filter {
            let st = $0.dailyState()
            return st == .availableToday || st == .checkedToday
        }
        let orderedHabits = visibleWidgetHabits.sorted { a, b in
            if a.isCoreHabit != b.isCoreHabit { return a.isCoreHabit }
            if a.builtinPriority != b.builtinPriority { return a.builtinPriority < b.builtinPriority }
            if a.isPinned != b.isPinned { return a.isPinned }
            return a.createTime > b.createTime
        }
        let habitSummaries: [WidgetHabitSummary] = orderedHabits.prefix(4).map { habit in
            WidgetHabitSummary(
                id: habit.id,
                title: habit.name,
                todayCount: habit.todayCheckCount(),
                isCore: habit.isCoreHabit
            )
        }

        let weightedTotal = totalShineSteps
        let speciesIdx = ForestTreeCatalog.activeSpeciesIndex(forTotalShine: weightedTotal)

        let currentWindow = AnchorRoughWindow.current()
        let activePlanMap = Dictionary(ongoingPlans.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let activeHabitMap = Dictionary(activeHabits.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let anchorCues: [WidgetAnchorCueSummary] = anchors.compactMap { anchor in
            let firstPlanTitle = anchor.planIds.compactMap { activePlanMap[$0]?.name }.first
            let firstHabit = anchor.habitIds.compactMap { activeHabitMap[$0] }.first {
                let st = $0.dailyState()
                return st == .availableToday || st == .checkedToday
            }
            let firstStep = firstHabit.map { ($0.starterStep?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? $0.starterStep! : $0.name }
                ?? firstPlanTitle
            guard let resolvedFirstStep = firstStep, !resolvedFirstStep.isEmpty else { return nil }
            let explicitCue = anchor.trimmedLifeCueAction
            let inferredWindow = anchor.inferredRoughWindow
            return WidgetAnchorCueSummary(
                id: anchor.id,
                anchorName: anchor.name,
                cueText: explicitCue ?? "",
                firstStepText: resolvedFirstStep,
                physicalCue: anchor.trimmedPhysicalCue,
                roughWindowRaw: inferredWindow?.rawValue,
                triggerTime: anchor.effectiveTriggerTrack == .lifeCue ? nil : anchor.triggerTime,
                hasExplicitCue: explicitCue != nil
            )
        }
        let sortedAnchorCues = anchorCues.sorted { a, b in
            let aMatch = (a.roughWindowRaw == currentWindow.rawValue)
            let bMatch = (b.roughWindowRaw == currentWindow.rawValue)
            if aMatch != bMatch { return aMatch }
            return false
        }
        let primaryAnchorCue = sortedAnchorCues.first

        let snapshot = ShineWidgetSnapshot(
            todayShineCount: todayShineSteps,
            totalShineCount: weightedTotal,
            themeId: themeSkin.rawValue,
            latestActionTitle: latestTitle,
            seedColorSeeds: recentSeeds,
            updatedAtMs: Int64(Date().timeIntervalSince1970 * 1000),
            pendingPlans: planSummaries,
            pendingHabits: habitSummaries,
            totalPendingPlans: deskTopPlans.count,
            todayHabitsDone: todayDoneHabitsCount,
            totalHabitsCount: visibleWidgetHabits.count,
            treeSpeciesIndex: speciesIdx,
            activeAnchorCue: primaryAnchorCue,
            allAnchorCues: Array(sortedAnchorCues.prefix(6))
        )
        SharedWidgetStore.save(snapshot)
    }

    @discardableResult
    func handleWidgetDeepLink(_ url: URL, isPro: Bool = false) -> Bool {
        guard url.scheme == SharedWidgetStore.urlScheme else { return false }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let targetId = components?.queryItems?.first(where: { $0.name == "id" })?.value

        switch url.host {
        case "complete-plan":
            guard let id = targetId,
                  let plan = plans.first(where: { $0.id == id }),
                  plan.status == .ongoing else { return false }
            Task { @MainActor in
                await self.togglePlanStatus(id: id, isPro: isPro)
            }
            return true
        case "complete-habit":
            guard let id = targetId,
                  let habit = habits.first(where: { $0.id == id }),
                  habit.status == .active else { return false }
            Task { @MainActor in
                await self.checkHabit(id: id, isPro: isPro)
            }
            return true
        case "open-anchor":
            guard let id = targetId,
                  anchors.contains(where: { $0.id == id }) else { return false }
            pendingOpenedAnchorId = id
            return true
        default:
            return false
        }
    }

    // MARK: - 统计计算属性与叶子候选

    var coldJokeRatio: Int {
        max(0, 100 - rainbowRatio - fortuneRatio)
    }

    /// 低电量护盾专用：严格只读取「今日小木盘」当前投影微步，每槽只推 1 条，绝不越界或用温室项兜底
    var lowEnergyLeafCandidates: [PlanItem] {
        var seen = Set<String>()
        var leaves: [(plan: PlanItem, isReady: Bool)] = []

        for top in todayDeskPlans {
            let presentation = todayDeskPresentation(for: top)
            if presentation.actionPlan.status == .ongoing,
               seen.insert(presentation.actionPlan.id).inserted {
                let isReady = top.dewdropSize == .light || top.isEasyToHandle || top.actionAbilityTiny == true
                leaves.append((presentation.actionPlan, isReady))
            }
        }

        return leaves.sorted { a, b in
            if a.isReady != b.isReady { return a.isReady }
            if a.plan.name.count != b.plan.name.count { return a.plan.name.count < b.plan.name.count }
            if a.plan.createTime != b.plan.createTime { return a.plan.createTime < b.plan.createTime }
            return a.plan.id < b.plan.id
        }.map(\.plan)
    }

    private func computeTodayShineCount(now: Date = Date()) -> Int {
        shineMonthIndex.todayStats(now: now).count
    }

    private func computeTodayShineSteps(now: Date = Date()) -> Int {
        shineMonthIndex.todayStats(now: now).weightedSteps
    }

    func todayDayKey(now: Date = Date()) -> String {
        GentleCompanionEngine.formatLocalDayKey(Int64(now.timeIntervalSince1970 * 1000))
    }

    func refreshTodayShineCountIfNewDay() {
        let now = Date()
        let key = todayDayKey(now: now)
        syncLowEnergyRestingDayBoundary(now: now)
        if key != todayShineDayKey {
            todayShineDayKey = key
            if defaults.string(forKey: Self.dailyEnergyDateKey) != key {
                dailyEnergyLevel = .light
                isLowEnergyShieldBypassed = false
                isLowEnergyResting = false
                lowEnergyRestingDayKey = ""
                lowEnergyPinnedPlanId = nil
            }
            if smartDeferredDayKey != key {
                smartDeferredDayKey = key
                smartDeferredActionIds = []
                defaults.removeObject(forKey: SmartNowStore.deferredIdsKey)
                defaults.set(key, forKey: SmartNowStore.deferredDayKey)
            }
            todayShineCount = computeTodayShineCount(now: now)
            todayShineSteps = computeTodayShineSteps(now: now)
            rebuildCaches()
            _ = autoPopulateTodayDeskIfNeeded(now: now)
        }
    }

    func rebuildCaches() {
        let now = Date()
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        todayShineDayKey = todayKey
        todayShineCount = computeTodayShineCount(now: now)
        todayShineSteps = computeTodayShineSteps(now: now)

        var byId: [String: PlanItem] = [:]
        byId.reserveCapacity(plans.count)
        for p in plans { byId[p.id] = p }
        planByIdCache = byId

        var subsMap: [String: [PlanItem]] = [:]
        for p in plans where p.status != .archived {
            if let pid = p.parentId {
                subsMap[pid, default: []].append(p)
            }
        }
        for (pid, list) in subsMap {
            subsMap[pid] = list.sorted { a, b in
                switch (a.sortOrder, b.sortOrder) {
                case let (.some(oa), .some(ob)):
                    if oa != ob { return oa < ob }
                case (.some, .none):
                    return true
                case (.none, .some):
                    return false
                case (.none, .none):
                    break
                }
                if a.createTime != b.createTime { return a.createTime > b.createTime }
                return a.id > b.id
            }
        }
        directSubsCache = subsMap

        var progMap: [String: (completed: Int, total: Int)] = [:]
        func computeProgress(for id: String, visited: inout Set<String>) -> (completed: Int, total: Int) {
            if let cached = progMap[id] { return cached }
            guard let children = subsMap[id], !children.isEmpty else {
                progMap[id] = (0, 0)
                return (0, 0)
            }
            var done = 0
            var total = 0
            for child in children {
                total += 1
                if child.status == .completed { done += 1 }
                if !visited.contains(child.id) {
                    visited.insert(child.id)
                    let sub = computeProgress(for: child.id, visited: &visited)
                    done += sub.completed
                    total += sub.total
                }
            }
            progMap[id] = (done, total)
            return (done, total)
        }
        for pid in subsMap.keys {
            var visited: Set<String> = [pid]
            _ = computeProgress(for: pid, visited: &visited)
        }
        subProgressCache = progMap

        let ongoing = plans.filter { $0.status == .ongoing }
        ongoingPlans = ongoing.sorted { a, b in
            if a.isMainContradiction != b.isMainContradiction { return a.isMainContradiction }
            if a.isPinned != b.isPinned { return a.isPinned }
            if a.createTime != b.createTime { return a.createTime > b.createTime }
            return a.id > b.id
        }
        topLevelOngoingPlans = ongoingPlans.filter { $0.parentId == nil }
        todayDeskPlans = topLevelOngoingPlans.filter { $0.deskDateKey == todayKey }
        yesterdayCarryoverPlans = topLevelOngoingPlans.filter {
            guard let dk = $0.deskDateKey else { return false }
            return dk < todayKey
        }
        let nonDeskPool = topLevelOngoingPlans.filter {
            guard let dk = $0.deskDateKey else { return true }
            return dk > todayKey
        }
        dueResurfacePlans = nonDeskPool.filter {
            guard let r = $0.resurfaceAtMs else { return false }
            return r <= nowMs
        }
        sleepingCapsulePlans = nonDeskPool.filter {
            guard let r = $0.resurfaceAtMs else { return false }
            return r > nowMs
        }
        greenhousePlans = nonDeskPool.filter {
            guard let r = $0.resurfaceAtMs else { return true }
            return r <= nowMs
        }

        #if DEBUG
        let isSnapshot = UISnapshotLaunchConfig.isEnabled
        #else
        let isSnapshot = false
        #endif
        needsDualPoolMigrationGuide = !isSnapshot
            && !defaults.bool(forKey: Self.dualPoolMigratedKey)
            && !topLevelOngoingPlans.isEmpty
            && todayDeskPlans.isEmpty
            && yesterdayCarryoverPlans.isEmpty

        mainContradictionPlans = topLevelOngoingPlans.filter { $0.isMainContradiction }
        normalOngoingPlans = topLevelOngoingPlans.filter { !$0.isMainContradiction }

        var anchorCounts: [String: Int] = [:]
        var habitAnchorCounts: [String: Int] = [:]
        for anchor in anchors {
            for pid in anchor.planIds {
                anchorCounts[pid, default: 0] += 1
            }
            for hid in anchor.habitIds {
                habitAnchorCounts[hid, default: 0] += 1
            }
        }
        boundAnchorCountCache = anchorCounts
        habitBoundAnchorCountCache = habitAnchorCounts
        foggScoreCache = buildFoggScoreCache(for: topLevelOngoingPlans, anchorCounts: anchorCounts)

        completedPlans = plans
            .filter { $0.status == .completed && $0.parentId == nil }
            .sorted { ($0.completeTime ?? 0) > ($1.completeTime ?? 0) }

        let todayStart = Calendar.current.startOfDay(for: now)
        let todayEnd = Calendar.current.date(byAdding: .day, value: 1, to: todayStart) ?? todayStart.addingTimeInterval(86_400)
        let todayStartMs = Int64(todayStart.timeIntervalSince1970 * 1000)
        let todayEndMs = Int64(todayEnd.timeIntervalSince1970 * 1000)
        let completedTodayDirect = plans.filter { p in
            guard p.status == .completed, p.isCascadeCompleted != true, let ct = p.completeTime else { return false }
            return ct >= todayStartMs && ct < todayEndMs
        }.sorted { ($0.completeTime ?? 0) < ($1.completeTime ?? 0) }
        todayDeskCompletedItems = completedTodayDirect.filter {
            $0.completedOnDeskDateKey == todayKey || ($0.completedOnDeskDateKey == nil && $0.parentId == nil && $0.deskDateKey == todayKey)
        }
        todayGreenhouseCompletedItems = completedTodayDirect.filter {
            $0.completedOnDeskDateKey != todayKey && !($0.completedOnDeskDateKey == nil && $0.parentId == nil && $0.deskDateKey == todayKey)
        }

        archivedPlans = plans
            .filter { $0.status == .archived }
            .sorted { $0.createTime > $1.createTime }

        activeHabits = habits
            .filter { $0.status == .active }
            .sorted { a, b in
                if a.isCoreHabit != b.isCoreHabit { return a.isCoreHabit }
                if a.builtinPriority != b.builtinPriority { return a.builtinPriority < b.builtinPriority }
                if a.isPinned != b.isPinned { return a.isPinned }
                if a.createTime != b.createTime { return a.createTime > b.createTime }
                return a.id > b.id
            }
        coreHabits = activeHabits.filter { $0.isCoreHabit }
        normalActiveHabits = activeHabits.filter { !$0.isCoreHabit }

        stoppedHabits = habits
            .filter { $0.status == .stopped }
            .sorted { $0.createTime > $1.createTime }

        var habitCountMap: [String: Int] = [:]
        habitCountMap.reserveCapacity(habits.count)
        var habitLastMap: [String: Int64] = [:]
        habitLastMap.reserveCapacity(habits.count)
        for h in habits {
            habitCountMap[h.id] = h.todayCheckCount(referenceDate: now)
            habitLastMap[h.id] = h.completionHistory.max() ?? 0
        }
        habitTodayCountCache = habitCountMap
        habitLastCompleteMsCache = habitLastMap
        todayCheckedHabitsCount = activeHabits.reduce(0) { $0 + ((habitCountMap[$1.id] ?? 0) > 0 ? 1 : 0) }
        habitFoggScoreCache = buildHabitFoggScoreCache(for: activeHabits, anchorCounts: habitBoundAnchorCountCache)

        var staleMap: [String: Int] = [:]
        staleMap.reserveCapacity(plans.count)
        for p in plans {
            staleMap[p.id] = max(0, Int((nowMs - p.effectiveLastTouchedMs) / 86_400_000))
        }
        planStaleDaysCache = staleMap

        nextUpcomingAnchorIdCache = AnchorItem.resolveUpcomingTimedAnchorId(from: anchors, at: now)
    }

    var todayDeskBonusCount: Int {
        let cap = dailyEnergyLevel.deskCapacity
        return max(0, todayDeskCompletedItems.count - cap) + todayGreenhouseCompletedItems.count
    }

    private static let realHighlightSourceKinds: Set<ShineSourceKind> = [
        .plan,
        .subStep,
        .habit,
        .anchor,
        .naturalRecallAnchor,
        .flashBlitz,
        .oldKnotUntangled
    ]

    func isRealActionShineRecord(_ record: ShineRecord) -> Bool {
        guard let kind = record.sourceKind else { return true }
        return Self.realHighlightSourceKinds.contains(kind)
    }

    /// 昨日真实存在的最近 1 条高光记录（严格零兜底：仅保留真实行动来源，彻底排除仪式/陪伴/情绪关怀记录）
    func yesterdayRealHighlightRecord(now: Date = Date()) -> ShineRecord? {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: now)
        let yesterdayStart = cal.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart.addingTimeInterval(-86_400)
        let startMs = Int64(yesterdayStart.timeIntervalSince1970 * 1000)
        let endMs = Int64(todayStart.timeIntervalSince1970 * 1000)
        let yesterdayRecs = shineRecords.filter {
            $0.timestamp >= startMs && $0.timestamp < endMs && isRealActionShineRecord($0)
        }
        return yesterdayRecs.first(where: \.isGrand) ?? yesterdayRecs.first
    }

    func todayCheckCount(for habit: HabitItem) -> Int {
        habitTodayCountCache[habit.id] ?? habit.todayCheckCount()
    }

    func lastCheckMs(for habit: HabitItem) -> Int64 {
        habitLastCompleteMsCache[habit.id] ?? (habit.completionHistory.max() ?? 0)
    }

    func staleDays(for plan: PlanItem) -> Int {
        planStaleDaysCache[plan.id] ?? 0
    }

    func effectiveDepth(of plan: PlanItem) -> Int {
        var depth = 0
        var currentParentId = plan.parentId
        var visited: Set<String> = [plan.id]
        while let pid = currentParentId, !visited.contains(pid) {
            visited.insert(pid)
            depth += 1
            currentParentId = planByIdCache[pid]?.parentId
        }
        return max(depth, plan.decompositionLevel)
    }

    func parentPlan(of plan: PlanItem) -> PlanItem? {
        guard let pid = plan.parentId else { return nil }
        return planByIdCache[pid]
    }

    func directSubPlans(of parentId: String) -> [PlanItem] {
        directSubsCache[parentId] ?? []
    }

    func subProgress(of parentId: String) -> (completed: Int, total: Int) {
        subProgressCache[parentId] ?? (0, 0)
    }

    func descendantIds(of rootId: String) -> Set<String> {
        allDescendantIds(of: rootId, includeArchived: false)
    }

    /// 直接遍历 `plans` 的 `parentId` 链收集后代 ID，避免 `directSubsCache` 排除 `.archived` 导致归档删除/恢复遗漏孤儿子项
    func allDescendantIds(of rootId: String, includeArchived: Bool = true) -> Set<String> {
        var childrenMap: [String: [PlanItem]] = [:]
        for plan in plans {
            guard let pid = plan.parentId else { continue }
            if !includeArchived && plan.status == .archived { continue }
            childrenMap[pid, default: []].append(plan)
        }
        var result: Set<String> = []
        var queue: [String] = [rootId]
        while !queue.isEmpty {
            let current = queue.removeFirst()
            for child in childrenMap[current] ?? [] where !result.contains(child.id) {
                result.insert(child.id)
                queue.append(child.id)
            }
        }
        return result
    }

    private func nextGroupColorIndex() -> Int {
        let used = plans.map(\.groupColorIndex).filter { $0 >= 0 }
        return (used.max() ?? -1) + 1
    }

    // MARK: - 愿望 CRUD 与 0ms 立即落库分层庆祝

    @discardableResult
    func addPlan(
        name: String,
        dueDateMs: Int64? = nil,
        isMainContradiction: Bool = false,
        skipStaleHint: Bool = false,
        isEasyToHandle: Bool = false,
        notes: String? = nil,
        categoryTag: String? = nil,
        priorityLevel: Int = 0,
        reminderTimeMs: Int64? = nil,
        deskDateKey: String? = nil,
        dewdropSize: PlanDewdropSize? = nil,
        originSpark: String? = nil
    ) -> PlanItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let maxTopTs = plans.filter { $0.parentId == nil }.map(\.createTime).max() ?? 0
        let ts = max(nowMs, maxTopTs + 1)
        let topOrders = plans.filter { $0.parentId == nil }.compactMap(\.sortOrder)
        let minOrder = (topOrders.min() ?? 0) - 1
        let cleanNotes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTag = categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSpark = originSpark?.trimmingCharacters(in: .whitespacesAndNewlines)
        let item = PlanItem(
            name: trimmed,
            createTime: ts,
            isMainContradiction: isMainContradiction,
            dueDateMs: dueDateMs,
            skipStaleHint: skipStaleHint,
            isEasyToHandle: isEasyToHandle,
            sortOrder: minOrder,
            notes: (cleanNotes?.isEmpty ?? true) ? nil : cleanNotes,
            categoryTag: (cleanTag?.isEmpty ?? true) ? nil : cleanTag,
            priorityLevel: priorityLevel,
            reminderTimeMs: reminderTimeMs,
            deskDateKey: deskDateKey,
            dewdropSize: dewdropSize,
            originSpark: (cleanSpark?.isEmpty ?? true) ? nil : cleanSpark,
            lastTouchedAtMs: ts
        )
        plans.insert(item, at: 0)
        if deskDateKey == todayDayKey() {
            isLowEnergyResting = false
            isLowEnergyShieldBypassed = false
        }
        smartMarkUserInteraction()
        smartRecordAgencyFlow()
        persist()
        if let remMs = reminderTimeMs {
            scheduleLocalPlanNotification(planId: item.id, title: item.name, fireAtMs: remMs)
        }
        if twoWayRemindersSync {
            let due = dueDateMs.map { Date(timeIntervalSince1970: TimeInterval($0) / 1000.0) }
            Task {
                _ = await pushPlanToAppleReminders(planId: item.id, dueDate: due)
            }
        }
        return item
    }

    @discardableResult
    func addSubPlan(parentId: String, name: String) -> PlanItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let parentIdx = plans.firstIndex(where: { $0.id == parentId }) else { return nil }

        let resolvedColor: Int
        if plans[parentIdx].groupColorIndex >= 0 {
            resolvedColor = plans[parentIdx].groupColorIndex
        } else {
            resolvedColor = nextGroupColorIndex()
            plans[parentIdx].groupColorIndex = resolvedColor
        }

        let depth = effectiveDepth(of: plans[parentIdx]) + 1
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let maxSiblingTs = plans.filter { $0.parentId == parentId }.map(\.createTime).max() ?? 0
        let ts = max(nowMs, maxSiblingTs + 1)

        // 按自然顺序追加至已有子任务末尾，保留既有排序位置，不再顶掉当前正在做的子步
        let existingOrdered = directSubPlans(of: parentId)
        var nextSortOrder = 0
        if !existingOrdered.isEmpty {
            let existingOrders = existingOrdered.compactMap(\.sortOrder)
            if existingOrders.count == existingOrdered.count, let maxOrder = existingOrders.max() {
                nextSortOrder = maxOrder + 1
            } else {
                for (idx, item) in existingOrdered.enumerated() {
                    if let pIdx = plans.firstIndex(where: { $0.id == item.id }) {
                        plans[pIdx].sortOrder = idx
                    }
                }
                nextSortOrder = existingOrdered.count
            }
        }

        let sub = PlanItem(
            name: trimmed,
            createTime: ts,
            isMainContradiction: plans[parentIdx].isMainContradiction,
            parentId: parentId,
            decompositionLevel: depth,
            groupColorIndex: resolvedColor,
            sortOrder: nextSortOrder
        )
        plans[parentIdx].foggReviewedAtMs = nowMs
        plans[parentIdx].lastTouchedAtMs = nowMs
        plans.append(sub)
        smartMarkUserInteraction()
        smartRecordAgencyFlow()
        persist()
        return sub
    }

    /// 持久化子任务拖拽重排顺序
    func reorderSubPlans(parentId: String, orderedSubIds: [String]) {
        guard !orderedSubIds.isEmpty else { return }
        var changed = false
        for (idx, subId) in orderedSubIds.enumerated() {
            if let pIdx = plans.firstIndex(where: { $0.id == subId && $0.parentId == parentId }),
               plans[pIdx].sortOrder != idx {
                plans[pIdx].sortOrder = idx
                changed = true
            }
        }
        if changed {
            persist()
        }
    }

    /// 将目标未完成直接子步切换为当前聚焦步（置为同级最小 sortOrder，使今日 3 件 / 顺手做 / 低电量 / 小组件统一聚焦）
    func setFocusedSubPlan(parentId: String, subPlanId: String) {
        let existingOrdered = directSubPlans(of: parentId)
        guard let target = existingOrdered.first(where: { $0.id == subPlanId && $0.status == .ongoing }),
              let targetPlanIdx = plans.firstIndex(where: { $0.id == target.id && $0.parentId == parentId }) else {
            return
        }

        let existingOrders = existingOrdered.compactMap(\.sortOrder)
        if existingOrders.count == existingOrdered.count, let minOrder = existingOrders.min() {
            if existingOrdered.first(where: { $0.status == .ongoing })?.id == subPlanId {
                return
            }
            plans[targetPlanIdx].sortOrder = minOrder - 1
        } else {
            for (idx, item) in existingOrdered.enumerated() {
                if let pIdx = plans.firstIndex(where: { $0.id == item.id }) {
                    plans[pIdx].sortOrder = idx
                }
            }
            plans[targetPlanIdx].sortOrder = -1
        }

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if let parentIdx = plans.firstIndex(where: { $0.id == parentId }) {
            plans[parentIdx].lastTouchedAtMs = nowMs
        }
        smartMarkUserInteraction()
        persist()
    }

    func updatePlanName(id: String, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[idx].name = trimmed
        persist()
    }

    func updatePlanFullDetails(
        id: String,
        name: String,
        notes: String?,
        dueDateMs: Int64?,
        categoryTag: String?,
        priorityLevel: Int,
        isMainContradiction: Bool,
        isEasyToHandle: Bool,
        reminderTimeMs: Int64?,
        dewdropSize: PlanDewdropSize? = nil,
        originSpark: String? = nil,
        updateOptionalBuild7Fields: Bool = false
    ) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedName.isEmpty {
            plans[idx].name = trimmedName
        }
        let trimmedNotes = notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        plans[idx].notes = trimmedNotes.isEmpty ? nil : trimmedNotes
        plans[idx].dueDateMs = dueDateMs
        let trimmedTag = categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        plans[idx].categoryTag = trimmedTag.isEmpty ? nil : trimmedTag
        plans[idx].priorityLevel = max(0, min(3, priorityLevel))
        plans[idx].isEasyToHandle = isEasyToHandle
        plans[idx].reminderTimeMs = reminderTimeMs
        plans[idx].lastTouchedAtMs = nowMs
        if updateOptionalBuild7Fields {
            plans[idx].dewdropSize = dewdropSize
            let trimmedSpark = originSpark?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            plans[idx].originSpark = trimmedSpark.isEmpty ? nil : trimmedSpark
        }
        if plans[idx].isMainContradiction != isMainContradiction {
            setMainContradiction(id: id, value: isMainContradiction)
        } else {
            persist()
        }
        if let remMs = reminderTimeMs, plans[idx].status == .ongoing {
            scheduleLocalPlanNotification(planId: id, title: plans[idx].name, fireAtMs: remMs)
        } else {
            cancelLocalPlanNotification(planId: id)
        }
    }

    func setPlanSortMode(_ mode: PlanSortMode) {
        planSortMode = mode
        defaults.set(mode.rawValue, forKey: Self.planSortModeKey)
    }

    func setHabitSortMode(_ mode: HabitSortMode) {
        habitSortMode = mode
        defaults.set(mode.rawValue, forKey: Self.habitSortModeKey)
    }

    func setPreferInstantPlanComplete(_ enabled: Bool) {
        _ = enabled
        preferInstantPlanComplete = false
        defaults.set(false, forKey: Self.preferInstantPlanCompleteKey)
    }

    func reorderTopLevelPlans(orderedIds: [String]) {
        guard !orderedIds.isEmpty else { return }
        var changed = false
        for (idx, pid) in orderedIds.enumerated() {
            if let pIdx = plans.firstIndex(where: { $0.id == pid && $0.parentId == nil }),
               plans[pIdx].sortOrder != idx {
                plans[pIdx].sortOrder = idx
                changed = true
            }
        }
        if changed {
            setPlanSortMode(.manual)
            persist()
        }
    }

    /// 免费本地单条愿望定时通知（不绑定 Pro）
    func scheduleLocalPlanNotification(planId: String, title: String, fireAtMs: Int64) {
        let fireDate = Date(timeIntervalSince1970: TimeInterval(fireAtMs) / 1000.0)
        guard fireDate > Date() else { return }
        let center = UNUserNotificationCenter.current()
        let notifId = "micro_plan_\(planId)"
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "微步轻提醒"
            content.body = title
            content.sound = .default
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let req = UNNotificationRequest(identifier: notifId, content: content, trigger: trigger)
            center.removePendingNotificationRequests(withIdentifiers: [notifId])
            center.add(req)
        }
    }

    func cancelLocalPlanNotification(planId: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["micro_plan_\(planId)"])
    }

    func togglePinPlan(id: String) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[idx].isPinned.toggle()
        persist()
    }

    func toggleSkipStaleHint(id: String) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[idx].skipStaleHint.toggle()
        persist()
    }

    func setSkipStaleHint(id: String, value: Bool) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[idx].skipStaleHint = value
        persist()
    }

    func toggleEasyToHandle(id: String) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[idx].isEasyToHandle.toggle()
        persist()
    }

    func setEasyToHandle(id: String, value: Bool) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[idx].isEasyToHandle = value
        persist()
    }

    private func familyIds(of id: String) -> Set<String> {
        var rootId = id
        var visited: Set<String> = [id]
        while let pid = planByIdCache[rootId]?.parentId, !visited.contains(pid) {
            visited.insert(pid)
            rootId = pid
        }
        return descendantIds(of: rootId).union([rootId])
    }

    func toggleMainContradiction(id: String) {
        guard let target = plans.first(where: { $0.id == id }) else { return }
        setMainContradiction(id: id, value: !target.isMainContradiction)
    }

    func setMainContradiction(id: String, value: Bool) {
        let family = familyIds(of: id)
        for i in plans.indices where family.contains(plans[i].id) {
            plans[i].isMainContradiction = value
        }
        persist()
    }

    func topLevelPlanId(for planId: String) -> String {
        var currentId = planId
        var visited: Set<String> = [planId]
        while let pid = planByIdCache[currentId]?.parentId, !visited.contains(pid) {
            visited.insert(pid)
            currentId = pid
        }
        return currentId
    }

    func archivePlan(id: String) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        let descIds = allDescendantIds(of: id, includeArchived: true)
        let targetIds = descIds.union([id])
        plans[idx].status = .archived
        plans[idx].deskDateKey = nil
        for i in plans.indices where descIds.contains(plans[i].id) && plans[i].status == .ongoing {
            plans[i].status = .archived
            plans[i].deskDateKey = nil
        }
        for pid in targetIds {
            cancelLocalPlanNotification(planId: pid)
        }
        persist()
        refreshAnchorNotificationsSoon()
    }

    @discardableResult
    func restoreArchivedPlan(id: String, putOnTodayDesk: Bool = false) -> Bool {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return false }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        plans[idx].status = .ongoing
        plans[idx].deskDateKey = nil
        plans[idx].droppedAtMs = nil
        plans[idx].dropNote = nil
        plans[idx].resurfaceAtMs = nil
        plans[idx].lastTouchedAtMs = nowMs

        let descArchivedIds = allDescendantIds(of: id, includeArchived: true)
        var restoredChildren: Set<String> = []
        for i in plans.indices where descArchivedIds.contains(plans[i].id) && plans[i].status == .archived {
            plans[i].status = .ongoing
            plans[i].deskDateKey = nil
            plans[i].droppedAtMs = nil
            plans[i].dropNote = nil
            plans[i].resurfaceAtMs = nil
            plans[i].lastTouchedAtMs = nowMs
            restoredChildren.insert(plans[i].id)
        }
        let restoredAll = restoredChildren.union([id])
        for p in plans where restoredAll.contains(p.id) {
            if let remMs = p.reminderTimeMs, remMs > nowMs {
                scheduleLocalPlanNotification(planId: p.id, title: p.name, fireAtMs: remMs)
            }
        }
        persist()
        refreshAnchorNotificationsSoon()
        if putOnTodayDesk {
            return placePlanOnTodayDesk(id: id) == .placed
        }
        return true
    }

    func deletePlan(id: String) {
        let toDelete = allDescendantIds(of: id, includeArchived: true).union([id])
        for pid in toDelete { cancelLocalPlanNotification(planId: pid) }
        plans.removeAll { toDelete.contains($0.id) }
        for i in anchors.indices {
            anchors[i].planIds.removeAll { toDelete.contains($0) }
        }
        rebuildCaches()
        persist()
    }

    func deletePlanWithUndo(id: String) {
        guard let snapshot = deleteSubPlanWithUndo(id: id) else { return }
        for p in snapshot.removedPlans { cancelLocalPlanNotification(planId: p.id) }
        toastSeq += 1
        let tid = toastSeq
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            activePlanUndoToast = PlanUndoToast(
                id: tid,
                message: "已删除「\(snapshot.rootSubPlan.name)」",
                canCelebrate: false,
                celebrateTitle: nil,
                shineRecordId: nil,
                undoKind: .deletion(snapshot: snapshot)
            )
        }
        scheduleUndoToastDismiss(toastId: tid)
    }

    func triggerPlanUndo() {
        guard let toast = activePlanUndoToast else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            activePlanUndoToast = nil
        }
        switch toast.undoKind {
        case .deletion(let snapshot):
            restoreDeletedPlans(snapshot)
        case .completion(let planId, let shineRecordId):
            if let idx = plans.firstIndex(where: { $0.id == planId }) {
                plans[idx].status = .ongoing
                plans[idx].completeTime = nil
                plans[idx].completedOnDeskDateKey = nil
                plans[idx].isCascadeCompleted = nil
            }
            if let rid = shineRecordId {
                shineRecords.removeAll { $0.id == rid }
                _ = shineMonthIndex.remove(id: rid)
            }
            smartRecordPlanReopened()
            persist()
        }
        SensoryFeedbackService.shared.selection()
    }

    func openCelebrationFromToast(_ toast: PlanUndoToast) async {
        guard let title = toast.celebrateTitle else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            activePlanUndoToast = nil
        }
        let ids = toast.shineRecordId.map { [$0] } ?? []
        await presentFullCelebrationPoster(
            actionTitle: title,
            sourceKind: .plan,
            tier: .l2,
            stepNumberToday: max(1, todayShineSteps),
            estimatedTotalShine: max(1, totalShineSteps),
            linkedRecordIds: ids,
            milestoneLabel: nil
        )
    }

    private func scheduleUndoToastDismiss(toastId: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) { [weak self] in
            guard let self, self.activePlanUndoToast?.id == toastId else { return }
            withAnimation(.easeOut(duration: 0.22)) {
                self.activePlanUndoToast = nil
            }
        }
    }

    /// 删除子任务并返回用于 4 秒内一键撤销恢复的快照
    @discardableResult
    func deleteSubPlanWithUndo(id: String) -> DeletedSubPlanSnapshot? {
        guard let rootSub = plans.first(where: { $0.id == id }) else { return nil }
        let toDelete = allDescendantIds(of: id, includeArchived: true).union([id])
        let removedPlans = plans.filter { toDelete.contains($0.id) }
        var removedBindings: [(anchorId: String, planId: String)] = []
        for anchor in anchors {
            for pid in anchor.planIds where toDelete.contains(pid) {
                removedBindings.append((anchorId: anchor.id, planId: pid))
            }
        }
        plans.removeAll { toDelete.contains($0.id) }
        for i in anchors.indices {
            anchors[i].planIds.removeAll { toDelete.contains($0) }
        }
        rebuildCaches()
        persist()
        return DeletedSubPlanSnapshot(
            rootSubPlan: rootSub,
            removedPlans: removedPlans,
            removedAnchorBindings: removedBindings
        )
    }

    func restoreDeletedPlans(_ snapshot: DeletedSubPlanSnapshot) {
        let existingIds = Set(plans.map(\.id))
        let missing = snapshot.removedPlans.filter { !existingIds.contains($0.id) }
        guard !missing.isEmpty else { return }
        plans.append(contentsOf: missing)
        for binding in snapshot.removedAnchorBindings {
            if let idx = anchors.firstIndex(where: { $0.id == binding.anchorId }),
               !anchors[idx].planIds.contains(binding.planId) {
                anchors[idx].planIds.append(binding.planId)
            }
        }
        persist()
    }

    /// 勾选完成逻辑：
    /// - 无论主愿望还是子步骤，0ms 点击即刻落库（状态变为 `.completed`、写入 `ShineRecord`、同步 Reminders、刷新列表）
    /// - 随后以 `pendingCelebrationCommit = nil` & `initialStamped = true` 弹出纯喜悦花瓣庆祝海报（绝不重复落库或双倍计步）
    func togglePlanStatus(id: String, isPro: Bool = false, openPosterDirectly: Bool = false) async {
        _ = openPosterDirectly
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        if plans[idx].status == .completed {
            plans[idx].status = .ongoing
            plans[idx].completeTime = nil
            plans[idx].completedOnDeskDateKey = nil
            plans[idx].isCascadeCompleted = nil
            let remId = plans[idx].reminderIdentifier
            persist()
            recordCompanionHesitation()
            smartRecordPlanReopened()
            if let remId, isPro && twoWayRemindersSync {
                await AppleEcoService.shared.markReminderCompleted(identifier: remId, completed: false)
            }
            return
        }

        let target = plans[idx]
        let isSubStep = target.parentId != nil
        let isLastSubStep: Bool = {
            guard let pid = target.parentId else { return false }
            let remainingSiblings = plans.filter { $0.parentId == pid && $0.id != target.id && $0.status == .ongoing }
            return remainingSiblings.isEmpty
        }()

        let stepWeight = max(1, target.dewdropSize?.rawValue ?? 1)
        let beforeCollectibleIds = currentUnlockedCollectibleIds()
        let prevTotalShine = totalShineSteps
        smartMarkUserInteraction()
        pendingCelebrationCommit = nil
        guard let recordId = commitPlanCompletionImmediate(id: id, isPro: isPro, isGrand: true) else { return }
        if isSubStep {
            completedSubStepTitlesToday.append(target.name)
        }
        finalizeImmediateCompletion(beforeCollectibleIds: beforeCollectibleIds)

        await dispatchLayeredCelebration(
            actionTitle: target.name,
            sourceKind: isSubStep ? .subStep : .plan,
            linkedRecordIds: [recordId],
            previousTotalShine: prevTotalShine,
            estimatedStepDelta: stepWeight,
            isLastSubStep: isLastSubStep,
            habitTodayCountBefore: 0,
            explicitGrand: true,
            alreadyCommitted: true
        )
    }

    // MARK: - 习惯 CRUD 与待确认打卡

    @discardableResult
    func addHabit(name: String, isCoreHabit: Bool = false, rhythm: HabitRhythm? = nil) -> HabitItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let maxHabitTs = habits.map(\.createTime).max() ?? 0
        let ts = max(nowMs, maxHabitTs + 1)
        let habit = HabitItem(name: trimmed, createTime: ts, isCoreHabit: isCoreHabit, rhythm: rhythm)
        habits.insert(habit, at: 0)
        smartMarkUserInteraction()
        persist()
        return habit
    }

    func updateHabitRhythm(id: String, rhythm: HabitRhythm?) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].rhythm = rhythm
        persist()
        refreshAnchorNotificationsSoon()
    }

    /// 切换「今日护根留白」：仅记录主动留白日键，绝不写入 completionHistory、绝不增加 totalDays 或成长树步数
    @discardableResult
    func toggleHabitRestToday(id: String, now: Date = Date()) -> Bool {
        guard let idx = habits.firstIndex(where: { $0.id == id }), habits[idx].status == .active else { return false }
        let todayKey = HabitItem.formatDayKey(now)
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -90, to: now) ?? now
        let cutoffKey = HabitItem.formatDayKey(cutoffDate)
        var keys = (habits[idx].restDayKeys ?? []).filter { $0 >= cutoffKey }
        let nowResting: Bool
        if keys.contains(todayKey) {
            keys.removeAll { $0 == todayKey }
            nowResting = false
        } else {
            keys.append(todayKey)
            nowResting = true
        }
        habits[idx].restDayKeys = keys.isEmpty ? nil : keys
        persist()
        refreshAnchorNotificationsSoon()
        return nowResting
    }

    func presentSelfCompassionBreak(step: Int = 0) {
        selfCompassionInitialStep = step
        showSelfCompassionBreak = true
    }

    func updateHabitName(id: String, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].name = trimmed
        persist()
    }

    func deleteHabit(id: String) {
        if HabitItem.isBuiltinLockedId(id) {
            defaults.set(true, forKey: Self.builtinHabitsSeededV1Key)
        }
        habits.removeAll { $0.id == id }
        for i in anchors.indices {
            anchors[i].habitIds.removeAll { $0 == id }
        }
        persist()
    }

    func toggleHabitStatus(id: String) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].status = habits[idx].status == .active ? .stopped : .active
        persist()
    }

    func togglePinHabit(id: String) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].isPinned.toggle()
        persist()
    }

    func toggleCoreHabit(id: String) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].isCoreHabit.toggle()
        persist()
    }

    func setCoreHabit(id: String, value: Bool) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].isCoreHabit = value
        persist()
    }

    /// 微习惯打卡：0ms 点击即刻落库并弹出已完成喜悦花瓣海报；间隔 ≥3 天自动点亮「温柔回归」高光仪式
    func checkHabit(id: String, isPro: Bool = false) async {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let habitCountBefore = habits[idx].todayCheckCount()
        let gapDays = habits[idx].daysSinceLastCheck()
        let returnGap: Int? = (gapDays ?? 0) >= 3 ? gapDays : nil
        let name = habits[idx].name
        let beforeCollectibleIds = currentUnlockedCollectibleIds()
        let prevTotalShine = totalShineSteps

        pendingCelebrationCommit = nil
        smartMarkUserInteraction()
        guard let recordId = commitHabitCompletionImmediate(id: id, isPro: isPro, isGrand: true) else { return }
        finalizeImmediateCompletion(beforeCollectibleIds: beforeCollectibleIds)

        await dispatchLayeredCelebration(
            actionTitle: name,
            sourceKind: .habit,
            linkedRecordIds: [recordId],
            previousTotalShine: prevTotalShine,
            estimatedStepDelta: 1,
            isLastSubStep: false,
            habitTodayCountBefore: habitCountBefore,
            habitReturnGapDays: returnGap,
            explicitGrand: true,
            alreadyCommitted: true
        )
    }

    // MARK: - 时间锚点管理与一键节拍完成

    @discardableResult
    func addAnchor(
        name: String,
        triggerTime: String,
        repeatCycle: AnchorRepeatCycle,
        weeklyWeekday: Int = 2,
        monthlyDay: Int = 1,
        alarmEnabled: Bool = false,
        reminderEnabled: Bool? = nil,
        triggerTrack: AnchorTriggerTrack? = nil,
        lifeCueAction: String? = nil,
        roughWindow: AnchorRoughWindow? = nil,
        physicalCue: String? = nil
    ) -> AnchorItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let cleanCue = lifeCueAction?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPhysical = physicalCue?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedReminder = reminderEnabled ?? (triggerTrack != .lifeCue)
        let resolvedAlarm = (triggerTrack == .lifeCue) ? false : alarmEnabled
        let anchor = AnchorItem(
            name: trimmed,
            triggerTime: triggerTime,
            repeatCycle: repeatCycle,
            weeklyWeekday: weeklyWeekday,
            monthlyDay: monthlyDay,
            reminderEnabled: resolvedReminder,
            alarmEnabled: resolvedAlarm,
            triggerTrack: triggerTrack,
            lifeCueAction: (cleanCue?.isEmpty ?? true) ? nil : cleanCue,
            roughWindow: roughWindow,
            physicalCue: (cleanPhysical?.isEmpty ?? true) ? nil : cleanPhysical
        )
        anchors.insert(anchor, at: 0)
        anchors = sortAnchorsByDayTime(anchors)
        lastCreatedAnchorId = anchor.id
        smartMarkUserInteraction()
        persist()
        refreshAnchorNotificationsSoon()
        return anchor
    }

    func updateAnchor(_ anchor: AnchorItem) {
        guard let idx = anchors.firstIndex(where: { $0.id == anchor.id }) else { return }
        anchors[idx] = anchor
        anchors = sortAnchorsByDayTime(anchors)
        persist()
        refreshAnchorNotificationsSoon()
    }

    func sortAnchorsByDayTime(_ items: [AnchorItem]) -> [AnchorItem] {
        func windowOrder(_ w: AnchorRoughWindow?) -> Int {
            switch w {
            case .morning: return 8 * 60
            case .noon: return 12 * 60 + 30
            case .evening: return 18 * 60
            case .night: return 22 * 60
            case .none: return Int.max
            }
        }
        return items.sorted { a, b in
            let aMin = a.effectiveTriggerTrack == .lifeCue
                ? windowOrder(a.inferredRoughWindow)
                : (a.hourAndMinute.map { $0.hour * 60 + $0.minute } ?? windowOrder(a.inferredRoughWindow))
            let bMin = b.effectiveTriggerTrack == .lifeCue
                ? windowOrder(b.inferredRoughWindow)
                : (b.hourAndMinute.map { $0.hour * 60 + $0.minute } ?? windowOrder(b.inferredRoughWindow))
            if aMin != bMin { return aMin < bMin }
            if a.createTime != b.createTime { return a.createTime > b.createTime }
            return a.id > b.id
        }
    }

    func deleteAnchor(id: String) {
        anchors.removeAll { $0.id == id }
        persist()
        refreshAnchorNotificationsSoon()
    }

    func toggleAnchorReminder(id: String) {
        guard let idx = anchors.firstIndex(where: { $0.id == id }) else { return }
        guard anchors[idx].effectiveTriggerTrack != .lifeCue else { return }
        anchors[idx].reminderEnabled.toggle()
        if !anchors[idx].reminderEnabled {
            anchors[idx].alarmEnabled = false
        }
        persist()
        refreshAnchorNotificationsSoon()
    }

    func toggleAnchorAlarm(id: String) {
        guard let idx = anchors.firstIndex(where: { $0.id == id }) else { return }
        guard anchors[idx].effectiveTriggerTrack != .lifeCue,
              anchors[idx].reminderEnabled else {
            if anchors[idx].alarmEnabled {
                anchors[idx].alarmEnabled = false
                persist()
                refreshAnchorNotificationsSoon()
            }
            return
        }
        anchors[idx].alarmEnabled.toggle()
        persist()
        refreshAnchorNotificationsSoon()
    }

    func enableAnchorTimedReminder(
        anchorId: String,
        triggerTime: String,
        repeatCycle: AnchorRepeatCycle? = nil,
        weeklyWeekday: Int? = nil,
        monthlyDay: Int? = nil,
        reminderEnabled: Bool = true,
        alarmEnabled: Bool = false
    ) {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        let cleanTime = triggerTime.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTime.isEmpty else { return }
        let hasCue = anchors[idx].trimmedLifeCueAction != nil
        anchors[idx].triggerTrack = hasCue ? .dualTrack : .timedClock
        anchors[idx].triggerTime = cleanTime
        if let repeatCycle { anchors[idx].repeatCycle = repeatCycle }
        if let weeklyWeekday { anchors[idx].weeklyWeekday = min(7, max(1, weeklyWeekday)) }
        if let monthlyDay { anchors[idx].monthlyDay = min(31, max(1, monthlyDay)) }
        anchors[idx].reminderEnabled = reminderEnabled
        anchors[idx].alarmEnabled = reminderEnabled ? alarmEnabled : false
        anchors = sortAnchorsByDayTime(anchors)
        persist()
        refreshAnchorNotificationsSoon()
    }

    @discardableResult
    func disableAnchorTimedReminderToLifeCue(anchorId: String) -> Bool {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return false }
        guard anchors[idx].trimmedLifeCueAction != nil else { return false }
        anchors[idx].triggerTrack = .lifeCue
        anchors[idx].triggerTime = ""
        anchors[idx].reminderEnabled = false
        anchors[idx].alarmEnabled = false
        anchors = sortAnchorsByDayTime(anchors)
        persist()
        refreshAnchorNotificationsSoon()
        return true
    }

    func bindPlanToAnchor(anchorId: String, planId: String) {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        if !anchors[idx].planIds.contains(planId) {
            anchors[idx].planIds.append(planId)
            persist()
            refreshAnchorNotificationsSoon()
        }
    }

    func unbindPlanFromAnchor(anchorId: String, planId: String) {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        anchors[idx].planIds.removeAll { $0 == planId }
        persist()
        refreshAnchorNotificationsSoon()
    }

    func bindHabitToAnchor(anchorId: String, habitId: String) {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        if !anchors[idx].habitIds.contains(habitId) {
            anchors[idx].habitIds.append(habitId)
            persist()
            refreshAnchorNotificationsSoon()
        }
    }

    func unbindHabitFromAnchor(anchorId: String, habitId: String) {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        anchors[idx].habitIds.removeAll { $0 == habitId }
        persist()
        refreshAnchorNotificationsSoon()
    }

    func boundAnchors(forHabitId habitId: String) -> [AnchorItem] {
        anchors.filter { $0.habitIds.contains(habitId) }
    }

    func toggleHabitAnchorBinding(anchorId: String, habitId: String) {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if anchors[idx].habitIds.contains(habitId) {
            anchors[idx].habitIds.removeAll { $0 == habitId }
        } else {
            anchors[idx].habitIds.append(habitId)
        }
        if let hIdx = habits.firstIndex(where: { $0.id == habitId }) {
            habits[hIdx].foggReviewedAtMs = nowMs
            habits[hIdx].lastTouchedAtMs = nowMs
        }
        persist()
        refreshAnchorNotificationsSoon()
    }

    func foggFormulaText(for habit: HabitItem, anchor: AnchorItem) -> String {
        let step = (habit.starterStep?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? habit.starterStep!.trimmingCharacters(in: .whitespacesAndNewlines)
            : habit.name
        let lead: String
        if let cue = anchor.trimmedLifeCueAction {
            lead = "在「\(cue)」之后"
        } else if anchor.effectiveTriggerTrack != .lifeCue, !anchor.triggerTime.isEmpty {
            lead = "到点「\(anchor.name)」(\(anchor.triggerTime))"
        } else {
            lead = "锚点「\(anchor.name)」"
        }
        if let celebration = habit.trimmedCelebrationCue {
            return "\(lead) → 先做「\(step)」 → 立刻「\(celebration)」"
        }
        return "\(lead) → 先做「\(step)」"
    }

    func foggABCFormulaText(for habit: HabitItem, anchor: AnchorItem) -> String {
        let step = habit.trimmedStarterStep ?? habit.name
        let c = habit.trimmedCelebrationCue ?? "立刻给自己一个小庆祝"
        let lead: String
        if let cue = anchor.trimmedLifeCueAction {
            lead = "在「\(cue)」之后"
        } else if anchor.effectiveTriggerTrack != .lifeCue, !anchor.triggerTime.isEmpty {
            lead = "到点「\(anchor.name)」(\(anchor.triggerTime))"
        } else {
            lead = "锚点「\(anchor.name)」"
        }
        return "\(lead) → 先做「\(step)」 → 「\(c)」"
    }

    func recordAnchorRehearsal(anchorId: String, now: Date = Date()) {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        anchors[idx].rehearsedAtMs = Int64(now.timeIntervalSince1970 * 1000)
        persist()
    }

    func updateAnchorCueDetails(
        anchorId: String,
        name: String? = nil,
        triggerTrack: AnchorTriggerTrack?,
        lifeCueAction: String?,
        roughWindow: AnchorRoughWindow?,
        physicalCue: String?,
        triggerTime: String? = nil,
        repeatCycle: AnchorRepeatCycle? = nil,
        reminderEnabled: Bool? = nil,
        alarmEnabled: Bool? = nil
    ) {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        if let name {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { anchors[idx].name = trimmed }
        }
        anchors[idx].triggerTrack = triggerTrack
        let cleanCue = lifeCueAction?.trimmingCharacters(in: .whitespacesAndNewlines)
        anchors[idx].lifeCueAction = (cleanCue?.isEmpty ?? true) ? nil : cleanCue
        anchors[idx].roughWindow = roughWindow
        let cleanPhysical = physicalCue?.trimmingCharacters(in: .whitespacesAndNewlines)
        anchors[idx].physicalCue = (cleanPhysical?.isEmpty ?? true) ? nil : cleanPhysical
        if let triggerTime { anchors[idx].triggerTime = triggerTime }
        if let repeatCycle { anchors[idx].repeatCycle = repeatCycle }
        if let reminderEnabled {
            anchors[idx].reminderEnabled = reminderEnabled
            if !reminderEnabled {
                anchors[idx].alarmEnabled = false
            }
        }
        if let alarmEnabled {
            anchors[idx].alarmEnabled = anchors[idx].reminderEnabled ? alarmEnabled : false
        }
        if triggerTrack == .lifeCue {
            anchors[idx].triggerTime = ""
            anchors[idx].reminderEnabled = false
            anchors[idx].alarmEnabled = false
        }
        anchors = sortAnchorsByDayTime(anchors)
        persist()
        refreshAnchorNotificationsSoon()
    }

    func refreshAnchorNotificationsSoon() {
        let currentAnchors = anchors
        let currentPlans = plans
        let currentHabits = habits
        Task {
            await AppleEcoService.shared.refreshAnchorNotifications(
                anchors: currentAnchors,
                plans: currentPlans,
                habits: currentHabits
            )
        }
    }

    /// 一键完成时间锚点下全部待完成愿望与未打卡微习惯：0ms 立即批量落库并弹出喜悦花瓣庆祝海报
    func completeAllForAnchor(anchorId: String, isPro: Bool = false) async {
        guard let anchor = anchors.first(where: { $0.id == anchorId }) else { return }
        let targetPlans = plans.filter { anchor.planIds.contains($0.id) && $0.status == .ongoing }
        let targetHabits = habits.filter {
            anchor.habitIds.contains($0.id) &&
            $0.status == .active &&
            $0.dailyState() == .availableToday
        }
        let totalCount = targetPlans.count + targetHabits.count
        guard totalCount > 0 else { return }

        let title: String
        if totalCount == 1 {
            title = targetPlans.first?.name ?? targetHabits.first?.name ?? anchor.name
        } else {
            title = "「\(anchor.name)」全部 \(totalCount) 项行动"
        }

        let beforeCollectibleIds = currentUnlockedCollectibleIds()
        let prevTotalShine = totalShineSteps
        pendingCelebrationCommit = nil
        var linkedIds: [String] = []
        for p in targetPlans {
            if let rid = commitPlanCompletionImmediate(id: p.id, isPro: isPro, isGrand: true) {
                if p.parentId != nil {
                    completedSubStepTitlesToday.append(p.name)
                }
                linkedIds.append(rid)
            }
        }
        for h in targetHabits {
            if let rid = commitHabitCompletionImmediate(id: h.id, isPro: isPro, isGrand: true) {
                linkedIds.append(rid)
            }
        }
        guard !linkedIds.isEmpty else { return }
        finalizeImmediateCompletion(beforeCollectibleIds: beforeCollectibleIds)

        await dispatchLayeredCelebration(
            actionTitle: title,
            sourceKind: .anchor,
            linkedRecordIds: linkedIds,
            previousTotalShine: prevTotalShine,
            estimatedStepDelta: linkedIds.count,
            isLastSubStep: false,
            habitTodayCountBefore: 0,
            explicitGrand: true,
            alreadyCommitted: true
        )
    }

    /// 锚点内局部多选习惯/愿望后一次合盖庆祝（0ms 立即落库所选项并弹出喜悦海报）
    func completeSelectedForAnchor(
        anchorId: String,
        planIds: [String],
        habitIds: [String],
        isPro: Bool = false
    ) async {
        guard let anchor = anchors.first(where: { $0.id == anchorId }) else { return }
        let planSet = Set(planIds)
        let habitSet = Set(habitIds)
        let targetPlans = plans.filter { planSet.contains($0.id) && anchor.planIds.contains($0.id) && $0.status == .ongoing }
        let targetHabits = habits.filter { habitSet.contains($0.id) && anchor.habitIds.contains($0.id) && $0.status == .active }
        let totalCount = targetPlans.count + targetHabits.count
        guard totalCount > 0 else { return }

        let title: String
        if totalCount == 1 {
            title = targetPlans.first?.name ?? targetHabits.first?.name ?? anchor.name
        } else {
            title = "「\(anchor.name)」完成 \(totalCount) 项"
        }

        let beforeCollectibleIds = currentUnlockedCollectibleIds()
        let prevTotalShine = totalShineSteps
        pendingCelebrationCommit = nil
        var linkedIds: [String] = []
        for p in targetPlans {
            if let rid = commitPlanCompletionImmediate(id: p.id, isPro: isPro, isGrand: true) {
                if p.parentId != nil {
                    completedSubStepTitlesToday.append(p.name)
                }
                linkedIds.append(rid)
            }
        }
        for h in targetHabits {
            if let rid = commitHabitCompletionImmediate(id: h.id, isPro: isPro, isGrand: true) {
                linkedIds.append(rid)
            }
        }
        guard !linkedIds.isEmpty else { return }
        finalizeImmediateCompletion(beforeCollectibleIds: beforeCollectibleIds)

        await dispatchLayeredCelebration(
            actionTitle: title,
            sourceKind: .anchor,
            linkedRecordIds: linkedIds,
            previousTotalShine: prevTotalShine,
            estimatedStepDelta: linkedIds.count,
            isLastSubStep: false,
            habitTodayCountBefore: 0,
            explicitGrand: true,
            alreadyCommitted: true
        )
    }

    /// 「自然想起来了！」高阶庆祝：0ms 立即升格统计 naturalRecallCount 并落库所选项，弹出喜悦花瓣海报
    func celebrateNaturalRecallForAnchor(
        anchorId: String,
        planIds: [String] = [],
        habitIds: [String] = [],
        isPro: Bool = false
    ) async {
        guard let aIdx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        let anchor = anchors[aIdx]
        let planSet = Set(planIds)
        let habitSet = Set(habitIds)
        let targetPlans = plans.filter { planSet.contains($0.id) && anchor.planIds.contains($0.id) && $0.status == .ongoing }
        let targetHabits = habits.filter { habitSet.contains($0.id) && anchor.habitIds.contains($0.id) && $0.status == .active }
        let recallAnchorLabel = anchor.trimmedLifeCueAction.map { "「\($0)」" } ?? "锚点「\(anchor.name)」"
        let stepCount = max(1, targetPlans.count + targetHabits.count)
        let title: String
        if targetPlans.isEmpty && targetHabits.isEmpty {
            title = "自然想起\(recallAnchorLabel)"
        } else if stepCount == 1 {
            title = "自然想起 · \(targetPlans.first?.name ?? targetHabits.first?.name ?? anchor.name)"
        } else {
            title = "自然想起\(recallAnchorLabel)并顺手做完 \(stepCount) 项"
        }

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let beforeCollectibleIds = currentUnlockedCollectibleIds()
        let prevTotalShine = totalShineSteps
        pendingCelebrationCommit = nil
        anchors[aIdx].naturalRecallCount = (anchors[aIdx].naturalRecallCount ?? 0) + 1
        anchors[aIdx].lastNaturalRecallMs = nowMs

        var linkedIds: [String] = []
        for p in targetPlans {
            if let rid = commitPlanCompletionImmediate(id: p.id, isPro: isPro, isGrand: true, sourceKindOverride: .naturalRecallAnchor) {
                if p.parentId != nil {
                    completedSubStepTitlesToday.append(p.name)
                }
                linkedIds.append(rid)
            }
        }
        for h in targetHabits {
            if let rid = commitHabitCompletionImmediate(id: h.id, isPro: isPro, isGrand: true, sourceKindOverride: .naturalRecallAnchor) {
                linkedIds.append(rid)
            }
        }
        if linkedIds.isEmpty {
            let record = ShineRecord(
                timestamp: nowMs,
                title: "自然想起\(recallAnchorLabel)",
                isGrand: true,
                sourceKind: .naturalRecallAnchor
            )
            appendShineRecord(record)
            linkedIds.append(record.id)
        }
        finalizeImmediateCompletion(beforeCollectibleIds: beforeCollectibleIds, nowMs: nowMs)

        await dispatchLayeredCelebration(
            actionTitle: title,
            sourceKind: .naturalRecallAnchor,
            linkedRecordIds: linkedIds,
            previousTotalShine: prevTotalShine,
            estimatedStepDelta: stepCount,
            isLastSubStep: false,
            habitTodayCountBefore: 0,
            explicitGrand: true,
            alreadyCommitted: true
        )
    }

    private func finalizeImmediateCompletion(
        beforeCollectibleIds: Set<String>,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        lastCelebrationAtMs = nowMs
        RelaxationGuardService.shared.clearHesitationOnProgress()
        smartRecordActionCompleted(nowMs: nowMs)
        persist(asyncIO: true)
        evaluateNewlyUnlockedCollectible(beforeUnlockedIds: beforeCollectibleIds)
        triggerDewdropPulse(launchFlight: false, warmTone: true)
    }

    private func commitPlanCompletionImmediate(
        id: String,
        isPro: Bool,
        isGrand: Bool = true,
        sourceKindOverride: ShineSourceKind? = nil
    ) -> String? {
        guard let idx = plans.firstIndex(where: { $0.id == id }),
              plans[idx].status == .ongoing else { return nil }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let wasSubStep = plans[idx].parentId != nil
        let wasOnTodayDesk: Bool = {
            if wasSubStep {
                let rootId = topLevelPlanId(for: id)
                return plans.first(where: { $0.id == rootId && $0.parentId == nil })?.deskDateKey == todayKey
            } else {
                return plans[idx].deskDateKey == todayKey
            }
        }()

        plans[idx].status = .completed
        plans[idx].completeTime = nowMs
        plans[idx].completedOnDeskDateKey = wasOnTodayDesk ? todayKey : nil
        plans[idx].isCascadeCompleted = nil
        let targetName = plans[idx].name
        let remId = plans[idx].reminderIdentifier

        let descIds = descendantIds(of: id)
        for i in plans.indices where descIds.contains(plans[i].id) && plans[i].status == .ongoing {
            plans[i].status = .completed
            plans[i].completeTime = nowMs
            plans[i].completedOnDeskDateKey = nil
            plans[i].isCascadeCompleted = true
        }

        // 大愿望的今日子步完成后：绝不自动勾掉父愿望；今日此格圆满通关并退回温室，次日再自动续接下一小步
        if wasSubStep {
            let rootId = topLevelPlanId(for: id)
            if let rootIdx = plans.firstIndex(where: { $0.id == rootId && $0.parentId == nil && $0.status == .ongoing }) {
                plans[rootIdx].lastTouchedAtMs = nowMs
                if plans[rootIdx].deskDateKey == todayKey {
                    plans[rootIdx].deskDateKey = nil
                    plans[rootIdx].autoAssignedDeskDateKey = nil
                }
            }
        }

        let completedSet = descIds.union([id])
        var unboundAnyAnchor = false
        for i in anchors.indices {
            let beforeCount = anchors[i].planIds.count
            anchors[i].planIds.removeAll { completedSet.contains($0) }
            if anchors[i].planIds.count != beforeCount {
                unboundAnyAnchor = true
            }
        }
        for pid in completedSet {
            cancelLocalPlanNotification(planId: pid)
        }
        if unboundAnyAnchor {
            refreshAnchorNotificationsSoon()
        }

        let weight = plans[idx].dewdropSize?.rawValue
        let stepDelta = max(1, weight ?? 1)
        let prevTotal = totalShineSteps
        let prevToday = todayShineSteps
        let record = ShineRecord(
            timestamp: nowMs,
            title: targetName,
            isGrand: isGrand,
            stepWeight: weight,
            sourceKind: sourceKindOverride ?? (wasSubStep ? .subStep : .plan)
        )
        appendShineRecord(record)
        _ = (stepDelta, prevTotal, prevToday)

        if isPro && autoCalendarFootprint {
            Task {
                _ = await AppleEcoService.shared.recordFootprintToCalendar(
                    title: targetName,
                    notes: "微步愿望达成"
                )
            }
        }
        if let remId, isPro && twoWayRemindersSync {
            Task {
                await AppleEcoService.shared.markReminderCompleted(identifier: remId, completed: true)
            }
        }
        return record.id
    }

    private func commitHabitCompletionImmediate(
        id: String,
        isPro: Bool,
        isGrand: Bool = true,
        sourceKindOverride: ShineSourceKind? = nil
    ) -> String? {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return nil }
        let now = Date()
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        habits[idx].totalDays += 1
        habits[idx].completionHistory.append(nowMs)
        let todayKey = HabitItem.formatDayKey(now)
        if var restKeys = habits[idx].restDayKeys, restKeys.contains(todayKey) {
            restKeys.removeAll { $0 == todayKey }
            habits[idx].restDayKeys = restKeys.isEmpty ? nil : restKeys
        }
        let name = habits[idx].name
        let todayCount = habits[idx].todayCheckCount()
        let total = habits[idx].totalDays

        let record = ShineRecord(
            timestamp: nowMs,
            title: name,
            isGrand: isGrand,
            sourceKind: sourceKindOverride ?? .habit
        )
        appendShineRecord(record)

        if isPro && autoCalendarFootprint {
            Task {
                _ = await AppleEcoService.shared.recordFootprintToCalendar(
                    title: name,
                    notes: "今日第 \(todayCount) 次滋养 · 累计 \(total) 次"
                )
            }
        }
        return record.id
    }

    // MARK: - 欢迎信可选 10 秒真实微动作写入（未选/跳过则绝不调用）

    func commitWelcomeMicroAction(_ actionTitle: String) {
        let trimmed = actionTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let record = ShineRecord(title: trimmed, isGrand: true, sourceKind: .welcomeContract)
        appendShineRecord(record)
        lastCelebrationAtMs = record.timestamp
        persist()
        triggerDewdropPulse()
    }

    // MARK: - 分层庆祝调度（L1 轻浮条 / L2 完整海报 / L3 里程碑 / Replay）

    private func triggerDewdropPulse(launchFlight: Bool = true, warmTone: Bool = false) {
        dewdropPulseCounter += 1
        if launchFlight {
            dewdropFlightWarmTone = warmTone
            dewdropFlightSignal += 1
        }
    }

    private func triggerWarmStampDewdropFlight() {
        dewdropFlightWarmTone = true
        dewdropFlightSignal += 1
    }

    func dispatchLayeredCelebration(
        actionTitle: String,
        sourceKind: ShineSourceKind,
        linkedRecordIds: [String],
        previousTotalShine: Int,
        estimatedStepDelta: Int = 1,
        isLastSubStep: Bool,
        habitTodayCountBefore: Int,
        habitReturnGapDays: Int? = nil,
        explicitGrand: Bool,
        alreadyCommitted: Bool = false
    ) async {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let estimatedTotalShine = alreadyCommitted
            ? max(1, totalShineSteps)
            : (previousTotalShine + max(0, estimatedStepDelta))
        let estimatedStepToday = alreadyCommitted
            ? max(1, todayShineSteps)
            : max(1, todayShineSteps + max(0, estimatedStepDelta))
        let msSinceLast = lastCelebrationAtMs.map { max(0, nowMs - $0) }

        let decision = CelebrationLibrary.decideCelebrationRoute(
            CelebrationRouteInput(
                rhythmMode: .alwaysFull,
                sourceKind: sourceKind,
                stepNumberToday: estimatedStepToday,
                previousTotalShine: previousTotalShine,
                totalShineAfter: estimatedTotalShine,
                isLastSubStep: isLastSubStep,
                habitTodayCountBefore: habitTodayCountBefore,
                msSinceLastCelebration: msSinceLast,
                explicitGrand: explicitGrand
            )
        )

        // 每步均弹出精美手帐收藏卡，不提前发射飞行露珠、不走冗余 L1 浮条
        activeMicroToast = nil
        await presentFullCelebrationPoster(
            actionTitle: actionTitle,
            sourceKind: sourceKind,
            tier: decision.tier,
            stepNumberToday: estimatedStepToday,
            estimatedTotalShine: max(1, estimatedTotalShine),
            linkedRecordIds: linkedRecordIds,
            milestoneLabel: decision.milestoneLabel,
            habitReturnGapDays: habitReturnGapDays,
            explicitGrand: explicitGrand,
            initialStamped: alreadyCommitted
        )
    }

    func dismissMicroToast() {
        activeMicroToast = nil
    }

    func hasRecordedEmotionWeatherCareToday(now: Date = Date()) -> Bool {
        let todayKey = GentleCompanionEngine.formatLocalDayKey(Int64(now.timeIntervalSince1970 * 1000))
        return shineRecords.contains {
            $0.sourceKind == .emotionWeatherCare
                && GentleCompanionEngine.formatLocalDayKey($0.timestamp) == todayKey
        }
    }

    private func defaultEmotionCelebrationTitle(for emotion: SmartEmotionCheckIn) -> String {
        switch emotion {
        case .joyful: return "这份好心情值得好好记住"
        case .calm: return "今天也好好接住自己"
        case .tense: return "起风天也稳稳停了一下"
        case .anxious: return "云层偏厚也允许放轻一点"
        case .sad: return "阵雨天也接住了自己"
        case .tired: return "累了也允许自己歇会儿"
        }
    }

    /// 情绪天气低刺激柔光庆祝（每日至多向成长树贡献 1 步叶片，内置 4 重低刺激安全锁）
    func presentEmotionWeatherCelebration(for emotion: SmartEmotionCheckIn, customTitle: String? = nil) {
        let now = Date()
        let alreadyRecordedToday = hasRecordedEmotionWeatherCareToday(now: now)
        let trimmedCustom = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let resolvedTitle = trimmedCustom.isEmpty ? defaultEmotionCelebrationTitle(for: emotion) : trimmedCustom

        let stepDelta = alreadyRecordedToday ? 0 : 1
        let estimatedTotal = max(1, totalShineSteps + stepDelta)
        let stepToday = max(1, todayShineSteps + stepDelta)
        let milestoneLabel = alreadyRecordedToday
            ? "今日情绪关怀已记步 · 随时柔光歇会儿"
            : "情绪天气 · 柔光接住"

        smartMarkUserInteraction()
        activeMicroToast = nil
        pendingCelebrationCommit = .free(title: resolvedTitle, sourceKind: .emotionWeatherCare)

        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.presentFullCelebrationPoster(
                actionTitle: resolvedTitle,
                sourceKind: .emotionWeatherCare,
                tier: .l2,
                stepNumberToday: stepToday,
                estimatedTotalShine: estimatedTotal,
                linkedRecordIds: [],
                milestoneLabel: milestoneLabel,
                habitReturnGapDays: nil,
                explicitGrand: false,
                treeStepAlreadyRecordedToday: alreadyRecordedToday
            )
        }
    }

    private func presentFullCelebrationPoster(
        actionTitle: String,
        sourceKind: ShineSourceKind,
        tier: CelebrationTier,
        stepNumberToday: Int,
        estimatedTotalShine: Int? = nil,
        linkedRecordIds: [String],
        milestoneLabel: String?,
        habitReturnGapDays: Int? = nil,
        explicitGrand: Bool = true,
        treeStepAlreadyRecordedToday: Bool = false,
        initialStamped: Bool = false
    ) async {
        let initialPendingCommit = pendingCelebrationCommit
        let isEmotionWeatherCare = (sourceKind == .emotionWeatherCare)
        // 安全锁 1：情绪天气关怀禁止抽中 .joke 与 .sweet
        let contentKind: CelebrationContentKind = isEmotionWeatherCare
            ? .praise
            : rollCelebrationContentKind()
        let preferOnline = isEmotionWeatherCare ? false : preferOnlineQuotes
        let energy = dailyEnergyLevel
        let isGentleHabitReturn = (sourceKind == .habit && (habitReturnGapDays ?? 0) >= 3)

        let customPick: String? = {
            guard !isEmotionWeatherCare else { return nil }
            if !customAffirmations.isEmpty && Double.random(in: 0..<1) < 0.22,
               let custom = customAffirmations.randomElement() {
                return custom.replacingOccurrences(of: "{action}", with: actionTitle)
            }
            return nil
        }()

        async let famousTask = quoteService.takeFamousQuote(preferOnline: preferOnline)

        let quoteText: String
        let sweetText: String?
        let jokeText: String?
        if isEmotionWeatherCare {
            let weatherCalmQuotes = [
                "心情起雾或下雨的时候，不需要勉强自己立刻放晴，先安心接住现在的自己就好。",
                "能停下来照顾有点低落或疲惫的自己，本身就是非常温柔且诚实的勇气。",
                "乌云挡住太阳只是天气在换气，今天不用完成什么任务，先让自己舒服地待一会儿。",
                "哪怕今天只是安静地呼吸、喝一口温水，你依然稳稳地陪在自己身边。"
            ]
            let idx = abs(actionTitle.hashValue &+ stepNumberToday) % weatherCalmQuotes.count
            quoteText = weatherCalmQuotes[idx]
            sweetText = nil
            jokeText = nil
        } else {
            async let sweetTask = quoteService.takeSweetQuote()
            async let jokeTask = quoteService.takeColdJokeQuote(preferOnline: preferOnline)
            if let customPick {
                quoteText = customPick
            } else if isGentleHabitReturn, let returnQuote = CelebrationLibrary.gentleReturnQuotes.randomElement() {
                quoteText = returnQuote
            } else {
                quoteText = await quoteService.takePraiseQuote(
                    actionTitle: actionTitle,
                    energy: energy,
                    preferOnline: preferOnline
                )
            }
            sweetText = await sweetTask
            jokeText = await jokeTask
        }
        let famousItem = await famousTask
        if initialPendingCommit != nil && pendingCelebrationCommit != initialPendingCommit {
            return
        }

        let totalForDisplay = max(1, estimatedTotalShine ?? totalShineSteps)
        // 安全锁 4：情绪天气关怀锁定雨雾冬藏松弛签
        let fortune: MicroFortuneSlip
        if isEmotionWeatherCare {
            let rainWinterIds: Set<String> = ["f-5", "f-11", "f-19"]
            let rainWinterPool = CelebrationLibrary.fortuneSlips.filter {
                $0.season == "冬藏卷" || rainWinterIds.contains($0.id)
            }
            let fresh = rainWinterPool.filter { !recentFortuneIds.contains($0.id) }
            let pool = fresh.isEmpty ? rainWinterPool : fresh
            fortune = pool.randomElement() ?? CelebrationLibrary.fortuneSlips[0]
        } else {
            fortune = CelebrationLibrary.drawFortuneSlip(totalCount: totalForDisplay, recentIds: recentFortuneIds)
        }
        pushFortuneLru(fortune.id)

        celebrationSeq += 1
        let badge = isEmotionWeatherCare
            ? "柔光照顾自己"
            : CelebrationLibrary.computeAntiHustleBadgeTitle(
                stepNumberToday: stepNumberToday,
                tier: tier,
                sourceKind: sourceKind,
                habitReturnGapDays: habitReturnGapDays
            )
        let effectiveMilestone: String? = isGentleHabitReturn
            ? (milestoneLabel ?? "间隔 \(habitReturnGapDays ?? 3) 天温柔回归")
            : milestoneLabel

        let currentSeq = celebrationSeq
        let resolvedIsGrand = explicitGrand && (tier == .l3 || tier == .l2 || isGentleHabitReturn)
        var payload = CelebrationPayload(
            id: celebrationSeq,
            actionTitle: actionTitle,
            quote: quoteText,
            sweetQuote: sweetText,
            jokeQuote: jokeText,
            famousQuote: famousItem,
            aiQuote: nil,
            fortuneSlip: fortune,
            isGrand: resolvedIsGrand,
            milestoneTag: effectiveMilestone,
            tier: tier,
            sourceKind: sourceKind,
            stepNumberToday: stepNumberToday,
            totalShineNumber: totalForDisplay,
            linkedShineRecordIds: linkedRecordIds,
            badgeTitle: badge,
            contentKind: contentKind,
            praiseDimensionLabel: isEmotionWeatherCare ? "情绪天气柔光" : contentKind.eyebrowLabel,
            fixedCardStyleIndex: isCelebrationRandomStyle ? Int.random(in: 0..<4) : max(0, min(3, fixedCelebrationStyleIndex))
        )
        payload.initialStamped = initialStamped
        payload.treeStepAlreadyRecordedToday = treeStepAlreadyRecordedToday
        activeCelebration = payload

        // 安全锁 2：情绪天气关怀禁止强行运行冷面吐槽/霸总/冷笑话人设夸夸
        guard !isEmotionWeatherCare else { return }

        // 唤醒 AI 专属夸夸官：默认关闭以零延迟使用纯中文短句库；仅开关打开、且为非高频重复打卡时触发，并命中 7 天持久化缓存
        let normalizedTitleKey = "\(aiPersona.rawValue)::\(actionTitle.trimmingCharacters(in: .whitespacesAndNewlines))"
        if contentKind == .praise, let cachedAi = cachedAiPraise(for: normalizedTitleKey) {
            if var current = self.activeCelebration, current.id == currentSeq {
                current.aiQuote = cachedAi
                self.activeCelebration = current
            }
        } else {
            let isNonHabitOrGrand = (sourceKind != .habit) || tier == .l2 || tier == .l3
            let shouldFetchAiPraise = enableAiCelebrationPraise
                && isAiApiConfigured
                && contentKind == .praise
                && isNonHabitOrGrand
            #if DEBUG
            let allowNetworkAi = shouldFetchAiPraise && !UISnapshotLaunchConfig.isEnabled
            #else
            let allowNetworkAi = shouldFetchAiPraise
            #endif
            if allowNetworkAi {
                let persona = aiPersona
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    guard let aiText = try? await self.deepSeek.generatePersonalizedCelebration(actionTitle: actionTitle, persona: persona),
                          !aiText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        return
                    }
                    self.saveAiPraiseCache(aiText, for: normalizedTitleKey)
                    if var current = self.activeCelebration, current.id == currentSeq {
                        current.aiQuote = aiText
                        self.activeCelebration = current
                    }
                }
            }
        }
    }

    private func rollCelebrationContentKind() -> CelebrationContentKind {
        let roll = Int.random(in: 0..<100)
        if roll < rainbowRatio && rainbowRatio > 0 {
            // 在彩虹屁比例内自然穿插彩虹屁 / 微甜情话 / 名人名言（默认以彩虹屁为主）
            let sub = Int.random(in: 0..<100)
            if sub < 58 { return .praise }
            if sub < 80 { return .sweet }
            return .famous
        }
        if roll < rainbowRatio + fortuneRatio && fortuneRatio > 0 { return .fortune }
        if coldJokeRatio > 0 { return .joke }
        if rainbowRatio > 0 { return .praise }
        return .fortune
    }

    private func pushPraiseLru(_ id: String) {
        recentPraiseTemplateIds.removeAll { $0 == id }
        recentPraiseTemplateIds.append(id)
        if recentPraiseTemplateIds.count > 16 {
            recentPraiseTemplateIds = Array(recentPraiseTemplateIds.suffix(16))
        }
    }

    private func pushFortuneLru(_ id: String) {
        recentFortuneIds.removeAll { $0 == id }
        recentFortuneIds.append(id)
        if recentFortuneIds.count > 8 {
            recentFortuneIds = Array(recentFortuneIds.suffix(8))
        }
    }

    private func appendShineRecord(_ record: ShineRecord) {
        shineRecords.insert(record, at: 0)
        shineMonthIndex.insert(record)
    }

    private func currentUnlockedCollectibleIds() -> Set<String> {
        Set(
            EcoCollectibleCatalog.evaluate(
                shineRecords: shineRecords,
                plans: plans,
                habits: habits,
                anchors: anchors,
                collectedFortuneIds: collectedFortuneIds
            ).filter(\.isUnlocked).map(\.id)
        )
    }

    private func evaluateNewlyUnlockedCollectible(beforeUnlockedIds: Set<String>) {
        let after = EcoCollectibleCatalog.evaluate(
            shineRecords: shineRecords,
            plans: plans,
            habits: habits,
            anchors: anchors,
            collectedFortuneIds: collectedFortuneIds
        )
        if let picked = after.first(where: { $0.isUnlocked && !beforeUnlockedIds.contains($0.id) }) {
            newlyUnlockedCollectible = picked
        }
    }

    /// 未盖章时点击空白遮罩或 ×：安全暂缓并清空挂起提交（任务/习惯保持未完成，绝不提前写库；试看海报取消不再误记高权重取消压力）
    func cancelPendingCelebration() {
        let hadPending = pendingCelebrationCommit != nil
        pendingCelebrationCommit = nil
        activeCelebration = nil
        newlyUnlockedCollectible = nil
        if hadPending {
            smartMarkUserInteraction()
        }
    }

    func dismissActiveCelebration() {
        pendingCelebrationCommit = nil
        activeCelebration = nil
        newlyUnlockedCollectible = nil
    }

    /// 卡片收起后在主舞台发射暖金露珠飞入顶部成长树，彻底避免被卡片本身遮挡
    func launchWarmStampDewdropFlight(isReplay: Bool) {
        guard !isReplay else { return }
        triggerWarmStampDewdropFlight()
    }

    /// 火漆落印或按住共振确认：批量将关联 ShineRecord 升格为 isGrand = true（Replay 不重复写库）
    func confirmCelebrationStamp(linkedShineRecordIds: [String], isReplay: Bool) {
        guard !isReplay, !linkedShineRecordIds.isEmpty else { return }
        let targetSet = Set(linkedShineRecordIds)
        var changed = false
        for i in shineRecords.indices where targetSet.contains(shineRecords[i].id) {
            if !shineRecords[i].isGrand {
                shineRecords[i].isGrand = true
                changed = true
            }
        }
        if changed {
            persist()
        }
    }

    /// 用户完成长按圆印章或滑印落印：真正落库挂起的任务/习惯/锚点/自由庆祝，写 ShineRecord(isGrand: true) 并按需记录当前松弛签
    func confirmPendingCelebration(collectedFortuneId: String? = nil) {
        let beforeCollectibleIds = currentUnlockedCollectibleIds()
        let isReplayTier = (activeCelebration?.tier == .replay)
        if !isReplayTier, let fid = collectedFortuneId {
            recordCollectedFortune(id: fid)
        }

        if let commit = pendingCelebrationCommit {
            pendingCelebrationCommit = nil
            let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
            var didMutate = false

            switch commit {
            case .plan(let id, let isPro):
                if let target = plans.first(where: { $0.id == id }),
                   target.status == .ongoing,
                   commitPlanCompletionImmediate(id: id, isPro: isPro, isGrand: true) != nil {
                    if target.parentId != nil {
                        completedSubStepTitlesToday.append(target.name)
                    }
                    didMutate = true
                }

            case .habit(let id, let isPro):
                if commitHabitCompletionImmediate(id: id, isPro: isPro, isGrand: true) != nil {
                    didMutate = true
                }

            case .anchorAll(let anchorId, let isPro):
                if let anchor = anchors.first(where: { $0.id == anchorId }) {
                    let targetPlans = plans.filter { anchor.planIds.contains($0.id) && $0.status == .ongoing }
                    let targetHabits = habits.filter {
                        anchor.habitIds.contains($0.id) &&
                        $0.status == .active &&
                        $0.dailyState() == .availableToday
                    }
                    for p in targetPlans {
                        if commitPlanCompletionImmediate(id: p.id, isPro: isPro, isGrand: true) != nil {
                            if p.parentId != nil {
                                completedSubStepTitlesToday.append(p.name)
                            }
                            didMutate = true
                        }
                    }
                    for h in targetHabits {
                        if commitHabitCompletionImmediate(id: h.id, isPro: isPro, isGrand: true) != nil {
                            didMutate = true
                        }
                    }
                }

            case .anchorSelection(let anchorId, let planIds, let habitIds, let isPro):
                if let anchor = anchors.first(where: { $0.id == anchorId }) {
                    let planSet = Set(planIds)
                    let habitSet = Set(habitIds)
                    let targetPlans = plans.filter { planSet.contains($0.id) && anchor.planIds.contains($0.id) && $0.status == .ongoing }
                    let targetHabits = habits.filter { habitSet.contains($0.id) && anchor.habitIds.contains($0.id) && $0.status == .active }
                    for p in targetPlans {
                        if commitPlanCompletionImmediate(id: p.id, isPro: isPro, isGrand: true) != nil {
                            if p.parentId != nil {
                                completedSubStepTitlesToday.append(p.name)
                            }
                            didMutate = true
                        }
                    }
                    for h in targetHabits {
                        if commitHabitCompletionImmediate(id: h.id, isPro: isPro, isGrand: true) != nil {
                            didMutate = true
                        }
                    }
                }

            case .anchorNaturalRecall(let anchorId, let planIds, let habitIds, let isPro):
                if let aIdx = anchors.firstIndex(where: { $0.id == anchorId }) {
                    anchors[aIdx].naturalRecallCount = (anchors[aIdx].naturalRecallCount ?? 0) + 1
                    anchors[aIdx].lastNaturalRecallMs = nowMs
                    let anchor = anchors[aIdx]
                    let planSet = Set(planIds)
                    let habitSet = Set(habitIds)
                    let targetPlans = plans.filter { planSet.contains($0.id) && anchor.planIds.contains($0.id) && $0.status == .ongoing }
                    let targetHabits = habits.filter { habitSet.contains($0.id) && anchor.habitIds.contains($0.id) && $0.status == .active }
                    var itemCommitted = false
                    for p in targetPlans {
                        if commitPlanCompletionImmediate(id: p.id, isPro: isPro, isGrand: true, sourceKindOverride: .naturalRecallAnchor) != nil {
                            if p.parentId != nil {
                                completedSubStepTitlesToday.append(p.name)
                            }
                            itemCommitted = true
                        }
                    }
                    for h in targetHabits {
                        if commitHabitCompletionImmediate(id: h.id, isPro: isPro, isGrand: true, sourceKindOverride: .naturalRecallAnchor) != nil {
                            itemCommitted = true
                        }
                    }
                    if !itemCommitted {
                        let cueTitle = anchor.trimmedLifeCueAction.map { "「\($0)」" } ?? "锚点「\(anchor.name)」"
                        let record = ShineRecord(
                            timestamp: nowMs,
                            title: "自然想起\(cueTitle)",
                            isGrand: true,
                            sourceKind: .naturalRecallAnchor
                        )
                        appendShineRecord(record)
                    }
                    didMutate = true
                }

            case .flashBlitz(let planIds, let customTitles, let summaryTitle, let isPro):
                var committedAnyPlan = false
                for pid in planIds {
                    if commitPlanCompletionImmediate(id: pid, isPro: isPro, isGrand: true, sourceKindOverride: .flashBlitz) != nil {
                        committedAnyPlan = true
                        didMutate = true
                    }
                }
                if !customTitles.isEmpty || !committedAnyPlan {
                    let recordTitle: String
                    if !customTitles.isEmpty && committedAnyPlan {
                        recordTitle = "3 分钟闪电战顺手扫净：\(customTitles.joined(separator: "、"))"
                    } else {
                        recordTitle = summaryTitle
                    }
                    let record = ShineRecord(timestamp: nowMs, title: recordTitle, isGrand: true, sourceKind: .flashBlitz)
                    appendShineRecord(record)
                    didMutate = true
                }

            case .free(let title, let sourceKind):
                let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
                let nowDate = Date(timeIntervalSince1970: TimeInterval(nowMs) / 1000.0)
                let shouldCreditStep: Bool
                if sourceKind == .growthMorningLight {
                    shouldCreditStep = (lastMorningLightCreditDayKey != todayKey)
                } else if sourceKind == .emotionWeatherCare {
                    shouldCreditStep = !hasRecordedEmotionWeatherCareToday(now: nowDate)
                } else {
                    shouldCreditStep = true
                }
                if shouldCreditStep {
                    let isGrandRecord = (sourceKind != .emotionWeatherCare)
                    let record = ShineRecord(timestamp: nowMs, title: title, isGrand: isGrandRecord, sourceKind: sourceKind)
                    appendShineRecord(record)
                    if sourceKind == .growthMorningLight {
                        lastMorningLightCreditDayKey = todayKey
                        defaults.set(todayKey, forKey: Self.lastMorningLightCreditDayKeyName)
                    }
                    didMutate = true
                }
                if sourceKind == .emotionWeatherCare {
                    // 盖章后关闭承接卡，且保留用户有效手选情绪窗口
                    activeEmotionWeatherCare = nil
                }
            }

            if didMutate {
                lastCelebrationAtMs = nowMs
                RelaxationGuardService.shared.clearHesitationOnProgress()
                smartRecordActionCompleted(nowMs: nowMs)
                persist(asyncIO: true)
                evaluateNewlyUnlockedCollectible(beforeUnlockedIds: beforeCollectibleIds)
                triggerDewdropPulse(launchFlight: false, warmTone: true)
            } else if !isReplayTier, collectedFortuneId != nil {
                evaluateNewlyUnlockedCollectible(beforeUnlockedIds: beforeCollectibleIds)
            }
            return
        }

        guard let payload = activeCelebration else { return }
        confirmCelebrationStamp(
            linkedShineRecordIds: payload.linkedShineRecordIds,
            isReplay: payload.tier == .replay
        )
        evaluateNewlyUnlockedCollectible(beforeUnlockedIds: beforeCollectibleIds)
    }

    // MARK: - 设置项控制

    func setAppearanceMode(_ mode: AppAppearanceMode) {
        appearanceMode = mode
        defaults.set(mode.rawValue, forKey: Self.appearanceModeKey)
        persist()
    }

    func setCelebrationRhythmMode(_ mode: CelebrationRhythmMode) {
        celebrationRhythmMode = .alwaysFull
        defaults.set(CelebrationRhythmMode.alwaysFull.rawValue, forKey: Self.celebrationRhythmKey)
        persist()
    }

    func setRainbowRatio(_ ratio: Int) {
        let clamped = max(0, min(100 - fortuneRatio, ratio))
        rainbowRatio = clamped
        persist()
    }

    func setCelebrationRatios(ai: Int, rainbow: Int) {
        let clampedRainbow = max(0, min(100 - fortuneRatio, rainbow))
        aiRatio = 0
        rainbowRatio = clampedRainbow
        persist()
    }

    func setSpotlightRatios(rainbow: Int, fortune: Int) {
        let clampedFortune = max(0, min(100, fortune))
        let clampedRainbow = max(0, min(100 - clampedFortune, rainbow))
        fortuneRatio = clampedFortune
        rainbowRatio = clampedRainbow
        aiRatio = 0
        defaults.set(clampedFortune, forKey: "celebration_fortune_ratio_v1")
        persist()
    }

    func setSoundEnabled(_ enabled: Bool) {
        soundEnabled = enabled
        SensoryFeedbackService.shared.chargeSoundEnabled = enabled
        persist()
    }

    func setAiPersona(_ persona: AiCelebrationPersona) {
        aiPersona = persona
        persist()
    }

    func setThemeSkin(_ skin: CelebrationThemeSkin) {
        themeSkin = skin
        persist()
    }

    func setCelebrationPosterMode(isRandom: Bool, fixedIndex: Int? = nil) {
        isCelebrationRandomStyle = isRandom
        defaults.set(isRandom, forKey: "celebration_random_style")
        if let fixedIndex {
            let clamped = max(0, min(3, fixedIndex))
            fixedCelebrationStyleIndex = clamped
            defaults.set(clamped, forKey: "celebration_fixed_style_idx")
        }
        persist()
    }

    var allCelebrationRituals: [String] {
        Self.defaultCelebrationRituals + customCelebrationRituals
    }

    func rituals(for scene: CelebrationRitualScene) -> [String] {
        switch scene {
        case .all:
            return enabledCelebrationRituals.isEmpty ? Self.defaultCelebrationRituals : enabledCelebrationRituals
        case .publicDiscrete, .homeJoy, .bedtimeCalm:
            let sceneCandidates = scene.presetRituals + customCelebrationRituals
            let enabledMatches = sceneCandidates.filter { enabledCelebrationRituals.contains($0) }
            if !enabledMatches.isEmpty {
                return enabledMatches
            }
            return scene.presetRituals
        }
    }

    func pickCelebrationRitual(seed: Int) -> String {
        // 安全锁 3：情绪天气关怀海报锁定睡前静心舒缓微动作
        if activeCelebration?.sourceKind == .emotionWeatherCare {
            let calmPool = CelebrationRitualScene.bedtimeCalm.presetRituals
            guard !calmPool.isEmpty else { return Self.defaultCelebrationRituals[0] }
            return calmPool[abs(seed) % calmPool.count]
        }
        if !isCelebrationRitualRandom, !fixedCelebrationRitual.isEmpty {
            if celebrationRitualScene == .all
                || celebrationRitualScene.presetRituals.contains(fixedCelebrationRitual)
                || customCelebrationRituals.contains(fixedCelebrationRitual) {
                return fixedCelebrationRitual
            }
        }
        let pool = rituals(for: celebrationRitualScene)
        guard !pool.isEmpty else { return Self.defaultCelebrationRituals[0] }
        return pool[abs(seed) % pool.count]
    }

    func setCelebrationRitualScene(_ scene: CelebrationRitualScene) {
        celebrationRitualScene = scene
        defaults.set(scene.rawValue, forKey: Self.celebrationRitualSceneKey)
        persist()
    }

    func previewCelebrationRitual(_ ritual: String) {
        let trimmed = ritual.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        previewRitualText = trimmed
    }

    func setCelebrationRitualMode(isRandom: Bool, fixed: String? = nil) {
        isCelebrationRitualRandom = isRandom
        defaults.set(isRandom, forKey: "celebration_ritual_random")
        if let fixed, !fixed.isEmpty {
            fixedCelebrationRitual = fixed
            defaults.set(fixed, forKey: "celebration_fixed_ritual_v2")
        }
        persist()
    }

    func toggleCelebrationRitual(_ ritual: String) {
        if !isCelebrationRitualRandom {
            setCelebrationRitualMode(isRandom: false, fixed: ritual)
            return
        }
        if let idx = enabledCelebrationRituals.firstIndex(of: ritual) {
            guard enabledCelebrationRituals.count > 1 else { return }
            enabledCelebrationRituals.remove(at: idx)
        } else {
            enabledCelebrationRituals.append(ritual)
        }
        defaults.set(enabledCelebrationRituals, forKey: "celebration_enabled_rituals_v2")
        persist()
    }

    func addCustomCelebrationRitual(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !allCelebrationRituals.contains(trimmed) else { return }
        customCelebrationRituals.append(trimmed)
        enabledCelebrationRituals.append(trimmed)
        defaults.set(customCelebrationRituals, forKey: "celebration_custom_rituals")
        defaults.set(enabledCelebrationRituals, forKey: "celebration_enabled_rituals_v2")
        if !isCelebrationRitualRandom {
            setCelebrationRitualMode(isRandom: false, fixed: trimmed)
        } else {
            persist()
        }
    }

    func deleteCustomCelebrationRitual(_ ritual: String) {
        customCelebrationRituals.removeAll { $0 == ritual }
        enabledCelebrationRituals.removeAll { $0 == ritual }
        if enabledCelebrationRituals.isEmpty {
            enabledCelebrationRituals = [Self.defaultCelebrationRituals[0]]
        }
        if fixedCelebrationRitual == ritual {
            fixedCelebrationRitual = enabledCelebrationRituals[0]
            defaults.set(fixedCelebrationRitual, forKey: "celebration_fixed_ritual_v2")
        }
        defaults.set(customCelebrationRituals, forKey: "celebration_custom_rituals")
        defaults.set(enabledCelebrationRituals, forKey: "celebration_enabled_rituals_v2")
        persist()
    }

    func setSoundPack(_ pack: CelebrationSoundPack) {
        soundPack = pack
        persist()
    }

    func addCustomAffirmation(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        customAffirmations.removeAll { $0 == trimmed }
        customAffirmations.insert(trimmed, at: 0)
        persist()
    }

    func removeCustomAffirmation(_ text: String) {
        customAffirmations.removeAll { $0 == text }
        persist()
    }

    func setQuoteSourceMode(_ mode: QuoteSourceMode) {
        quoteSourceMode = mode
        defaults.set(mode.rawValue, forKey: Self.quoteSourceModeKey)
        if mode == .onlineFirst {
            Task { await quoteService.warmUp(preferOnline: true) }
        }
    }

    func setCelebrationLayoutStyle(_ style: CelebrationLayoutStyle) {
        celebrationLayoutStyle = style
        defaults.set(style.rawValue, forKey: Self.celebrationLayoutKey)
        persist()
    }

    private var preferOnlineQuotes: Bool {
        quoteSourceMode == .onlineFirst
    }

    func warmUpQuotesIfNeeded() {
        let preferOnline = preferOnlineQuotes
        Task { await quoteService.ensureWarmedUp(preferOnline: preferOnline) }
    }

    func pickNextCelebrationQuote() async -> String {
        if !customAffirmations.isEmpty && Double.random(in: 0..<1) < 0.18 {
            return customAffirmations.randomElement() ?? customAffirmations[0]
        }
        let roll = Int.random(in: 0..<100)
        if roll < rainbowRatio {
            return await quoteService.takeRainbowQuote(preferOnline: preferOnlineQuotes)
        } else {
            return await quoteService.takeColdJokeQuote(preferOnline: preferOnlineQuotes)
        }
    }

    func setDailyEnergyLevel(_ level: DailyEnergyLevel) {
        dailyEnergyLevel = level
        isLowEnergyShieldBypassed = false
        isLowEnergyResting = false
        autoLowEnergyActivated = false
        let todayKey = todayDayKey()
        if level == .light {
            lowEnergyRestingDayKey = ""
            lowEnergyPinnedPlanId = nil
            defaults.set(todayKey, forKey: SmartNowStore.manualLightDayKey)
            smartRecordEnergyTurnedOff(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
        }
        defaults.set(level.rawValue, forKey: Self.dailyEnergyKey)
        defaults.set(todayKey, forKey: Self.dailyEnergyDateKey)
        defaults.set("", forKey: SmartNowStore.autoLowEnergyFlagKey)
        refreshCompanionAssessment()
        smartRebuildAndReschedule(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
    }

    func activateLowEnergyFocusShield() {
        setDailyEnergyLevel(.low)
    }

    // MARK: - 物理双池隔离 / WIP 3-2-1 槽位 / 昨日余温 / 晚间收桌 / 主动放下 / 动机保鲜 6 套机制

    func completeDualPoolMigration(selectedTodayIds: [String]) {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let maxCap = dailyEnergyLevel.deskCapacity
        let picked = Set(selectedTodayIds.prefix(maxCap))
        var placedAny = false
        for i in plans.indices where picked.contains(plans[i].id) && isEligibleForTodayDesk(plans[i]) {
            plans[i].deskDateKey = todayKey
            plans[i].lastTouchedAtMs = nowMs
            placedAny = true
        }
        if placedAny {
            isLowEnergyResting = false
            isLowEnergyShieldBypassed = false
        }
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        persist()
    }

    func dismissDualPoolMigrationGuide() {
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        needsDualPoolMigrationGuide = false
    }

    // MARK: - 严格门禁与四端统一前台投影（零存储迁移）

    /// 递归寻找顶层愿望下第 1 条未完成叶子子步（与卡片展开排序一致）
    private func firstPendingLeafPlan(under rootId: String, visited: inout Set<String>) -> PlanItem? {
        guard visited.insert(rootId).inserted else { return nil }
        for child in directSubPlans(of: rootId) where child.status == .ongoing {
            let grandChildrenOngoing = directSubPlans(of: child.id).filter { $0.status == .ongoing }
            if grandChildrenOngoing.isEmpty {
                return child
            }
            if let deeper = firstPendingLeafPlan(under: child.id, visited: &visited) {
                return deeper
            }
        }
        return nil
    }

    /// 严格门禁：仅以下顶层进行中愿望允许进入「今日小木盘 / 明日盘」：
    /// 1. 已有任意非归档子步（有未完成子步推第 1 步；全完成则以「待收官」放行）；
    /// 2. 或无子步且已显式确认「已经很小了」(actionAbilityTiny == true)。
    func isEligibleForTodayDesk(_ plan: PlanItem) -> Bool {
        guard plan.parentId == nil, plan.status == .ongoing else { return false }
        let prog = subProgress(of: plan.id)
        if prog.total > 0 || !directSubPlans(of: plan.id).isEmpty {
            return true
        }
        return plan.actionAbilityTiny == true
    }

    /// 四端统一投影：大愿望仅推送第 1 个未完成子步（或全完待收官），小愿望直推自身
    func todayDeskPresentation(for rootPlan: PlanItem) -> TodayDeskSlotPresentation {
        let prog = subProgress(of: rootPlan.id)
        var visited: Set<String> = []
        if let nextSub = firstPendingLeafPlan(under: rootPlan.id, visited: &visited) {
            return TodayDeskSlotPresentation(
                rootPlan: rootPlan,
                actionPlan: nextSub,
                kind: .activeSubStep(
                    parentName: rootPlan.name,
                    completedSubCount: prog.completed,
                    totalSubCount: max(prog.total, 1)
                )
            )
        }
        if prog.total > 0 {
            return TodayDeskSlotPresentation(
                rootPlan: rootPlan,
                actionPlan: rootPlan,
                kind: .readyToCloseParent(completedSubCount: prog.total)
            )
        }
        return TodayDeskSlotPresentation(
            rootPlan: rootPlan,
            actionPlan: rootPlan,
            kind: .singleTiny
        )
    }

    @discardableResult
    func placePlanOnTodayDesk(id: String) -> DeskPlacementResult {
        guard let idx = plans.firstIndex(where: { $0.id == id && $0.parentId == nil && $0.status == .ongoing }) else {
            return .alreadyOnDesk
        }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        if plans[idx].deskDateKey == todayKey {
            return .alreadyOnDesk
        }
        guard isEligibleForTodayDesk(plans[idx]) else {
            return .needsStarterStep(plan: plans[idx])
        }
        let capacity = dailyEnergyLevel.deskCapacity
        if todayDeskPlans.count >= capacity {
            return .deskFull(currentDeskPlans: todayDeskPlans, capacity: capacity)
        }
        plans[idx].deskDateKey = todayKey
        plans[idx].resurfaceAtMs = nil
        plans[idx].lastTouchedAtMs = nowMs
        isLowEnergyResting = false
        isLowEnergyShieldBypassed = false
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        persist()
        return .placed
    }

    /// 5 秒轻窗动作 1：写下今日第 1 条起手子步并摆上今日小木盘
    @discardableResult
    func prepareAndPlacePlanOnTodayDesk(parentId: String, starterStepName: String) -> DeskPlacementResult {
        guard let parent = plans.first(where: { $0.id == parentId && $0.parentId == nil && $0.status == .ongoing }) else {
            return .alreadyOnDesk
        }
        let trimmed = starterStepName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .needsStarterStep(plan: parent)
        }
        _ = addSubPlan(parentId: parentId, name: trimmed)
        return placePlanOnTodayDesk(id: parentId)
    }

    /// 5 秒轻窗动作 2：显式确认「它已经够小了」并直接摆上今日小木盘
    @discardableResult
    func markTinyAndPlacePlanOnTodayDesk(id: String) -> DeskPlacementResult {
        guard let idx = plans.firstIndex(where: { $0.id == id && $0.parentId == nil && $0.status == .ongoing }) else {
            return .alreadyOnDesk
        }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        plans[idx].actionAbilityTiny = true
        plans[idx].foggReviewedAtMs = plans[idx].foggReviewedAtMs ?? nowMs
        plans[idx].lastTouchedAtMs = nowMs
        persist()
        return placePlanOnTodayDesk(id: id)
    }

    func swapPlanOntoTodayDesk(incomingId: String, outgoingId: String) {
        guard let inIdx = plans.firstIndex(where: { $0.id == incomingId && $0.parentId == nil && $0.status == .ongoing }),
              isEligibleForTodayDesk(plans[inIdx]) else {
            return
        }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        if let outIdx = plans.firstIndex(where: { $0.id == outgoingId }) {
            plans[outIdx].deskDateKey = nil
            plans[outIdx].lastTouchedAtMs = nowMs
        }
        plans[inIdx].deskDateKey = todayKey
        plans[inIdx].resurfaceAtMs = nil
        plans[inIdx].lastTouchedAtMs = nowMs
        isLowEnergyResting = false
        isLowEnergyShieldBypassed = false
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        persist()
    }

    func returnPlanToGreenhouse(id: String) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        plans[idx].deskDateKey = nil
        plans[idx].lastTouchedAtMs = nowMs
        plans[idx].foggReviewedAtMs = nowMs
        persist()
    }

    @discardableResult
    func returnAllCarryoverToGreenhouse() -> Int {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        var count = 0
        for i in plans.indices where plans[i].parentId == nil && plans[i].status == .ongoing {
            if let dk = plans[i].deskDateKey, dk < todayKey {
                plans[i].deskDateKey = nil
                count += 1
            }
        }
        if count > 0 {
            persist()
        }
        return count
    }

    @discardableResult
    func clearTodayDeskToGreenhouse() -> Int {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        var count = 0
        for i in plans.indices where plans[i].parentId == nil && plans[i].status == .ongoing {
            if let dk = plans[i].deskDateKey, dk <= todayKey {
                plans[i].deskDateKey = nil
                count += 1
            }
        }
        if count > 0 {
            persist()
        }
        return count
    }

    func releasePlanMindfully(id: String, note: String? = nil, celebrate: Bool = true) async {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        let planName = plans[idx].name
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        plans[idx].droppedAtMs = nowMs
        let cleanNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        plans[idx].dropNote = (cleanNote?.isEmpty ?? true) ? nil : cleanNote
        plans[idx].deskDateKey = nil
        archivePlan(id: id)
        if celebrate {
            await presentPendingFreeCelebration(
                title: "主动放下「\(planName)」",
                sourceKind: .mindfulRelease,
                emitSensory: true
            )
        }
    }

    func applyWarmthDowngrade(planId: String, newMiniName: String) {
        let trimmed = newMiniName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = plans.firstIndex(where: { $0.id == planId }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if plans[idx].originalWarmName == nil {
            plans[idx].originalWarmName = plans[idx].name
        }
        plans[idx].name = trimmed
        plans[idx].actionAbilityTiny = true
        plans[idx].foggReviewedAtMs = nowMs
        plans[idx].lastTouchedAtMs = nowMs
        persist()
    }

    // MARK: - 轻装整理 · 福格三要素评估、综合评分与智能小木盘排盘（严格零兜底）

    func boundAnchors(forPlanId planId: String) -> [AnchorItem] {
        anchors.filter { $0.planIds.contains(planId) }
    }

    func togglePlanAnchorBinding(anchorId: String, planId: String) {
        guard let aIdx = anchors.firstIndex(where: { $0.id == anchorId }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if anchors[aIdx].planIds.contains(planId) {
            anchors[aIdx].planIds.removeAll { $0 == planId }
        } else {
            anchors[aIdx].planIds.append(planId)
        }
        if let pIdx = plans.firstIndex(where: { $0.id == planId }) {
            plans[pIdx].foggReviewedAtMs = nowMs
            plans[pIdx].lastTouchedAtMs = nowMs
        }
        persist()
        refreshAnchorNotificationsSoon()
    }

    func updatePlanMotivation(id: String, level: PlanMotivationLevel?) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        plans[idx].motivationLevel = level
        plans[idx].foggReviewedAtMs = nowMs
        plans[idx].lastTouchedAtMs = nowMs
        persist()
    }

    func updatePlanAbilityTiny(id: String, isTiny: Bool?) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        plans[idx].actionAbilityTiny = isTiny
        plans[idx].foggReviewedAtMs = nowMs
        plans[idx].lastTouchedAtMs = nowMs
        persist()
    }

    /// 轻装整理按动机分档冷却天数（很想做 3 天 / 有点想或仅先放着 7 天 / 暂时无感 14 天）
    func declutterCooldownDays(for plan: PlanItem) -> Int {
        plan.motivationLevel?.declutterCooldownDays ?? 7
    }

    /// 判断愿望当前是否到期需要进入轻装整理台复检（未标过立即到期；标过则满对应冷却天数后才重新出现）
    func isPlanDueForDeclutter(_ plan: PlanItem, now: Date = Date()) -> Bool {
        guard let reviewedAtMs = plan.foggReviewedAtMs else { return true }
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let cooldownMs = Int64(declutterCooldownDays(for: plan)) * 86_400_000
        return (nowMs - reviewedAtMs) >= cooldownMs
    }

    /// 轻装整理台当前到期队列（未标记优先，其后按添加时间顺序；已标且未满冷却期与已约明日的不重复出现）
    func declutterDuePlans(now: Date = Date(), includeCreatedToday: Bool = true) -> [PlanItem] {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let minAgeMs: Int64 = 86_400_000
        return greenhousePlans
            .filter { plan in
                guard isPlanDueForDeclutter(plan, now: now),
                      !isPlanScheduledForTomorrowDesk(plan, now: now) else {
                    return false
                }
                return includeCreatedToday || (nowMs - plan.createTime) >= minAgeMs
            }
            .sorted { a, b in
                let aReviewed = a.foggReviewedAtMs != nil
                let bReviewed = b.foggReviewedAtMs != nil
                if aReviewed != bReviewed { return !aReviewed }
                if a.createTime != b.createTime { return a.createTime < b.createTime }
                return a.id < b.id
            }
    }

    /// 冷却期内已整理过的温室愿望（方便用户随时切过去提前改标）
    func declutterCoolingPlans(now: Date = Date()) -> [PlanItem] {
        greenhousePlans
            .filter { !isPlanDueForDeclutter($0, now: now) && !isPlanScheduledForTomorrowDesk($0, now: now) }
            .sorted { a, b in
                let aMs = a.foggReviewedAtMs ?? 0
                let bMs = b.foggReviewedAtMs ?? 0
                if aMs != bMs { return aMs > bMs }
                if a.createTime != b.createTime { return a.createTime > b.createTime }
                return a.id < b.id
            }
    }

    /// 显式记录本次轻装整理审阅时间（触发对应动机冷却或先放着 7 天冷却）
    func markPlanDeclutterReviewed(id: String, now: Date = Date()) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        plans[idx].foggReviewedAtMs = nowMs
        plans[idx].lastTouchedAtMs = nowMs
        persist()
    }

    /// 实时判定单条愿望是否满足排入明日小木盘的严格门禁与零兜底资格（顶层进行中 + 过今日门禁 + 非「暂时无感」+ 至少具备 1 项真实福格信号）
    func tomorrowDayKey(referenceDate: Date = Date()) -> String {
        let cal = Calendar.current
        let nextDay = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: referenceDate)) ?? referenceDate.addingTimeInterval(86_400)
        return GentleCompanionEngine.formatLocalDayKey(Int64(nextDay.timeIntervalSince1970 * 1000))
    }

    /// 明日独立容量（默认 3 格，彻底与今晚今日低电量解耦，仅在明日页允许用户切 1/3）
    func tomorrowDeskCapacity(for now: Date = Date()) -> Int {
        let tomorrowKey = tomorrowDayKey(referenceDate: now)
        if defaults.string(forKey: Self.tomorrowDeskCapacityDateKey) == tomorrowKey {
            let saved = defaults.integer(forKey: Self.tomorrowDeskCapacityKey)
            if saved == 1 || saved == 3 {
                return saved
            }
        }
        return 3
    }

    func setTomorrowDeskCapacity(_ capacity: Int, now: Date = Date()) {
        let normalized = (capacity == 1) ? 1 : 3
        let tomorrowKey = tomorrowDayKey(referenceDate: now)
        tomorrowDeskCapacityValue = normalized
        defaults.set(normalized, forKey: Self.tomorrowDeskCapacityKey)
        defaults.set(tomorrowKey, forKey: Self.tomorrowDeskCapacityDateKey)
    }

    func isPlanScheduledForTomorrowDesk(_ plan: PlanItem, now: Date = Date()) -> Bool {
        plan.deskDateKey == tomorrowDayKey(referenceDate: now)
    }

    var tomorrowScheduledDeskPlans: [PlanItem] {
        tomorrowScheduledDeskPlans(for: Date())
    }

    func tomorrowScheduledDeskPlans(for now: Date = Date()) -> [PlanItem] {
        let key = tomorrowDayKey(referenceDate: now)
        return topLevelOngoingPlans.filter { $0.deskDateKey == key }
    }

    /// 明日槽位原地打字直接新建并入槽（默认微步 actionAbilityTiny = true，不反复弹大任务门禁）
    @discardableResult
    func createAndScheduleTinyPlanForTomorrow(name: String, now: Date = Date()) -> PlanItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let tomorrowKey = tomorrowDayKey(referenceDate: now)
        let currentScheduledCount = plans.filter {
            $0.parentId == nil && $0.status == .ongoing && $0.deskDateKey == tomorrowKey
        }.count
        let cap = tomorrowDeskCapacity(for: now)
        guard currentScheduledCount < cap else { return nil }

        guard let created = addPlan(name: trimmed, deskDateKey: tomorrowKey),
              let idx = plans.firstIndex(where: { $0.id == created.id }) else {
            return nil
        }
        plans[idx].actionAbilityTiny = true
        plans[idx].autoAssignedDeskDateKey = nil
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        persist()
        return plans[idx]
    }

    /// 保留大任务强制门禁后的明日入槽（写好明天的第 1 小步）
    @discardableResult
    func prepareAndPlacePlanOnTomorrowDesk(parentId: String, starterStepName: String, now: Date = Date()) -> TomorrowDeskScheduleResult {
        guard plans.contains(where: { $0.id == parentId && $0.parentId == nil && $0.status == .ongoing }) else {
            return .ineligible
        }
        let trimmed = starterStepName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .needsStarterStep }
        _ = addSubPlan(parentId: parentId, name: trimmed)
        return schedulePlanForTomorrowDesk(id: parentId, now: now)
    }

    /// 保留大任务强制门禁后的明日入槽（确认「它已经够小了」）
    @discardableResult
    func markTinyAndPlacePlanOnTomorrowDesk(id: String, now: Date = Date()) -> TomorrowDeskScheduleResult {
        guard let idx = plans.firstIndex(where: { $0.id == id && $0.parentId == nil && $0.status == .ongoing }) else {
            return .ineligible
        }
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        plans[idx].actionAbilityTiny = true
        plans[idx].foggReviewedAtMs = plans[idx].foggReviewedAtMs ?? nowMs
        plans[idx].lastTouchedAtMs = nowMs
        persist()
        return schedulePlanForTomorrowDesk(id: id, now: now)
    }

    /// 将今日未做完或愿望池卡片安排到明天（从今日直接挪出到明天，避免两天重复出现；大任务仍走门禁）
    @discardableResult
    func movePlanToTomorrowDesk(id: String, now: Date = Date()) -> TomorrowDeskScheduleResult {
        schedulePlanForTomorrowDesk(id: id, now: now)
    }

    @discardableResult
    func schedulePlanForTomorrowDesk(id: String, now: Date = Date()) -> TomorrowDeskScheduleResult {
        guard let idx = plans.firstIndex(where: { $0.id == id && $0.parentId == nil && $0.status == .ongoing }) else {
            return .ineligible
        }
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let tomorrowKey = tomorrowDayKey(referenceDate: now)

        if plans[idx].deskDateKey == tomorrowKey {
            return .alreadyScheduled
        }
        // 大任务必须保留强制门禁：未拆子步且未标够小时，拦下并由调用方弹出 TodayDeskStarterGateSheet
        guard isEligibleForTodayDesk(plans[idx]) else {
            return .needsStarterStep
        }

        let capacity = tomorrowDeskCapacity(for: now)
        let currentScheduledCount = plans.filter {
            $0.parentId == nil && $0.status == .ongoing && $0.deskDateKey == tomorrowKey
        }.count
        if currentScheduledCount >= capacity {
            return .deskFull(capacity: capacity)
        }

        plans[idx].deskDateKey = tomorrowKey
        plans[idx].autoAssignedDeskDateKey = nil
        plans[idx].resurfaceAtMs = nil
        plans[idx].lastTouchedAtMs = nowMs
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        smartMarkUserInteraction()
        persist()
        return .scheduled
    }

    /// 明日盘 1 进 1 出置换（换下 outgoingId，放入已过严格门禁的 incomingId；支持今日未做完直接挪明天）
    @discardableResult
    func swapPlanOntoTomorrowDesk(incomingId: String, outgoingId: String, now: Date = Date()) -> Bool {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let tomorrowKey = tomorrowDayKey(referenceDate: now)
        guard let inIdx = plans.firstIndex(where: { $0.id == incomingId && $0.parentId == nil && $0.status == .ongoing }),
              isEligibleForTodayDesk(plans[inIdx]) else {
            return false
        }
        if let outIdx = plans.firstIndex(where: { $0.id == outgoingId && $0.deskDateKey == tomorrowKey }) {
            plans[outIdx].deskDateKey = nil
            plans[outIdx].autoAssignedDeskDateKey = nil
            plans[outIdx].lastTouchedAtMs = nowMs
        }
        plans[inIdx].deskDateKey = tomorrowKey
        plans[inIdx].autoAssignedDeskDateKey = nil
        plans[inIdx].resurfaceAtMs = nil
        plans[inIdx].lastTouchedAtMs = nowMs
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        smartMarkUserInteraction()
        persist()
        return true
    }

    func unschedulePlanFromTomorrowDesk(id: String) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        if plans[idx].deskDateKey == tomorrowDayKey() {
            plans[idx].deskDateKey = nil
            plans[idx].autoAssignedDeskDateKey = nil
            persist()
        }
    }

    private func buildFoggScoreCache(
        for topLevelPlans: [PlanItem],
        anchorCounts: [String: Int]
    ) -> [String: PlanFoggScoreBreakdown] {
        let ongoingTop = topLevelPlans.filter { $0.parentId == nil && $0.status == .ongoing }
        let orderedByCreateTime = ongoingTop.sorted { a, b in
            if a.createTime != b.createTime { return a.createTime < b.createTime }
            return a.id < b.id
        }
        var rankById: [String: Int] = [:]
        rankById.reserveCapacity(orderedByCreateTime.count)
        for (idx, item) in orderedByCreateTime.enumerated() {
            rankById[item.id] = idx
        }

        var result: [String: PlanFoggScoreBreakdown] = [:]
        result.reserveCapacity(ongoingTop.count)
        for plan in ongoingTop {
            result[plan.id] = computeFoggScoreBreakdown(
                for: plan,
                orderedCount: orderedByCreateTime.count,
                rank: rankById[plan.id],
                hasBoundAnchor: (anchorCounts[plan.id] ?? 0) > 0
            )
        }
        return result
    }

    private func computeFoggScoreBreakdown(
        for plan: PlanItem,
        orderedCount: Int,
        rank: Int?,
        hasBoundAnchor: Bool
    ) -> PlanFoggScoreBreakdown {
        let motivationScore = plan.motivationLevel?.scorePoints ?? 0

        let hasMiniTitle: Bool = {
            guard let orig = plan.originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !orig.isEmpty else { return false }
            return orig != plan.name
        }()
        let hasSubStep = !directSubPlans(of: plan.id).isEmpty
        let explicitTiny = (plan.actionAbilityTiny == true)
        let explicitTooBig = (plan.actionAbilityTiny == false)

        let abilityScore: Int
        if explicitTooBig && !hasMiniTitle && !hasSubStep {
            abilityScore = 0
        } else if (hasMiniTitle || explicitTiny) && hasSubStep {
            abilityScore = 25
        } else if hasMiniTitle || hasSubStep || explicitTiny {
            abilityScore = 18
        } else {
            abilityScore = 0
        }

        let promptScore = hasBoundAnchor ? 20 : 0
        let hasAnyFoggSignal = (plan.motivationLevel != nil) || (abilityScore > 0) || (promptScore > 0)

        guard hasAnyFoggSignal else {
            return PlanFoggScoreBreakdown(
                motivationScore: 0,
                abilityScore: 0,
                promptScore: 0,
                timeOrderScore: 0,
                hasAnyFoggSignal: false
            )
        }

        // 明确标记「暂时无感」的愿望不额外叠加时间顺序助推分，避免无感旧愿望顶入高分区
        let timeOrderScore: Int
        if plan.motivationLevel == .low {
            timeOrderScore = 0
        } else if orderedCount <= 1 {
            timeOrderScore = 15
        } else if let rank {
            let ratio = Double(orderedCount - 1 - rank) / Double(orderedCount - 1)
            timeOrderScore = Int(round(ratio * 15.0))
        } else {
            timeOrderScore = 0
        }

        return PlanFoggScoreBreakdown(
            motivationScore: motivationScore,
            abilityScore: abilityScore,
            promptScore: promptScore,
            timeOrderScore: timeOrderScore,
            hasAnyFoggSignal: true
        )
    }

    /// 透明计算单条愿望的福格三要素 + 添加时间顺序综合评分（全站统一基准缓存，未标记维度严格 0 分，绝不伪造默认值）
    func foggScoreBreakdown(for plan: PlanItem, among referencePool: [PlanItem]? = nil) -> PlanFoggScoreBreakdown {
        if referencePool == nil, let cached = foggScoreCache[plan.id] {
            return cached
        }
        let rawPool = (referencePool ?? topLevelOngoingPlans).filter { $0.parentId == nil && $0.status == .ongoing }
        let orderedByCreateTime = rawPool.sorted { a, b in
            if a.createTime != b.createTime { return a.createTime < b.createTime }
            return a.id < b.id
        }
        let rank = orderedByCreateTime.firstIndex(where: { $0.id == plan.id })
        let hasBoundAnchor = (boundAnchorCountCache[plan.id] ?? boundAnchors(forPlanId: plan.id).count) > 0
        return computeFoggScoreBreakdown(
            for: plan,
            orderedCount: orderedByCreateTime.count,
            rank: rank,
            hasBoundAnchor: hasBoundAnchor
        )
    }

    /// 返回按「综合评分 + 动机强烈度 + 添加时间顺序」排好序的智能推荐候选（仅放行过严格门禁的愿望，并排除「暂时无感」与无福格信号项）
    func rankedFoggCandidates(from pool: [PlanItem], excludingIds: Set<String> = []) -> [(plan: PlanItem, score: PlanFoggScoreBreakdown)] {
        let eligible = pool.filter { plan in
            isEligibleForTodayDesk(plan)
                && !excludingIds.contains(plan.id)
                && plan.motivationLevel != .low
        }
        let scored = eligible.compactMap { plan -> (plan: PlanItem, score: PlanFoggScoreBreakdown)? in
            let breakdown = foggScoreBreakdown(for: plan)
            guard breakdown.hasAnyFoggSignal else { return nil }
            return (plan, breakdown)
        }
        return scored.sorted { a, b in
            if a.score.totalScore != b.score.totalScore { return a.score.totalScore > b.score.totalScore }
            if a.score.motivationScore != b.score.motivationScore { return a.score.motivationScore > b.score.motivationScore }
            if a.plan.createTime != b.plan.createTime { return a.plan.createTime < b.plan.createTime }
            return a.plan.id < b.plan.id
        }
    }

    /// 严格零兜底计算单条愿望的「明日安排」真实推荐评分：
    /// 仅基于真实落盘字段计分（逾期 +35 / 今明 +32 / 近3天 +16、重点 +28 / 置顶 +15、P1/P2/P3 +24/+14/+6、
    /// 动机很想做 +24 / 有点想 +12、已有子步或已缩量 +10、已绑锚点 +10、今日未完 +18、好上手 +8），未设严格记 0。
    func tomorrowRecommendScore(
        for plan: PlanItem,
        includeTodayCarryover: Bool = true,
        now: Date = Date()
    ) -> TomorrowRecommendScore {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: now)
        let todayStartMs = Int64(todayStart.timeIntervalSince1970 * 1000)
        let dayAfterTomorrowStart = cal.date(byAdding: .day, value: 2, to: todayStart) ?? todayStart.addingTimeInterval(2 * 86_400)
        let dayAfterTomorrowMs = Int64(dayAfterTomorrowStart.timeIntervalSince1970 * 1000)
        let threeDaysEndStart = cal.date(byAdding: .day, value: 4, to: todayStart) ?? todayStart.addingTimeInterval(4 * 86_400)
        let threeDaysEndMs = Int64(threeDaysEndStart.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(Int64(now.timeIntervalSince1970 * 1000))

        var badges: [String] = []

        // 1. 到期紧迫度
        let dueScore: Int
        if let dueMs = plan.dueDateMs {
            if dueMs < todayStartMs {
                dueScore = 35
                badges.append("已逾期")
            } else if dueMs < dayAfterTomorrowMs {
                dueScore = 32
                let dueDate = Date(timeIntervalSince1970: TimeInterval(dueMs) / 1000.0)
                badges.append(cal.isDateInToday(dueDate) ? "今天到期" : "明天到期")
            } else if dueMs < threeDaysEndMs {
                dueScore = 16
                badges.append("近3天到期")
            } else {
                dueScore = 0
            }
        } else {
            dueScore = 0
        }

        // 2. 重点与置顶
        var focusPinScore = 0
        if plan.isMainContradiction {
            focusPinScore += 28
            badges.append("重点")
        }
        if plan.isPinned {
            focusPinScore += 15
            badges.append("置顶")
        }

        // 3. 优先级
        let priorityScore: Int
        switch plan.priority {
        case .high:
            priorityScore = 24
            badges.append("P1")
        case .medium:
            priorityScore = 14
            badges.append("P2")
        case .low:
            priorityScore = 6
            badges.append("P3")
        case .none:
            priorityScore = 0
        }

        // 4. 动机（暂时无感与未标严格 0）
        let motivationScore: Int
        switch plan.motivationLevel {
        case .strong:
            motivationScore = 24
            badges.append("很想做")
        case .medium:
            motivationScore = 12
            badges.append("有点想")
        case .low, .none:
            motivationScore = 0
        }

        // 5. 今日未完顺延
        let todayCarryoverScore: Int
        if includeTodayCarryover && plan.deskDateKey == todayKey {
            todayCarryoverScore = 18
            badges.append("今日未完")
        } else {
            todayCarryoverScore = 0
        }

        // 6. 已有子步或已缩量（更小版本）
        let hasSubStep = !directSubPlans(of: plan.id).isEmpty
        let isShrunk = plan.isWarmDowngraded
        let readinessScore: Int
        if hasSubStep || isShrunk {
            readinessScore = 10
            badges.append(hasSubStep ? "已有小步" : "更小版本")
        } else {
            readinessScore = 0
        }

        // 7. 已绑日常动作/锚点
        let hasBoundAnchor = (boundAnchorCountCache[plan.id] ?? boundAnchors(forPlanId: plan.id).count) > 0
        let anchorScore: Int
        if hasBoundAnchor {
            anchorScore = 10
            badges.append("日常动作后")
        } else {
            anchorScore = 0
        }

        // 8. 好上手
        let easyScore: Int
        if plan.isEasyToHandle {
            easyScore = 8
            badges.append("好上手")
        } else {
            easyScore = 0
        }

        return TomorrowRecommendScore(
            dueScore: dueScore,
            focusPinScore: focusPinScore,
            priorityScore: priorityScore,
            motivationScore: motivationScore,
            readinessScore: readinessScore,
            anchorScore: anchorScore,
            todayCarryoverScore: todayCarryoverScore,
            easyScore: easyScore,
            reasonBadges: badges
        )
    }

    private func sortTomorrowCandidates(_ lhs: TomorrowDeskCandidate, _ rhs: TomorrowDeskCandidate) -> Bool {
        if lhs.score.totalScore != rhs.score.totalScore {
            return lhs.score.totalScore > rhs.score.totalScore
        }
        if lhs.score.dueScore != rhs.score.dueScore {
            return lhs.score.dueScore > rhs.score.dueScore
        }
        let lhsPriority = lhs.score.focusPinScore + lhs.score.priorityScore
        let rhsPriority = rhs.score.focusPinScore + rhs.score.priorityScore
        if lhsPriority != rhsPriority {
            return lhsPriority > rhsPriority
        }
        if lhs.plan.createTime != rhs.plan.createTime {
            return lhs.plan.createTime < rhs.plan.createTime
        }
        return lhs.plan.id < rhs.plan.id
    }

    /// 返回按多维真实信号排好序的明日一键推荐候选（严格零兜底：仅总分 > 0、非「暂时无感」、且已过起手步门禁；默认纳入今日未完）
    func tomorrowDeskRecommendedCandidates(
        includeTodayCarryover: Bool = true,
        excludingIds: Set<String> = [],
        now: Date = Date()
    ) -> [TomorrowDeskCandidate] {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)

        let candidates: [TomorrowDeskCandidate] = topLevelOngoingPlans.compactMap { plan in
            guard !excludingIds.contains(plan.id),
                  plan.motivationLevel != .low,
                  isEligibleForTodayDesk(plan) else {
                return nil
            }
            let isSleeping = (plan.resurfaceAtMs != nil && (plan.resurfaceAtMs ?? 0) > nowMs)
            guard !isSleeping else { return nil }
            let isFromToday = (plan.deskDateKey == todayKey)
            if isFromToday && !includeTodayCarryover {
                return nil
            }
            let score = tomorrowRecommendScore(for: plan, includeTodayCarryover: includeTodayCarryover, now: now)
            guard score.hasRealSignal else { return nil }
            return TomorrowDeskCandidate(
                plan: plan,
                score: score,
                isFromTodayDesk: isFromToday,
                needsGate: false
            )
        }
        return candidates.sorted(by: sortTomorrowCandidates)
    }

    /// 返回具有真实推荐信号但尚未拆第 1 小步的大愿望（绝不绕过门禁，供槽位下方轻提示点开 5 秒门禁）
    func tomorrowDeskBlockedHighSignalCandidates(
        includeTodayCarryover: Bool = true,
        now: Date = Date()
    ) -> [TomorrowDeskCandidate] {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let tomorrowKey = tomorrowDayKey(referenceDate: now)

        let blocked: [TomorrowDeskCandidate] = topLevelOngoingPlans.compactMap { plan in
            guard plan.motivationLevel != .low,
                  plan.deskDateKey != tomorrowKey,
                  !isEligibleForTodayDesk(plan) else {
                return nil
            }
            let isSleeping = (plan.resurfaceAtMs != nil && (plan.resurfaceAtMs ?? 0) > nowMs)
            guard !isSleeping else { return nil }
            let isFromToday = (plan.deskDateKey == todayKey)
            if isFromToday && !includeTodayCarryover {
                return nil
            }
            let score = tomorrowRecommendScore(for: plan, includeTodayCarryover: includeTodayCarryover, now: now)
            guard score.hasRealSignal else { return nil }
            return TomorrowDeskCandidate(
                plan: plan,
                score: score,
                isFromTodayDesk: isFromToday,
                needsGate: true
            )
        }
        return blocked.sorted(by: sortTomorrowCandidates)
    }

    /// 返回「整理 → 明天」全量可手动挑选列表（统一纳入今日未完 + 愿望池非休眠项，绝不编造假分）
    func tomorrowDeskAllPickableCandidates(now: Date = Date()) -> [TomorrowDeskCandidate] {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let tomorrowKey = tomorrowDayKey(referenceDate: now)

        let pool = topLevelOngoingPlans.filter { plan in
            let notAlreadyTomorrow = (plan.deskDateKey != tomorrowKey)
            let notSleeping = (plan.resurfaceAtMs == nil || (plan.resurfaceAtMs ?? 0) <= nowMs)
            return notAlreadyTomorrow && notSleeping
        }

        let mapped: [TomorrowDeskCandidate] = pool.map { plan in
            let isFromToday = (plan.deskDateKey == todayKey)
            let score = tomorrowRecommendScore(for: plan, includeTodayCarryover: true, now: now)
            return TomorrowDeskCandidate(
                plan: plan,
                score: score,
                isFromTodayDesk: isFromToday,
                needsGate: !isEligibleForTodayDesk(plan)
            )
        }

        func bucket(for item: TomorrowDeskCandidate) -> Int {
            if item.isFromTodayDesk { return 0 }
            if item.plan.motivationLevel == .low { return 3 }
            if item.score.hasRealSignal { return 1 }
            return 2
        }

        return mapped.sorted { a, b in
            let ba = bucket(for: a)
            let bb = bucket(for: b)
            if ba != bb { return ba < bb }
            if ba == 0 || ba == 1 {
                return sortTomorrowCandidates(a, b)
            }
            if a.plan.createTime != b.plan.createTime { return a.plan.createTime > b.plan.createTime }
            return a.plan.id < b.plan.id
        }
    }

    /// 返回「明日盘」可手动自由勾选的温室进行中愿望（保留既有温室筛选语义）：
    /// 1. 智能高分推荐（有福格信号且非无感：按综合评分→动机→先添顺序）
    /// 2. 未标福格要素的普通温室愿望（按最新添加降序，绝不伪造分数）
    /// 3. 明确标为暂时无感的愿望（按最新添加降序垫底）
    func tomorrowDeskSelectableCandidates(now: Date = Date()) -> [(plan: PlanItem, score: PlanFoggScoreBreakdown)] {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let pool = topLevelOngoingPlans.filter { plan in
            let notToday = (plan.deskDateKey != todayKey)
            let notSleeping = (plan.resurfaceAtMs == nil || (plan.resurfaceAtMs ?? 0) <= nowMs)
            return notToday && notSleeping
        }

        func bucket(for plan: PlanItem, score: PlanFoggScoreBreakdown) -> Int {
            if plan.motivationLevel == .low { return 2 }
            if score.hasAnyFoggSignal { return 0 }
            return 1
        }

        return pool
            .map { ($0, foggScoreBreakdown(for: $0)) }
            .sorted { a, b in
                let ba = bucket(for: a.0, score: a.1)
                let bb = bucket(for: b.0, score: b.1)
                if ba != bb { return ba < bb }
                if ba == 0 {
                    if a.1.totalScore != b.1.totalScore { return a.1.totalScore > b.1.totalScore }
                    if a.1.motivationScore != b.1.motivationScore { return a.1.motivationScore > b.1.motivationScore }
                    if a.0.createTime != b.0.createTime { return a.0.createTime < b.0.createTime }
                } else {
                    if a.0.createTime != b.0.createTime { return a.0.createTime > b.0.createTime }
                }
                return a.0.id < b.0.id
            }
    }

    /// 计算明日推荐预选 ID（优先保留已预约明天的任务，其余空槽按多维真实推荐补齐，不足绝不硬凑）
    func defaultTomorrowDeskRecommendedIds(
        includeTodayCarryover: Bool = false,
        now: Date = Date()
    ) -> [String] {
        let capacity = tomorrowDeskCapacity(for: now)
        guard capacity > 0 else { return [] }
        let scheduled = tomorrowScheduledDeskPlans(for: now)
        let ranked = tomorrowDeskRecommendedCandidates(includeTodayCarryover: includeTodayCarryover, now: now)

        var chosen: [String] = []
        var chosenSet: Set<String> = []

        for plan in scheduled where isEligibleForTodayDesk(plan) {
            if chosen.count >= capacity { break }
            if chosenSet.insert(plan.id).inserted {
                chosen.append(plan.id)
            }
        }
        for entry in ranked {
            if chosen.count >= capacity { break }
            if chosenSet.insert(entry.plan.id).inserted {
                chosen.append(entry.plan.id)
            }
        }
        return chosen
    }

    /// 零兜底一键推荐落盘：
    /// - 有空槽时：尊重已有槽位，仅用高分真实信号项补满剩余空槽（不足绝不硬凑）；
    /// - 已满槽时：支持连续「换一批」，排除 `excludingBatchIds` 与当前槽位轮换次优项，轮完后回到首位；
    /// - 返回变更前 `TomorrowDeskSnapshot`，支持 3 秒内精确一键撤销（含把今日未完还回今天）。
    @discardableResult
    func applySmartTomorrowRecommendation(
        excludingBatchIds: Set<String> = [],
        includeTodayCarryover: Bool = true,
        now: Date = Date()
    ) -> TomorrowRecommendApplyResult {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let tomorrowKey = tomorrowDayKey(referenceDate: now)
        let capacity = tomorrowDeskCapacity(for: now)
        let currentScheduled = tomorrowScheduledDeskPlans(for: now)
        let currentIds = currentScheduled.map(\.id)
        let currentIdSet = Set(currentIds)

        let allRanked = tomorrowDeskRecommendedCandidates(
            includeTodayCarryover: includeTodayCarryover,
            now: now
        )
        guard !allRanked.isEmpty else {
            return TomorrowRecommendApplyResult(
                appliedIds: currentIds,
                addedIds: [],
                isBatchSwap: currentIds.count >= capacity,
                cycledToStart: false,
                snapshot: nil
            )
        }

        // 分支 1：当前有空槽 → 仅智能补齐剩余空槽
        if currentIds.count < capacity {
            let remaining = capacity - currentIds.count
            let additions = allRanked
                .filter { !currentIdSet.contains($0.plan.id) }
                .prefix(remaining)
                .map(\.plan.id)
            guard !additions.isEmpty else {
                return TomorrowRecommendApplyResult(
                    appliedIds: currentIds,
                    addedIds: [],
                    isBatchSwap: false,
                    cycledToStart: false,
                    snapshot: nil
                )
            }

            let additionSet = Set(additions)
            var originalKeys: [String: String?] = [:]
            for i in plans.indices where additionSet.contains(plans[i].id) {
                originalKeys[plans[i].id] = plans[i].deskDateKey
                plans[i].deskDateKey = tomorrowKey
                plans[i].autoAssignedDeskDateKey = nil
                plans[i].resurfaceAtMs = nil
                plans[i].lastTouchedAtMs = nowMs
            }
            defaults.set(true, forKey: Self.dualPoolMigratedKey)
            smartMarkUserInteraction()
            smartRecordAgencyFlow()
            persist()
            return TomorrowRecommendApplyResult(
                appliedIds: currentIds + additions,
                addedIds: additions,
                isBatchSwap: false,
                cycledToStart: false,
                snapshot: TomorrowDeskSnapshot(originalDeskDateKeys: originalKeys)
            )
        }

        // 分支 2：已满槽 → 整批换新（轮换次优真实信号项）
        let combinedExcluded = excludingBatchIds.union(currentIdSet)
        var nextBatch = allRanked
            .filter { !combinedExcluded.contains($0.plan.id) }
            .prefix(capacity)
            .map(\.plan.id)
        var cycled = false

        if nextBatch.isEmpty {
            let wrapCandidates = allRanked
                .filter { !currentIdSet.contains($0.plan.id) }
                .prefix(capacity)
                .map(\.plan.id)
            if !wrapCandidates.isEmpty {
                nextBatch = wrapCandidates
                cycled = true
            }
        }

        guard !nextBatch.isEmpty else {
            return TomorrowRecommendApplyResult(
                appliedIds: currentIds,
                addedIds: [],
                isBatchSwap: true,
                cycledToStart: false,
                snapshot: nil
            )
        }

        let nextSet = Set(nextBatch)
        let affectedIds = currentIdSet.union(nextSet)
        var originalKeys: [String: String?] = [:]
        for i in plans.indices where affectedIds.contains(plans[i].id) {
            originalKeys[plans[i].id] = plans[i].deskDateKey
            if nextSet.contains(plans[i].id) {
                plans[i].deskDateKey = tomorrowKey
                plans[i].autoAssignedDeskDateKey = nil
                plans[i].resurfaceAtMs = nil
                plans[i].lastTouchedAtMs = nowMs
            } else if plans[i].deskDateKey == tomorrowKey {
                plans[i].deskDateKey = nil
                plans[i].autoAssignedDeskDateKey = nil
                plans[i].lastTouchedAtMs = nowMs
            }
        }
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        smartMarkUserInteraction()
        smartRecordAgencyFlow()
        persist()
        return TomorrowRecommendApplyResult(
            appliedIds: nextBatch,
            addedIds: nextBatch,
            isBatchSwap: true,
            cycledToStart: cycled,
            snapshot: TomorrowDeskSnapshot(originalDeskDateKeys: originalKeys)
        )
    }

    /// 将「今日未完」顺次挪入明天剩余空槽（遵守起手步门禁与明日容量，返回撤销快照）
    @discardableResult
    func moveTodayPlansToTomorrowDesk(now: Date = Date()) -> TomorrowTodayMoveResult {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let tomorrowKey = tomorrowDayKey(referenceDate: now)
        let capacity = tomorrowDeskCapacity(for: now)
        let currentTomorrowCount = tomorrowScheduledDeskPlans(for: now).count
        var remainingSlots = max(0, capacity - currentTomorrowCount)

        let todayPending = topLevelOngoingPlans.filter { $0.deskDateKey == todayKey }
        guard !todayPending.isEmpty else {
            return TomorrowTodayMoveResult(movedIds: [], blockedIds: [], remainingCount: 0, snapshot: nil)
        }

        var movedIds: [String] = []
        var blockedIds: [String] = []
        var originalKeys: [String: String?] = [:]

        for plan in todayPending {
            if !isEligibleForTodayDesk(plan) {
                blockedIds.append(plan.id)
                continue
            }
            guard remainingSlots > 0 else { break }
            if let idx = plans.firstIndex(where: { $0.id == plan.id }) {
                originalKeys[plan.id] = plans[idx].deskDateKey
                plans[idx].deskDateKey = tomorrowKey
                plans[idx].autoAssignedDeskDateKey = nil
                plans[idx].resurfaceAtMs = nil
                plans[idx].lastTouchedAtMs = nowMs
                movedIds.append(plan.id)
                remainingSlots -= 1
            }
        }

        let remainingCount = max(0, todayPending.count - movedIds.count)
        guard !movedIds.isEmpty else {
            return TomorrowTodayMoveResult(movedIds: [], blockedIds: blockedIds, remainingCount: remainingCount, snapshot: nil)
        }

        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        smartMarkUserInteraction()
        smartRecordAgencyFlow()
        persist()
        return TomorrowTodayMoveResult(
            movedIds: movedIds,
            blockedIds: blockedIds,
            remainingCount: remainingCount,
            snapshot: TomorrowDeskSnapshot(originalDeskDateKeys: originalKeys)
        )
    }

    /// 精确恢复明日盘变更前快照（支持 3 秒撤销，把今日未完还原回今日盘、原明日项还原回明日盘）
    func restoreTomorrowDeskSnapshot(_ snapshot: TomorrowDeskSnapshot) {
        guard !snapshot.originalDeskDateKeys.isEmpty else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        for i in plans.indices {
            guard let originalKey = snapshot.originalDeskDateKeys[plans[i].id] else { continue }
            plans[i].deskDateKey = originalKey
            plans[i].autoAssignedDeskDateKey = nil
            plans[i].lastTouchedAtMs = nowMs
        }
        smartMarkUserInteraction()
        persist()
    }

    /// 批量写入明日小木盘（独立 3 格或明日页自选 1 格；默认不抢占今日小木盘，显式传入 allowFromTodayDesk 时允许从今日未完成挪明天）
    @discardableResult
    func replaceTomorrowDeskPlans(
        selectedIds: [String],
        allowManualAnyGreenhouse: Bool = false,
        allowFromTodayDesk: Bool = false,
        now: Date = Date()
    ) -> Int {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let tomorrowKey = tomorrowDayKey(referenceDate: now)
        let capacity = tomorrowDeskCapacity(for: now)

        var dedupedSelected: [String] = []
        var seen: Set<String> = []
        for id in selectedIds where seen.insert(id).inserted {
            dedupedSelected.append(id)
        }

        let eligibleIds: Set<String> = {
            if allowManualAnyGreenhouse {
                let basePool = allowFromTodayDesk
                    ? topLevelOngoingPlans
                    : tomorrowDeskSelectableCandidates(now: now).map(\.plan)
                return Set(
                    basePool
                        .filter { isEligibleForTodayDesk($0) }
                        .map(\.id)
                )
            } else {
                return Set(
                    tomorrowDeskRecommendedCandidates(
                        includeTodayCarryover: allowFromTodayDesk,
                        now: now
                    ).map(\.plan.id)
                )
            }
        }()
        let targetSet = Set(dedupedSelected.filter { eligibleIds.contains($0) }.prefix(capacity))

        var scheduledCount = 0
        for i in plans.indices where plans[i].parentId == nil && plans[i].status == .ongoing {
            let canMoveThis = allowFromTodayDesk || plans[i].deskDateKey != todayKey
            if targetSet.contains(plans[i].id) && canMoveThis {
                plans[i].deskDateKey = tomorrowKey
                plans[i].autoAssignedDeskDateKey = nil
                plans[i].resurfaceAtMs = nil
                if !allowManualAnyGreenhouse {
                    plans[i].foggReviewedAtMs = plans[i].foggReviewedAtMs ?? nowMs
                }
                plans[i].lastTouchedAtMs = nowMs
                scheduledCount += 1
            } else if plans[i].deskDateKey == tomorrowKey {
                plans[i].deskDateKey = nil
                plans[i].autoAssignedDeskDateKey = nil
            }
        }

        if scheduledCount > 0 {
            defaults.set(true, forKey: Self.dualPoolMigratedKey)
        }
        smartMarkUserInteraction()
        persist()
        return scheduledCount
    }

    /// 明日安排为空时自动预填一键推荐的默认 3 件（不覆盖已有手选，不绕过起手步门禁）
    @discardableResult
    func applyDefaultRecommendedTomorrowIfEmpty(now: Date = Date()) -> Int {
        guard tomorrowScheduledDeskPlans(for: now).isEmpty else { return 0 }
        let capacity = tomorrowDeskCapacity(for: now)
        guard capacity > 0 else { return 0 }

        let ranked = tomorrowDeskRecommendedCandidates(
            includeTodayCarryover: false,
            now: now
        )
        let pickedIds = Array(ranked.prefix(capacity).map(\.plan.id))
        guard !pickedIds.isEmpty else { return 0 }

        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let tomorrowKey = tomorrowDayKey(referenceDate: now)
        let pickedSet = Set(pickedIds)
        var appliedCount = 0
        for i in plans.indices where pickedSet.contains(plans[i].id) && plans[i].status == .ongoing {
            plans[i].deskDateKey = tomorrowKey
            plans[i].autoAssignedDeskDateKey = tomorrowKey
            plans[i].resurfaceAtMs = nil
            plans[i].lastTouchedAtMs = nowMs
            appliedCount += 1
        }
        if appliedCount > 0 {
            defaults.set(true, forKey: Self.dualPoolMigratedKey)
            persist()
        }
        return appliedCount
    }

    /// 次日/当日打开自动排盘：若今天尚未自动排过且小木盘有空位，按智能算法把高分愿望自动放入今日小木盘；
    /// 当福格高分候选不足时，复用明日一键推荐同源候选项（过严格门禁且未标无感）补足至今日容量（默认 3 件）
    @discardableResult
    func autoPopulateTodayDeskIfNeeded(now: Date = Date()) -> Int {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        if defaults.string(forKey: Self.lastAutoDeskPopulateDateKey) == todayKey {
            return 0
        }
        let capacity = dailyEnergyLevel.deskCapacity
        let currentDeskCount = plans.filter {
            $0.parentId == nil && $0.status == .ongoing && $0.deskDateKey == todayKey
        }.count
        let remainingSlots = max(0, capacity - currentDeskCount)
        if remainingSlots == 0 {
            defaults.set(todayKey, forKey: Self.lastAutoDeskPopulateDateKey)
            return 0
        }

        let eligibleGreenhouse = plans.filter { plan in
            plan.parentId == nil
                && plan.status == .ongoing
                && plan.deskDateKey == nil
                && (plan.resurfaceAtMs == nil || (plan.resurfaceAtMs ?? 0) <= nowMs)
        }
        let ranked = rankedFoggCandidates(from: eligibleGreenhouse)
        var pickedOrder: [String] = []
        var pickedIds: Set<String> = []

        for entry in ranked {
            if pickedOrder.count >= remainingSlots { break }
            if pickedIds.insert(entry.plan.id).inserted {
                pickedOrder.append(entry.plan.id)
            }
        }

        if pickedOrder.count < remainingSlots {
            let eligibleIdSet = Set(eligibleGreenhouse.map(\.id))
            let recommended = tomorrowDeskRecommendedCandidates(
                includeTodayCarryover: false,
                now: now
            )
            for entry in recommended {
                if pickedOrder.count >= remainingSlots { break }
                guard eligibleIdSet.contains(entry.plan.id),
                      entry.plan.motivationLevel != .low,
                      isEligibleForTodayDesk(entry.plan) else { continue }
                if pickedIds.insert(entry.plan.id).inserted {
                    pickedOrder.append(entry.plan.id)
                }
            }
        }

        guard !pickedIds.isEmpty else {
            return 0
        }

        var placedCount = 0
        for i in plans.indices where pickedIds.contains(plans[i].id) && plans[i].status == .ongoing {
            plans[i].deskDateKey = todayKey
            plans[i].autoAssignedDeskDateKey = todayKey
            plans[i].resurfaceAtMs = nil
            placedCount += 1
        }
        if placedCount > 0 {
            defaults.set(todayKey, forKey: Self.lastAutoDeskPopulateDateKey)
            defaults.set(true, forKey: Self.dualPoolMigratedKey)
            persist()
        }
        return placedCount
    }

    /// 今日小木盘不满意时一键「换一批」：将当前盘内未完成任务放回温室，并从其余高分候选中重新挑选
    @discardableResult
    func repickTodayDeskWithRecommendedBatch(excludingIds: Set<String> = [], now: Date = Date()) -> [PlanItem] {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let capacity = dailyEnergyLevel.deskCapacity
        let previousDeskIds = Set(
            plans
                .filter { $0.parentId == nil && $0.status == .ongoing && $0.deskDateKey == todayKey }
                .map(\.id)
        )
        let combinedExcluded = excludingIds.union(previousDeskIds)

        let candidatePool = topLevelOngoingPlans.filter { plan in
            plan.status == .ongoing
                && (plan.resurfaceAtMs == nil || (plan.resurfaceAtMs ?? 0) <= nowMs)
                && !isPlanScheduledForTomorrowDesk(plan, now: now)
        }

        var nextBatch = rankedFoggCandidates(from: candidatePool, excludingIds: combinedExcluded)
            .prefix(capacity)
            .map(\.plan)

        if nextBatch.isEmpty {
            // 若排除当前盘后已无更多带福格评分的项，允许从除当前盘外其它过严格门禁且未无感的温室项按添加时间顺序补选，绝不绕过门禁塞入大任务
            let fallbackByTime = candidatePool
                .filter { !combinedExcluded.contains($0.id) && $0.motivationLevel != .low && isEligibleForTodayDesk($0) }
                .sorted { a, b in
                    if a.createTime != b.createTime { return a.createTime < b.createTime }
                    return a.id < b.id
                }
            nextBatch = Array(fallbackByTime.prefix(capacity))
        }

        guard !nextBatch.isEmpty else {
            return []
        }

        let nextIds = Set(nextBatch.map(\.id))
        for i in plans.indices where plans[i].parentId == nil && plans[i].status == .ongoing {
            if previousDeskIds.contains(plans[i].id) && !nextIds.contains(plans[i].id) {
                plans[i].deskDateKey = nil
                plans[i].autoAssignedDeskDateKey = nil
            } else if nextIds.contains(plans[i].id) {
                plans[i].deskDateKey = todayKey
                plans[i].autoAssignedDeskDateKey = todayKey
                plans[i].resurfaceAtMs = nil
            }
        }
        isLowEnergyResting = false
        isLowEnergyShieldBypassed = false
        defaults.set(todayKey, forKey: Self.lastAutoDeskPopulateDateKey)
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        persist()
        return nextBatch
    }

    /// 用户在重选面板中手动挑选今日小木盘内容（完整替换当前今日小木盘，且严格过滤仅允许过门禁项）
    func replaceTodayDeskPlans(selectedIds: [String], now: Date = Date()) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let capacity = dailyEnergyLevel.deskCapacity
        let eligibleIds = Set(topLevelOngoingPlans.filter { isEligibleForTodayDesk($0) }.map(\.id))
        let targetSet = Set(selectedIds.filter { eligibleIds.contains($0) }.prefix(capacity))

        for i in plans.indices where plans[i].parentId == nil && plans[i].status == .ongoing {
            if targetSet.contains(plans[i].id) {
                plans[i].deskDateKey = todayKey
                plans[i].autoAssignedDeskDateKey = nil
                plans[i].resurfaceAtMs = nil
                plans[i].lastTouchedAtMs = nowMs
            } else if plans[i].deskDateKey == todayKey {
                plans[i].deskDateKey = nil
                plans[i].autoAssignedDeskDateKey = nil
            }
        }
        if !targetSet.isEmpty {
            isLowEnergyResting = false
            isLowEnergyShieldBypassed = false
        }
        defaults.set(todayKey, forKey: Self.lastAutoDeskPopulateDateKey)
        defaults.set(true, forKey: Self.dualPoolMigratedKey)
        persist()
    }

    func requestAiWarmthDowngrade(planId: String) async throws -> [String] {
        guard let plan = plans.first(where: { $0.id == planId }) else {
            throw NSError(domain: "AppState", code: 404, userInfo: [NSLocalizedDescriptionKey: "未找到对应愿望"])
        }
        return try await deepSeek.suggestWarmthDowngrade(planName: plan.name, originSpark: plan.originSpark)
    }

    func snoozePlanResurface(planId: String, resurfaceAtMs: Int64) {
        guard let idx = plans.firstIndex(where: { $0.id == planId }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        plans[idx].resurfaceAtMs = resurfaceAtMs
        plans[idx].deskDateKey = nil
        plans[idx].lastTouchedAtMs = nowMs
        plans[idx].foggReviewedAtMs = nowMs
        persist()
    }

    @discardableResult
    func wakeResurfacePlan(planId: String, putOnTodayDesk: Bool) -> DeskPlacementResult {
        guard let idx = plans.firstIndex(where: { $0.id == planId }) else { return .alreadyOnDesk }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        plans[idx].resurfaceAtMs = nil
        plans[idx].lastTouchedAtMs = nowMs
        plans[idx].foggReviewedAtMs = nowMs
        persist()
        if putOnTodayDesk {
            return placePlanOnTodayDesk(id: planId)
        }
        return .placed
    }

    @discardableResult
    func convertPlanToHabit(planId: String, starterStep: String?) -> HabitItem? {
        guard let plan = plans.first(where: { $0.id == planId }) else { return nil }
        guard let created = addHabit(name: plan.name, isCoreHabit: false) else { return nil }
        let cleanStarter = starterStep?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let cleanStarter, !cleanStarter.isEmpty {
            updateHabitStarterStep(id: created.id, starterStep: cleanStarter)
        }
        if let idx = plans.firstIndex(where: { $0.id == planId }) {
            plans[idx].droppedAtMs = Int64(Date().timeIntervalSince1970 * 1000)
            plans[idx].dropNote = "已转为温柔微习惯"
        }
        archivePlan(id: planId)
        return created
    }

    func recordWarmupTrialResult(planId: String, keptGoing: Bool, placeOnDeskIfKept: Bool = true) async {
        guard let idx = plans.firstIndex(where: { $0.id == planId }) else { return }
        let planName = plans[idx].name
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if keptGoing {
            plans[idx].lastTouchedAtMs = nowMs
            if placeOnDeskIfKept && isEligibleForTodayDesk(plans[idx]) && plans[idx].deskDateKey == nil && todayDeskPlans.count < dailyEnergyLevel.deskCapacity {
                plans[idx].deskDateKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
                isLowEnergyResting = false
                isLowEnergyShieldBypassed = false
            }
            persist()
            await presentPendingFreeCelebration(
                title: "试了 2 分钟「\(planName)」",
                sourceKind: .companionStillOnPath,
                emitSensory: true
            )
        } else {
            await releasePlanMindfully(id: planId, note: "试过 2 分钟水温后清醒放下", celebrate: true)
        }
    }

    /// 零欠账软重启：将停留 >= 3 天且未设等待时机的旧愿望温柔归档（含级联后代与取消通知）
    @discardableResult
    func archiveStalePlansForSoftReset() -> Int {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let staleIds = plans
            .filter { $0.parentId == nil && GentleCompanionEngine.isPlanStale($0, nowMs: nowMs) }
            .map(\.id)
        guard !staleIds.isEmpty else { return 0 }

        var allToArchive: Set<String> = []
        for rootId in staleIds {
            allToArchive.insert(rootId)
            allToArchive.formUnion(allDescendantIds(of: rootId, includeArchived: true))
        }
        for i in plans.indices where allToArchive.contains(plans[i].id) && plans[i].status == .ongoing {
            plans[i].status = .archived
            plans[i].deskDateKey = nil
        }
        for pid in allToArchive {
            cancelLocalPlanNotification(planId: pid)
        }
        persist()
        refreshAnchorNotificationsSoon()
        return staleIds.count
    }

    func pickNextPraiseQuote(for actionTitle: String = "") async -> String {
        if !customAffirmations.isEmpty && Double.random(in: 0..<1) < 0.18,
           let custom = customAffirmations.randomElement() {
            return custom.replacingOccurrences(of: "{action}", with: actionTitle)
        }
        return await quoteService.takePraiseQuote(
            actionTitle: actionTitle,
            energy: dailyEnergyLevel,
            preferOnline: preferOnlineQuotes
        )
    }

    func pickNextSweetQuote() async -> String {
        await quoteService.takeSweetQuote()
    }

    func pickNextRainbowQuote() async -> String {
        await pickNextPraiseQuote(for: "")
    }

    func pickNextColdJokeQuote() async -> String {
        await quoteService.takeColdJokeQuote(preferOnline: preferOnlineQuotes)
    }

    func pickNextFamousQuote() async -> FamousQuoteItem {
        await quoteService.takeFamousQuote(preferOnline: preferOnlineQuotes)
    }

    /// 重温历史发光记录的庆祝海报（绝不重复记步，tier = .replay）
    func replayShineCelebration(record: ShineRecord, stepIndexInTree: Int = 1) {
        let preferOnline = preferOnlineQuotes
        let energy = dailyEnergyLevel
        Task { @MainActor in
            async let quoteTask = quoteService.takePraiseQuote(actionTitle: record.title, energy: energy, preferOnline: preferOnline)
            async let sweetTask = quoteService.takeSweetQuote()
            async let jokeTask = quoteService.takeColdJokeQuote(preferOnline: preferOnline)
            async let famousTask = quoteService.takeFamousQuote(preferOnline: preferOnline)
            let quote = await quoteTask
            let sweet = await sweetTask
            let joke = await jokeTask
            let famous = await famousTask

            celebrationSeq += 1
            activeCelebration = CelebrationPayload(
                id: celebrationSeq,
                actionTitle: record.title,
                quote: quote,
                sweetQuote: sweet,
                jokeQuote: joke,
                famousQuote: famous,
                aiQuote: nil,
                fortuneSlip: CelebrationLibrary.drawFortuneSlip(totalCount: max(1, stepIndexInTree), recentIds: recentFortuneIds),
                isGrand: record.isGrand,
                milestoneTag: nil,
                tier: .replay,
                sourceKind: .plan,
                stepNumberToday: max(1, stepIndexInTree),
                totalShineNumber: max(1, totalShineSteps),
                linkedShineRecordIds: [record.id],
                badgeTitle: "重温微光",
                contentKind: .praise,
                praiseDimensionLabel: "历史重温",
                fixedCardStyleIndex: isCelebrationRandomStyle ? Int.random(in: 0..<4) : max(0, min(3, fixedCelebrationStyleIndex))
            )
        }
    }

    /// 成长树「按住送一缕晨光」或温柔陪伴「肯定在路上的自己」自由庆祝（emitSensory 支持关闭避免双重爆音）
    @discardableResult
    func celebrateFreely(
        title: String = "送给成长树的一缕晨光",
        sourceKind: ShineSourceKind = .growthMorningLight,
        emitSensory: Bool = true
    ) async -> CelebrationPayload {
        async let quoteTask = pickNextPraiseQuote(for: title)
        async let sweetTask = pickNextSweetQuote()
        async let jokeTask = pickNextColdJokeQuote()
        async let famousTask = pickNextFamousQuote()
        let quote = await quoteTask
        let sweet = await sweetTask
        let joke = await jokeTask
        let famous = await famousTask

        let todayKey = GentleCompanionEngine.formatLocalDayKey(Int64(Date().timeIntervalSince1970 * 1000))
        let shouldCreditStep = (sourceKind != .growthMorningLight) || (lastMorningLightCreditDayKey != todayKey)

        let prevTotal = totalShineSteps
        var linkedRecordIds: [String] = []
        newlyUnlockedCollectible = nil
        if shouldCreditStep {
            let beforeCollectibleIds = currentUnlockedCollectibleIds()
            let record = ShineRecord(title: title, isGrand: true, sourceKind: sourceKind)
            appendShineRecord(record)
            linkedRecordIds = [record.id]
            lastCelebrationAtMs = record.timestamp
            if sourceKind == .growthMorningLight {
                lastMorningLightCreditDayKey = todayKey
                defaults.set(todayKey, forKey: Self.lastMorningLightCreditDayKeyName)
            }
            persist()
            evaluateNewlyUnlockedCollectible(beforeUnlockedIds: beforeCollectibleIds)
            triggerDewdropPulse(launchFlight: false, warmTone: true)
        }

        celebrationSeq += 1
        let stepToday = max(1, todayShineSteps)
        let fortune = CelebrationLibrary.drawFortuneSlip(totalCount: max(1, totalShineSteps), recentIds: recentFortuneIds)

        let milestone: String
        if !shouldCreditStep && sourceKind == .growthMorningLight {
            milestone = "今日晨光已记步 · 仍可随时抱抱自己"
        } else {
            milestone = ForestTreeCatalog.detectEcoMilestone(previousTotalShine: prevTotal, totalShineAfter: totalShineSteps)
                ?? (sourceKind == .companionStillOnPath ? "现在仍走在路上" : "送给成长树的一缕晨光")
        }

        if emitSensory {
            SensoryFeedbackService.shared.celebrateGrand(soundEnabled: soundEnabled, soundPack: soundPack)
        }

        let payload = CelebrationPayload(
            id: celebrationSeq,
            actionTitle: title,
            quote: quote,
            sweetQuote: sweet,
            jokeQuote: joke,
            famousQuote: famous,
            aiQuote: nil,
            fortuneSlip: fortune,
            isGrand: true,
            milestoneTag: milestone,
            tier: .l3,
            sourceKind: sourceKind,
            stepNumberToday: stepToday,
            totalShineNumber: max(1, totalShineSteps),
            linkedShineRecordIds: linkedRecordIds,
            badgeTitle: CelebrationLibrary.computeAntiHustleBadgeTitle(stepNumberToday: stepToday, tier: .l3, sourceKind: sourceKind),
            contentKind: .praise,
            praiseDimensionLabel: "温柔肯定",
            fixedCardStyleIndex: isCelebrationRandomStyle ? Int.random(in: 0..<4) : max(0, min(3, fixedCelebrationStyleIndex))
        )
        return payload
    }

    /// 挂起式自由庆祝（如「此刻仍在路上 / 盖章卡 / 自我肯定」）：先弹出海报，用户盖章确认后才记入闪光记录与集邮
    func presentPendingFreeCelebration(
        title: String,
        sourceKind: ShineSourceKind = .companionStillOnPath,
        emitSensory: Bool = true
    ) async {
        let todayKey = GentleCompanionEngine.formatLocalDayKey(Int64(Date().timeIntervalSince1970 * 1000))
        let willCredit = (sourceKind != .growthMorningLight) || (lastMorningLightCreditDayKey != todayKey)
        let stepDelta = willCredit ? 1 : 0
        let prevTotal = totalShineSteps

        if emitSensory {
            SensoryFeedbackService.shared.lightTap()
        }
        pendingCelebrationCommit = .free(title: title, sourceKind: sourceKind)
        await dispatchLayeredCelebration(
            actionTitle: title,
            sourceKind: sourceKind,
            linkedRecordIds: [],
            previousTotalShine: prevTotal,
            estimatedStepDelta: stepDelta,
            isLastSubStep: false,
            habitTodayCountBefore: 0,
            explicitGrand: true
        )
    }

    /// 今日成长树晨光是否已完成记步（每日至多记 1 步，防止连点/重按刷树叶）
    var hasCreditedMorningLightToday: Bool {
        let todayKey = GentleCompanionEngine.formatLocalDayKey(Int64(Date().timeIntervalSince1970 * 1000))
        return lastMorningLightCreditDayKey == todayKey
    }

    /// 真实收集抽到的四季松弛签
    func recordCollectedFortune(id: String) {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !collectedFortuneIds.contains(trimmed) else { return }
        collectedFortuneIds.insert(trimmed)
        defaults.set(Array(collectedFortuneIds).sorted(), forKey: Self.collectedFortuneIdsKey)
    }

    /// 小圆雀佩戴或卸下信物
    func selectEquippedBirdToken(_ tokenId: String?) {
        if let tokenId, !tokenId.isEmpty {
            equippedBirdTokenId = tokenId
            defaults.set(tokenId, forKey: Self.equippedBirdTokenKey)
        } else {
            equippedBirdTokenId = nil
            defaults.removeObject(forKey: Self.equippedBirdTokenKey)
        }
    }

    // MARK: - 8 维智能反焦虑与自我关怀陪伴接入

    var daysSinceLastShineAction: Int {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        guard let lastDay = shineRecords
            .map({ cal.startOfDay(for: Date(timeIntervalSince1970: TimeInterval($0.timestamp) / 1000.0)) })
            .max() else {
            return 0
        }
        return max(0, cal.dateComponents([.day], from: lastDay, to: todayStart).day ?? 0)
    }

    func makeCompanionSnapshot(now: Date = Date()) -> CompanionBehaviorSnapshot {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        let currentMinutes = (comps.hour ?? 8) * 60 + (comps.minute ?? 0)
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let sevenDaysAgoMs = nowMs - 7 * 86_400_000
        let recentCreated = plans.filter { $0.parentId == nil && $0.createTime >= sevenDaysAgoMs }.count
        let recentCompleted = plans.filter {
            $0.parentId == nil && $0.status == .completed && ($0.completeTime ?? 0) >= sevenDaysAgoMs
        }.count
        let smartAssessment = smartCurrentAssessment(nowMs: nowMs)
        let smartCalibration = SmartNowStore.loadCalibration(from: defaults)
        return CompanionBehaviorSnapshot(
            plans: plans,
            directSubsByParentId: directSubsCache,
            habits: habits,
            todayShineCount: todayShineCount,
            currentMinutes: currentMinutes,
            completedSubStepTitlesToday: completedSubStepTitlesToday,
            lastCelebratedAtMs: lastCelebrationAtMs,
            nowMs: nowMs,
            daysSinceLastAction: daysSinceLastShineAction,
            energyLevel: dailyEnergyLevel,
            todayDeskCount: todayDeskPlans.count,
            yesterdayCarryoverCount: yesterdayCarryoverPlans.count,
            greenhouseCount: greenhousePlans.count,
            recent7dCreatedPlansCount: recentCreated,
            recent7dCompletedPlansCount: recentCompleted,
            smartMood: smartAssessment.mood,
            adaptiveLateNightStartMinute: smartAssessment.rhythmBaseline?.adaptiveLateNightStartMinute,
            hesitationCalibrationWeight: smartCalibration.weight(for: .tabPingPong)
        )
    }

    func refreshCompanionAssessment() {
        let snapshot = makeCompanionSnapshot()
        latestCompanionAssessment = GentleCompanionEngine.assessCompanionNeed(
            snapshot: snapshot,
            state: RelaxationGuardService.shared.loadCompanionState(),
            ignoreGuards: false
        )
        if birdMoodRadar == nil || birdMoodRadar?.source == .localPerception {
            birdMoodRadar = buildLocalBirdRadarSnapshot()
        }
    }

    func evaluateCompanionAutoIfNeeded() {
        guard activeCelebration == nil, activeCompanionGuidance == nil else { return }
        let snapshot = makeCompanionSnapshot()
        let assessment = RelaxationGuardService.shared.evaluateCompanionAuto(snapshot: snapshot)
        latestCompanionAssessment = assessment
        if assessment.eligible, let guidance = assessment.guidance {
            activeCompanionGuidance = guidance
        }
        if birdMoodRadar == nil || birdMoodRadar?.source == .localPerception {
            birdMoodRadar = buildLocalBirdRadarSnapshot()
        }
    }

    func buildLocalBirdRadarSnapshot(now: Date = Date()) -> BirdMoodRadarSnapshot {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)

        // 优先尊重用户手动点选的情绪天气（.joyful 暖阳附和，.sad / .tired 静静喝茶/打盹陪伴）
        if let manual = activeManualSmartCheckIn {
            switch manual {
            case .joyful:
                return BirdMoodRadarSnapshot(
                    statusLabel: manual.weatherLabel,
                    pose: .clap,
                    whisper: "今天的阳光刚好落在你这边，这份轻盈的好心情值得先多留一会儿。",
                    actionTitle: "记份好心情",
                    primaryIntent: .celebrate,
                    targetPlanId: nil,
                    source: .localPerception,
                    updatedAtMs: nowMs
                )
            case .sad:
                return BirdMoodRadarSnapshot(
                    statusLabel: manual.weatherLabel,
                    pose: .tea,
                    whisper: "外面像下着小雨，不急着振作或清清单，我端杯热茶静静陪你待会儿。",
                    actionTitle: "接住自己",
                    primaryIntent: .compassionBreak,
                    targetPlanId: nil,
                    source: .localPerception,
                    updatedAtMs: nowMs
                )
            case .tired:
                return BirdMoodRadarSnapshot(
                    statusLabel: manual.weatherLabel,
                    pose: .nap,
                    whisper: "今天电量像阴天一样低，先窝在暖叶子上歇会儿，不做清单也完全没关系。",
                    actionTitle: "歇一会儿",
                    primaryIntent: .compassionBreak,
                    targetPlanId: nil,
                    source: .localPerception,
                    updatedAtMs: nowMs
                )
            case .tense, .anxious, .calm:
                break
            }
        }

        let assessment = latestCompanionAssessment
        let guidance = activeCompanionGuidance ?? assessment?.guidance
        let targetPlanId = guidance?.targetPlan?.id ?? assessment?.targetPlan?.id
        let period = DayPeriodEngine.currentPeriod(for: now)

        if let guidance {
            let pose: CanopyBirdPose
            let whisper: String
            let actionTitle: String
            switch guidance.kind {
            case .overloadAnxiety:
                pose = .tea
                whisper = "今天不用摆太满，先挑手里最轻的一小格就好。"
                actionTitle = "理理今天"
            case .needsShrinkStep:
                pose = .curious
                whisper = "停了一阵子也没关系，写下一句最轻的小起手试试。"
                actionTitle = "写一小步"
            case .celebrateSmallWin:
                pose = .clap
                whisper = "你已经走了一段路了，今天这份认真完全值得给自己盖枚章。"
                actionTitle = "盖枚肯定章"
            case .hesitationLoop:
                pose = .breathe
                whisper = "来回看了几次说明你在意，先把肩膀放下来慢呼一口气。"
                actionTitle = "先歇一口气"
            case .lateEveningUnload:
                pose = .nap
                whisper = "夜色渐深啦，没做完的留给明天的光，今晚先把心事放轻。"
                actionTitle = "晚间自我关怀"
            case .highIntensityAffirm:
                pose = .blush
                whisper = "今天已经点亮 \(todayShineCount) 次啦，做得够好，允许自己停下歇会儿。"
                actionTitle = "停下歇会儿"
            case .gentleReturnSoftReset:
                pose = .sing
                whisper = "隔了几天重新回来不需要补任何欠账，随时按当下的步调重新开始。"
                actionTitle = "无压重启"
            case .selfCompassionBreak:
                pose = .breathe
                whisper = "如果现在有点紧绷，像照顾老朋友一样抱抱自己也算往前走。"
                actionTitle = "自我关怀"
            }
            return BirdMoodRadarSnapshot(
                statusLabel: guidance.badge,
                pose: pose,
                whisper: whisper,
                actionTitle: actionTitle,
                primaryIntent: guidance.primaryIntent,
                targetPlanId: targetPlanId,
                source: .localPerception,
                updatedAtMs: nowMs
            )
        }

        if dailyEnergyLevel == .low {
            return BirdMoodRadarSnapshot(
                statusLabel: "低耗保护",
                pose: .tea,
                whisper: "今天电量偏低，每次只看眼前这一件小事，不用去追整张清单。",
                actionTitle: "盖枚肯定章",
                primaryIntent: .celebrate,
                targetPlanId: topLevelOngoingPlans.first?.id,
                source: .localPerception,
                updatedAtMs: nowMs
            )
        }

        if period == .dusk && (Calendar.current.component(.hour, from: now) >= 21) {
            return BirdMoodRadarSnapshot(
                statusLabel: "夜间留白",
                pose: .nap,
                whisper: "天色不早了，今天做到的每一件都算数，剩下的明早再看。",
                actionTitle: "自我关怀",
                primaryIntent: .compassionBreak,
                targetPlanId: nil,
                source: .localPerception,
                updatedAtMs: nowMs
            )
        }

        if todayShineCount > 0 {
            return BirdMoodRadarSnapshot(
                statusLabel: "安稳在路上",
                pose: .cheer,
                whisper: "今天已经顺手点亮 \(todayShineCount) 步，按你觉得舒服的节奏慢慢走就好。",
                actionTitle: "盖枚肯定章",
                primaryIntent: .celebrate,
                targetPlanId: (todayDeskPlans.first ?? topLevelOngoingPlans.first)?.id,
                source: .localPerception,
                updatedAtMs: nowMs
            )
        }

        return BirdMoodRadarSnapshot(
            statusLabel: "轻盈观望",
            pose: .curious,
            whisper: "树影很安静，不急着一口气忙完，挑一件顺手的小事起个头就行。",
            actionTitle: topLevelOngoingPlans.isEmpty ? "盖枚肯定章" : "写一小步",
            primaryIntent: topLevelOngoingPlans.isEmpty ? .celebrate : .shrink,
            targetPlanId: (todayDeskPlans.first ?? topLevelOngoingPlans.first)?.id,
            source: .localPerception,
            updatedAtMs: nowMs
        )
    }

    /// 仅本地规则即时刷新小圆雀感知（0 Token、0 网络请求；如有仍在 TTL 内的 AI 持久化结果优先保留）
    func refreshBirdMoodRadarLocalOnly() {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if let existing = birdMoodRadar,
           existing.source == .aiPerception,
           nowMs - existing.updatedAtMs < Self.birdRadarCacheTtlMs {
            return
        }
        birdMoodRadar = buildLocalBirdRadarSnapshot()
    }

    func resetBirdMoodRadarToLocal(now: Date = Date()) {
        birdMoodRadar = buildLocalBirdRadarSnapshot(now: now)
    }

    private func loadPersistedBirdAiCache() {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if isAiSmartEnhancementActive,
           let data = defaults.data(forKey: Self.birdAiRadarCacheKey),
           let cached = try? JSONDecoder().decode(PersistedBirdAiCache.self, from: data),
           nowMs - cached.updatedAtMs < Self.birdRadarCacheTtlMs,
           let pose = CanopyBirdPose(rawValue: cached.poseRaw),
           let intent = CompanionPrimaryIntent(rawValue: cached.intentRaw) {
            lastBirdAiFetchAtMs = cached.updatedAtMs
            birdMoodRadar = BirdMoodRadarSnapshot(
                statusLabel: cached.statusLabel,
                pose: pose,
                whisper: cached.whisper,
                actionTitle: cached.actionTitle,
                primaryIntent: intent,
                targetPlanId: cached.targetPlanId,
                source: .aiPerception,
                updatedAtMs: cached.updatedAtMs
            )
            return
        }
        birdMoodRadar = buildLocalBirdRadarSnapshot()
    }

    /// 刷新小圆雀情绪雷达：未配 API Key 或已关闭智能增强走诚实的本地 8 维感知；已启用仅在手动强刷或有效缓存未过期时复用
    func refreshBirdMoodRadar(force: Bool = false, now: Date = Date()) async {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        birdRadarErrorMessage = nil

        if !isAiSmartEnhancementActive {
            birdMoodRadar = buildLocalBirdRadarSnapshot(now: now)
            return
        }

        if !force,
           let existing = birdMoodRadar,
           existing.source == .aiPerception,
           nowMs - lastBirdAiFetchAtMs < Self.birdRadarCacheTtlMs {
            return
        }

        guard !isRefreshingBirdRadar else { return }
        isRefreshingBirdRadar = true
        defer { isRefreshingBirdRadar = false }

        let staleCount = plans.filter { $0.parentId == nil && GentleCompanionEngine.isPlanStale($0, nowMs: nowMs) }.count
        let ongoingNames = topLevelOngoingPlans.prefix(4).map { String($0.name.prefix(16)) }
        let periodLabel: String = {
            switch DayPeriodEngine.currentPeriod(for: now) {
            case .morning: return "晨间"
            case .noon: return "午后"
            case .dusk: return "暮夜"
            }
        }()

        let habitBriefText = compactHabitContextSummary()
        let yesterdayRealWin = yesterdayRealHighlightRecord(now: now)?.title

        do {
            let result = try await deepSeek.analyzeUserStateForBird(
                ongoingNames: ongoingNames,
                staleCount: staleCount,
                todayShines: todayShineCount,
                periodLabel: periodLabel,
                energyLabel: dailyEnergyLevel.displayName,
                habitContext: habitBriefText,
                yesterdayRealWin: yesterdayRealWin
            )
            guard let resolvedPose = CanopyBirdPose(rawValue: result.poseRaw),
                  let resolvedIntent = CompanionPrimaryIntent(rawValue: result.actionIntent) else {
                birdRadarErrorMessage = "AI 返回的小圆雀姿态或动作字段无效，请稍后重试"
                return
            }
            let status = result.statusLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            let whisper = result.whisper.trimmingCharacters(in: .whitespacesAndNewlines)
            let actionTitle = result.actionTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !status.isEmpty, !whisper.isEmpty, !actionTitle.isEmpty else {
                birdRadarErrorMessage = "AI 返回的小圆雀感知字段为空，请稍后重试"
                return
            }
            lastBirdAiFetchAtMs = nowMs
            let targetId = topLevelOngoingPlans.first?.id
            birdMoodRadar = BirdMoodRadarSnapshot(
                statusLabel: status,
                pose: resolvedPose,
                whisper: whisper,
                actionTitle: actionTitle,
                primaryIntent: resolvedIntent,
                targetPlanId: targetId,
                source: .aiPerception,
                updatedAtMs: nowMs
            )
            let persisted = PersistedBirdAiCache(
                statusLabel: status,
                poseRaw: resolvedPose.rawValue,
                whisper: whisper,
                actionTitle: actionTitle,
                intentRaw: resolvedIntent.rawValue,
                targetPlanId: targetId,
                updatedAtMs: nowMs
            )
            if let encoded = try? JSONEncoder().encode(persisted) {
                defaults.set(encoded, forKey: Self.birdAiRadarCacheKey)
            }
        } catch {
            birdRadarErrorMessage = error.localizedDescription
        }
    }

    /// 设置页手动按真实状态试评一次（不造假分，若无压力信号如实返回提示文本）
    func triggerManualCompanionCheck() -> String {
        let snapshot = makeCompanionSnapshot()
        let assessment = RelaxationGuardService.shared.evaluateCompanionManual(snapshot: snapshot)
        latestCompanionAssessment = assessment
        if let guidance = assessment.guidance {
            activeCompanionGuidance = guidance
            return "已按当前状态识别到「\(guidance.badge)」，已在顶部轻柔展示"
        }
        return "当前清单轻盈平稳（压力分 \(assessment.totalScore)），暂无需打扰"
    }

    func recordCompanionHesitation() {
        RelaxationGuardService.shared.recordHesitation()
        evaluateCompanionAutoIfNeeded()
    }

    func dismissCompanionGuidance(outcome: CompanionDismissOutcome, dwellMs: Int64) {
        RelaxationGuardService.shared.recordCompanionFeedback(outcome: outcome, dwellMs: dwellMs)
        activeCompanionGuidance = nil
        refreshCompanionAssessment()
    }

    func setEnableAiCelebrationPraise(_ enabled: Bool) {
        enableAiCelebrationPraise = enabled
        defaults.set(enabled, forKey: Self.enableAiCelebrationPraiseKey)
        persist()
    }

    /// 倾诉支持返回结果（严格区分为真实 AI 生成还是本地算法护盾，绝不冒充）
    struct BirdVentingOutcome {
        let empathy: String
        let tinyStep: String
        let matchedPlanId: String?
        let isFromAi: Bool
        let aiErrorHint: String?
    }

    func requestBirdVentingSupport(
        userText: String,
        forceLocalMode: Bool = false,
        recentTurns: [String] = []
    ) async -> BirdVentingOutcome {
        let trimmed = userText.trimmingCharacters(in: .whitespacesAndNewlines)
        let ongoing = topLevelOngoingPlans

        let habitContextText = compactHabitContextSummary()

        if isAiApiConfigured && !forceLocalMode {
            do {
                let aiReply = try await deepSeek.gentleVentingReply(
                    userText: trimmed.isEmpty ? "感觉事情好多有点焦虑，不知怎么开始" : trimmed,
                    ongoingPlans: ongoing.map(\.name),
                    todayShines: todayShineCount,
                    habitContext: habitContextText,
                    recentTurns: recentTurns
                )
                let matchedId = aiReply.matchedPlanName.flatMap { name in
                    ongoing.first(where: { $0.name == name })?.id
                }
                return BirdVentingOutcome(
                    empathy: aiReply.empathy,
                    tinyStep: aiReply.tinyStep,
                    matchedPlanId: matchedId,
                    isFromAi: true,
                    aiErrorHint: nil
                )
            } catch {
                // 严格零兜底：已配置智能接口时失败如实提示并支持重试，绝不私自冒充本地建议顶替
                return BirdVentingOutcome(
                    empathy: "",
                    tinyStep: "",
                    matchedPlanId: nil,
                    isFromAi: true,
                    aiErrorHint: "刚刚没连上，再试一次就好（\(error.localizedDescription)）"
                )
            }
        }

        return buildLocalVentingOutcome(userText: trimmed, ongoing: ongoing, aiErrorHint: nil)
    }

    private func buildLocalVentingOutcome(userText: String, ongoing: [PlanItem], aiErrorHint: String?) -> BirdVentingOutcome {
        let isSadMood = userText.contains("难过")
            || userText.contains("想哭")
            || userText.contains("委屈")
            || userText.contains("低落")
            || userText.contains("伤心")
            || userText.contains("崩溃")

        if isSadMood {
            let sadEmpathy = "听到你这么说，心里一定沉甸甸的吧。想哭或委屈的时候不用急着振作——心情本来就跟外面的天气一样，有晴天就会有突然下雨、起雾的日子。先把这份重量交给我接住一点，今天先好好喘口气。"
            return BirdVentingOutcome(
                empathy: sadEmpathy,
                tinyStep: "今天什么任务都不做也没关系，去洗把温水脸或裹上毯子歇 5 分钟",
                matchedPlanId: nil,
                isFromAi: false,
                aiErrorHint: aiErrorHint
            )
        }

        let empathy: String
        if userText.contains("习惯") || userText.contains("断") || userText.contains("漏") || userText.contains("自责") {
            empathy = "习惯本来就不是每天全勤的打卡考卷呀！偶尔停几天、今天没空做太正常不过了，绝不需要补任何旧账——你可以直接点一下「今日留白」，或者只做 30 秒起手步就已经很棒。"
        } else if userText.contains("不够好") || userText.contains("责怪") || userText.contains("批评") {
            empathy = "先停一秒，像哄一位刚学会走路的小朋友那样对自己说话好吗？你没有掉队，更不欠谁一张满分答卷。愿意点开这里整理心情，本身就是非常温柔的勇气。"
        } else if userText.contains("太多") || userText.contains("做不完") {
            empathy = "看着一大串清单发怵太正常啦！我们不需要一口气扛起整座山，今天只算你现在手里能碰到的那一小块。其余的通通可以先放一边。"
        } else if userText.contains("不想动") || userText.contains("累") {
            empathy = "电量低的时候什么都不想做，是身体在认真保护你呢。哪怕现在只深呼吸三次、或者喝一口温水，也完全值得被庆祝、被记作今天在路上的一步。"
        } else {
            empathy = "脑子乱成一团的时候不用逼自己想通全部。把手边的噪音轻轻收起来，我们只挑眼前最轻的一丁点小事试试看，做 30 秒就停也完全算数。"
        }

        if userText.contains("习惯") || userText.contains("断") || userText.contains("漏") {
            if let lightestHabit = activeHabits.first(where: { $0.dailyState() == .availableToday }) {
                let step = (lightestHabit.starterStep?.isEmpty == false)
                    ? "只做 30 秒「\(lightestHabit.starterStep!)」，或点今日留白"
                    : "只摸一下「\(lightestHabit.name)」30 秒，不想做就点留白"
                return BirdVentingOutcome(
                    empathy: empathy,
                    tinyStep: step,
                    matchedPlanId: nil,
                    isFromAi: false,
                    aiErrorHint: aiErrorHint
                )
            }
        }

        // 基于真实愿望列表挑选最轻起手事项（绝不调用本地模板拆步，绝不造假列表项）
        if let lightest = lowEnergyLeafCandidates.first {
            let step = "先看一眼「\(lightest.name)」，只试 2 分钟水温"
            let topParentId = topLevelPlanId(for: lightest.id)
            return BirdVentingOutcome(
                empathy: empathy,
                tinyStep: step,
                matchedPlanId: topParentId,
                isFromAi: false,
                aiErrorHint: aiErrorHint
            )
        }

        return BirdVentingOutcome(
            empathy: empathy,
            tinyStep: "放下手机站起身，慢喝一口温水并长长呼出一口气",
            matchedPlanId: nil,
            isFromAi: false,
            aiErrorHint: aiErrorHint
        )
    }

    // MARK: - DeepSeek AI 能力（持久化缓存 + 零冗余复用）

    private func cachedAiPraise(for key: String) -> String? {
        guard let data = defaults.data(forKey: Self.aiPraiseCacheKey),
              let map = try? JSONDecoder().decode([String: CachedPraiseEntry].self, from: data),
              let hit = map[key] else { return nil }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        guard nowMs - hit.ts < 7 * 86_400_000 else { return nil }
        return hit.text
    }

    private func saveAiPraiseCache(_ text: String, for key: String) {
        var map = (defaults.data(forKey: Self.aiPraiseCacheKey).flatMap {
            try? JSONDecoder().decode([String: CachedPraiseEntry].self, from: $0)
        }) ?? [:]
        map[key] = CachedPraiseEntry(text: text, ts: Int64(Date().timeIntervalSince1970 * 1000))
        if map.count > 60 {
            let trimmed = map.sorted { $0.value.ts > $1.value.ts }.prefix(60)
            map = Dictionary(uniqueKeysWithValues: trimmed.map { ($0.key, $0.value) })
        }
        if let encoded = try? JSONEncoder().encode(map) {
            defaults.set(encoded, forKey: Self.aiPraiseCacheKey)
        }
    }

    /// 海报页按需手动点击生成 AI 夸夸（命中 7 天持久化缓存时不消耗 Token）
    func requestOnDemandAiPraise(actionTitle: String) async throws -> String {
        let key = "\(aiPersona.rawValue)::\(actionTitle.trimmingCharacters(in: .whitespacesAndNewlines))"
        if let hit = cachedAiPraise(for: key) {
            return hit
        }
        let text = try await deepSeek.generatePersonalizedCelebration(actionTitle: actionTitle, persona: aiPersona)
        if !text.isEmpty {
            saveAiPraiseCache(text, for: key)
        }
        return text
    }

    private func planFingerprint(plan: PlanItem, subs: [String]) -> String {
        "\(plan.id)|\(plan.name)|\(subs.joined(separator: ","))"
    }

    private func cachedDiagnosis(for planId: String, fingerprint: String) -> SinglePlanDiagnosis? {
        guard let data = defaults.data(forKey: Self.aiPlanDiagnosisCacheKey),
              let map = try? JSONDecoder().decode([String: CachedDiagnosisEntry].self, from: data),
              let entry = map[planId],
              entry.fingerprint == fingerprint else { return nil }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        guard nowMs - entry.ts < 7 * 86_400_000 else { return nil }
        return entry.diagnosis
    }

    private func saveDiagnosisCache(_ diagnosis: SinglePlanDiagnosis, planId: String, fingerprint: String) {
        var map = (defaults.data(forKey: Self.aiPlanDiagnosisCacheKey).flatMap {
            try? JSONDecoder().decode([String: CachedDiagnosisEntry].self, from: $0)
        }) ?? [:]
        map[planId] = CachedDiagnosisEntry(
            fingerprint: fingerprint,
            diagnosis: diagnosis,
            ts: Int64(Date().timeIntervalSince1970 * 1000)
        )
        if map.count > 40 {
            let trimmed = map.sorted { $0.value.ts > $1.value.ts }.prefix(40)
            map = Dictionary(uniqueKeysWithValues: trimmed.map { ($0.key, $0.value) })
        }
        if let encoded = try? JSONEncoder().encode(map) {
            defaults.set(encoded, forKey: Self.aiPlanDiagnosisCacheKey)
        }
    }

    func previewAiBreakdownSteps(planId: String) async throws -> [String] {
        guard let parent = plans.first(where: { $0.id == planId }) else {
            throw NSError(domain: "AppState", code: 404, userInfo: [NSLocalizedDescriptionKey: "未找到对应愿望"])
        }
        let subs = directSubPlans(of: planId).map(\.name)
        let fp = planFingerprint(plan: parent, subs: subs)
        if let cached = cachedDiagnosis(for: planId, fingerprint: fp), !cached.microSteps.isEmpty {
            return cached.microSteps
        }
        return try await deepSeek.breakdownGoalToMicroSteps(goalTitle: parent.name, isHabitShrink: false)
    }

    func updateHabitStarterStep(id: String, starterStep: String?, markReviewed: Bool = false) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let trimmed = starterStep?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        habits[idx].starterStep = trimmed.isEmpty ? nil : trimmed
        habits[idx].lastTouchedAtMs = nowMs
        if markReviewed {
            habits[idx].foggReviewedAtMs = nowMs
        }
        persist()
    }

    // MARK: - 习惯轻装整理 · 福格三要素评估、分档冷却与综合评分（严格零兜底）

    func applyHabitWarmthDowngrade(habitId: String, newMiniName: String) {
        let trimmed = newMiniName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let idx = habits.firstIndex(where: { $0.id == habitId }),
              habits[idx].name != trimmed else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if habits[idx].originalWarmName == nil {
            habits[idx].originalWarmName = habits[idx].name
        }
        habits[idx].name = trimmed
        habits[idx].actionAbilityTiny = true
        habits[idx].foggReviewedAtMs = nowMs
        habits[idx].lastTouchedAtMs = nowMs
        persist()
        refreshAnchorNotificationsSoon()
    }

    func updateHabitMotivation(id: String, level: PlanMotivationLevel?) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        habits[idx].motivationLevel = level
        habits[idx].foggReviewedAtMs = nowMs
        habits[idx].lastTouchedAtMs = nowMs
        persist()
    }

    func updateHabitAbilityTiny(id: String, isTiny: Bool?) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        habits[idx].actionAbilityTiny = isTiny
        habits[idx].foggReviewedAtMs = nowMs
        habits[idx].lastTouchedAtMs = nowMs
        persist()
    }

    func hibernateHabitFromDeclutter(id: String, now: Date = Date()) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        habits[idx].status = .stopped
        habits[idx].foggReviewedAtMs = nowMs
        habits[idx].lastTouchedAtMs = nowMs
        persist()
        refreshAnchorNotificationsSoon()
    }

    /// 习惯轻装整理按动机分档冷却天数（很想做 3 天 / 有点想或仅先养着 7 天 / 暂时无感 14 天）
    func declutterCooldownDays(for habit: HabitItem) -> Int {
        habit.motivationLevel?.declutterCooldownDays ?? 7
    }

    /// 判断进行中的习惯是否到期需要进入轻装整理台复检
    func isHabitDueForDeclutter(_ habit: HabitItem, now: Date = Date()) -> Bool {
        guard habit.status == .active else { return false }
        guard let reviewedAtMs = habit.foggReviewedAtMs else { return true }
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let cooldownMs = Int64(declutterCooldownDays(for: habit)) * 86_400_000
        return (nowMs - reviewedAtMs) >= cooldownMs
    }

    /// 习惯轻装整理台当前到期队列（未标过优先，其后按添加时间顺序；仅纳入进行中习惯）
    func declutterDueHabits(now: Date = Date(), includeCreatedToday: Bool = true) -> [HabitItem] {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let minAgeMs: Int64 = 86_400_000
        return habits
            .filter { habit in
                guard habit.status == .active,
                      isHabitDueForDeclutter(habit, now: now) else {
                    return false
                }
                return includeCreatedToday || (nowMs - habit.createTime) >= minAgeMs
            }
            .sorted { a, b in
                let aReviewed = a.foggReviewedAtMs != nil
                let bReviewed = b.foggReviewedAtMs != nil
                if aReviewed != bReviewed { return !aReviewed }
                if a.createTime != b.createTime { return a.createTime < b.createTime }
                return a.id < b.id
            }
    }

    /// 冷却期内已整理过的活跃习惯（方便用户随时切过去提前改标）
    func declutterCoolingHabits(now: Date = Date()) -> [HabitItem] {
        habits
            .filter { $0.status == .active && !isHabitDueForDeclutter($0, now: now) }
            .sorted { a, b in
                let aMs = a.foggReviewedAtMs ?? 0
                let bMs = b.foggReviewedAtMs ?? 0
                if aMs != bMs { return aMs > bMs }
                if a.createTime != b.createTime { return a.createTime > b.createTime }
                return a.id < b.id
            }
    }

    /// 显式记录本次习惯轻装整理审阅时间（触发对应动机冷却或先养着 7 天冷却）
    func markHabitDeclutterReviewed(id: String, now: Date = Date()) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        habits[idx].foggReviewedAtMs = nowMs
        habits[idx].lastTouchedAtMs = nowMs
        persist()
    }

    private func buildHabitFoggScoreCache(
        for activeHabitsList: [HabitItem],
        anchorCounts: [String: Int]
    ) -> [String: HabitFoggScoreBreakdown] {
        let orderedByCreateTime = activeHabitsList.sorted { a, b in
            if a.createTime != b.createTime { return a.createTime < b.createTime }
            return a.id < b.id
        }
        var rankById: [String: Int] = [:]
        rankById.reserveCapacity(orderedByCreateTime.count)
        for (idx, item) in orderedByCreateTime.enumerated() {
            rankById[item.id] = idx
        }

        var result: [String: HabitFoggScoreBreakdown] = [:]
        result.reserveCapacity(activeHabitsList.count)
        for habit in activeHabitsList {
            result[habit.id] = computeHabitFoggScoreBreakdown(
                for: habit,
                orderedCount: orderedByCreateTime.count,
                rank: rankById[habit.id],
                hasBoundAnchor: (anchorCounts[habit.id] ?? 0) > 0
            )
        }
        return result
    }

    private func computeHabitFoggScoreBreakdown(
        for habit: HabitItem,
        orderedCount: Int,
        rank: Int?,
        hasBoundAnchor: Bool
    ) -> HabitFoggScoreBreakdown {
        let motivationScore = habit.motivationLevel?.scorePoints ?? 0

        let hasMiniTitle: Bool = {
            guard let orig = habit.originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !orig.isEmpty else { return false }
            return orig != habit.name
        }()
        let hasStarterStep = habit.trimmedStarterStep != nil
        let explicitTiny = (habit.actionAbilityTiny == true)
        let explicitTooBig = (habit.actionAbilityTiny == false)

        let abilityScore: Int
        if explicitTooBig && !hasMiniTitle && !hasStarterStep {
            abilityScore = 0
        } else if (hasMiniTitle || explicitTiny) && hasStarterStep {
            abilityScore = 25
        } else if hasMiniTitle || hasStarterStep || explicitTiny {
            abilityScore = 18
        } else {
            abilityScore = 0
        }

        let promptScore = hasBoundAnchor ? 20 : 0
        let hasAnyFoggSignal = (habit.motivationLevel != nil) || (abilityScore > 0) || (promptScore > 0)

        guard hasAnyFoggSignal else {
            return HabitFoggScoreBreakdown(
                motivationScore: 0,
                abilityScore: 0,
                promptScore: 0,
                timeOrderScore: 0,
                hasAnyFoggSignal: false
            )
        }

        // 明确标记「暂时无感」的习惯不叠加时间顺序助推分
        let timeOrderScore: Int
        if habit.motivationLevel == .low {
            timeOrderScore = 0
        } else if orderedCount <= 1 {
            timeOrderScore = 15
        } else if let rank {
            let ratio = Double(orderedCount - 1 - rank) / Double(orderedCount - 1)
            timeOrderScore = Int(round(ratio * 15.0))
        } else {
            timeOrderScore = 0
        }

        return HabitFoggScoreBreakdown(
            motivationScore: motivationScore,
            abilityScore: abilityScore,
            promptScore: promptScore,
            timeOrderScore: timeOrderScore,
            hasAnyFoggSignal: true
        )
    }

    /// 透明计算单个习惯的福格三要素 + 添加时间顺序综合评分（全站统一基准缓存，未标记维度严格 0 分，绝不伪造默认值）
    func habitFoggScoreBreakdown(for habit: HabitItem, among referencePool: [HabitItem]? = nil) -> HabitFoggScoreBreakdown {
        if referencePool == nil, let cached = habitFoggScoreCache[habit.id] {
            return cached
        }
        let rawPool = (referencePool ?? activeHabits).filter { $0.status == .active }
        let orderedByCreateTime = rawPool.sorted { a, b in
            if a.createTime != b.createTime { return a.createTime < b.createTime }
            return a.id < b.id
        }
        let rank = orderedByCreateTime.firstIndex(where: { $0.id == habit.id })
        let hasBoundAnchor = (habitBoundAnchorCountCache[habit.id] ?? boundAnchors(forHabitId: habit.id).count) > 0
        return computeHabitFoggScoreBreakdown(
            for: habit,
            orderedCount: orderedByCreateTime.count,
            rank: rank,
            hasBoundAnchor: hasBoundAnchor
        )
    }

    func previewAiHabitStarterSteps(habitId: String) async throws -> [String] {
        guard let habit = habits.first(where: { $0.id == habitId }) else {
            throw NSError(domain: "AppState", code: 404, userInfo: [NSLocalizedDescriptionKey: "未找到对应习惯"])
        }
        return try await deepSeek.breakdownGoalToMicroSteps(goalTitle: habit.name, isHabitShrink: true)
    }

    func analyzeSinglePlan(planId: String, forceRefresh: Bool = false) async throws -> SinglePlanDiagnosis {
        guard let plan = plans.first(where: { $0.id == planId }) else {
            throw NSError(domain: "AppState", code: 404, userInfo: [NSLocalizedDescriptionKey: "未找到对应愿望"])
        }
        let subs = directSubPlans(of: planId).map(\.name)
        let fp = planFingerprint(plan: plan, subs: subs)
        if !forceRefresh, let cached = cachedDiagnosis(for: planId, fingerprint: fp) {
            return cached
        }
        let result = try await deepSeek.analyzeSinglePlan(planName: plan.name, subtasks: subs)
        saveDiagnosisCache(result, planId: planId, fingerprint: fp)
        return result
    }

    func runOverviewAnalysis(force: Bool = false) {
        guard !isAnalyzingOverview else { return }
        let snapshot = buildCompactOverviewInput()
        if !force,
           cachedAnalyticsReport != nil,
           defaults.string(forKey: Self.analyticsDataHashKey) == snapshot.fingerprint {
            analyticsErrorMessage = "行动数据与上次一致，无需重复消耗 Token（若需重算可再次点此确认）"
            return
        }
        isAnalyzingOverview = true
        analyticsErrorMessage = nil
        Task {
            do {
                let report = try await deepSeek.analyzeOverview(
                    compactSummary: snapshot.compactText,
                    localHabitRank: snapshot.localHabitRank
                )
                let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
                await MainActor.run {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                        self.cachedAnalyticsReport = report
                        self.cachedAnalyticsTimestamp = nowMs
                        self.isAnalyzingOverview = false
                    }
                    self.defaults.set(snapshot.fingerprint, forKey: Self.analyticsDataHashKey)
                    self.saveCachedAnalytics(report, timestamp: nowMs)
                }
            } catch {
                await MainActor.run {
                    withAnimation(.easeOut(duration: 0.22)) {
                        self.analyticsErrorMessage = error.localizedDescription
                        self.isAnalyzingOverview = false
                    }
                }
            }
        }
    }

    private func loadCachedAnalytics() {
        if let data = defaults.data(forKey: Self.analyticsCacheKey),
           let decoded = try? JSONDecoder().decode(AiAnalyticsReport.self, from: data) {
            cachedAnalyticsReport = decoded
            cachedAnalyticsTimestamp = defaults.object(forKey: Self.analyticsTimeKey) as? Int64
        }
    }

    private func saveCachedAnalytics(_ report: AiAnalyticsReport, timestamp: Int64) {
        if let data = try? JSONEncoder().encode(report) {
            defaults.set(data, forKey: Self.analyticsCacheKey)
            defaults.set(timestamp, forKey: Self.analyticsTimeKey)
        }
    }

    func compactHabitContextSummary() -> String {
        guard !activeHabits.isEmpty else { return "" }
        let now = Date()
        let cal = Calendar.current
        let recent7Keys: Set<String> = Set((0..<7).compactMap { offset in
            cal.date(byAdding: .day, value: -offset, to: now).map { HabitItem.formatDayKey($0, calendar: cal) }
        })
        let recentRestCount = activeHabits.reduce(0) { sum, h in
            let hits = (h.restDayKeys ?? []).filter { recent7Keys.contains($0) }.count
            return sum + hits
        }
        let itemsText = activeHabits.prefix(6).map { h in
            "\(h.name)[\(h.rhythmDisplayLabel),\(h.totalDays)次]"
        }.joined(separator: ",")
        return recentRestCount > 0 ? "\(itemsText)|近7日留白\(recentRestCount)次" : itemsText
    }

    private func buildCompactOverviewInput() -> (compactText: String, localHabitRank: [AiAnalyticsReport.HabitRank], fingerprint: String) {
        let topBrief = topLevelOngoingPlans.prefix(10).map { p in
            let sub = subProgressCache[p.id]
            let subTag = (sub != nil && sub!.total > 0) ? "(\(sub!.completed)/\(sub!.total))" : ""
            return "\(p.isMainContradiction ? "*" : "")\(String(p.name.prefix(14)))\(subTag)"
        }.joined(separator: ",")
        let doneBrief = completedPlans.prefix(5).map { String($0.name.prefix(14)) }.joined(separator: ",")
        let now = Date()
        let cal = Calendar.current
        let recent7Keys: Set<String> = Set((0..<7).compactMap { offset in
            cal.date(byAdding: .day, value: -offset, to: now).map { HabitItem.formatDayKey($0, calendar: cal) }
        })
        let habitBrief = activeHabits.prefix(10).map { h in
            let rest7 = (h.restDayKeys ?? []).filter { recent7Keys.contains($0) }.count
            let restTag = rest7 > 0 ? ",留\(rest7)天" : ""
            return "\(String(h.name.prefix(14)))(\(h.rhythmDisplayLabel),\(h.totalDays)次\(restTag))"
        }.joined(separator: ",")
        let anchorBrief = anchors.prefix(6).map { "\($0.triggerTime)\(String($0.name.prefix(12)))" }.joined(separator: ",")
        let compact = "今\(todayShineCount)/累\(shineRecords.count)|行(\(topLevelOngoingPlans.count)):\(topBrief)|完(\(completedPlans.count)):\(doneBrief)|习:\(habitBrief)|锚:\(anchorBrief)"
        let localRank = activeHabits
            .sorted { $0.totalDays > $1.totalDays }
            .prefix(8)
            .map { AiAnalyticsReport.HabitRank(name: $0.name, count: $0.totalDays) }
        let fp = "\(todayShineCount)-\(shineRecords.count)-\(plans.count)-\(habits.count)-\(topBrief.hashValue)-\(habitBrief.hashValue)"
        return (compact, localRank, fp)
    }

    func analyzeOverview() async throws -> AiAnalyticsReport {
        let snapshot = buildCompactOverviewInput()
        return try await deepSeek.analyzeOverview(
            compactSummary: snapshot.compactText,
            localHabitRank: snapshot.localHabitRank
        )
    }

    // MARK: - 苹果提醒事项双向同步

    func setAutoCalendarFootprint(_ enabled: Bool) {
        autoCalendarFootprint = enabled
        persist()
    }

    func setTwoWayRemindersSync(_ enabled: Bool) {
        twoWayRemindersSync = enabled
        persist()
        if enabled {
            AppleEcoService.shared.startObservingReminderChanges { [weak self] in
                Task { @MainActor in
                    await self?.syncWithAppleReminders()
                }
            }
            Task { await syncWithAppleReminders() }
        } else {
            AppleEcoService.shared.stopObservingReminderChanges()
        }
    }

    func pushPlanToAppleReminders(planId: String, dueDate: Date? = nil) async -> Bool {
        guard let idx = plans.firstIndex(where: { $0.id == planId }) else { return false }
        if let identifier = await AppleEcoService.shared.addPlanToReminders(
            title: plans[idx].name,
            notes: "来自「微步」",
            dueDate: dueDate
        ) {
            plans[idx].reminderIdentifier = identifier
            plans[idx].dueDateMs = dueDate.map { Int64($0.timeIntervalSince1970 * 1000) }
            persist()
            return true
        }
        return false
    }

    @discardableResult
    func syncWithAppleReminders() async -> (imported: Int, completed: Int) {
        let reminders = await AppleEcoService.shared.fetchRemindersInMicroActionList()
        var imported = 0
        var completed = 0
        for rem in reminders {
            let remId = rem.calendarItemIdentifier
            let title = (rem.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }

            if let idx = plans.firstIndex(where: { $0.reminderIdentifier == remId }) {
                if plans[idx].status == .archived {
                    continue
                }
                if rem.isCompleted && plans[idx].status == .ongoing {
                    plans[idx].status = .completed
                    plans[idx].completeTime = Int64((rem.completionDate ?? Date()).timeIntervalSince1970 * 1000)
                    plans[idx].deskDateKey = nil
                    completed += 1
                }
            } else if !rem.isCompleted {
                var newPlan = PlanItem(name: title, reminderIdentifier: remId, deskDateKey: nil)
                if let comps = rem.dueDateComponents, let date = Calendar.current.date(from: comps) {
                    newPlan.dueDateMs = Int64(date.timeIntervalSince1970 * 1000)
                }
                plans.insert(newPlan, at: 0)
                imported += 1
            }
        }
        if imported > 0 || completed > 0 {
            persist()
        }
        return (imported, completed)
    }

    #if DEBUG
    func applyRuntimeSnapshotRoute() {
        if let mode = UISnapshotLaunchConfig.appearanceMode {
            self.appearanceMode = mode
        }
        let seed = UISnapshotLaunchConfig.seedMode ?? .demo
        applySnapshotSeed(seed, targetScene: UISnapshotLaunchConfig.scene)
        snapshotRenderEpoch += 1
    }

    private func applySnapshotSeed(_ seed: UISnapshotSeedMode, targetScene: UISnapshotScene?) {
        activeMicroToast = nil
        activeCompanionGuidance = nil
        activeCelebration = nil
        pendingCelebrationCommit = nil
        showSoftResetCard = false
        showSelfCompassionBreak = false
        softResetGapDays = 0
        selfCompassionInitialStep = 0
        dailyEnergyLevel = (targetScene == .plansLowEnergy) ? .low : .light
        isLowEnergyShieldBypassed = false
        isLowEnergyResting = false
        lowEnergyRestingDayKey = ""
        lowEnergyPinnedPlanId = nil
        pendingOpenedAnchorId = nil
        lastCreatedAnchorId = nil
        pendingLocatePlanId = nil
        pendingLocateHabitId = nil

        switch seed {
        case .empty:
            plans = []
            habits = []
            ensureBuiltinCoreHabits(forceBuiltin: true)
            anchors = []
            shineRecords = []
            oldKnots = []
            focusMaps = []
            shineMonthIndex = .empty
            rebuildCaches()

        case .demo:
            let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
            let dayMs: Int64 = 86_400_000
            let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
            let mainPlanId = "snapshot_plan_main_1"
            let readPlanId = "snapshot_plan_read_2"
            let waterHabitId = "snapshot_habit_water"
            let nightHabitId = "snapshot_habit_read"

            plans = [
                PlanItem(
                    id: mainPlanId,
                    name: "整理书桌只留笔记本与水杯",
                    status: .ongoing,
                    createTime: nowMs - 3_600_000,
                    isPinned: true,
                    isMainContradiction: true,
                    decompositionLevel: 0,
                    groupColorIndex: 0,
                    isEasyToHandle: true,
                    categoryTag: LifeSixElement.work.rawValue,
                    deskDateKey: todayKey,
                    originSpark: "桌面清爽了，打开电脑时心里才不会乱"
                ),
                PlanItem(
                    id: "snapshot_plan_main_sub_1",
                    name: "把旧快递纸盒拿到门外",
                    status: .completed,
                    createTime: nowMs - 3_400_000,
                    completeTime: nowMs - 1_800_000,
                    parentId: mainPlanId,
                    decompositionLevel: 1,
                    groupColorIndex: 0
                ),
                PlanItem(
                    id: "snapshot_plan_main_sub_2",
                    name: "擦干净键盘前那一小块区域",
                    status: .ongoing,
                    createTime: nowMs - 3_200_000,
                    parentId: mainPlanId,
                    decompositionLevel: 1,
                    groupColorIndex: 0,
                    isEasyToHandle: true
                ),
                PlanItem(
                    id: "snapshot_plan_water",
                    name: "喝杯温水",
                    status: .ongoing,
                    createTime: nowMs - 7_200_000,
                    groupColorIndex: 1,
                    isEasyToHandle: true,
                    categoryTag: LifeSixElement.health.rawValue,
                    deskDateKey: todayKey
                ),
                PlanItem(
                    id: readPlanId,
                    name: "阅读手边那本纸质书 5 分钟",
                    status: .ongoing,
                    createTime: nowMs - 18_000_000,
                    groupColorIndex: 2
                ),
                PlanItem(
                    id: "snapshot_plan_read_sub_1",
                    name: "翻开夹着书签的那一页读完一段",
                    status: .ongoing,
                    createTime: nowMs - 17_800_000,
                    parentId: readPlanId,
                    decompositionLevel: 1,
                    groupColorIndex: 2,
                    isEasyToHandle: true
                ),
                PlanItem(
                    id: "snapshot_plan_done_1",
                    name: "把手机放远一点专心呼吸一分钟",
                    status: .completed,
                    createTime: nowMs - dayMs,
                    completeTime: nowMs - 5_400_000,
                    groupColorIndex: 3,
                    isEasyToHandle: true
                )
            ]

            habits = []
            ensureBuiltinCoreHabits(forceBuiltin: true)
            habits.append(contentsOf: [
                HabitItem(
                    id: waterHabitId,
                    name: "早起喝一杯温水",
                    status: .active,
                    createTime: nowMs - 14 * dayMs,
                    totalDays: 12,
                    completionHistory: [nowMs - 2_400_000, nowMs - dayMs, nowMs - 2 * dayMs],
                    isPinned: false,
                    isCoreHabit: false,
                    starterStep: "接半杯温水放在手边，喝完第一口就算完成"
                ),
                HabitItem(
                    id: nightHabitId,
                    name: "睡前放下手机读两页书",
                    status: .active,
                    createTime: nowMs - 10 * dayMs,
                    totalDays: 7,
                    completionHistory: [nowMs - dayMs, nowMs - 2 * dayMs],
                    isPinned: false,
                    isCoreHabit: false,
                    starterStep: "翻开书签所在那一页，只看前两段"
                )
            ])

            anchors = sortAnchorsByDayTime([
                AnchorItem(
                    id: "snapshot_anchor_morning",
                    name: "起床后",
                    triggerTime: "07:30",
                    repeatCycle: .daily,
                    reminderEnabled: true,
                    planIds: ["snapshot_plan_water"],
                    habitIds: [waterHabitId],
                    createTime: nowMs - 10 * dayMs
                ),
                AnchorItem(
                    id: "snapshot_anchor_noon",
                    name: "午饭后散步前",
                    triggerTime: "13:15",
                    repeatCycle: .daily,
                    reminderEnabled: true,
                    planIds: [mainPlanId],
                    habitIds: [HabitItem.builtinCelebrateId],
                    createTime: nowMs - 8 * dayMs
                ),
                AnchorItem(
                    id: "snapshot_anchor_night",
                    name: "晚上洗漱后",
                    triggerTime: "22:00",
                    repeatCycle: .daily,
                    reminderEnabled: true,
                    planIds: [readPlanId],
                    habitIds: [nightHabitId],
                    createTime: nowMs - 6 * dayMs
                )
            ])

            let shineSpec: [(daysAgo: Int64, title: String, isGrand: Bool)] = [
                (0, "把旧快递纸盒拿到门外", false),
                (0, "把手机放远一点专心呼吸一分钟", true),
                (0, "早起喝一杯温水", false),
                (1, "整理出桌面一个角落", true),
                (1, "站起来伸展背脊十秒钟", false),
                (2, "写下明天最轻的一件小事", false),
                (3, "泡好一杯热茶深呼吸", false),
                (4, "读完纸质书两页", true),
                (5, "睡前把手机放在书桌边", false),
                (6, "清晨拉开窗帘晒两分钟太阳", false),
                (7, "把积攒的小票收进抽屉", false),
                (8, "认真洗完手并抹上护手霜", false),
                (9, "完成一个两分钟微起步", true),
                (10, "给植物换了半杯清水", false),
                (11, "慢下来喝完一杯温水", false),
                (12, "在日历上记下今日小确幸", false),
                (13, "整理书包里零散的耳机线", false),
                (13, "迈出今天的第一小步", true)
            ]
            shineRecords = shineSpec.enumerated().map { idx, item in
                ShineRecord(
                    id: "snapshot_shine_\(idx)",
                    timestamp: nowMs - item.daysAgo * dayMs - Int64(idx * 600_000),
                    title: item.title,
                    isGrand: item.isGrand,
                    colorSeed: idx % 6
                )
            }
            shineMonthIndex = ShineMonthIndex.build(from: shineRecords)
            rebuildCaches()
        }

        if let scene = targetScene {
            switch scene {
            case .celebration:
                celebrationLayoutStyle = .classicFirework
                isCelebrationRandomStyle = false
                fixedCelebrationStyleIndex = (appearanceMode == .dark) ? 0 : 2
                activeCelebration = makeSnapshotCelebration(
                    kind: .praise,
                    tier: .l2,
                    milestone: nil,
                    stamped: false,
                    styleIndex: fixedCelebrationStyleIndex
                )
            case .celebrationPraise:
                celebrationLayoutStyle = .classicFirework
                isCelebrationRandomStyle = false
                fixedCelebrationStyleIndex = 2
                activeCelebration = makeSnapshotCelebration(kind: .praise, tier: .l2, milestone: nil, stamped: false, styleIndex: 2)
            case .celebrationSweet:
                celebrationLayoutStyle = .classicFirework
                isCelebrationRandomStyle = false
                fixedCelebrationStyleIndex = 0
                activeCelebration = makeSnapshotCelebration(kind: .sweet, tier: .l2, milestone: nil, stamped: false, styleIndex: 0)
            case .celebrationJoke:
                celebrationLayoutStyle = .classicSpotlight
                isCelebrationRandomStyle = false
                fixedCelebrationStyleIndex = 3
                activeCelebration = makeSnapshotCelebration(kind: .joke, tier: .l2, milestone: nil, stamped: false, styleIndex: 3)
            case .celebrationFamous:
                celebrationLayoutStyle = .classicFirework
                isCelebrationRandomStyle = false
                fixedCelebrationStyleIndex = 1
                activeCelebration = makeSnapshotCelebration(kind: .famous, tier: .l2, milestone: nil, stamped: false, styleIndex: 1)
            case .celebrationFortune:
                celebrationLayoutStyle = .classicFirework
                isCelebrationRandomStyle = false
                fixedCelebrationStyleIndex = 2
                activeCelebration = makeSnapshotCelebration(kind: .fortune, tier: .l2, milestone: nil, stamped: false, styleIndex: 2)
            case .celebrationL3:
                celebrationLayoutStyle = .classicFirework
                isCelebrationRandomStyle = false
                fixedCelebrationStyleIndex = 1
                activeCelebration = CelebrationPayload(
                    id: 7,
                    actionTitle: "现在仍在路上的自己",
                    quote: "就算今天只是安稳撑过来了，愿意停下来抱抱自己，也完全值得一枚暖金印章。",
                    sweetQuote: "今天吹过你耳边的每一阵微风，都在悄悄偏心正在认真生活的你。",
                    jokeQuote: "一朵云飘到山顶突然停住了，山风问它怎么不走了？云说：「刚才走了一小段，我得先停下来给自己鼓两秒掌。」",
                    famousQuote: FamousQuoteItem(text: "行到水穷处，坐看云起时。", author: "王维", source: "终南别业"),
                    fortuneSlip: CelebrationLibrary.fortuneSlips[2],
                    isGrand: true,
                    milestoneTag: "现在仍走在路上",
                    tier: .l3,
                    sourceKind: .companionStillOnPath,
                    stepNumberToday: 3,
                    totalShineNumber: max(18, shineRecords.count),
                    badgeTitle: "现在仍走在路上",
                    contentKind: .praise,
                    praiseDimensionLabel: "内在小孩肯定",
                    fixedCardStyleIndex: 1
                )
            case .celebrationStamped:
                celebrationLayoutStyle = .waxStamp
                isCelebrationRandomStyle = false
                fixedCelebrationStyleIndex = 0
                activeCelebration = makeSnapshotCelebration(kind: .praise, tier: .l2, milestone: nil, stamped: true, styleIndex: 0)
            case .quickCapture:
                break
            case .softReset:
                softResetGapDays = 4
                showSoftResetCard = true
            case .selfCompassion:
                selfCompassionInitialStep = 1
                showSelfCompassionBreak = true
            default:
                break
            }
        }
    }

    private func makeSnapshotCelebration(
        kind: CelebrationContentKind,
        tier: CelebrationTier,
        milestone: String?,
        stamped: Bool,
        styleIndex: Int = 2
    ) -> CelebrationPayload {
        CelebrationPayload(
            id: 1,
            actionTitle: "整理书桌只留笔记本与水杯",
            quote: "把自己当成小朋友用力夸一夸吧：刚刚把「整理书桌只留笔记本与水杯」稳稳落地，连窗外的风都在替你鼓掌！",
            sweetQuote: "你知道今天天气预报为什么说局部升温吗？因为你刚完成了一件小事，顺手把空气也暖热了。",
            jokeQuote: "为什么橡树从来不担心自己出门忘带伞？因为它每天都在认真长叶子，自己就是一把大绿伞。",
            famousQuote: FamousQuoteItem(text: "竹杖芒鞋轻胜马，谁怕？一蓑烟雨任平生。", author: "苏轼", source: "定风波"),
            fortuneSlip: CelebrationLibrary.fortuneSlips[0],
            isGrand: true,
            milestoneTag: milestone,
            tier: tier,
            sourceKind: .plan,
            stepNumberToday: 3,
            totalShineNumber: max(18, shineRecords.count),
            badgeTitle: "温柔扎根者",
            contentKind: kind,
            praiseDimensionLabel: kind.eyebrowLabel,
            fixedCardStyleIndex: styleIndex,
            initialStamped: stamped
        )
    }
    #endif
}
