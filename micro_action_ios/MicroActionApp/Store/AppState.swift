import Foundation
import SwiftUI

/// 应用全局核心状态引擎（管理愿望/多级子任务前置、习惯、时间锚点、发光庆祝体系、AI 拆解与夸夸、苹果生态与 Widget 同步）
@MainActor
final class AppState: ObservableObject {
    @Published var plans: [PlanItem] = []
    @Published var habits: [HabitItem] = []
    @Published var anchors: [AnchorItem] = []
    @Published var shineRecords: [ShineRecord] = []
    @Published var customAffirmations: [String] = []

    @Published var rainbowRatio: Int = 60
    @Published var fortuneRatio: Int = UserDefaults.standard.object(forKey: "celebration_fortune_ratio_v1") as? Int ?? 20
    @Published var aiRatio: Int = 0
    @Published var soundEnabled: Bool = true
    @Published var aiPersona: AiCelebrationPersona = .sweetBestie
    @Published var themeSkin: CelebrationThemeSkin = .emerald
    @Published var soundPack: CelebrationSoundPack = .crystalBell
    @Published var autoCalendarFootprint: Bool = true
    @Published var twoWayRemindersSync: Bool = false
    @Published var isCelebrationRandomStyle: Bool = UserDefaults.standard.object(forKey: "celebration_random_style") as? Bool ?? true
    @Published var fixedCelebrationStyleIndex: Int = UserDefaults.standard.integer(forKey: "celebration_fixed_style_idx")

    /// 内置 6 个自然不尴尬的福格微庆祝动作（纯文字极简呈现）
    static let defaultCelebrationRituals: [String] = [
        "轻轻握拳，心里说声「漂亮！」",
        "嘴角微微上扬 2 秒，感受此刻发光",
        "轻轻拍一下自己肩膀：干得真棒",
        "深吸一口气，在心里放一朵小烟花",
        "暗暗给自己竖个大拇指：又赢一局",
        "心里默念「Yes！我正在变好」"
    ]

    @Published var enabledCelebrationRituals: [String] = (UserDefaults.standard.stringArray(forKey: "celebration_enabled_rituals") ?? AppState.defaultCelebrationRituals)
    @Published var customCelebrationRituals: [String] = (UserDefaults.standard.stringArray(forKey: "celebration_custom_rituals") ?? [])
    @Published var isCelebrationRitualRandom: Bool = UserDefaults.standard.object(forKey: "celebration_ritual_random") as? Bool ?? true
    @Published var fixedCelebrationRitual: String = UserDefaults.standard.string(forKey: "celebration_fixed_ritual") ?? AppState.defaultCelebrationRituals[0]
    @Published var showAiConfigPrompt: Bool = false

    var isAiApiConfigured: Bool {
        deepSeek.isApiConfigured
    }

    @discardableResult
    func requireAiApiConfigured() -> Bool {
        if isAiApiConfigured { return true }
        showAiConfigPrompt = true
        return false
    }

    /// 缓存排序后的列表与父子树索引（O(1) 读取，彻底消除滚动时的 O(N^2) 重复计算）
    @Published private(set) var ongoingPlans: [PlanItem] = []
    @Published private(set) var mainContradictionPlans: [PlanItem] = []
    @Published private(set) var normalOngoingPlans: [PlanItem] = []
    @Published private(set) var completedPlans: [PlanItem] = []
    @Published private(set) var archivedPlans: [PlanItem] = []
    @Published private(set) var activeHabits: [HabitItem] = []
    @Published private(set) var coreHabits: [HabitItem] = []
    @Published private(set) var normalActiveHabits: [HabitItem] = []
    @Published private(set) var stoppedHabits: [HabitItem] = []

    /// 顶层全局庆祝海报载荷（挂载于 App 根视图最顶层，彻底解决被锚点弹窗遮挡问题）
    @Published var activeCelebration: CelebrationPayload? = nil
    /// 控制弹出 Pro 会员付费墙及当前触发上下文
    @Published var showProPaywall: Bool = false
    @Published var proPaywallContext: ProPaywallContext = .general

    func presentProPaywall(context: ProPaywallContext = .general) {
        proPaywallContext = context
        showProPaywall = true
    }
    /// 点击时间锚点系统通知后待直接打开的锚点 ID
    @Published var pendingOpenedAnchorId: String? = nil
    /// 从成长洞察页跳转定位并展开指定愿望或习惯的 ID
    @Published var pendingLocatePlanId: String? = nil
    @Published var pendingLocateHabitId: String? = nil

    /// 成长洞察 AI 分析状态与持久化缓存（切换 Tab 或重启 App 不丢失）
    @Published var cachedAnalyticsReport: AiAnalyticsReport? = nil
    @Published var cachedAnalyticsTimestamp: Int64? = nil
    @Published var isAnalyzingOverview: Bool = false
    @Published var analyticsErrorMessage: String? = nil
    /// 庆祝语料来源模式（默认优先在线多源接口，可切换为仅本地离线库）
    @Published var quoteSourceMode: QuoteSourceMode = .onlineFirst
    /// 庆祝海报布局样式（森系花信版 / 春风花瓣版 / 火漆盖章版，默认火漆盖章版）
    @Published var celebrationLayoutStyle: CelebrationLayoutStyle = .waxStamp

    private let store: LocalStoreService
    private let quoteService = QuoteNetworkService()
    private let deepSeek = DeepSeekService()
    private var celebrationSeq: Int = 0
    private var anchorNotifObserver: NSObjectProtocol?

    /// 等待庆祝页印章确认后才真正落库的待完成动作（点 × 取消则彻底放弃，不完成任务）
    private enum PendingCelebrationCommit {
        case plan(id: String, isPro: Bool, quote: String)
        case habit(id: String, isPro: Bool, quote: String)
        case anchorAll(anchorId: String, planIds: [String], habitIds: [String], isPro: Bool, quote: String)
    }
    private var pendingCelebrationCommit: PendingCelebrationCommit? = nil

    var hasPendingCelebrationCommit: Bool {
        pendingCelebrationCommit != nil
    }
    private var planByIdCache: [String: PlanItem] = [:]
    private var directSubsCache: [String: [PlanItem]] = [:]
    private var subProgressCache: [String: (completed: Int, total: Int)] = [:]
    private static let analyticsCacheKey = "micro_action_cached_ai_report_v1"
    private static let analyticsTimeKey = "micro_action_cached_ai_report_ts_v1"
    private static let quoteSourceModeKey = "micro_quote_source_mode_v1"
    private static let celebrationLayoutKey = "micro_celebration_layout_style_v1"

    init(store: LocalStoreService = LocalStoreService(), preloadNetwork: Bool = true) {
        self.store = store
        if let rawMode = UserDefaults.standard.string(forKey: Self.quoteSourceModeKey),
           let savedMode = QuoteSourceMode(rawValue: rawMode) {
            self.quoteSourceMode = savedMode
        }
        if let rawLayout = UserDefaults.standard.string(forKey: Self.celebrationLayoutKey) {
            self.celebrationLayoutStyle = CelebrationLayoutStyle(fromRawCompat: rawLayout)
        }
        loadFromDisk()
        loadCachedAnalytics()
        sanitizeLegacyCelebrationRituals()
        syncWidgetSnapshot()
        if preloadNetwork {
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
        customAffirmations = data.customAffirmations
        aiRatio = 0
        let storedFortune = UserDefaults.standard.object(forKey: "celebration_fortune_ratio_v1") as? Int
        let loadedFortune = max(0, min(100, storedFortune ?? 20))
        let rawRainbow = (data.aiRatio > 0 && data.rainbowRatio == 0) ? 60 : max(0, min(100, data.rainbowRatio))
        fortuneRatio = loadedFortune
        // 若此前未单独设置过幸运签且旧彩虹屁为默认 80，则自然拆为 60 彩虹屁 + 20 宜忌签 + 20 冷笑话
        if storedFortune == nil && rawRainbow == 80 {
            rainbowRatio = 60
        } else {
            rainbowRatio = min(rawRainbow, 100 - loadedFortune)
        }
        soundEnabled = data.soundEnabled
        aiPersona = data.aiPersona
        themeSkin = data.themeSkin
        soundPack = data.soundPack
        autoCalendarFootprint = data.autoCalendarFootprint
        twoWayRemindersSync = data.twoWayRemindersSync
        ensureBuiltinCoreHabits()
        rebuildCaches()
        syncWidgetSnapshot()
    }

    /// 确保软件双基石常驻核心习惯永久存在、激活并置顶
    private func ensureBuiltinCoreHabits() {
        let builtins: [(id: String, name: String, legacyName: String, starter: String)] = [
            (
                HabitItem.builtinCelebrateId,
                "为自己庆祝一次",
                "每天为自己庆祝一次",
                "做完任何一件小事，立刻微笑或心里说声「漂亮！」"
            ),
            (
                HabitItem.builtinSimplifyId,
                "给太难的事降降难度",
                "每天给太难的事降降难度",
                "挑 1 个卡住没动的愿望或习惯，缩小到能轻松动手的一小步"
            )
        ]

        for item in builtins.reversed() {
            if let idx = habits.firstIndex(where: { $0.id == item.id }) {
                habits[idx].status = .active
                habits[idx].isCoreHabit = true
                habits[idx].isPinned = true
                if habits[idx].name == item.legacyName {
                    habits[idx].name = item.name
                }
            } else {
                let habit = HabitItem(
                    id: item.id,
                    name: item.name,
                    status: .active,
                    isPinned: true,
                    isCoreHabit: true,
                    starterStep: item.starter
                )
                habits.insert(habit, at: 0)
            }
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
            hapticProfileRaw: SensoryFeedbackService.shared.currentProfile.rawValue
        )
    }

    private func persist() {
        rebuildCaches()
        store.save(makeBackupSnapshot())
        syncWidgetSnapshot()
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
        customAffirmations = imported.customAffirmations
        aiRatio = 0

        let importedFortune = max(0, min(100, imported.fortuneRatio ?? 20))
        fortuneRatio = importedFortune
        UserDefaults.standard.set(importedFortune, forKey: "celebration_fortune_ratio_v1")

        let rawRainbow = (imported.aiRatio > 0 && imported.rainbowRatio == 0) ? 60 : max(0, min(100, imported.rainbowRatio))
        if imported.fortuneRatio == nil && rawRainbow == 80 {
            rainbowRatio = 60
        } else {
            rainbowRatio = min(rawRainbow, 100 - importedFortune)
        }

        soundEnabled = imported.soundEnabled
        SensoryFeedbackService.shared.chargeSoundEnabled = imported.soundEnabled
        aiPersona = imported.aiPersona
        themeSkin = imported.themeSkin
        soundPack = imported.soundPack
        autoCalendarFootprint = imported.autoCalendarFootprint
        twoWayRemindersSync = imported.twoWayRemindersSync

        if let randStyle = imported.isCelebrationRandomStyle {
            isCelebrationRandomStyle = randStyle
            UserDefaults.standard.set(randStyle, forKey: "celebration_random_style")
        }
        if let fixedIdx = imported.fixedCelebrationStyleIndex {
            fixedCelebrationStyleIndex = fixedIdx
            UserDefaults.standard.set(fixedIdx, forKey: "celebration_fixed_style_idx")
        }
        if let enabledRituals = imported.enabledCelebrationRituals {
            enabledCelebrationRituals = enabledRituals
            UserDefaults.standard.set(enabledRituals, forKey: "celebration_enabled_rituals")
        }
        if let customRituals = imported.customCelebrationRituals {
            customCelebrationRituals = customRituals
            UserDefaults.standard.set(customRituals, forKey: "celebration_custom_rituals")
        }
        if let randRitual = imported.isCelebrationRitualRandom {
            isCelebrationRitualRandom = randRitual
            UserDefaults.standard.set(randRitual, forKey: "celebration_ritual_random")
        }
        if let fixedRitual = imported.fixedCelebrationRitual {
            fixedCelebrationRitual = fixedRitual
            UserDefaults.standard.set(fixedRitual, forKey: "celebration_fixed_ritual")
        }
        if let hapticRaw = imported.hapticProfileRaw, let profile = HapticProfile(rawValue: hapticRaw) {
            SensoryFeedbackService.shared.currentProfile = profile
        }

        ensureBuiltinCoreHabits()
        persist()
        refreshAnchorNotificationsSoon()
    }

    func syncWidgetSnapshot() {
        let recentSeeds = Array(shineRecords.prefix(24)).map(\.colorSeed)
        let latestTitle = shineRecords.first?.title ?? "完成一件微小的事，点亮今日星籽"

        let ongoingTopPlans = plans
            .filter { $0.parentId == nil && $0.status == .ongoing }
            .sorted { a, b in
                if a.isPinned != b.isPinned { return a.isPinned }
                return a.createTime > b.createTime
            }

        let planSummaries: [WidgetPlanSummary] = ongoingTopPlans.prefix(6).map { plan in
            let pendingSubs = plans.filter { $0.parentId == plan.id && $0.status == .ongoing }.count
            return WidgetPlanSummary(id: plan.id, title: plan.name, pendingSubCount: pendingSubs)
        }

        let activeHabits = habits.filter { $0.status == .active }
        let todayDoneHabitsCount = activeHabits.filter { $0.todayCheckCount() > 0 }.count
        let orderedHabits = activeHabits.sorted { a, b in
            let aDone = a.todayCheckCount() > 0
            let bDone = b.todayCheckCount() > 0
            if aDone != bDone { return !aDone }
            if a.isCoreHabit != b.isCoreHabit { return a.isCoreHabit }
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

        let speciesIdx = shineRecords.isEmpty ? 0 : ((shineRecords.count - 1) / 100) % 4

        let snapshot = ShineWidgetSnapshot(
            todayShineCount: todayShineCount,
            totalShineCount: shineRecords.count,
            themeId: themeSkin.rawValue,
            latestActionTitle: latestTitle,
            seedColorSeeds: recentSeeds,
            updatedAtMs: Int64(Date().timeIntervalSince1970 * 1000),
            pendingPlans: planSummaries,
            pendingHabits: habitSummaries,
            totalPendingPlans: ongoingTopPlans.count,
            todayHabitsDone: todayDoneHabitsCount,
            totalHabitsCount: activeHabits.count,
            treeSpeciesIndex: speciesIdx
        )
        SharedWidgetStore.save(snapshot)
    }

    func handleWidgetDeepLink(_ url: URL) {
        guard url.scheme == "microaction" else { return }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let targetId = components?.queryItems?.first(where: { $0.name == "id" })?.value

        switch url.host {
        case "complete-plan":
            guard let id = targetId,
                  let plan = plans.first(where: { $0.id == id }),
                  plan.status == .ongoing else { return }
            Task { @MainActor in
                await self.togglePlanStatus(id: id)
            }
        case "complete-habit":
            guard let id = targetId,
                  habits.contains(where: { $0.id == id }) else { return }
            Task { @MainActor in
                await self.checkHabit(id: id)
            }
        default:
            break
        }
    }

    // MARK: - 统计计算属性

    var todayShineCount: Int {
        let startMs = Int64(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970 * 1000)
        return shineRecords.filter { $0.timestamp >= startMs }.count
    }

    var coldJokeRatio: Int {
        max(0, 100 - rainbowRatio - fortuneRatio)
    }

    /// 一次性构建全量列表与父子树索引缓存，彻底消除列表滚动时的 O(N^2) 计算开销
    private func rebuildCaches() {
        var byId: [String: PlanItem] = [:]
        byId.reserveCapacity(plans.count)
        for p in plans {
            byId[p.id] = p
        }
        planByIdCache = byId

        var subsMap: [String: [PlanItem]] = [:]
        for p in plans where p.status != .archived {
            if let pid = p.parentId {
                subsMap[pid, default: []].append(p)
            }
        }
        for (pid, list) in subsMap {
            subsMap[pid] = list.sorted { $0.createTime < $1.createTime }
        }
        directSubsCache = subsMap

        // 计算每个父级愿望的递归子任务进度缓存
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

        // 预排序列表缓存：置顶优先，其余严格按创建时间倒序（最新创建排在最前面）
        let ongoing = plans.filter { $0.status == .ongoing }
        ongoingPlans = ongoing.sorted { a, b in
            if a.isMainContradiction != b.isMainContradiction { return a.isMainContradiction }
            if a.isPinned != b.isPinned { return a.isPinned }
            if a.createTime != b.createTime { return a.createTime > b.createTime }
            return a.id > b.id
        }
        mainContradictionPlans = ongoingPlans.filter { $0.isMainContradiction }
        normalOngoingPlans = ongoingPlans.filter { !$0.isMainContradiction }

        completedPlans = plans
            .filter { $0.status == .completed }
            .sorted { ($0.completeTime ?? 0) > ($1.completeTime ?? 0) }

        archivedPlans = plans
            .filter { $0.status == .archived }
            .sorted { $0.createTime > $1.createTime }

        activeHabits = habits
            .filter { $0.status == .active }
            .sorted { a, b in
                if a.isCoreHabit != b.isCoreHabit { return a.isCoreHabit }
                if a.isPinned != b.isPinned { return a.isPinned }
                if a.createTime != b.createTime { return a.createTime > b.createTime }
                return a.builtinPriority < b.builtinPriority
            }
        coreHabits = activeHabits.filter { $0.isCoreHabit }
        normalActiveHabits = activeHabits.filter { !$0.isCoreHabit }

        stoppedHabits = habits
            .filter { $0.status == .stopped }
            .sorted { $0.createTime > $1.createTime }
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
        var result: Set<String> = []
        var queue: [String] = [rootId]
        while !queue.isEmpty {
            let current = queue.removeFirst()
            for p in directSubsCache[current] ?? [] where !result.contains(p.id) {
                result.insert(p.id)
                queue.append(p.id)
            }
        }
        return result
    }

    private func nextGroupColorIndex() -> Int {
        let used = plans.map(\.groupColorIndex).filter { $0 >= 0 }
        return (used.max() ?? -1) + 1
    }

    // MARK: - 愿望 CRUD、主要矛盾标记、子任务拆解与完成庆祝

    @discardableResult
    func addPlan(
        name: String,
        dueDateMs: Int64? = nil,
        isMainContradiction: Bool = false,
        skipStaleHint: Bool = false,
        isEasyToHandle: Bool = false
    ) -> PlanItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let item = PlanItem(
            name: trimmed,
            isMainContradiction: isMainContradiction,
            dueDateMs: dueDateMs,
            skipStaleHint: skipStaleHint,
            isEasyToHandle: isEasyToHandle
        )
        plans.insert(item, at: 0)
        persist()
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
        // 保证连续快速添加时时间戳严格递增，维持正序
        let maxSiblingTs = plans.filter { $0.parentId == parentId }.map(\.createTime).max() ?? 0
        let ts = max(nowMs, maxSiblingTs + 1)

        let sub = PlanItem(
            name: trimmed,
            createTime: ts,
            isMainContradiction: plans[parentIdx].isMainContradiction,
            parentId: parentId,
            decompositionLevel: depth,
            groupColorIndex: resolvedColor
        )
        plans.append(sub)
        persist()
        return sub
    }

    func updatePlanName(id: String, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[idx].name = trimmed
        persist()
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

    func archivePlan(id: String) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[idx].status = .archived
        persist()
    }

    func restoreArchivedPlan(id: String) {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[idx].status = .ongoing
        persist()
    }

    func deletePlan(id: String) {
        let toDelete = descendantIds(of: id).union([id])
        plans.removeAll { toDelete.contains($0.id) }
        for i in anchors.indices {
            anchors[i].planIds.removeAll { toDelete.contains($0) }
        }
        persist()
    }

    func togglePlanStatus(id: String, isPro: Bool = false) async {
        guard let idx = plans.firstIndex(where: { $0.id == id }) else { return }
        if plans[idx].status == .completed {
            plans[idx].status = .ongoing
            plans[idx].completeTime = nil
            let remId = plans[idx].reminderIdentifier
            persist()
            if let remId, isPro && twoWayRemindersSync {
                await AppleEcoService.shared.markReminderCompleted(identifier: remId, completed: false)
            }
            return
        }

        let wasFirstToday = todayShineCount == 0
        let targetName = plans[idx].name
        let tag = wasFirstToday ? "今日首胜" : "目标达成"
        let quote = await emitCelebrationByRatio(actionTitle: targetName, isPro: isPro, defaultTag: tag)
        pendingCelebrationCommit = .plan(id: id, isPro: isPro, quote: quote)
    }

    // MARK: - 习惯 CRUD 与打卡

    @discardableResult
    func addHabit(name: String, isCoreHabit: Bool = false) -> HabitItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let habit = HabitItem(name: trimmed, isCoreHabit: isCoreHabit)
        habits.insert(habit, at: 0)
        persist()
        return habit
    }

    func updateHabitName(id: String, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].name = trimmed
        persist()
    }

    func deleteHabit(id: String) {
        guard !HabitItem.isBuiltinLockedId(id) else { return }
        habits.removeAll { $0.id == id }
        for i in anchors.indices {
            anchors[i].habitIds.removeAll { $0 == id }
        }
        persist()
    }

    func toggleHabitStatus(id: String) {
        guard !HabitItem.isBuiltinLockedId(id) else { return }
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].status = habits[idx].status == .active ? .stopped : .active
        persist()
    }

    func togglePinHabit(id: String) {
        guard !HabitItem.isBuiltinLockedId(id) else { return }
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].isPinned.toggle()
        persist()
    }

    func toggleCoreHabit(id: String) {
        guard !HabitItem.isBuiltinLockedId(id) else { return }
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].isCoreHabit.toggle()
        persist()
    }

    func setCoreHabit(id: String, value: Bool) {
        guard !HabitItem.isBuiltinLockedId(id) else { return }
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[idx].isCoreHabit = value
        persist()
    }

    func checkHabit(id: String, isPro: Bool = false) async {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let wasFirstToday = todayShineCount == 0
        let name = habits[idx].name
        let tag = wasFirstToday ? "今日首胜" : "习惯发光"
        let quote = await emitCelebrationByRatio(actionTitle: name, isPro: isPro, defaultTag: tag)
        pendingCelebrationCommit = .habit(id: id, isPro: isPro, quote: quote)
    }

    // MARK: - 时间锚点管理

    @discardableResult
    func addAnchor(
        name: String,
        triggerTime: String,
        repeatCycle: AnchorRepeatCycle,
        weeklyWeekday: Int = 2,
        monthlyDay: Int = 1,
        alarmEnabled: Bool = false
    ) -> AnchorItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let anchor = AnchorItem(
            name: trimmed,
            triggerTime: triggerTime,
            repeatCycle: repeatCycle,
            weeklyWeekday: weeklyWeekday,
            monthlyDay: monthlyDay,
            alarmEnabled: alarmEnabled
        )
        anchors.insert(anchor, at: 0)
        anchors = sortAnchorsByDayTime(anchors)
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

    /// 锚点列表统一按一天内触发时间（00:00 -> 23:59）从早到晚升序排列，同一时刻最新创建的排前面
    private func sortAnchorsByDayTime(_ items: [AnchorItem]) -> [AnchorItem] {
        items.sorted { a, b in
            let aMin = a.hourAndMinute.map { $0.hour * 60 + $0.minute } ?? Int.max
            let bMin = b.hourAndMinute.map { $0.hour * 60 + $0.minute } ?? Int.max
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
        anchors[idx].reminderEnabled.toggle()
        persist()
        refreshAnchorNotificationsSoon()
    }

    func toggleAnchorAlarm(id: String) {
        guard let idx = anchors.firstIndex(where: { $0.id == id }) else { return }
        anchors[idx].alarmEnabled.toggle()
        if anchors[idx].alarmEnabled && !anchors[idx].reminderEnabled {
            anchors[idx].reminderEnabled = true
        }
        persist()
        refreshAnchorNotificationsSoon()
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

    /// 一键完成指定时间锚点下的全部待完成愿望与今日未打卡微习惯（挂起至印章确认后真正落库）
    func completeAllForAnchor(anchorId: String, isPro: Bool = false) async {
        guard let anchor = anchors.first(where: { $0.id == anchorId }) else { return }
        let targetPlans = plans.filter { anchor.planIds.contains($0.id) && $0.status == .ongoing }
        let targetHabits = habits.filter { anchor.habitIds.contains($0.id) && $0.status == .active && $0.todayCheckCount() == 0 }
        let totalCount = targetPlans.count + targetHabits.count
        guard totalCount > 0 else { return }

        let title: String
        let tag: String
        if totalCount == 1 {
            title = targetPlans.first?.name ?? targetHabits.first?.name ?? anchor.name
            tag = todayShineCount == 0 ? "今日首胜" : (targetPlans.isEmpty ? "习惯发光" : "目标达成")
        } else {
            title = "「\(anchor.name)」全部 \(totalCount) 项行动"
            tag = "锚点一键清零"
        }

        let quote = await emitCelebrationByRatio(actionTitle: title, isPro: isPro, defaultTag: tag)
        pendingCelebrationCommit = .anchorAll(
            anchorId: anchorId,
            planIds: targetPlans.map(\.id),
            habitIds: targetHabits.map(\.id),
            isPro: isPro,
            quote: quote
        )
    }

    /// 庆祝页面点击右上角 × 或遮罩关闭：取消本次待完成动作，任务保持未完成状态
    func cancelPendingCelebration() {
        pendingCelebrationCommit = nil
        activeCelebration = nil
    }

    /// 庆祝页面按住下方印章完成：真正提交并持久化对应的任务完成与发光记录
    func confirmPendingCelebration() {
        guard let commit = pendingCelebrationCommit else { return }
        pendingCelebrationCommit = nil

        switch commit {
        case .plan(let id, let isPro, let quote):
            commitPlanCompletion(id: id, isPro: isPro, quote: quote)
            persist()

        case .habit(let id, let isPro, let quote):
            commitHabitCompletion(id: id, isPro: isPro, quote: quote)
            persist()

        case .anchorAll(_, let planIds, let habitIds, let isPro, let quote):
            for pid in planIds {
                commitPlanCompletion(id: pid, isPro: isPro, quote: quote)
            }
            for hid in habitIds {
                commitHabitCompletion(id: hid, isPro: isPro, quote: quote)
            }
            persist()
        }
    }

    private func commitPlanCompletion(id: String, isPro: Bool, quote: String) {
        guard let idx = plans.firstIndex(where: { $0.id == id }),
              plans[idx].status == .ongoing else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        plans[idx].status = .completed
        plans[idx].completeTime = nowMs
        let targetName = plans[idx].name
        let remId = plans[idx].reminderIdentifier

        // 级联完成后代未完成子任务
        let descIds = descendantIds(of: id)
        for i in plans.indices where descIds.contains(plans[i].id) && plans[i].status == .ongoing {
            plans[i].status = .completed
            plans[i].completeTime = nowMs
        }

        // 解绑锚点中已完成的愿望
        let completedSet = descIds.union([id])
        for i in anchors.indices {
            anchors[i].planIds.removeAll { completedSet.contains($0) }
        }

        shineRecords.insert(ShineRecord(title: targetName, isGrand: true), at: 0)

        if isPro && autoCalendarFootprint {
            Task {
                _ = await AppleEcoService.shared.recordFootprintToCalendar(
                    title: targetName,
                    notes: "微行动愿望达成\n\(quote)"
                )
            }
        }
        if let remId, isPro && twoWayRemindersSync {
            Task {
                await AppleEcoService.shared.markReminderCompleted(identifier: remId, completed: true)
            }
        }
    }

    private func commitHabitCompletion(id: String, isPro: Bool, quote: String) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        habits[idx].totalDays += 1
        habits[idx].completionHistory.append(nowMs)
        let name = habits[idx].name
        let todayCount = habits[idx].todayCheckCount()
        let total = habits[idx].totalDays

        shineRecords.insert(ShineRecord(title: name, isGrand: true), at: 0)

        if isPro && autoCalendarFootprint {
            Task {
                _ = await AppleEcoService.shared.recordFootprintToCalendar(
                    title: name,
                    notes: "今日第 \(todayCount) 次打卡 · 累计 \(total) 次\n\(quote)"
                )
            }
        }
    }

    // MARK: - 庆祝体系与比例控制（AI 鼓励 / 彩虹屁 / 冷笑话三者比例自由调节，合计 100%）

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

    /// 设置庆祝单焦点随机比例（彩虹屁 / 宜忌幸运签 / 冷笑话三者合计 100%）
    func setSpotlightRatios(rainbow: Int, fortune: Int) {
        let clampedFortune = max(0, min(100, fortune))
        let clampedRainbow = max(0, min(100 - clampedFortune, rainbow))
        fortuneRatio = clampedFortune
        rainbowRatio = clampedRainbow
        aiRatio = 0
        UserDefaults.standard.set(clampedFortune, forKey: "celebration_fortune_ratio_v1")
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
        UserDefaults.standard.set(isRandom, forKey: "celebration_random_style")
        if let fixedIndex {
            let clamped = max(0, min(3, fixedIndex))
            fixedCelebrationStyleIndex = clamped
            UserDefaults.standard.set(clamped, forKey: "celebration_fixed_style_idx")
        }
    }

    private func sanitizeLegacyCelebrationRituals() {
        let stripEmoji: (String) -> String = { text in
            let prefixes = ["✊ ", "😊 ", "👏 ", "✨ ", "👍 ", "🌱 "]
            for p in prefixes where text.hasPrefix(p) {
                return String(text.dropFirst(p.count))
            }
            return text
        }
        let cleanedEnabled = enabledCelebrationRituals.map(stripEmoji)
        if cleanedEnabled != enabledCelebrationRituals {
            enabledCelebrationRituals = cleanedEnabled
            UserDefaults.standard.set(cleanedEnabled, forKey: "celebration_enabled_rituals")
        }
        let cleanedFixed = stripEmoji(fixedCelebrationRitual)
        if cleanedFixed != fixedCelebrationRitual {
            fixedCelebrationRitual = cleanedFixed
            UserDefaults.standard.set(cleanedFixed, forKey: "celebration_fixed_ritual")
        }
    }

    var allCelebrationRituals: [String] {
        Self.defaultCelebrationRituals + customCelebrationRituals
    }

    func pickCelebrationRitual(seed: Int) -> String {
        if !isCelebrationRitualRandom, !fixedCelebrationRitual.isEmpty {
            return fixedCelebrationRitual
        }
        let pool = enabledCelebrationRituals.isEmpty ? Self.defaultCelebrationRituals : enabledCelebrationRituals
        return pool[abs(seed) % pool.count]
    }

    func setCelebrationRitualMode(isRandom: Bool, fixed: String? = nil) {
        isCelebrationRitualRandom = isRandom
        UserDefaults.standard.set(isRandom, forKey: "celebration_ritual_random")
        if let fixed, !fixed.isEmpty {
            fixedCelebrationRitual = fixed
            UserDefaults.standard.set(fixed, forKey: "celebration_fixed_ritual")
        }
    }

    func toggleCelebrationRitual(_ ritual: String) {
        if let idx = enabledCelebrationRituals.firstIndex(of: ritual) {
            guard enabledCelebrationRituals.count > 1 else { return }
            enabledCelebrationRituals.remove(at: idx)
        } else {
            enabledCelebrationRituals.append(ritual)
        }
        UserDefaults.standard.set(enabledCelebrationRituals, forKey: "celebration_enabled_rituals")
    }

    func addCustomCelebrationRitual(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !allCelebrationRituals.contains(trimmed) else { return }
        customCelebrationRituals.append(trimmed)
        enabledCelebrationRituals.append(trimmed)
        UserDefaults.standard.set(customCelebrationRituals, forKey: "celebration_custom_rituals")
        UserDefaults.standard.set(enabledCelebrationRituals, forKey: "celebration_enabled_rituals")
        if !isCelebrationRitualRandom {
            setCelebrationRitualMode(isRandom: false, fixed: trimmed)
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
            UserDefaults.standard.set(fixedCelebrationRitual, forKey: "celebration_fixed_ritual")
        }
        UserDefaults.standard.set(customCelebrationRituals, forKey: "celebration_custom_rituals")
        UserDefaults.standard.set(enabledCelebrationRituals, forKey: "celebration_enabled_rituals")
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
        UserDefaults.standard.set(mode.rawValue, forKey: Self.quoteSourceModeKey)
        if mode == .onlineFirst {
            Task { await quoteService.warmUp(preferOnline: true) }
        }
    }

    func setCelebrationLayoutStyle(_ style: CelebrationLayoutStyle) {
        celebrationLayoutStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: Self.celebrationLayoutKey)
    }

    private var preferOnlineQuotes: Bool {
        quoteSourceMode == .onlineFirst
    }

    /// 同时并发准备彩虹屁（或专属语）与冷笑话，支撑庆祝页双卡互动
    @discardableResult
    private func emitCelebrationByRatio(actionTitle: String, isPro: Bool, defaultTag: String) async -> String {
        let preferOnline = preferOnlineQuotes
        async let jokeTask = quoteService.takeColdJokeQuote(preferOnline: preferOnline)

        let quote: String
        let tag: String
        if !customAffirmations.isEmpty, Double.random(in: 0..<1) < 0.22,
           let custom = customAffirmations.randomElement() {
            quote = custom
            tag = "\(defaultTag) · 专属语"
        } else {
            quote = await quoteService.takeRainbowQuote(preferOnline: preferOnline)
            tag = "\(defaultTag) · 彩虹屁"
        }

        let joke = await jokeTask
        recordAndEmitCelebration(
            actionTitle: actionTitle,
            quote: quote,
            jokeQuote: joke,
            milestoneTag: tag
        )
        return quote
    }

    /// 每次回到前台时确保彩虹屁与冷笑话队列已提前预加载好
    func warmUpQuotesIfNeeded() {
        let preferOnline = preferOnlineQuotes
        Task { await quoteService.ensureWarmedUp(preferOnline: preferOnline) }
    }

    /// 严格按用户设定的彩虹屁/冷笑话比例抽取庆祝文案
    func pickNextCelebrationQuote() async -> String {
        if !customAffirmations.isEmpty && Double.random(in: 0..<1) < 0.18 {
            return customAffirmations.randomElement() ?? customAffirmations[0]
        }
        let roll = Int.random(in: 0..<100)
        let preferOnline = preferOnlineQuotes
        if roll < rainbowRatio {
            return await quoteService.takeRainbowQuote(preferOnline: preferOnline)
        } else {
            return await quoteService.takeColdJokeQuote(preferOnline: preferOnline)
        }
    }

    /// 独立抽取下一条彩虹屁（或个人专属鼓励）
    func pickNextRainbowQuote() async -> String {
        if !customAffirmations.isEmpty && Double.random(in: 0..<1) < 0.18 {
            return customAffirmations.randomElement() ?? customAffirmations[0]
        }
        return await quoteService.takeRainbowQuote(preferOnline: preferOnlineQuotes)
    }

    /// 重温历史发光记录的庆祝海报（不重复计入新记录）
    func replayShineCelebration(record: ShineRecord) {
        let preferOnline = preferOnlineQuotes
        Task { @MainActor in
            let quote = await quoteService.takeRainbowQuote(preferOnline: preferOnline)
            let joke = await quoteService.takeColdJokeQuote(preferOnline: preferOnline)
            pendingCelebrationCommit = nil
            activeCelebration = CelebrationPayload(
                id: Int.random(in: 1000...999999),
                actionTitle: record.title,
                quote: quote,
                jokeQuote: joke,
                aiQuote: nil,
                fortuneSlip: CelebrationLibrary.fortuneSlips.randomElement(),
                isGrand: record.isGrand,
                milestoneTag: "历史高光重温"
            )
        }
    }

    /// 独立抽取下一条冷笑话
    func pickNextColdJokeQuote() async -> String {
        return await quoteService.takeColdJokeQuote(preferOnline: preferOnlineQuotes)
    }

    private func recordAndEmitCelebration(
        actionTitle: String,
        quote: String,
        jokeQuote: String? = nil,
        aiQuote: String? = nil,
        milestoneTag: String?
    ) {
        celebrationSeq += 1

        let fortune = CelebrationLibrary.drawFortuneSlip(totalCount: shineRecords.count + 1)

        activeCelebration = CelebrationPayload(
            id: celebrationSeq,
            actionTitle: actionTitle,
            quote: quote,
            jokeQuote: jokeQuote,
            aiQuote: aiQuote,
            fortuneSlip: fortune,
            isGrand: true,
            milestoneTag: milestoneTag
        )
    }

    /// 发光星籽罐内随时自由夸夸自己
    func celebrateFreely() async -> CelebrationPayload {
        async let quoteTask = pickNextRainbowQuote()
        async let jokeTask = pickNextColdJokeQuote()
        let quote = await quoteTask
        let joke = await jokeTask

        let record = ShineRecord(title: "主动为自己庆祝", isGrand: true)
        shineRecords.insert(record, at: 0)
        persist()
        celebrationSeq += 1

        let fortune = CelebrationLibrary.drawFortuneSlip(totalCount: shineRecords.count)

        SensoryFeedbackService.shared.celebrateGrand(soundEnabled: soundEnabled, soundPack: soundPack)
        return CelebrationPayload(
            id: celebrationSeq,
            actionTitle: "主动为自己庆祝",
            quote: quote,
            jokeQuote: joke,
            fortuneSlip: fortune,
            isGrand: true,
            milestoneTag: "夸夸自己"
        )
    }

    // MARK: - DeepSeek AI 能力（Pro 专属）

    func generateAiCelebration(actionTitle: String, persona: AiCelebrationPersona? = nil) async throws -> String {
        let chosen = persona ?? aiPersona
        return try await deepSeek.generatePersonalizedCelebration(actionTitle: actionTitle, persona: chosen)
    }

    func previewAiBreakdownSteps(planId: String) async throws -> [String] {
        guard let parent = plans.first(where: { $0.id == planId }) else {
            throw NSError(domain: "AppState", code: 404, userInfo: [NSLocalizedDescriptionKey: "未找到对应愿望"])
        }
        return try await deepSeek.breakdownGoalToMicroSteps(goalTitle: parent.name)
    }

    func updateHabitStarterStep(id: String, starterStep: String?) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = starterStep?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        habits[idx].starterStep = trimmed.isEmpty ? nil : trimmed
        persist()
    }

    func previewAiHabitStarterSteps(habitId: String) async throws -> [String] {
        guard let habit = habits.first(where: { $0.id == habitId }) else {
            throw NSError(domain: "AppState", code: 404, userInfo: [NSLocalizedDescriptionKey: "未找到对应习惯"])
        }
        return try await deepSeek.breakdownGoalToMicroSteps(goalTitle: "把日常习惯「\(habit.name)」缩小成 30 秒就能轻松起步的最小微步")
    }

    func aiBreakdownPlan(parentId: String) async throws -> [PlanItem] {
        guard let parent = plans.first(where: { $0.id == parentId }) else {
            throw NSError(domain: "AppState", code: 404, userInfo: [NSLocalizedDescriptionKey: "未找到对应愿望"])
        }
        let steps = try await deepSeek.breakdownGoalToMicroSteps(goalTitle: parent.name)
        var created: [PlanItem] = []
        for step in steps {
            if let sub = addSubPlan(parentId: parentId, name: step) {
                created.append(sub)
            }
        }
        return created
    }

    func analyzeSinglePlan(planId: String) async throws -> SinglePlanDiagnosis {
        guard let plan = plans.first(where: { $0.id == planId }) else {
            throw NSError(domain: "AppState", code: 404, userInfo: [NSLocalizedDescriptionKey: "未找到对应愿望"])
        }
        let subs = directSubPlans(of: planId).map(\.name)
        return try await deepSeek.analyzeSinglePlan(planName: plan.name, subtasks: subs)
    }

    func runOverviewAnalysis() {
        guard !isAnalyzingOverview else { return }
        isAnalyzingOverview = true
        analyticsErrorMessage = nil
        Task {
            do {
                let report = try await analyzeOverview()
                let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
                await MainActor.run {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                        self.cachedAnalyticsReport = report
                        self.cachedAnalyticsTimestamp = nowMs
                        self.isAnalyzingOverview = false
                    }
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
        if let data = UserDefaults.standard.data(forKey: Self.analyticsCacheKey),
           let decoded = try? JSONDecoder().decode(AiAnalyticsReport.self, from: data) {
            cachedAnalyticsReport = decoded
            let ts = UserDefaults.standard.object(forKey: Self.analyticsTimeKey) as? Int64
            cachedAnalyticsTimestamp = ts
        }
    }

    private func saveCachedAnalytics(_ report: AiAnalyticsReport, timestamp: Int64) {
        if let data = try? JSONEncoder().encode(report) {
            UserDefaults.standard.set(data, forKey: Self.analyticsCacheKey)
            UserDefaults.standard.set(timestamp, forKey: Self.analyticsTimeKey)
        }
    }

    func analyzeOverview() async throws -> AiAnalyticsReport {
        let mainDetails = mainContradictionPlans.prefix(8).map { p in
            let subs = directSubPlans(of: p.id)
            if subs.isEmpty { return p.name }
            let doneSubs = subs.filter { $0.status == .completed }.count
            return "\(p.name)(步骤\(doneSubs)/\(subs.count))"
        }.joined(separator: "、")

        let normalDetails = normalOngoingPlans.prefix(10).map { p in
            let subs = directSubPlans(of: p.id)
            if subs.isEmpty { return p.name }
            let doneSubs = subs.filter { $0.status == .completed }.count
            return "\(p.name)(步骤\(doneSubs)/\(subs.count))"
        }.joined(separator: "、")

        let doneNames = completedPlans.prefix(10).map(\.name).joined(separator: "、")
        let planText = """
        主要矛盾（优先解决）\(mainContradictionPlans.count) 项：\(mainDetails.isEmpty ? "暂无标记" : mainDetails)
        其他进行中愿望 \(normalOngoingPlans.count) 项：\(normalDetails.isEmpty ? "无" : normalDetails)
        已完成愿望 \(completedPlans.count) 项：\(doneNames.isEmpty ? "无" : doneNames)
        已归档 \(archivedPlans.count) 项
        """

        let coreHabitText = coreHabits.map { h in
            "\(h.name)(累计\(h.totalDays)次\(h.todayCheckCount() > 0 ? ",今日已打卡" : ""))"
        }.joined(separator: "、")
        let normalHabitText = normalActiveHabits.map { h in
            "\(h.name)(累计\(h.totalDays)次\(h.todayCheckCount() > 0 ? ",今日已打卡" : ""))"
        }.joined(separator: "、")
        let habitText = """
        核心习惯（优先坚持）\(coreHabits.count) 项：\(coreHabitText.isEmpty ? "暂无标记" : coreHabitText)
        其他活跃微习惯 \(normalActiveHabits.count) 项：\(normalHabitText.isEmpty ? "无" : normalHabitText)
        已停用微习惯 \(stoppedHabits.count) 项
        """

        let anchorText = anchors.prefix(10).map { a in
            "\(a.triggerTime) \(a.name)(绑定\(a.planIds.count)愿望/\(a.habitIds.count)习惯)"
        }.joined(separator: "、")

        return try await deepSeek.analyzeOverview(
            plansSummary: planText,
            habitsSummary: habitText,
            anchorsSummary: anchorText.isEmpty ? "暂无时间锚点" : anchorText,
            todayShines: todayShineCount,
            totalShines: shineRecords.count
        )
    }

    // MARK: - 苹果提醒事项双向同步（Pro 专属）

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
            notes: "来自「微行动助手」",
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
                if rem.isCompleted && plans[idx].status == .ongoing {
                    plans[idx].status = .completed
                    plans[idx].completeTime = Int64((rem.completionDate ?? Date()).timeIntervalSince1970 * 1000)
                    completed += 1
                }
            } else if !rem.isCompleted {
                var newPlan = PlanItem(name: title, reminderIdentifier: remId)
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
}
