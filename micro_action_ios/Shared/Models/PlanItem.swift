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

/// 微行动愿望模型（支持主要矛盾优先标记、多级子任务分解、排期/备注/清单标签/优先级/本地定时提醒，向后兼容旧版 JSON）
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

    var priority: PlanPriority {
        PlanPriority(rawValue: priorityLevel) ?? .none
    }

    enum CodingKeys: String, CodingKey {
        case id, name, status, createTime, completeTime, isPinned, isMainContradiction, parentId
        case decompositionLevel, groupColorIndex, reminderIdentifier, reminderId
        case calendarEventId, dueDateMs, skipStaleHint, isEasyToHandle, sortOrder
        case notes, categoryTag, priorityLevel, reminderTimeMs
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
        reminderTimeMs: Int64? = nil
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
    }
}
