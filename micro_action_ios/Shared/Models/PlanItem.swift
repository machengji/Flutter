import Foundation

/// 计划优先级（标准待办 4 档）
enum PlanPriority: Int, Codable, CaseIterable, Sendable {
    case none = 0
    case low = 1
    case medium = 2
    case high = 3

    var label: String {
        switch self {
        case .none: return "无"
        case .low: return "低"
        case .medium: return "中"
        case .high: return "高"
        }
    }

    var shortBadge: String? {
        switch self {
        case .none: return nil
        case .low: return "P3"
        case .medium: return "P2"
        case .high: return "P1"
        }
    }

    var accentHex: UInt32 {
        switch self {
        case .none: return 0x8A998E
        case .low: return 0x4E8FA8
        case .medium: return 0xD4923A
        case .high: return 0xC85A4A
        }
    }
}

/// 生命六要素（健康 / 工作 / 财务 / 关系 / 成长 / 心灵），直接读写 categoryTag
enum LifeSixElement: String, CaseIterable, Identifiable, Sendable {
    case health = "健康"
    case work = "工作"
    case finance = "财务"
    case relationship = "关系"
    case growth = "成长"
    case mind = "心灵"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .health: return "heart.fill"
        case .work: return "briefcase.fill"
        case .finance: return "yensign.circle.fill"
        case .relationship: return "person.2.fill"
        case .growth: return "book.fill"
        case .mind: return "leaf.fill"
        }
    }

    var accentHex: UInt32 {
        switch self {
        case .health: return 0x2F7A59
        case .work: return 0x3D6D8C
        case .finance: return 0xB8822E
        case .relationship: return 0xBD6D5A
        case .growth: return 0x5B7E47
        case .mind: return 0x6B6A94
        }
    }
}

/// 可选 3 档露珠体量（决定单次完成为成长树贡献的叶片权重，不刷屏叶片回忆）
enum PlanDewdropSize: Int, Codable, CaseIterable, Identifiable, Sendable {
    case light = 1
    case medium = 2
    case deep = 3

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .light: return "轻露 · +1 叶"
        case .medium: return "中露 · +2 叶"
        case .deep: return "深露 · +3 叶"
        }
    }

    var shortLabel: String {
        switch self {
        case .light: return "轻露"
        case .medium: return "中露"
        case .deep: return "深露"
        }
    }
}

/// 轻装整理 · 福格动机 3 档直觉标记（未点严格保持 nil，绝不预设默认值）
enum PlanMotivationLevel: Int, Codable, CaseIterable, Identifiable, Sendable {
    case strong = 3
    case medium = 2
    case low = 1

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .strong: return "很想做"
        case .medium: return "有点想"
        case .low: return "暂时无感"
        }
    }

    var shortLabel: String {
        switch self {
        case .strong: return "很想做"
        case .medium: return "有点想"
        case .low: return "无感"
        }
    }

    var scorePoints: Int {
        switch self {
        case .strong: return 40
        case .medium: return 24
        case .low: return 6
        }
    }

    /// 轻装整理按动机分档复检冷却天数（很想做 3 天 / 有点想 7 天 / 暂时无感 14 天）
    var declutterCooldownDays: Int {
        switch self {
        case .strong: return 3
        case .medium: return 7
        case .low: return 14
        }
    }
}

/// 轻装整理综合评分拆解（福格三要素 M/A/P + 添加时间顺序 T，满分 100，未标记维度严格记 0）
struct PlanFoggScoreBreakdown: Equatable, Sendable {
    let motivationScore: Int   // 0 / 6 / 24 / 40（未标记严格为 0）
    let abilityScore: Int      // 0 / 18 / 25（改小标题、起手子步或显式标记已够小）
    let promptScore: Int       // 0 / 20（是否绑定真实生活锚点）
    let timeOrderScore: Int    // 0...15（按真实 createTime 顺序线性加权，先添加优先）
    let hasAnyFoggSignal: Bool // 至少设置过 1 项福格要素才参与智能自动排盘

    var foggElementsScore: Int {
        motivationScore + abilityScore + promptScore
    }

    var totalScore: Int {
        foggElementsScore + timeOrderScore
    }
}

/// 明日一键推荐透明评分拆解（全部基于真实落盘字段，未设维度严格 0 分，绝不编造假分）
struct TomorrowRecommendScore: Equatable, Sendable {
    let dueScore: Int             // 逾期 +35 / 今明 +32 / 近3天 +16 / 无 = 0
    let focusPinScore: Int        // 重点 +28 / 置顶 +15 / 无 = 0
    let priorityScore: Int        // P1 +24 / P2 +14 / P3 +6 / 无 = 0
    let motivationScore: Int      // 很想做 +24 / 有点想 +12 / 未标或无感 = 0
    let readinessScore: Int       // 已有子步或已缩量 +10 / 无 = 0
    let anchorScore: Int          // 已绑生活锚点 +10 / 无 = 0
    let todayCarryoverScore: Int  // 今日未完顺延 +18（纳入今日未完时）/ 无 = 0
    let easyScore: Int            // 好上手 +8 / 无 = 0
    let reasonBadges: [String]    // 真实命中维度的简短白话理由标签

    static let zero = TomorrowRecommendScore(
        dueScore: 0,
        focusPinScore: 0,
        priorityScore: 0,
        motivationScore: 0,
        readinessScore: 0,
        anchorScore: 0,
        todayCarryoverScore: 0,
        easyScore: 0,
        reasonBadges: []
    )

    var totalScore: Int {
        dueScore + focusPinScore + priorityScore + motivationScore
            + readinessScore + anchorScore + todayCarryoverScore + easyScore
    }

    var hasRealSignal: Bool {
        totalScore > 0
    }
}

/// 双池分区切换（今日小木盘 vs 灵感温室）
enum PlanPoolTab: String, CaseIterable, Identifiable, Sendable {
    case todayDesk = "今天"
    case greenhouse = "愿望池"

    var id: String { rawValue }
}

/// 计划任务状态
enum PlanStatus: String, Codable, CaseIterable, Sendable {
    case ongoing = "进行中"
    case completed = "已完成"
    case archived = "已归档"

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        switch raw {
        case "已完成", "completed", "done":
            self = .completed
        case "已归档", "archived":
            self = .archived
        case "未开始", "进行中", "ongoing", "pending", "":
            self = .ongoing
        default:
            self = .ongoing
        }
    }
}

/// 微行动愿望模型（支持双池隔离、露珠体量、初心火种、时光胶囊回访、常温降档及多级子任务分解，向后兼容旧版 JSON）
struct PlanItem: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var name: String
    var status: PlanStatus
    var createTime: Int64
    var completeTime: Int64?
    var isPinned: Bool
    var isMainContradiction: Bool
    var parentId: String?
    var decompositionLevel: Int
    var groupColorIndex: Int
    var reminderIdentifier: String?
    var calendarEventId: String?
    var dueDateMs: Int64?
    var skipStaleHint: Bool
    var isEasyToHandle: Bool
    var sortOrder: Int?
    var notes: String?
    var categoryTag: String?
    var priorityLevel: Int
    var reminderTimeMs: Int64?

    // Build 7 向后兼容扩展字段（全部 Optional + decodeIfPresent 默认 nil）
    var deskDateKey: String? = nil
    var droppedAtMs: Int64? = nil
    var dropNote: String? = nil
    var dewdropSize: PlanDewdropSize? = nil
    var originSpark: String? = nil
    var lastTouchedAtMs: Int64? = nil
    var resurfaceAtMs: Int64? = nil
    var originalWarmName: String? = nil

    // Build 9 轻装整理福格三要素与智能排盘扩展字段（全部 Optional + decodeIfPresent 默认 nil，零隐式兜底）
    var motivationLevel: PlanMotivationLevel? = nil
    var actionAbilityTiny: Bool? = nil
    var foggReviewedAtMs: Int64? = nil
    var autoAssignedDeskDateKey: String? = nil

    // Build 13 今日小木盘落印成果与彩蛋加餐精确来源标记（全部 Optional + decodeIfPresent 默认 nil）
    var completedOnDeskDateKey: String? = nil
    var isCascadeCompleted: Bool? = nil

    var priority: PlanPriority {
        PlanPriority(rawValue: priorityLevel) ?? .none
    }

    var effectiveLastTouchedMs: Int64 {
        lastTouchedAtMs ?? createTime
    }

    /// 是否曾做过「常温降档」改小标题（原始热血标题仍保留且与当前标题不同）
    var isWarmDowngraded: Bool {
        guard let orig = originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !orig.isEmpty else { return false }
        return orig != name
    }

    /// 是否处于时光胶囊休眠期（约定了未来回访时间，尚未到点）
    var isSleepingInCapsule: Bool {
        guard let resurface = resurfaceAtMs else { return false }
        return resurface > Int64(Date().timeIntervalSince1970 * 1000)
    }

    enum CodingKeys: String, CodingKey {
        case id, name, status, createTime, completeTime, isPinned, isMainContradiction, parentId
        case decompositionLevel, groupColorIndex, reminderIdentifier, reminderId
        case calendarEventId, dueDateMs, skipStaleHint, isEasyToHandle, sortOrder
        case notes, categoryTag, priorityLevel, reminderTimeMs
        case deskDateKey, droppedAtMs, dropNote, dewdropSize
        case originSpark, lastTouchedAtMs, resurfaceAtMs, originalWarmName
        case motivationLevel, actionAbilityTiny, foggReviewedAtMs, autoAssignedDeskDateKey
        case completedOnDeskDateKey, isCascadeCompleted
    }

    init(
        id: String = UUID().uuidString,
        name: String,
        status: PlanStatus = .ongoing,
        createTime: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        completeTime: Int64? = nil,
        isPinned: Bool = false,
        isMainContradiction: Bool = false,
        parentId: String? = nil,
        decompositionLevel: Int = 0,
        groupColorIndex: Int = -1,
        reminderIdentifier: String? = nil,
        calendarEventId: String? = nil,
        dueDateMs: Int64? = nil,
        skipStaleHint: Bool = false,
        isEasyToHandle: Bool = false,
        sortOrder: Int? = nil,
        notes: String? = nil,
        categoryTag: String? = nil,
        priorityLevel: Int = 0,
        reminderTimeMs: Int64? = nil,
        deskDateKey: String? = nil,
        droppedAtMs: Int64? = nil,
        dropNote: String? = nil,
        dewdropSize: PlanDewdropSize? = nil,
        originSpark: String? = nil,
        lastTouchedAtMs: Int64? = nil,
        resurfaceAtMs: Int64? = nil,
        originalWarmName: String? = nil,
        motivationLevel: PlanMotivationLevel? = nil,
        actionAbilityTiny: Bool? = nil,
        foggReviewedAtMs: Int64? = nil,
        autoAssignedDeskDateKey: String? = nil,
        completedOnDeskDateKey: String? = nil,
        isCascadeCompleted: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.status = status
        self.createTime = createTime
        self.completeTime = completeTime
        self.isPinned = isPinned
        self.isMainContradiction = isMainContradiction
        self.parentId = parentId
        self.decompositionLevel = decompositionLevel
        self.groupColorIndex = groupColorIndex
        self.reminderIdentifier = reminderIdentifier
        self.calendarEventId = calendarEventId
        self.dueDateMs = dueDateMs
        self.skipStaleHint = skipStaleHint
        self.isEasyToHandle = isEasyToHandle
        self.sortOrder = sortOrder
        self.notes = notes
        self.categoryTag = categoryTag
        self.priorityLevel = priorityLevel
        self.reminderTimeMs = reminderTimeMs
        self.deskDateKey = deskDateKey
        self.droppedAtMs = droppedAtMs
        self.dropNote = dropNote
        self.dewdropSize = dewdropSize
        self.originSpark = originSpark
        self.lastTouchedAtMs = lastTouchedAtMs
        self.resurfaceAtMs = resurfaceAtMs
        self.originalWarmName = originalWarmName
        self.motivationLevel = motivationLevel
        self.actionAbilityTiny = actionAbilityTiny
        self.foggReviewedAtMs = foggReviewedAtMs
        self.autoAssignedDeskDateKey = autoAssignedDeskDateKey
        self.completedOnDeskDateKey = completedOnDeskDateKey
        self.isCascadeCompleted = isCascadeCompleted
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        status = (try? c.decode(PlanStatus.self, forKey: .status)) ?? .ongoing
        createTime = (try? c.decode(Int64.self, forKey: .createTime)) ?? Int64(Date().timeIntervalSince1970 * 1000)
        completeTime = try c.decodeIfPresent(Int64.self, forKey: .completeTime)
        isPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        isMainContradiction = try c.decodeIfPresent(Bool.self, forKey: .isMainContradiction) ?? false
        parentId = try c.decodeIfPresent(String.self, forKey: .parentId)
        decompositionLevel = try c.decodeIfPresent(Int.self, forKey: .decompositionLevel) ?? 0
        groupColorIndex = try c.decodeIfPresent(Int.self, forKey: .groupColorIndex) ?? -1
        let nativeRem = try c.decodeIfPresent(String.self, forKey: .reminderIdentifier)
        let flutterRem = try c.decodeIfPresent(String.self, forKey: .reminderId)
        reminderIdentifier = nativeRem ?? flutterRem
        calendarEventId = try c.decodeIfPresent(String.self, forKey: .calendarEventId)
        dueDateMs = try c.decodeIfPresent(Int64.self, forKey: .dueDateMs)
        skipStaleHint = try c.decodeIfPresent(Bool.self, forKey: .skipStaleHint) ?? false
        isEasyToHandle = try c.decodeIfPresent(Bool.self, forKey: .isEasyToHandle) ?? false
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        categoryTag = try c.decodeIfPresent(String.self, forKey: .categoryTag)
        priorityLevel = try c.decodeIfPresent(Int.self, forKey: .priorityLevel) ?? 0
        reminderTimeMs = try c.decodeIfPresent(Int64.self, forKey: .reminderTimeMs)
        deskDateKey = try c.decodeIfPresent(String.self, forKey: .deskDateKey)
        droppedAtMs = try c.decodeIfPresent(Int64.self, forKey: .droppedAtMs)
        dropNote = try c.decodeIfPresent(String.self, forKey: .dropNote)
        dewdropSize = try c.decodeIfPresent(PlanDewdropSize.self, forKey: .dewdropSize)
        originSpark = try c.decodeIfPresent(String.self, forKey: .originSpark)
        lastTouchedAtMs = try c.decodeIfPresent(Int64.self, forKey: .lastTouchedAtMs)
        resurfaceAtMs = try c.decodeIfPresent(Int64.self, forKey: .resurfaceAtMs)
        originalWarmName = try c.decodeIfPresent(String.self, forKey: .originalWarmName)
        motivationLevel = try c.decodeIfPresent(PlanMotivationLevel.self, forKey: .motivationLevel)
        actionAbilityTiny = try c.decodeIfPresent(Bool.self, forKey: .actionAbilityTiny)
        foggReviewedAtMs = try c.decodeIfPresent(Int64.self, forKey: .foggReviewedAtMs)
        autoAssignedDeskDateKey = try c.decodeIfPresent(String.self, forKey: .autoAssignedDeskDateKey)
        completedOnDeskDateKey = try c.decodeIfPresent(String.self, forKey: .completedOnDeskDateKey)
        isCascadeCompleted = try c.decodeIfPresent(Bool.self, forKey: .isCascadeCompleted)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(status, forKey: .status)
        try c.encode(createTime, forKey: .createTime)
        try c.encodeIfPresent(completeTime, forKey: .completeTime)
        try c.encode(isPinned, forKey: .isPinned)
        try c.encode(isMainContradiction, forKey: .isMainContradiction)
        try c.encodeIfPresent(parentId, forKey: .parentId)
        try c.encode(decompositionLevel, forKey: .decompositionLevel)
        try c.encode(groupColorIndex, forKey: .groupColorIndex)
        try c.encodeIfPresent(reminderIdentifier, forKey: .reminderIdentifier)
        try c.encodeIfPresent(calendarEventId, forKey: .calendarEventId)
        try c.encodeIfPresent(dueDateMs, forKey: .dueDateMs)
        try c.encode(skipStaleHint, forKey: .skipStaleHint)
        try c.encode(isEasyToHandle, forKey: .isEasyToHandle)
        try c.encodeIfPresent(sortOrder, forKey: .sortOrder)
        try c.encodeIfPresent(notes, forKey: .notes)
        try c.encodeIfPresent(categoryTag, forKey: .categoryTag)
        try c.encode(priorityLevel, forKey: .priorityLevel)
        try c.encodeIfPresent(reminderTimeMs, forKey: .reminderTimeMs)
        try c.encodeIfPresent(deskDateKey, forKey: .deskDateKey)
        try c.encodeIfPresent(droppedAtMs, forKey: .droppedAtMs)
        try c.encodeIfPresent(dropNote, forKey: .dropNote)
        try c.encodeIfPresent(dewdropSize, forKey: .dewdropSize)
        try c.encodeIfPresent(originSpark, forKey: .originSpark)
        try c.encodeIfPresent(lastTouchedAtMs, forKey: .lastTouchedAtMs)
        try c.encodeIfPresent(resurfaceAtMs, forKey: .resurfaceAtMs)
        try c.encodeIfPresent(originalWarmName, forKey: .originalWarmName)
        try c.encodeIfPresent(motivationLevel, forKey: .motivationLevel)
        try c.encodeIfPresent(actionAbilityTiny, forKey: .actionAbilityTiny)
        try c.encodeIfPresent(foggReviewedAtMs, forKey: .foggReviewedAtMs)
        try c.encodeIfPresent(autoAssignedDeskDateKey, forKey: .autoAssignedDeskDateKey)
        try c.encodeIfPresent(completedOnDeskDateKey, forKey: .completedOnDeskDateKey)
        try c.encodeIfPresent(isCascadeCompleted, forKey: .isCascadeCompleted)
    }
}

/// 今日小木盘 / 明日盘 / 低电量护盾 / 桌面小组件四端统一的前台展示投影（零存储迁移）
enum TodayDeskSlotKind: Equatable, Sendable {
    /// 单步小愿望（无子步且已确认够小）
    case singleTiny
    /// 大愿望进行中：前台只推当前第 1 个未完成叶子/子步
    case activeSubStep(parentName: String, completedSubCount: Int, totalSubCount: Int)
    /// 大愿望的已有子步已全部完成，等你亲手勾选收官（或再补新子步）
    case readyToCloseParent(completedSubCount: Int)
}

struct TodayDeskSlotPresentation: Identifiable, Equatable, Sendable {
    let rootPlan: PlanItem
    let actionPlan: PlanItem
    let kind: TodayDeskSlotKind

    var id: String { rootPlan.id }
    var displayTitle: String { actionPlan.name }

    var sourceLabel: String? {
        switch kind {
        case .singleTiny:
            return nil
        case .activeSubStep(let parentName, let done, let total):
            let currentStep = min(done + 1, max(1, total))
            return "来自 · \(parentName) (\(currentStep)/\(total))"
        case .readyToCloseParent(let done):
            return "子步已全完 (\(done)/\(done)) · 可亲手收官"
        }
    }
}
