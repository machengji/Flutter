import Foundation
import WidgetKit

/// 桌面小组件展示用的精简待办愿望项
struct WidgetPlanSummary: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let title: String
    let pendingSubCount: Int
}

/// 桌面小组件展示用的精简每日微习惯项
struct WidgetHabitSummary: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let title: String
    let todayCount: Int
    let isCore: Bool
}

/// 桌面/锁屏免打扰静默露出的当下时段福格锚点配方
struct WidgetAnchorCueSummary: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let anchorName: String
    let cueText: String
    let firstStepText: String
    let physicalCue: String?
    let roughWindowRaw: String?
    let triggerTime: String?
    var hasExplicitCue: Bool? = nil

    var displayLeadText: String {
        let trimmedCue = cueText.trimmingCharacters(in: .whitespacesAndNewlines)
        if hasExplicitCue == true, !trimmedCue.isEmpty {
            return trimmedCue
        }
        return anchorName
    }
}

/// 主 App 与桌面/锁屏微步小组件共享的数据快照
struct ShineWidgetSnapshot: Codable, Equatable, Sendable {
    var todayShineCount: Int
    var totalShineCount: Int
    var themeId: String
    var latestActionTitle: String
    var seedColorSeeds: [Int]
    var updatedAtMs: Int64
    var pendingPlans: [WidgetPlanSummary]
    var pendingHabits: [WidgetHabitSummary]
    var totalPendingPlans: Int
    var todayHabitsDone: Int
    var totalHabitsCount: Int
    var treeSpeciesIndex: Int
    var activeAnchorCue: WidgetAnchorCueSummary?
    var allAnchorCues: [WidgetAnchorCueSummary]

    init(
        todayShineCount: Int,
        totalShineCount: Int,
        themeId: String,
        latestActionTitle: String,
        seedColorSeeds: [Int],
        updatedAtMs: Int64,
        pendingPlans: [WidgetPlanSummary] = [],
        pendingHabits: [WidgetHabitSummary] = [],
        totalPendingPlans: Int = 0,
        todayHabitsDone: Int = 0,
        totalHabitsCount: Int = 0,
        treeSpeciesIndex: Int = 0,
        activeAnchorCue: WidgetAnchorCueSummary? = nil,
        allAnchorCues: [WidgetAnchorCueSummary] = []
    ) {
        self.todayShineCount = todayShineCount
        self.totalShineCount = totalShineCount
        self.themeId = themeId
        self.latestActionTitle = latestActionTitle
        self.seedColorSeeds = seedColorSeeds
        self.updatedAtMs = updatedAtMs
        self.pendingPlans = pendingPlans
        self.pendingHabits = pendingHabits
        self.totalPendingPlans = totalPendingPlans
        self.todayHabitsDone = todayHabitsDone
        self.totalHabitsCount = totalHabitsCount
        self.treeSpeciesIndex = treeSpeciesIndex
        self.activeAnchorCue = activeAnchorCue
        self.allAnchorCues = allAnchorCues
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        todayShineCount = try c.decodeIfPresent(Int.self, forKey: .todayShineCount) ?? 0
        totalShineCount = try c.decodeIfPresent(Int.self, forKey: .totalShineCount) ?? 0
        themeId = try c.decodeIfPresent(String.self, forKey: .themeId) ?? CelebrationThemeSkin.emerald.rawValue
        latestActionTitle = try c.decodeIfPresent(String.self, forKey: .latestActionTitle) ?? "走完一小步，种下今日新叶"
        seedColorSeeds = try c.decodeIfPresent([Int].self, forKey: .seedColorSeeds) ?? []
        updatedAtMs = try c.decodeIfPresent(Int64.self, forKey: .updatedAtMs) ?? 0
        pendingPlans = try c.decodeIfPresent([WidgetPlanSummary].self, forKey: .pendingPlans) ?? []
        pendingHabits = try c.decodeIfPresent([WidgetHabitSummary].self, forKey: .pendingHabits) ?? []
        totalPendingPlans = try c.decodeIfPresent(Int.self, forKey: .totalPendingPlans) ?? pendingPlans.count
        todayHabitsDone = try c.decodeIfPresent(Int.self, forKey: .todayHabitsDone) ?? 0
        totalHabitsCount = try c.decodeIfPresent(Int.self, forKey: .totalHabitsCount) ?? pendingHabits.count
        treeSpeciesIndex = try c.decodeIfPresent(Int.self, forKey: .treeSpeciesIndex) ?? 0
        activeAnchorCue = try c.decodeIfPresent(WidgetAnchorCueSummary.self, forKey: .activeAnchorCue)
        allAnchorCues = try c.decodeIfPresent([WidgetAnchorCueSummary].self, forKey: .allAnchorCues) ?? []
    }

    static let empty = ShineWidgetSnapshot(
        todayShineCount: 0,
        totalShineCount: 0,
        themeId: CelebrationThemeSkin.emerald.rawValue,
        latestActionTitle: "走完一小步，种下今日新叶",
        seedColorSeeds: [],
        updatedAtMs: 0,
        pendingPlans: [],
        pendingHabits: [],
        totalPendingPlans: 0,
        todayHabitsDone: 0,
        totalHabitsCount: 0,
        treeSpeciesIndex: 0
    )
}

/// App Group 跨进程共享存储（原子 JSON 文件主通道 + UserDefaults 双写，消除 cfprefsd 延迟）
enum SharedWidgetStore {
    static let appGroupId = "group.com.microaction.assistant"
    static var urlScheme: String { appGroupId.hasSuffix(".preview") ? "microaction-preview" : "microaction" }
    private static let snapshotKey = "shine_widget_snapshot_v1"
    private static let fileName = "widget_snapshot_v1.json"

    static var isAppGroupAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupId) != nil
    }

    private static var sharedFileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupId)?
            .appendingPathComponent(fileName)
    }

    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupId) ?? .standard
    }

    static func save(_ snapshot: ShineWidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        if let fileURL = sharedFileURL {
            try? data.write(to: fileURL, options: [.atomic])
        }
        let defaults = sharedDefaults
        defaults.set(data, forKey: snapshotKey)
        defaults.synchronize()
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func load() -> ShineWidgetSnapshot {
        if let fileURL = sharedFileURL,
           let fileData = try? Data(contentsOf: fileURL),
           let snapshot = try? JSONDecoder().decode(ShineWidgetSnapshot.self, from: fileData) {
            return snapshot
        }
        guard let data = sharedDefaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(ShineWidgetSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }
}
