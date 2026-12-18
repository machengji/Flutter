import Foundation

// MARK: - 第一批：伪畏难分流选择

enum LowMotivationBranchChoice: String, Codable, Equatable, Sendable {
    case trueDisinterest
    case hiddenFearTooBig
}

// MARK: - 第二批：15 秒 P→A→M 排障树（含福格能力链 5 要素）

enum PAMPrimaryStage: String, CaseIterable, Identifiable, Equatable, Sendable {
    case prompt = "prompt"
    case ability = "ability"
    case motivation = "motivation"

    var id: String { rawValue }

    var stepIndexLabel: String {
        switch self {
        case .prompt: return "忘了做"
        case .ability: return "觉得麻烦"
        case .motivation: return "不想做"
        }
    }

    var questionTitle: String {
        switch self {
        case .prompt: return "没想起来？"
        case .ability: return "哪一步觉得麻烦？"
        case .motivation: return "不想做吗？"
        }
    }

    var hintSummary: String {
        switch self {
        case .prompt: return "补一个眼前或顺手提醒"
        case .ability: return "选一个卡点，改小就行"
        case .motivation: return "太大就改小，不需要就放下"
        }
    }
}

enum AbilityChainFactor: String, CaseIterable, Identifiable, Equatable, Sendable {
    case time = "time"
    case money = "money"
    case physical = "physical"
    case mental = "mental"
    case routine = "routine"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .time: return "没时间"
        case .money: return "缺工具"
        case .physical: return "太累了"
        case .mental: return "没头绪"
        case .routine: return "太忙撞车"
        }
    }

    var symptomQuestion: String {
        switch self {
        case .time: return "腾不出整块时间"
        case .money: return "缺工具或场地"
        case .physical: return "当时身体很累"
        case .mental: return "不知从哪开头"
        case .routine: return "和手头事撞车"
        }
    }

    var foggPrescriptionTitle: String {
        switch self {
        case .time: return "缩到 30 秒内"
        case .money: return "用眼前现成替代"
        case .physical: return "只动 1 次/站 10 秒"
        case .mental: return "开头改成无脑动作"
        case .routine: return "换到清闲动作后"
        }
    }

    var microFixExample: String {
        switch self {
        case .time: return "只做 30 秒，如翻开第 1 页"
        case .money: return "先用眼前现成物品替代"
        case .physical: return "太累就只做 1 次或站 10 秒"
        case .mental: return "简化成无脑一步，如写 1 行字"
        case .routine: return "挪到倒完水或合电脑后"
        }
    }

    var symbolName: String {
        switch self {
        case .time: return "timer"
        case .money: return "bag"
        case .physical: return "figure.walk"
        case .mental: return "brain.head.profile"
        case .routine: return "arrow.triangle.2.circlepath"
        }
    }
}

enum PAMActionSuggestion: Equatable, Sendable {
    case switchAnchorCue
    case addPhysicalCue
    case shrinkStarterStep
    case gentleDowngrade
    case releaseOrCapsule
}

struct PAMResolutionCard: Equatable, Sendable {
    let stage: PAMPrimaryStage
    let factor: AbilityChainFactor?
    let diagnosisTitle: String
    let diagnosisDetail: String
    let primaryActionTitle: String
    let primarySuggestion: PAMActionSuggestion
    let secondaryActionTitle: String?
    let secondarySuggestion: PAMActionSuggestion?
}

enum PAMTroubleshootEngine {
    static func resolveForPrompt(hasCue: Bool, hasPhysicalCue: Bool) -> PAMResolutionCard {
        if !hasCue {
            return PAMResolutionCard(
                stage: .prompt,
                factor: nil,
                diagnosisTitle: "钉在每天常做的动作后",
                diagnosisDetail: "钉在每天常做的动作后，如刷完牙",
                primaryActionTitle: "接动作后",
                primarySuggestion: .switchAnchorCue,
                secondaryActionTitle: "放提醒物",
                secondarySuggestion: .addPhysicalCue
            )
        }
        if !hasPhysicalCue {
            return PAMResolutionCard(
                stage: .prompt,
                factor: nil,
                diagnosisTitle: "把提醒物摆在必经视线处",
                diagnosisDetail: "如水杯摆键盘旁、书放枕边",
                primaryActionTitle: "放提醒物",
                primarySuggestion: .addPhysicalCue,
                secondaryActionTitle: "接动作后",
                secondarySuggestion: .switchAnchorCue
            )
        }
        return PAMResolutionCard(
            stage: .prompt,
            factor: nil,
            diagnosisTitle: "原时机太忙，换个清闲动作后",
            diagnosisDetail: "挪到更清闲的顺手动作后面",
            primaryActionTitle: "换清闲时机",
            primarySuggestion: .switchAnchorCue,
            secondaryActionTitle: "缩成30秒",
            secondarySuggestion: .shrinkStarterStep
        )
    }

    static func resolveForAbility(factor: AbilityChainFactor) -> PAMResolutionCard {
        let primary: PAMActionSuggestion = (factor == .routine) ? .switchAnchorCue : .shrinkStarterStep
        let secondary: PAMActionSuggestion = (factor == .routine) ? .shrinkStarterStep : .gentleDowngrade
        return PAMResolutionCard(
            stage: .ability,
            factor: factor,
            diagnosisTitle: factor.foggPrescriptionTitle,
            diagnosisDetail: factor.microFixExample,
            primaryActionTitle: factor == .routine ? "换个时机" : "缩成30秒",
            primarySuggestion: primary,
            secondaryActionTitle: factor == .routine ? "缩成30秒" : "改轻名字",
            secondarySuggestion: secondary
        )
    }

    static func resolveForMotivation(isHiddenFear: Bool) -> PAMResolutionCard {
        if isHiddenFear {
            return PAMResolutionCard(
                stage: .motivation,
                factor: nil,
                diagnosisTitle: "目标太重，先切到 30 秒",
                diagnosisDetail: "只留 30 秒就能开头的一小步",
                primaryActionTitle: "缩成30秒",
                primarySuggestion: .shrinkStarterStep,
                secondaryActionTitle: "改轻名字",
                secondarySuggestion: .gentleDowngrade
            )
        }
        return PAMResolutionCard(
            stage: .motivation,
            factor: nil,
            diagnosisTitle: "先放一边，不记失败",
            diagnosisDetail: "先放一边，不记失败",
            primaryActionTitle: "先放一放",
            primarySuggestion: .releaseOrCapsule,
            secondaryActionTitle: nil,
            secondarySuggestion: nil
        )
    }
}

// MARK: - 第二批：珍珠锚点触发灵感（仅作用户输入快捷填充，不造假数据）

struct PearlTriggerPreset: Identifiable, Equatable, Sendable {
    let id: String
    let emotionTag: String
    let triggerCue: String
    let calmMicroStep: String
}

enum PearlTriggerCatalog {
    static let presets: [PearlTriggerPreset] = [
        PearlTriggerPreset(
            id: "pearl_scroll",
            emotionTag: "刷屏倦怠",
            triggerCue: "发现自己无意识连续刷屏超过 5 分钟时",
            calmMicroStep: "把手机屏幕朝下扣在桌面，站起深呼一口长气"
        ),
        PearlTriggerPreset(
            id: "pearl_rush",
            emotionTag: "被催发慌",
            triggerCue: "突然收到一条让人胸口一紧的催促消息时",
            calmMicroStep: "先把手心轻按在胸口数 3 秒呼吸，再去小圆雀吐一口气"
        ),
        PearlTriggerPreset(
            id: "pearl_freeze",
            emotionTag: "大脑卡壳",
            triggerCue: "盯着屏幕发呆不知从哪下手觉得烦躁时",
            calmMicroStep: "起身去接半杯温水，把大问题交给小圆雀拆一口"
        ),
        PearlTriggerPreset(
            id: "pearl_night_worry",
            emotionTag: "夜里反刍",
            triggerCue: "躺下后脑子又开始反复回放白天琐事时",
            calmMicroStep: "打开手机写一句心里话倒进小圆雀，然后合盖放回床头"
        ),
        PearlTriggerPreset(
            id: "pearl_sadness",
            emotionTag: "心里难过",
            triggerCue: "心里突然像下起阵雨，觉得委屈或低落时",
            calmMicroStep: "先抱抱肩头或捧一杯温水，什么都不用强迫自己做"
        ),
        PearlTriggerPreset(
            id: "pearl_burnout",
            emotionTag: "电量耗竭",
            triggerCue: "觉得全身精力见底、连小事都懒得动弹时",
            calmMicroStep: "允许自己靠在椅背闭眼歇 30 秒，再决定要不要留一件最小的事"
        )
    ]
}

// MARK: - 第二批：习惯温和生长与同锚点繁殖

struct HabitGrowthSuggestion: Equatable, Sendable {
    let habitId: String
    let canGrow: Bool
    let completedCount: Int
    let currentStepLabel: String
    let suggestedNextTierExample: String
    let suggestedChainExample: String
}

enum HabitGrowthAdvisor {
    static let minimumRealChecksForGrowth = 7

    static func evaluate(habit: HabitItem, linkedAnchor: AnchorItem?) -> HabitGrowthSuggestion {
        let baseText = habit.trimmedStarterStep ?? habit.name
        let anchorLead = linkedAnchor?.trimmedLifeCueAction ?? linkedAnchor.map { "锚点「\($0.name)」" } ?? "当前稳定习惯完成后"
        return HabitGrowthSuggestion(
            habitId: habit.id,
            canGrow: habit.status == .active && habit.totalDays >= minimumRealChecksForGrowth,
            completedCount: habit.totalDays,
            currentStepLabel: baseText,
            suggestedNextTierExample: "保留「\(baseText)」作为累时保底版，状态好时多加一点点",
            suggestedChainExample: "紧接在「\(anchorLead) → \(baseText)」之后，顺手再串 1 个 30 秒新微步"
        )
    }
}

// MARK: - 第三批：轻解旧结（第 7 章解毛线团）

enum OldKnotUntangleStrategy: String, Codable, CaseIterable, Identifiable, Sendable {
    case removePrompt = "removePrompt"
    case increaseFriction = "increaseFriction"
    case swapMicroAction = "swapMicroAction"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .removePrompt: return "移除提示"
        case .increaseFriction: return "加一点摩擦"
        case .swapMicroAction: return "替换微行为"
        }
    }

    var subtitle: String {
        switch self {
        case .removePrompt: return "把诱因移出视线"
        case .increaseFriction: return "多加 20 秒小门槛"
        case .swapMicroAction: return "同一时刻换个轻动作"
        }
    }

    var exampleHint: String {
        switch self {
        case .removePrompt: return "如：零食放高柜、娱乐软件移出首屏"
        case .increaseFriction: return "如：手机放客厅充电、退出自动登录"
        case .swapMicroAction: return "如：想刷视频时，先喝水或站 30 秒"
        }
    }

    var symbolName: String {
        switch self {
        case .removePrompt: return "eye.slash"
        case .increaseFriction: return "hand.raised"
        case .swapMicroAction: return "arrow.left.arrow.right"
        }
    }
}

struct OldKnotRecord: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var knotTitle: String
    var triggerPrompt: String
    var strategy: OldKnotUntangleStrategy
    var actionPlan: String
    var isUntangled: Bool
    var untangledAtMs: Int64?
    var createdAtMs: Int64

    enum CodingKeys: String, CodingKey {
        case id, knotTitle, triggerPrompt, strategy, actionPlan, isUntangled, untangledAtMs, createdAtMs
    }

    init(
        id: String = UUID().uuidString,
        knotTitle: String,
        triggerPrompt: String,
        strategy: OldKnotUntangleStrategy,
        actionPlan: String,
        isUntangled: Bool = false,
        untangledAtMs: Int64? = nil,
        createdAtMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.knotTitle = knotTitle
        self.triggerPrompt = triggerPrompt
        self.strategy = strategy
        self.actionPlan = actionPlan
        self.isUntangled = isUntangled
        self.untangledAtMs = untangledAtMs
        self.createdAtMs = createdAtMs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        knotTitle = try c.decode(String.self, forKey: .knotTitle)
        triggerPrompt = try c.decodeIfPresent(String.self, forKey: .triggerPrompt) ?? ""
        strategy = (try? c.decode(OldKnotUntangleStrategy.self, forKey: .strategy)) ?? .removePrompt
        actionPlan = try c.decodeIfPresent(String.self, forKey: .actionPlan) ?? ""
        isUntangled = try c.decodeIfPresent(Bool.self, forKey: .isUntangled) ?? false
        untangledAtMs = try c.decodeIfPresent(Int64.self, forKey: .untangledAtMs)
        createdAtMs = try c.decodeIfPresent(Int64.self, forKey: .createdAtMs) ?? Int64(Date().timeIntervalSince1970 * 1000)
    }
}

// MARK: - 第三批：焦点地图找黄金行为（Focus Mapping）

enum FocusMapQuadrant: String, Codable, Equatable, Sendable {
    case goldenBehavior
    case sweetDream
    case easyHabit
    case lowYield

    var title: String {
        switch self {
        case .goldenBehavior: return "黄金行为"
        case .sweetDream: return "高影响但暂偏重"
        case .easyHabit: return "顺手易做"
        case .lowYield: return "先不硬扛"
        }
    }

    var advice: String {
        switch self {
        case .goldenBehavior: return "影响力高又做得到且愿意做，立刻拆成 30 秒微习惯落地"
        case .sweetDream: return "价值很大但现在门槛偏高，再缩成更小一步就能进黄金区"
        case .easyHabit: return "做起来轻松，适合拿来练手感或搭配黄金行为串联"
        case .lowYield: return "费劲又收益低，先果断从眼前清单里拿走"
        }
    }
}

struct FocusMapCandidate: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var title: String
    var impactScore: Int       // 1...5 对目标的真实影响力
    var feasibilityScore: Int  // 1...5 我能做到且愿意做的程度
    var convertedHabitId: String?
    var convertedPlanId: String?

    var quadrant: FocusMapQuadrant {
        FocusMappingEngine.classify(impact: impactScore, feasibility: feasibilityScore)
    }

    var combinedPriorityScore: Int {
        impactScore * 2 + feasibilityScore * 2
    }

    init(
        id: String = UUID().uuidString,
        title: String,
        impactScore: Int,
        feasibilityScore: Int,
        convertedHabitId: String? = nil,
        convertedPlanId: String? = nil
    ) {
        self.id = id
        self.title = title
        self.impactScore = min(5, max(1, impactScore))
        self.feasibilityScore = min(5, max(1, feasibilityScore))
        self.convertedHabitId = convertedHabitId
        self.convertedPlanId = convertedPlanId
    }
}

struct FocusMapSession: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var goalTitle: String
    var candidates: [FocusMapCandidate]
    var createdAtMs: Int64

    var goldenCandidates: [FocusMapCandidate] {
        candidates
            .filter { $0.quadrant == .goldenBehavior }
            .sorted { $0.combinedPriorityScore > $1.combinedPriorityScore }
    }

    init(
        id: String = UUID().uuidString,
        goalTitle: String,
        candidates: [FocusMapCandidate],
        createdAtMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        self.id = id
        self.goalTitle = goalTitle
        self.candidates = candidates
        self.createdAtMs = createdAtMs
    }
}

enum FocusMappingEngine {
    static func classify(impact: Int, feasibility: Int) -> FocusMapQuadrant {
        let clampedImpact = min(5, max(1, impact))
        let clampedFeasibility = min(5, max(1, feasibility))
        switch (clampedImpact >= 4, clampedFeasibility >= 4) {
        case (true, true): return .goldenBehavior
        case (true, false): return .sweetDream
        case (false, true): return .easyHabit
        case (false, false): return .lowYield
        }
    }

    static func rankedGoldenCandidates(from candidates: [FocusMapCandidate]) -> [FocusMapCandidate] {
        candidates
            .filter { classify(impact: $0.impactScore, feasibility: $0.feasibilityScore) == .goldenBehavior }
            .sorted {
                if $0.combinedPriorityScore != $1.combinedPriorityScore {
                    return $0.combinedPriorityScore > $1.combinedPriorityScore
                }
                return $0.impactScore > $1.impactScore
            }
    }
}

// MARK: - 第三批：5 大改变技能与身份印记（完全由真实记录推导，零伪造）

enum FoggChangeSkillKind: String, CaseIterable, Identifiable, Sendable {
    case selfInsight
    case tinyDesign
    case promptWeaving
    case celebrationWiring
    case gentleEvolution

    var id: String { rawValue }

    var title: String {
        switch self {
        case .selfInsight: return "自我洞察"
        case .tinyDesign: return "微步设计"
        case .promptWeaving: return "提示编织"
        case .celebrationWiring: return "庆祝刻录"
        case .gentleEvolution: return "生长与解结"
        }
    }

    var description: String {
        switch self {
        case .selfInsight: return "挑出真正值得做的小事，不再硬扛"
        case .tinyDesign: return "把愿望拆小到 30 秒也能稳稳开始"
        case .promptWeaving: return "用日常动作、眼前提醒物和急救锚点承接日常"
        case .celebrationWiring: return "做完立刻盖章夸自己，记住轻松感"
        case .gentleEvolution: return "稳固后慢慢加一点，顺手改掉老习惯"
        }
    }

    var symbolName: String {
        switch self {
        case .selfInsight: return "compass.drawing"
        case .tinyDesign: return "leaf.fill"
        case .promptWeaving: return "link"
        case .celebrationWiring: return "seal.fill"
        case .gentleEvolution: return "arrow.triangle.branch"
        }
    }
}

struct FoggChangeSkillProgress: Identifiable, Equatable, Sendable {
    let kind: FoggChangeSkillKind
    let realActionCount: Int
    let targetForMastery: Int
    let evidenceSummary: String

    var id: String { kind.id }

    var progressRatio: Double {
        guard realActionCount > 0, targetForMastery > 0 else { return 0 }
        return min(1.0, Double(realActionCount) / Double(targetForMastery))
    }

    var stageLabel: String {
        if realActionCount <= 0 { return "待点亮" }
        if realActionCount >= targetForMastery { return "自如运用" }
        if realActionCount >= max(2, targetForMastery / 2) { return "渐入佳境" }
        return "初见微光"
    }
}

struct IdentityImprintItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let identityStatement: String
    let unlockRequirement: String
    let symbolName: String
    let isUnlocked: Bool
    let realEvidenceCount: Int
    let targetEvidenceCount: Int
}

struct FoggSkillsAndIdentitySnapshot: Equatable, Sendable {
    let skills: [FoggChangeSkillProgress]
    let identities: [IdentityImprintItem]

    var unlockedIdentityCount: Int {
        identities.filter(\.isUnlocked).count
    }

    var activeSkillsCount: Int {
        skills.filter { $0.realActionCount > 0 }.count
    }
}

enum FoggSkillsAndIdentityEngine {
    static func buildSnapshot(
        plans: [PlanItem],
        habits: [HabitItem],
        anchors: [AnchorItem],
        shineRecords: [ShineRecord],
        oldKnots: [OldKnotRecord],
        focusMaps: [FocusMapSession]
    ) -> FoggSkillsAndIdentitySnapshot {
        // 1. 自我洞察：轻装梳理（含 foggReviewedAtMs）+ 焦点地图 + 主动放下/休眠判断
        let reviewedPlans = plans.filter { $0.foggReviewedAtMs != nil }.count
        let reviewedHabits = habits.filter { $0.foggReviewedAtMs != nil }.count
        let focusGoldenCount = focusMaps.reduce(0) { $0 + $1.goldenCandidates.count }
        let insightCount = reviewedPlans + reviewedHabits + focusMaps.count + focusGoldenCount

        // 2. 微步设计：带起步微步的习惯 + 拆出子步的愿望 + 已完成极微步
        let habitsWithStarter = habits.filter { $0.trimmedStarterStep != nil }.count
        let subStepsCount = plans.filter { ($0.parentId?.isEmpty == false) }.count
        let tinyPlansCount = plans.filter {
            $0.dewdropSize == .light || $0.actionAbilityTiny == true || $0.isWarmDowngraded
        }.count
        let tinyCount = habitsWithStarter + subStepsCount + tinyPlansCount

        // 3. 提示编织：配了生活尾动作的锚点 + 物理提示物 + 珍珠锚点 + 自然想起真实次数
        let lifeCueAnchors = anchors.filter { $0.trimmedLifeCueAction != nil }.count
        let physicalCueAnchors = anchors.filter { $0.trimmedPhysicalCue != nil }.count
        let pearlAnchors = anchors.filter { $0.effectiveIsPearlAnchor }.count
        let naturalRecalls = anchors.reduce(0) { $0 + ($1.naturalRecallCount ?? 0) }
        let promptCount = lifeCueAnchors + physicalCueAnchors + pearlAnchors + naturalRecalls

        // 4. 庆祝刻录：真实发光记录 + 明确填写了庆祝动作 C 的习惯 + 连演次数
        let habitsWithC = habits.filter { $0.trimmedCelebrationCue != nil }.count
        let loopCount = anchors.reduce(0) { $0 + ($1.rehearsalLoopCount ?? 0) }
        let celebrationCount = shineRecords.count + habitsWithC + loopCount

        // 5. 生长与解结：温和生长/繁殖习惯 + 已解开的旧结 + 常温降档保全手感
        let grownHabits = habits.filter { ($0.growthStageLevel ?? 1) >= 2 || $0.grownFromHabitId != nil }.count
        let untangledKnots = oldKnots.filter(\.isUntangled).count
        let warmDowngradedCount = plans.filter { $0.isWarmDowngraded }.count + habits.filter { $0.isWarmDowngraded }.count
        let evolutionCount = grownHabits + untangledKnots + warmDowngradedCount

        let skills: [FoggChangeSkillProgress] = [
            FoggChangeSkillProgress(
                kind: .selfInsight,
                realActionCount: insightCount,
                targetForMastery: 8,
                evidenceSummary: insightCount > 0 ? "已梳理 \(insightCount) 次" : "整理 1 次即可点亮"
            ),
            FoggChangeSkillProgress(
                kind: .tinyDesign,
                realActionCount: tinyCount,
                targetForMastery: 10,
                evidenceSummary: tinyCount > 0 ? "已设 \(tinyCount) 处微步" : "写 1 个 30 秒小步点亮"
            ),
            FoggChangeSkillProgress(
                kind: .promptWeaving,
                realActionCount: promptCount,
                targetForMastery: 12,
                evidenceSummary: promptCount > 0 ? "已累计 \(promptCount) 次" : "绑定日常动作或提醒物点亮"
            ),
            FoggChangeSkillProgress(
                kind: .celebrationWiring,
                realActionCount: celebrationCount,
                targetForMastery: 15,
                evidenceSummary: celebrationCount > 0 ? "已记录 \(celebrationCount) 次" : "完成 1 次打卡即可点亮"
            ),
            FoggChangeSkillProgress(
                kind: .gentleEvolution,
                realActionCount: evolutionCount,
                targetForMastery: 6,
                evidenceSummary: evolutionCount > 0 ? "已调整 \(evolutionCount) 次" : "习惯加一点或改掉老习惯点亮"
            )
        ]

        // 真实足迹自然浮现的「身份印记」（零记录严格 0 解锁）
        let graduatedAnchorsCount = anchors.filter(\.isGraduatedFromAlarm).count
        let totalHabitChecks = habits.reduce(0) { $0 + $1.totalDays }
        let lowBatteryRecords = shineRecords.filter {
            $0.sourceKind == .companionStillOnPath || $0.sourceKind == .emotionWeatherCare
        }.count
        let blitzRecords = shineRecords.filter { $0.sourceKind == .flashBlitz }.count

        let identities: [IdentityImprintItem] = [
            IdentityImprintItem(
                id: "id_tiny_starter",
                title: "微步起手者",
                identityStatement: "愿意从小小 30 秒开始",
                unlockRequirement: "完成 5 次微步",
                symbolName: "leaf.fill",
                isUnlocked: shineRecords.count >= 5,
                realEvidenceCount: shineRecords.count,
                targetEvidenceCount: 5
            ),
            IdentityImprintItem(
                id: "id_abc_architect",
                title: "条件反射编织者",
                identityStatement: "把行动织进日常，不死扛毅力",
                unlockRequirement: "自然想起 5 次或退铃 1 个",
                symbolName: "bell.slash",
                isUnlocked: graduatedAnchorsCount >= 1 || anchors.contains { ($0.naturalRecallCount ?? 0) >= 5 },
                realEvidenceCount: max(graduatedAnchorsCount > 0 ? 5 : 0, anchors.map { $0.naturalRecallCount ?? 0 }.max() ?? 0),
                targetEvidenceCount: 5
            ),
            IdentityImprintItem(
                id: "id_celebrator",
                title: "愉悦刻录师",
                identityStatement: "做完小事就认真给自己鼓掌",
                unlockRequirement: "累计打卡发光 15 次",
                symbolName: "seal.fill",
                isUnlocked: shineRecords.count >= 15,
                realEvidenceCount: shineRecords.count,
                targetEvidenceCount: 15
            ),
            IdentityImprintItem(
                id: "id_steady_gardener",
                title: "温和园丁",
                identityStatement: "让习惯自然生长，累了也能收小",
                unlockRequirement: "习惯打卡 14 次或进阶 1 次",
                symbolName: "sun.max.fill",
                isUnlocked: totalHabitChecks >= 14 || grownHabits >= 1,
                realEvidenceCount: totalHabitChecks,
                targetEvidenceCount: 14
            ),
            IdentityImprintItem(
                id: "id_pearl_shifter",
                title: "造珍珠行者",
                identityStatement: "烦躁时也能顺手安顿自己",
                unlockRequirement: "建急救锚点并完成 1 次转念",
                symbolName: "drop.fill",
                isUnlocked: (pearlAnchors >= 1 && (shineRecords.contains { $0.sourceKind == .pearlShift } || lowBatteryRecords >= 1)) || lowBatteryRecords >= 3,
                realEvidenceCount: pearlAnchors + lowBatteryRecords,
                targetEvidenceCount: 2
            ),
            IdentityImprintItem(
                id: "id_knot_untangler",
                title: "旧结松绑手",
                identityStatement: "不靠自责，靠减少诱因改习惯",
                unlockRequirement: "改掉至少 1 个老习惯",
                symbolName: "scissors",
                isUnlocked: untangledKnots >= 1,
                realEvidenceCount: untangledKnots,
                targetEvidenceCount: 1
            ),
            IdentityImprintItem(
                id: "id_golden_navigator",
                title: "黄金行为猎手",
                identityStatement: "优先挑出最值得做的一小步",
                unlockRequirement: "挑出至少 1 个黄金行为",
                symbolName: "compass.drawing",
                isUnlocked: focusGoldenCount >= 1,
                realEvidenceCount: focusGoldenCount,
                targetEvidenceCount: 1
            ),
            IdentityImprintItem(
                id: "id_flash_sprinter",
                title: "闪光闪电侠",
                identityStatement: "3 分钟也能轻快扫净几件小事",
                unlockRequirement: "完成 1 轮 3 分钟连做",
                symbolName: "bolt.fill",
                isUnlocked: blitzRecords >= 1,
                realEvidenceCount: blitzRecords,
                targetEvidenceCount: 1
            )
        ]

        return FoggSkillsAndIdentitySnapshot(skills: skills, identities: identities)
    }
}

enum FoggToolSheetRoute: String, Identifiable, Equatable, Sendable {
    case oldKnot
    case focusMap
    case skillsIdentity
    case flashBlitz

    var id: String { rawValue }
}
