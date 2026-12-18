import Foundation

/// 习惯与日常锚点在当前时刻的匹配层级（与 SmartNow 时段判定同源，零隐式兜底）
enum HabitAnchorMatchTier: Int, Equatable, Sendable {
    case upcomingTimed = 0
    case currentWindow = 1
    case anytime = 2
    case otherWindow = 3
}

/// 习惯页「此刻顺手」的单个锚点场景分组
struct HabitAnchorSceneGroup: Identifiable, Equatable, Sendable {
    let anchor: AnchorItem
    let pendingHabits: [HabitItem]
    let completedHabits: [HabitItem]
    let tier: HabitAnchorMatchTier
    let minutesDistance: Int?
    let isNextUpcoming: Bool

    var id: String { anchor.id }
    var hasPending: Bool { !pendingHabits.isEmpty }
    var totalTodayCount: Int { pendingHabits.count + completedHabits.count }
}

/// 习惯页低电量单步焦点（严格源自真实待做习惯与已绑锚点，绝不造假）
struct HabitLowEnergyFocus: Equatable, Sendable {
    let habit: HabitItem
    let anchor: AnchorItem?
}

/// 习惯页「此刻顺手 | 习惯库」单次只读聚合快照
struct HabitMomentSnapshot: Equatable, Sendable {
    let currentWindow: AnchorRoughWindow
    let featuredGroups: [HabitAnchorSceneGroup]
    let overflowCurrentGroups: [HabitAnchorSceneGroup]
    let otherWindowGroups: [HabitAnchorSceneGroup]
    let todayCompletedHabits: [HabitItem]
    let todayRestingOrSatisfiedHabits: [HabitItem]
    let unboundPendingHabits: [HabitItem]
    let coldStartPreviewHabits: [HabitItem]
    let hasAnyAnchorWithActiveHabits: Bool
    let lowEnergyFocus: HabitLowEnergyFocus?

    var totalFeaturedPendingCount: Int {
        featuredGroups.reduce(0) { $0 + $1.pendingHabits.count }
    }

    var collapsedOtherGroups: [HabitAnchorSceneGroup] {
        overflowCurrentGroups + otherWindowGroups
    }

    var totalDoneOrSettledCount: Int {
        todayCompletedHabits.count + todayRestingOrSatisfiedHabits.count
    }

    var allDoneOrSettledHabits: [HabitItem] {
        todayCompletedHabits + todayRestingOrSatisfiedHabits
    }
}

/// 习惯库「按锚点」视角的真实分组结构
struct HabitLibraryAnchorBucket: Identifiable, Equatable, Sendable {
    let anchor: AnchorItem
    let habits: [HabitItem]

    var id: String { anchor.id }
}

extension AppState {
    /// 构建「habitId -> 已绑锚点列表」局部索引，避免列表渲染 O(N²) 遍历
    func habitBoundAnchorsIndex() -> [String: [AnchorItem]] {
        var map: [String: [AnchorItem]] = [:]
        for anchor in anchors {
            for habitId in anchor.habitIds {
                map[habitId, default: []].append(anchor)
            }
        }
        return map
    }

    /// 统计当前活跃习惯中，至少绑定了 1 个日常锚点的真实数量
    func boundActiveHabitsCount() -> Int {
        let index = habitBoundAnchorsIndex()
        return activeHabits.reduce(0) { count, habit in
            count + ((index[habit.id]?.isEmpty == false) ? 1 : 0)
        }
    }

    /// 聚合生成习惯页「此刻顺手」与低电量单步焦点快照（零兜底、不篡改任何已有习惯数据）
    func habitMomentSnapshot(
        at now: Date = Date(),
        calendar: Calendar = .current,
        featuredLimit: Int = 3
    ) -> HabitMomentSnapshot {
        let currentWindow = AnchorRoughWindow.current(for: now, calendar: calendar)
        let upcomingTimedId = AnchorItem.resolveUpcomingTimedAnchorId(from: anchors, at: now, calendar: calendar)
        let boundIndex = habitBoundAnchorsIndex()

        var pendingHabits: [HabitItem] = []
        var completedTodayHabits: [HabitItem] = []
        var restingOrSatisfiedHabits: [HabitItem] = []
        var dailyStateById: [String: HabitDailyState] = [:]
        dailyStateById.reserveCapacity(activeHabits.count)

        for habit in activeHabits {
            let state = habit.dailyState(on: now, calendar: calendar)
            dailyStateById[habit.id] = state
            switch state {
            case .availableToday:
                pendingHabits.append(habit)
            case .checkedToday:
                completedTodayHabits.append(habit)
            case .restingToday, .cycleSatisfied:
                restingOrSatisfiedHabits.append(habit)
            case .offSchedule, .dormant:
                break
            }
        }

        let habitRankById: [String: Int] = Dictionary(
            uniqueKeysWithValues: activeHabits.enumerated().map { ($1.id, $0) }
        )
        let habitById: [String: HabitItem] = Dictionary(
            uniqueKeysWithValues: activeHabits.map { ($0.id, $0) }
        )

        var rawCandidateGroups: [HabitAnchorSceneGroup] = []
        var hasAnyAnchorWithActiveHabits = false

        for anchor in anchors where anchor.matchesCycle(on: now, calendar: calendar) {
            var seenInAnchor = Set<String>()
            var groupPending: [HabitItem] = []
            var groupDone: [HabitItem] = []

            for hid in anchor.habitIds where seenInAnchor.insert(hid).inserted {
                guard let habit = habitById[hid], let st = dailyStateById[hid] else { continue }
                switch st {
                case .availableToday:
                    groupPending.append(habit)
                case .checkedToday, .restingToday, .cycleSatisfied:
                    groupDone.append(habit)
                case .offSchedule, .dormant:
                    break
                }
            }

            if groupPending.isEmpty && groupDone.isEmpty {
                continue
            }
            hasAnyAnchorWithActiveHabits = true

            groupPending.sort { (habitRankById[$0.id] ?? Int.max) < (habitRankById[$1.id] ?? Int.max) }
            groupDone.sort { (habitRankById[$0.id] ?? Int.max) < (habitRankById[$1.id] ?? Int.max) }

            let dist = anchor.minutesDistanceToTrigger(from: now, calendar: calendar)
            let tier: HabitAnchorMatchTier
            if let dist, dist <= 90 {
                tier = .upcomingTimed
            } else if anchor.inferredRoughWindow == currentWindow {
                tier = .currentWindow
            } else if anchor.inferredRoughWindow == nil {
                tier = .anytime
            } else {
                tier = .otherWindow
            }

            rawCandidateGroups.append(
                HabitAnchorSceneGroup(
                    anchor: anchor,
                    pendingHabits: groupPending,
                    completedHabits: groupDone,
                    tier: tier,
                    minutesDistance: dist,
                    isNextUpcoming: anchor.id == upcomingTimedId
                )
            )
        }

        let currentPendingCandidates = rawCandidateGroups
            .filter { $0.hasPending && $0.tier != .otherWindow }
            .sorted { lhs, rhs in
                if lhs.tier.rawValue != rhs.tier.rawValue {
                    return lhs.tier.rawValue < rhs.tier.rawValue
                }
                if lhs.isNextUpcoming != rhs.isNextUpcoming {
                    return lhs.isNextUpcoming
                }
                let lDist = lhs.minutesDistance ?? Int.max
                let rDist = rhs.minutesDistance ?? Int.max
                if lDist != rDist {
                    return lDist < rDist
                }
                if lhs.anchor.createTime != rhs.anchor.createTime {
                    return lhs.anchor.createTime < rhs.anchor.createTime
                }
                return lhs.anchor.id < rhs.anchor.id
            }

        // 首屏至多展示 3 组贴近此刻的锚点场景，且同一习惯跨多锚点时仅在最优先场景中出现一次
        var featuredGroups: [HabitAnchorSceneGroup] = []
        var overflowCurrentGroups: [HabitAnchorSceneGroup] = []
        var claimedHabitIds = Set<String>()

        for group in currentPendingCandidates {
            if featuredGroups.count < max(1, featuredLimit) {
                let dedupedPending = group.pendingHabits.filter { !claimedHabitIds.contains($0.id) }
                guard !dedupedPending.isEmpty else { continue }
                for h in dedupedPending {
                    claimedHabitIds.insert(h.id)
                }
                featuredGroups.append(
                    HabitAnchorSceneGroup(
                        anchor: group.anchor,
                        pendingHabits: dedupedPending,
                        completedHabits: group.completedHabits,
                        tier: group.tier,
                        minutesDistance: group.minutesDistance,
                        isNextUpcoming: group.isNextUpcoming
                    )
                )
            } else {
                overflowCurrentGroups.append(group)
            }
        }

        let otherWindowGroups = rawCandidateGroups
            .filter { $0.hasPending && $0.tier == .otherWindow }

        let unboundPendingHabits = pendingHabits.filter { habit in
            (boundIndex[habit.id]?.isEmpty ?? true)
        }

        let coldStartPreviewHabits: [HabitItem]
        if !hasAnyAnchorWithActiveHabits {
            let sortedPreview = pendingHabits.sorted { lhs, rhs in
                if lhs.isCoreHabit != rhs.isCoreHabit { return lhs.isCoreHabit }
                let lHasStarter = lhs.trimmedStarterStep != nil
                let rHasStarter = rhs.trimmedStarterStep != nil
                if lHasStarter != rHasStarter { return lHasStarter }
                return (habitRankById[lhs.id] ?? Int.max) < (habitRankById[rhs.id] ?? Int.max)
            }
            coldStartPreviewHabits = Array(sortedPreview.prefix(3))
        } else {
            coldStartPreviewHabits = []
        }

        // 低电量模式唯一单步焦点：此刻锚点待做核心 -> 此刻锚点待做首项 -> 其他时段锚点首项 -> 今日待做核心/首项
        let lowEnergyFocus: HabitLowEnergyFocus? = {
            if let primaryGroup = featuredGroups.first {
                if let core = primaryGroup.pendingHabits.first(where: \.isCoreHabit) {
                    return HabitLowEnergyFocus(habit: core, anchor: primaryGroup.anchor)
                }
                if let first = primaryGroup.pendingHabits.first {
                    return HabitLowEnergyFocus(habit: first, anchor: primaryGroup.anchor)
                }
            }
            if let otherGroup = otherWindowGroups.first, let first = otherGroup.pendingHabits.first {
                return HabitLowEnergyFocus(habit: first, anchor: otherGroup.anchor)
            }
            if let fallbackHabit = pendingHabits.first(where: \.isCoreHabit) ?? pendingHabits.first {
                return HabitLowEnergyFocus(habit: fallbackHabit, anchor: boundIndex[fallbackHabit.id]?.first)
            }
            return nil
        }()

        return HabitMomentSnapshot(
            currentWindow: currentWindow,
            featuredGroups: featuredGroups,
            overflowCurrentGroups: overflowCurrentGroups,
            otherWindowGroups: otherWindowGroups,
            todayCompletedHabits: completedTodayHabits,
            todayRestingOrSatisfiedHabits: restingOrSatisfiedHabits,
            unboundPendingHabits: unboundPendingHabits,
            coldStartPreviewHabits: coldStartPreviewHabits,
            hasAnyAnchorWithActiveHabits: hasAnyAnchorWithActiveHabits,
            lowEnergyFocus: lowEnergyFocus
        )
    }

    /// 习惯库「按锚点」视角下的真实锚点分组（保留输入数组既有排序，零兜底）
    func habitLibraryAnchorBuckets(from habitsList: [HabitItem]) -> (buckets: [HabitLibraryAnchorBucket], unbound: [HabitItem]) {
        let habitById = Dictionary(uniqueKeysWithValues: habitsList.map { ($0.id, $0) })
        let rankById = Dictionary(uniqueKeysWithValues: habitsList.enumerated().map { ($1.id, $0) })

        var boundHabitIds = Set<String>()
        var buckets: [HabitLibraryAnchorBucket] = []

        for anchor in anchors {
            var seen = Set<String>()
            var matched: [HabitItem] = []
            for hid in anchor.habitIds where seen.insert(hid).inserted {
                if let habit = habitById[hid] {
                    matched.append(habit)
                    boundHabitIds.insert(hid)
                }
            }
            guard !matched.isEmpty else { continue }
            matched.sort { (rankById[$0.id] ?? Int.max) < (rankById[$1.id] ?? Int.max) }
            buckets.append(HabitLibraryAnchorBucket(anchor: anchor, habits: matched))
        }

        let unbound = habitsList.filter { !boundHabitIds.contains($0.id) }
        return (buckets, unbound)
    }
}
