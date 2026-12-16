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
        case .prompt: return "第 1 步 · 查提示 (P)"
        case .ability: return "第 2 步 · 查能力 (A)"
        case .motivation: return "第 3 步 · 查意愿 (M)"
        }
    }

    var questionTitle: String {
        switch self {
        case .prompt: return "那一刻你根本没想起来要做吗？"
        case .ability: return "想起来了，但当时觉得费劲/迈不开腿？"
        case .motivation: return "其实很容易做，但心里根本提不起劲？"
        }
    }

    var hintSummary: String {
        switch self {
        case .prompt: return "福格第一原则：没有及时出现在眼前的提示，就不会有行为"
        case .ability: return "80% 的「做不到」不是懒，而是能力链 5 要素中某一环卡住了"
        case .motivation: return "顺着真实内心看一眼：是目标太假太大，还是最近真的不需要它"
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
        case .time: return "时间卡住了"
        case .money: return "物资/花费偏高"
        case .physical: return "体力消耗太大"
        case .mental: return "太费脑子起手难"
        case .routine: return "和当下作息撞车"
        }
    }

    var symptomQuestion: String {
        switch self {
        case .time: return "觉得要腾出 10~30 分钟太奢侈，干脆不开始"
        case .money: return "缺顺手工具、场地，或得先买装备/花钱"
        case .physical: return "那会儿身体正疲惫，动作幅度让人发怵"
        case .mental: return "不知道第一步具体看哪儿、写哪儿，想起来头大"
        case .routine: return "刚好撞上开会、接娃、赶地铁或刚吃完犯困"
        }
    }

    var foggPrescriptionTitle: String {
        switch self {
        case .time: return "缩到 30 秒以内极微步"
        case .money: return "用眼前现成零成本替代物"
        case .physical: return "砍掉体能门槛，先动 1 次/站 10 秒"
        case .mental: return "把开头写死成无脑傻瓜动作"
        case .routine: return "顺势搬家到不忙的尾随动作后"
        }
    }

    var microFixExample: String {
        switch self {
        case .time: return "不设完整时长，只规定「翻开第 1 页」或「做 3 个呼吸」"
        case .money: return "不买新设备，先用家里现有的水杯、纸笔或手机备忘"
        case .physical: return "把 20 分钟拉伸改成「原地转动手腕脚踝 2 圈」"
        case .mental: return "提前把文件/书摊在桌上，动作简化为「只写 1 行关键字」"
        case .routine: return "不要硬塞在高峰期，换到「倒完水」「合电脑」之后"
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
                diagnosisTitle: "提示缺少「前一秒的生活尾动作」",
                diagnosisDetail: "光靠大脑记住或等空闲很容易漏掉。把开关钉在每天一定会发生的动作末尾（例如「放回牙刷后」「合上电脑时」）。",
                primaryActionTitle: "去指定具体生活尾动作",
                primarySuggestion: .switchAnchorCue,
                secondaryActionTitle: "顺手摆一件物理提示物",
                secondarySuggestion: .addPhysicalCue
            )
        }
        if !hasPhysicalCue {
            return PAMResolutionCard(
                stage: .prompt,
                factor: nil,
                diagnosisTitle: "提示还缺一眼就能看见的「物理开关」",
                diagnosisDetail: "嘴上记得但视线没碰到它。把触发物件放在必经动线上（例如水杯放键盘旁、牙线放洗面台最外侧）。",
                primaryActionTitle: "写下一个眼前实物提示",
                primarySuggestion: .addPhysicalCue,
                secondaryActionTitle: "重新校准生活尾动作",
                secondarySuggestion: .switchAnchorCue
            )
        }
        return PAMResolutionCard(
            stage: .prompt,
            factor: nil,
            diagnosisTitle: "旧锚点当下可能太匆忙，信号被淹没了",
            diagnosisDetail: "提示存在但没被注意，通常是因为那个时刻手里正忙着别的事。试着挪到一个节奏更松弛的顺手收尾动作后面。",
            primaryActionTitle: "无痛换一个更清闲的锚点",
            primarySuggestion: .switchAnchorCue,
            secondaryActionTitle: "顺便把起步动作再缩半档",
            secondarySuggestion: .shrinkStarterStep
        )
    }

    static func resolveForAbility(factor: AbilityChainFactor) -> PAMResolutionCard {
        let primary: PAMActionSuggestion = (factor == .routine) ? .switchAnchorCue : .shrinkStarterStep
        let secondary: PAMActionSuggestion = (factor == .routine) ? .shrinkStarterStep : .gentleDowngrade
        return PAMResolutionCard(
            stage: .ability,
            factor: factor,
            diagnosisTitle: "\(factor.title) → \(factor.foggPrescriptionTitle)",
            diagnosisDetail: factor.microFixExample,
            primaryActionTitle: factor == .routine ? "换到不撞车的顺手动作" : "立刻改小成 30 秒起步微步",
            primarySuggestion: primary,
            secondaryActionTitle: factor == .routine ? "同时缩小动作门槛" : "先温柔降一档保住手感",
            secondarySuggestion: secondary
        )
    }

    static func resolveForMotivation(isHiddenFear: Bool) -> PAMResolutionCard {
        if isHiddenFear {
            return PAMResolutionCard(
                stage: .motivation,
                factor: nil,
                diagnosisTitle: "这多半是「怕做不好/嫌麻烦」伪装成的无感",
                diagnosisDetail: "真正的身体其实想变好，只是当前写法太重了。一刀砍掉 80% 体积，缩成连低电量都能闭眼完成的微步。",
                primaryActionTitle: "一刀缩成 30 秒极微步",
                primarySuggestion: .shrinkStarterStep,
                secondaryActionTitle: "改个更轻柔的标题",
                secondarySuggestion: .gentleDowngrade
            )
        }
        return PAMResolutionCard(
            stage: .motivation,
            factor: nil,
            diagnosisTitle: "此刻真的不需要它，允许自己体面放下",
            diagnosisDetail: "福格模型里没有愧疚感：不想要的目标不必硬扛，放进休眠或封存，把珍贵的心力留给真正让你眼睛发亮的事。",
            primaryActionTitle: "轻装封存 / 温和休眠",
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
        let anchorLead = linkedAnchor?.trimmedLifeCueAction ?? linkedAnchor?.name ?? "当前稳定习惯完成后"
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
        case .removePrompt: return "让诱因从视线和动线上消失（眼不见心不烦）"
        case .increaseFriction: return "给旧惯性多加 20 秒障碍，把顺手变成麻烦"
        case .swapMicroAction: return "保留同一生活触发点，只把后面的动作换成轻盈微步"
        }
    }

    var exampleHint: String {
        switch self {
        case .removePrompt: return "例如：把零食放进最高柜子、把娱乐图标移出首屏"
        case .increaseFriction: return "例如：夜里把手机充在客厅而不是枕边、退出自动登录"
        case .swapMicroAction: return "例如：烦躁想点外卖/刷视频时，先喝两口水或站 30 秒"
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
        case .selfInsight: return "先看清真正想要的黄金行为与卡点，不再盲目硬扛"
        case .tinyDesign: return "把愿望拆小到 30 秒也能稳稳迈出第一步"
        case .promptWeaving: return "用生活尾动作、物理提示与珍珠锚点承接日常"
        case .celebrationWiring: return "每次做完用即刻愉悦的「发光微礼」刻入神经回路"
        case .gentleEvolution: return "稳固后温和生长、串联繁殖，并用摩擦思维解开旧结"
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
                evidenceSummary: insightCount > 0 ? "已完成 \(insightCount) 次动机梳理或焦点筛选" : "做一次愿望/习惯梳理或焦点地图即可点亮"
            ),
            FoggChangeSkillProgress(
                kind: .tinyDesign,
                realActionCount: tinyCount,
                targetForMastery: 10,
                evidenceSummary: tinyCount > 0 ? "已设计 \(tinyCount) 处 30 秒微步或拆分" : "为任意习惯写下 30 秒起步微步即可点亮"
            ),
            FoggChangeSkillProgress(
                kind: .promptWeaving,
                realActionCount: promptCount,
                targetForMastery: 12,
                evidenceSummary: promptCount > 0 ? "已编织提示与自然想起合计 \(promptCount) 次" : "给锚点绑定顺手尾动作或物理提示即可点亮"
            ),
            FoggChangeSkillProgress(
                kind: .celebrationWiring,
                realActionCount: celebrationCount,
                targetForMastery: 15,
                evidenceSummary: celebrationCount > 0 ? "已完成 \(celebrationCount) 次发光落印或连演刻录" : "盖下第一枚微步发光印章即可点亮"
            ),
            FoggChangeSkillProgress(
                kind: .gentleEvolution,
                realActionCount: evolutionCount,
                targetForMastery: 6,
                evidenceSummary: evolutionCount > 0 ? "已沉淀 \(evolutionCount) 次温和生长、降档或解结" : "解锁习惯温和生长或解开 1 个旧结即可点亮"
            )
        ]

        // 真实足迹自然浮现的「身份印记」（零记录严格 0 解锁）
        let graduatedAnchorsCount = anchors.filter(\.isGraduatedFromAlarm).count
        let totalHabitChecks = habits.reduce(0) { $0 + $1.totalDays }
        let lowBatteryRecords = shineRecords.filter { $0.sourceKind == .companionStillOnPath }.count
        let blitzRecords = shineRecords.filter { $0.sourceKind == .flashBlitz }.count

        let identities: [IdentityImprintItem] = [
            IdentityImprintItem(
                id: "id_tiny_starter",
                title: "微步起手者",
                identityStatement: "我是那个愿意从小小 30 秒开始、不跟自己较劲的人",
                unlockRequirement: "真实点亮微步达到 5 次",
                symbolName: "leaf.fill",
                isUnlocked: shineRecords.count >= 5,
                realEvidenceCount: shineRecords.count,
                targetEvidenceCount: 5
            ),
            IdentityImprintItem(
                id: "id_abc_architect",
                title: "条件反射编织者",
                identityStatement: "我懂得把新行动顺手织进日常收尾动作里，而不是死扛毅力",
                unlockRequirement: "任意锚点自然想起 ≥ 5 次或毕业退铃 1 个",
                symbolName: "bell.slash",
                isUnlocked: graduatedAnchorsCount >= 1 || anchors.contains { ($0.naturalRecallCount ?? 0) >= 5 },
                realEvidenceCount: max(graduatedAnchorsCount > 0 ? 5 : 0, anchors.map { $0.naturalRecallCount ?? 0 }.max() ?? 0),
                targetEvidenceCount: 5
            ),
            IdentityImprintItem(
                id: "id_celebrator",
                title: "愉悦刻录师",
                identityStatement: "我是那个做完一点小事就认真给自己鼓掌的人",
                unlockRequirement: "真实盖章发光记录达到 15 次",
                symbolName: "seal.fill",
                isUnlocked: shineRecords.count >= 15,
                realEvidenceCount: shineRecords.count,
                targetEvidenceCount: 15
            ),
            IdentityImprintItem(
                id: "id_steady_gardener",
                title: "温和园丁",
                identityStatement: "我让习惯像植物一样自然生长与繁殖，累了也能退回保底枝桠",
                unlockRequirement: "真实习惯累计打卡达到 14 次或完成 1 次温和生长",
                symbolName: "sun.max.fill",
                isUnlocked: totalHabitChecks >= 14 || grownHabits >= 1,
                realEvidenceCount: totalHabitChecks,
                targetEvidenceCount: 14
            ),
            IdentityImprintItem(
                id: "id_pearl_shifter",
                title: "造珍珠行者",
                identityStatement: "遇到烦躁与突发干扰时，我也能顺手把它变成安顿自己的微光",
                unlockRequirement: "建立至少 1 枚珍珠锚点并完成 1 次情绪转化或低电量呵护",
                symbolName: "drop.fill",
                isUnlocked: (pearlAnchors >= 1 && (shineRecords.contains { $0.sourceKind == .pearlShift } || lowBatteryRecords >= 1)) || lowBatteryRecords >= 3,
                realEvidenceCount: pearlAnchors + lowBatteryRecords,
                targetEvidenceCount: 2
            ),
            IdentityImprintItem(
                id: "id_knot_untangler",
                title: "旧结松绑手",
                identityStatement: "我不靠自责对抗坏习惯，而是安静挪走提示或加一道摩擦",
                unlockRequirement: "轻解旧结面板真实解开至少 1 个旧结",
                symbolName: "scissors",
                isUnlocked: untangledKnots >= 1,
                realEvidenceCount: untangledKnots,
                targetEvidenceCount: 1
            ),
            IdentityImprintItem(
                id: "id_golden_navigator",
                title: "黄金行为猎手",
                identityStatement: "我会用影响力与可行性筛选出最值得投入的一小步",
                unlockRequirement: "用焦点地图找过至少 1 个黄金行为",
                symbolName: "compass.drawing",
                isUnlocked: focusGoldenCount >= 1,
                realEvidenceCount: focusGoldenCount,
                targetEvidenceCount: 1
            ),
            IdentityImprintItem(
                id: "id_flash_sprinter",
                title: "闪光闪电侠",
                identityStatement: "哪怕只有短短 3 分钟，我也能轻快扫净几个顺手微步",
                unlockRequirement: "完成过至少 1 轮 3 分钟闪光闪电战",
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
