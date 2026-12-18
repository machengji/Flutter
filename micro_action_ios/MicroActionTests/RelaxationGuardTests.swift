import XCTest
@testable import MicroActionApp

final class RelaxationGuardTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var service: RelaxationGuardService!

    override func setUp() {
        super.setUp()
        suiteName = "RelaxationGuardTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        service = RelaxationGuardService(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        service = nil
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    private func makeDate(hour: Int, minute: Int = 0, dayOffset: Int = 0) -> Date {
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 9 + dayOffset
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps)!
    }

    func testNormalTwoReopensDoNotTriggerFalsePositive() {
        let ctx = RelaxationBehaviorContext(
            todayShineCount: 0,
            hasHistory: true,
            ongoingTopPlanCount: 3,
            stalePlanCount: 0,
            totalActiveHabitCount: 3,
            completedHabitCountToday: 1
        )
        let t0 = makeDate(hour: 10, minute: 0)
        XCTAssertNil(service.evaluateOnForeground(context: ctx, now: t0))
        // 短时间切去微信再切回（第 2 次进入）绝不应误触发
        let t1 = makeDate(hour: 10, minute: 3)
        XCTAssertNil(service.evaluateOnForeground(context: ctx, now: t1))
    }

    func testMultiSignalReopenPlusBacklogTriggersAndEnforcesDailyCap() {
        let ctx = RelaxationBehaviorContext(
            todayShineCount: 0,
            hasHistory: true,
            ongoingTopPlanCount: 8,
            stalePlanCount: 3,
            totalActiveHabitCount: 5,
            completedHabitCountToday: 1
        )
        let t0 = makeDate(hour: 16, minute: 30)
        let t1 = makeDate(hour: 16, minute: 32)
        let t2 = makeDate(hour: 16, minute: 34)

        XCTAssertNil(service.evaluateOnForeground(context: ctx, now: t0))
        XCTAssertNil(service.evaluateOnForeground(context: ctx, now: t1))
        // 第 3 次无打卡切入 (+32) + 积压与午后未完成放大 (+42) => 74 >= 65，触发提醒
        let triggered = service.evaluateOnForeground(context: ctx, now: t2)
        XCTAssertNotNil(triggered)

        // 当天再次满足条件也受每日 1 次硬上限阻拦
        let t3 = makeDate(hour: 23, minute: 10)
        XCTAssertNil(service.evaluateOnForeground(context: ctx, now: t3))
    }

    func testBackoffEscalationAndAcknowledgeRecovery() {
        XCTAssertEqual(service.annoyanceLevel, 0)
        XCTAssertEqual(service.currentDynamicThreshold, 65)

        let now = makeDate(hour: 14, minute: 0)
        // 上滑忽略 -> 退避升级
        service.recordFeedback(.swipedAway(dwellSeconds: 1.0), now: now)
        XCTAssertEqual(service.annoyanceLevel, 1)
        XCTAssertEqual(service.currentDynamicThreshold, 73)

        // 8 秒超时未理会 -> 继续抬高阈值
        service.recordFeedback(.autoExpired, now: now)
        XCTAssertEqual(service.annoyanceLevel, 2)
        XCTAssertEqual(service.currentDynamicThreshold, 81)

        // 用户认真停留阅读并点击「好的，先松一口气」-> 平滑回落
        service.recordFeedback(.acknowledged(dwellSeconds: 4.5), now: now)
        XCTAssertEqual(service.annoyanceLevel, 1)
        XCTAssertEqual(service.currentDynamicThreshold, 73)
    }

    func testDisableAndMuteCompletelySilencesGuard() {
        let ctx = RelaxationBehaviorContext(
            todayShineCount: 14,
            hasHistory: true,
            ongoingTopPlanCount: 8,
            stalePlanCount: 3,
            totalActiveHabitCount: 6,
            completedHabitCountToday: 0
        )
        service.recordFeedback(.mutedByUser)
        XCTAssertFalse(service.isEnabled)
        XCTAssertNil(service.evaluateOnForeground(context: ctx, now: makeDate(hour: 23, minute: 30)))
    }

    func testOverloadAnxietyTriggersOnDualPoolAndUnassignedCarryover() {
        let now = makeDate(hour: 15, minute: 30)
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let snapshot = CompanionBehaviorSnapshot(
            plans: [],
            directSubsByParentId: [:],
            habits: [],
            todayShineCount: 0,
            currentMinutes: 15 * 60 + 30,
            completedSubStepTitlesToday: [],
            lastCelebratedAtMs: nil,
            nowMs: nowMs,
            daysSinceLastAction: 0,
            energyLevel: .light,
            todayDeskCount: 5,
            yesterdayCarryoverCount: 3,
            greenhouseCount: 19,
            recent7dCreatedPlansCount: 8,
            recent7dCompletedPlansCount: 1
        )
        let assess = GentleCompanionEngine.assessCompanionNeed(
            snapshot: snapshot,
            state: CompanionEngineState(),
            ignoreGuards: true
        )
        XCTAssertTrue(assess.eligible)
        XCTAssertEqual(assess.primarySignal?.kind, .overloadAnxiety)
    }

    func testPositiveCompletionsDoNotIncreaseCompanionStressScore() {
        let now = makeDate(hour: 15, minute: 30)
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let snapshot = CompanionBehaviorSnapshot(
            plans: [],
            directSubsByParentId: [:],
            habits: [],
            todayShineCount: 15,
            currentMinutes: 15 * 60 + 30,
            completedSubStepTitlesToday: ["完成第 1 步", "完成第 2 步"],
            lastCelebratedAtMs: nowMs - 60_000,
            nowMs: nowMs,
            daysSinceLastAction: 0,
            energyLevel: .light,
            todayDeskCount: 1,
            yesterdayCarryoverCount: 0,
            greenhouseCount: 25,
            recent7dCreatedPlansCount: 2,
            recent7dCompletedPlansCount: 15
        )
        let assess = GentleCompanionEngine.assessCompanionNeed(
            snapshot: snapshot,
            state: CompanionEngineState(),
            ignoreGuards: true
        )
        XCTAssertFalse(assess.eligible)
        XCTAssertEqual(assess.totalScore, 0)
        XCTAssertTrue(assess.signals.isEmpty)
        XCTAssertNil(assess.primarySignal)
    }

    func testPrimarySignalAlwaysAlignsWithFirstDisplayedSignal() {
        let now = makeDate(hour: 22, minute: 15)
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let bigUnstarted = PlanItem(
            name: "整理全年读书笔记与归档材料",
            createTime: nowMs - 5 * 86_400_000,
            deskDateKey: GentleCompanionEngine.formatLocalDayKey(nowMs)
        )
        let snapshot = CompanionBehaviorSnapshot(
            plans: [bigUnstarted],
            directSubsByParentId: [:],
            habits: [],
            todayShineCount: 0,
            currentMinutes: 22 * 60 + 15,
            completedSubStepTitlesToday: [],
            lastCelebratedAtMs: nil,
            nowMs: nowMs,
            daysSinceLastAction: 2,
            energyLevel: .light,
            todayDeskCount: 4,
            yesterdayCarryoverCount: 2,
            greenhouseCount: 30,
            recent7dCreatedPlansCount: 6,
            recent7dCompletedPlansCount: 0
        )
        let assess = GentleCompanionEngine.assessCompanionNeed(
            snapshot: snapshot,
            state: CompanionEngineState(),
            ignoreGuards: true
        )
        XCTAssertEqual(assess.primarySignal?.id, assess.signals.first?.id)
    }

    func testCompanionRespectsAdaptiveLateNightAndHesitationCalibrationWeight() {
        let now = makeDate(hour: 22, minute: 10)
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        var state = CompanionEngineState()
        state.recentHesitationTimestamps = [
            nowMs - 60_000,
            nowMs - 45_000,
            nowMs - 30_000,
            nowMs - 15_000
        ]

        // 个人晚间起算点自适应后移至 24:00 (1440m) 且切页权重被下调至 0.4 -> 22:10 不误触发晚间卸压和犹豫
        let relaxedSnapshot = CompanionBehaviorSnapshot(
            plans: [],
            directSubsByParentId: [:],
            habits: [HabitItem(name: "喝水", status: .active, isCoreHabit: true)],
            todayShineCount: 0,
            currentMinutes: 22 * 60 + 10,
            completedSubStepTitlesToday: [],
            lastCelebratedAtMs: nil,
            nowMs: nowMs,
            adaptiveLateNightStartMinute: 24 * 60,
            hesitationCalibrationWeight: 0.4
        )
        let assess = GentleCompanionEngine.assessCompanionNeed(
            snapshot: relaxedSnapshot,
            state: state,
            ignoreGuards: true
        )
        XCTAssertFalse(assess.signals.contains { $0.kind == .lateEveningUnload })
        XCTAssertFalse(assess.signals.contains { $0.kind == .hesitationLoop })
    }

    func testSadMoodTriggersSelfCompassionBreakEvaluation() {
        let now = makeDate(hour: 14, minute: 30)
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)

        let sadSnapshot = CompanionBehaviorSnapshot(
            plans: [],
            directSubsByParentId: [:],
            habits: [],
            todayShineCount: 0,
            currentMinutes: 14 * 60 + 30,
            completedSubStepTitlesToday: [],
            lastCelebratedAtMs: nil,
            nowMs: nowMs,
            energyLevel: .light,
            smartMood: .sad
        )
        let sadAssess = GentleCompanionEngine.assessCompanionNeed(
            snapshot: sadSnapshot,
            state: CompanionEngineState(),
            ignoreGuards: false
        )
        XCTAssertTrue(sadAssess.eligible)
        XCTAssertEqual(sadAssess.primarySignal?.kind, .selfCompassionBreak)
        XCTAssertEqual(sadAssess.guidance?.primaryIntent, .compassionBreak)
        XCTAssertGreaterThanOrEqual(sadAssess.signals.first?.score ?? 0, 68)

        let calmSnapshot = CompanionBehaviorSnapshot(
            plans: [],
            directSubsByParentId: [:],
            habits: [],
            todayShineCount: 0,
            currentMinutes: 14 * 60 + 30,
            completedSubStepTitlesToday: [],
            lastCelebratedAtMs: nil,
            nowMs: nowMs,
            energyLevel: .light,
            smartMood: .calm
        )
        let calmAssess = GentleCompanionEngine.assessCompanionNeed(
            snapshot: calmSnapshot,
            state: CompanionEngineState(),
            ignoreGuards: false
        )
        XCTAssertFalse(calmAssess.eligible)
    }
}
