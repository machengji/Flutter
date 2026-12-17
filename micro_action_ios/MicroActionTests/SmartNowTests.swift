import XCTest
@testable import MicroActionApp

/// Build 15「此刻」智能融合引擎单测：节奏推测、用户自述优先、自动低电量护盾与一键下一步
@MainActor
final class SmartNowTests: XCTestCase {
    private func makeTestState() -> AppState {
        let id = UUID().uuidString
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("smart_now_test_\(id).json")
        let suiteName = "com.microaction.smartnowtests.\(id)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        isolatedDefaults.removePersistentDomain(forName: suiteName)
        addTeardownBlock {
            isolatedDefaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempURL)
        }
        return AppState(
            store: LocalStoreService(customURL: tempURL),
            defaults: isolatedDefaults,
            preloadNetwork: false
        )
    }

    private func ms(_ date: Date) -> Int64 { Int64(date.timeIntervalSince1970 * 1000) }

    // MARK: - 引擎纯规则

    func testRapidSwitchingAndCancellingRaiseTensionWithoutMedicalClaim() {
        let now: Int64 = 1_800_000_000_000
        var signals: [SmartNowSignal] = [
            SmartNowSignal(kind: .appOpened, timestampMs: now - 20 * 60 * 1000),
            SmartNowSignal(kind: .appOpened, timestampMs: now - 10 * 60 * 1000),
            SmartNowSignal(kind: .appOpened, timestampMs: now - 2 * 60 * 1000)
        ]
        for i in 0..<3 {
            signals.append(SmartNowSignal(kind: .quickSwitch, timestampMs: now - Int64(60 + i * 30) * 1000))
        }
        signals.append(SmartNowSignal(kind: .cancelledAction, timestampMs: now - 25_000))

        let input = SmartNowInput(
            signals: signals,
            nowMs: now,
            currentEnergy: .light,
            unfinishedTopCount: 2,
            staleCount: 0,
            completedTodayCount: 0,
            hour: 15
        )
        let result = SmartNowEngine.assess(input)
        XCTAssertEqual(result.mood, .tense)
        XCTAssertGreaterThanOrEqual(result.tensionScore, SmartNowEngine.tenseThreshold)
        XCTAssertEqual(result.openCount, 3)
        XCTAssertEqual(result.switchCount, 3)
        XCTAssertEqual(result.cancelCount, 1)
        XCTAssertFalse(result.reasons.isEmpty)
        XCTAssertFalse(result.suggestAutoLowEnergy)
    }

    func testSingleOpenNeverTriggersTenseOrAutoLowEnergy() {
        let now: Int64 = 1_800_000_000_000
        let input = SmartNowInput(
            signals: [SmartNowSignal(kind: .appOpened, timestampMs: now - 5_000)],
            nowMs: now,
            currentEnergy: .light,
            unfinishedTopCount: 1,
            staleCount: 0,
            completedTodayCount: 1,
            hour: 10
        )
        let result = SmartNowEngine.assess(input)
        XCTAssertEqual(result.mood, .calm)
        XCTAssertFalse(result.suggestAutoLowEnergy)
    }

    func testHighConfidenceFatigueSuesAutoLowEnergyButCalmManualOverrides() {
        let now: Int64 = 1_800_000_000_000
        let lateNight = SmartNowInput(
            signals: [SmartNowSignal(kind: .appOpened, timestampMs: now - 10_000)],
            nowMs: now,
            currentEnergy: .light,
            unfinishedTopCount: 1,
            staleCount: 0,
            completedTodayCount: 0,
            hour: 23
        )
        XCTAssertTrue(SmartNowEngine.assess(lateNight).suggestAutoLowEnergy)
        XCTAssertEqual(SmartNowEngine.assess(lateNight).mood, .tired)

        // 深夜未动手但用户亲口说「还好」：30 分钟内强制归于平稳且清零紧绷分
        var calmedSignals = lateNight.signals
        calmedSignals.append(SmartNowSignal(kind: .manualCalm, timestampMs: now - 2_000))
        var calmed = lateNight
        calmed.signals = calmedSignals
        let calmedResult = SmartNowEngine.assess(calmed)
        XCTAssertFalse(calmedResult.suggestAutoLowEnergy)
        XCTAssertEqual(calmedResult.mood, .calm)
        XCTAssertEqual(calmedResult.tensionScore, 0)
        XCTAssertNotNil(calmedResult.calmOverrideUntilMs)
    }

    // MARK: - AppState 集成

    func testManualCheckInControlsMoodAndAutoShieldRespectsUserOverride() {
        let state = makeTestState()
        state.autoLowEnergyEnabled = true
        state.setDailyEnergyLevel(.light)
        let now = Date()
        let nowMs = ms(now)
        state.smartCheckIn(.anxious, now: now)
        XCTAssertEqual(state.smartCurrentAssessment(nowMs: nowMs).mood, .tense)
        XCTAssertTrue(state.smartSignals.contains { $0.kind == .manualTense })

        // 说「还好」立刻覆盖刚才的焦虑标记
        state.smartCheckIn(.calm, now: now.addingTimeInterval(1))
        XCTAssertEqual(state.smartCurrentAssessment(nowMs: nowMs + 1_000).mood, .calm)
        XCTAssertEqual(state.dailyEnergyLevel, .light)

        // 说「有点累」会激活可解释的自动低电量护盾
        state.smartCheckIn(.tired, now: now.addingTimeInterval(2))
        XCTAssertEqual(state.dailyEnergyLevel, .low)
        XCTAssertTrue(state.autoLowEnergyActivated)
        XCTAssertEqual(state.smartCurrentAssessment(nowMs: nowMs + 2_000).mood, .tired)

        // 手动切回轻盈：当天不再自动抢回
        state.setDailyEnergyLevel(.light)
        XCTAssertFalse(state.autoLowEnergyActivated)
        let switched = state.smartEvaluateAutoLowEnergy(nowMs: ms(now.addingTimeInterval(3)))
        XCTAssertFalse(switched)
        XCTAssertEqual(state.dailyEnergyLevel, .light)
    }

    func testAutoShieldCanBeTurnedOffCompletely() {
        let state = makeTestState()
        state.setSmartAutoLowEnergyEnabled(false)
        state.setDailyEnergyLevel(.light)
        let switched = state.smartEvaluateAutoLowEnergy(nowMs: ms(Date()))
        XCTAssertFalse(switched)
        XCTAssertEqual(state.dailyEnergyLevel, .light)
    }

    func testNextActionPicksOneRealTinyStepAndDoesNotFabricateWhenEmpty() async {
        let state = makeTestState()
        let now = Date()
        // 清空种子数据后：空清单时只给缓和呼吸，不编造任务
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }
        let emptyAction = state.smartNextAction(now: now)
        XCTAssertEqual(emptyAction.kind, .breathe)
        XCTAssertNil(emptyAction.targetId)

        // 真实愿望（需摆上今日小木盘）与习惯：显示真实名称与最小起手步，而非新造
        let habit = state.addHabit(name: "把桌面水杯续满", rhythm: .dailyGentle)!
        state.updateHabitStarterStep(id: habit.id, starterStep: "先倒半杯")
        let plan = state.addPlan(name: "整理全年相册", isEasyToHandle: true)!
        let step = state.addSubPlan(parentId: plan.id, name: "打开相册删 1 张模糊照")!
        _ = state.placePlanOnTodayDesk(id: plan.id)
        let queue = state.smartNextActionQueue(now: now)
        XCTAssertEqual(queue.count, 2)
        let action = state.smartNextAction(now: now)
        XCTAssertNotEqual(action.kind, .breathe)
        XCTAssertTrue(action.targetId == habit.id || action.targetId == step.id)

        // 愧疚检查：真正走一键按钮时会挂起盖章而不直接写假完成
        if action.kind == .habit {
            await state.smartPerformNextAction(now: now)
            XCTAssertNotNil(state.pendingCelebrationCommit)
            XCTAssertEqual(state.habits.first(where: { $0.id == habit.id })?.totalDays, 0)
            state.cancelPendingCelebration()
            XCTAssertTrue(state.smartSignals.contains { $0.kind == .cancelledAction })
        } else {
            XCTAssertEqual(action.targetId, step.id)
            await state.smartPerformNextAction(action, now: now)
            XCTAssertEqual(state.pendingCelebrationCommit, .plan(id: step.id, isPro: false))
            state.cancelPendingCelebration()
            XCTAssertTrue(state.smartSignals.contains { $0.kind == .cancelledAction })
        }
    }

    func testGreenhousePlansDoNotPolluteSmartAssessment() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for idx in 0..<12 {
            _ = state.addPlan(name: "温室愿望 \(idx)")
        }
        let assessment = state.smartCurrentAssessment(nowMs: ms(Date()))
        XCTAssertNotEqual(assessment.mood, .overloaded)
    }

    func testSmartQueueProjectsSubStepTargetIdAndEliminatesDuplicateTinyStep() {
        let state = makeTestState()
        let now = Date()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let singlePlan = state.addPlan(name: "洗鼻子", isEasyToHandle: true)!
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: singlePlan.id)

        let parentPlan = state.addPlan(name: "整理全年相册", isEasyToHandle: true)!
        let subStep = state.addSubPlan(parentId: parentPlan.id, name: "打开相册删 1 张模糊照")!
        _ = state.placePlanOnTodayDesk(id: parentPlan.id)

        let plainHabit = state.addHabit(name: "伸懒腰", rhythm: .dailyGentle)!
        let steppedHabit = state.addHabit(name: "把桌面水杯续满", rhythm: .dailyGentle)!
        state.updateHabitStarterStep(id: steppedHabit.id, starterStep: "先倒半杯")

        let queue = state.smartNextActionQueue(now: now)
        let singleAction = queue.first(where: { $0.targetId == singlePlan.id })
        XCTAssertNotNil(singleAction)
        XCTAssertNil(singleAction?.tinyStep)

        let subAction = queue.first(where: { $0.targetId == subStep.id })
        XCTAssertNotNil(subAction)
        XCTAssertEqual(subAction?.title, "整理全年相册")
        XCTAssertEqual(subAction?.tinyStep, "打开相册删 1 张模糊照")
        XCTAssertFalse(queue.contains(where: { $0.targetId == parentPlan.id }))

        let plainHabitAction = queue.first(where: { $0.targetId == plainHabit.id })
        XCTAssertNotNil(plainHabitAction)
        XCTAssertNil(plainHabitAction?.tinyStep)

        let steppedHabitAction = queue.first(where: { $0.targetId == steppedHabit.id })
        XCTAssertNotNil(steppedHabitAction)
        XCTAssertEqual(steppedHabitAction?.tinyStep, "先倒半杯")
    }

    func testSmartQueueZeroFallbackNeverRePushesCheckedHabit() async {
        let state = makeTestState()
        let now = Date()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let habit = state.addHabit(name: "喝一口温水", rhythm: .dailyGentle)!
        await state.checkHabit(id: habit.id)
        state.confirmPendingCelebration(collectedFortuneId: nil)

        let queue = state.smartNextActionQueue(now: now)
        XCTAssertEqual(queue.count, 1)
        XCTAssertEqual(queue.first?.kind, .breathe)
        XCTAssertFalse(queue.contains(where: { $0.targetId == habit.id }))
    }

    func testSmartPerformNextActionExecutesSpecifiedCard() async {
        let state = makeTestState()
        let now = Date()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let plan = state.addPlan(name: "回一条消息", isEasyToHandle: true)!
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: plan.id)
        let habit = state.addHabit(name: "站起来伸展 10 秒", rhythm: .dailyGentle)!

        let queue = state.smartNextActionQueue(now: now)
        XCTAssertEqual(queue.count, 2)
        let targetCard = queue[1]
        await state.smartPerformNextAction(targetCard, now: now)
        if targetCard.kind == .habit {
            XCTAssertEqual(state.pendingCelebrationCommit, .habit(id: habit.id, isPro: false))
        } else {
            XCTAssertEqual(state.pendingCelebrationCommit, .plan(id: plan.id, isPro: false))
        }
        state.cancelPendingCelebration()
    }

    func testSmartNudgeSeenIsOnlyRecordedWhenDisplayed() {
        let state = makeTestState()
        let now = Date()
        let nowMs = ms(now)
        let seenKey = "micro_action_welcome_letter_seen_v1"
        let hadSeenBefore = UserDefaults.standard.bool(forKey: seenKey)
        addTeardownBlock {
            UserDefaults.standard.set(hadSeenBefore, forKey: seenKey)
        }
        WelcomeLetterStore.shared.markAsSeen()

        state.smartCheckIn(.tense, now: now)
        XCTAssertNil(state.activeSmartNudge)
        XCTAssertTrue(state.smartNudgeSeen.isEmpty)

        state.smartRebuildAndReschedule(nowMs: nowMs, forceActiveNudge: true)
        XCTAssertNotNil(state.activeSmartNudge)
        XCTAssertEqual(state.smartNudgeSeen.count, 1)
    }

    func testActiveManualSmartCheckInDistinguishesTenseAndAnxious() {
        let state = makeTestState()
        state.smartCheckIn(.tense)
        XCTAssertEqual(state.activeManualSmartCheckIn, .tense)
        state.smartCheckIn(.anxious)
        XCTAssertEqual(state.activeManualSmartCheckIn, .anxious)
        state.smartCheckIn(.tired)
        XCTAssertEqual(state.activeManualSmartCheckIn, .tired)
        state.smartCheckIn(.calm)
        XCTAssertEqual(state.activeManualSmartCheckIn, .calm)
    }

    func testDeclutter24HourExemptionAndFoggReviewedUpdates() {
        let state = makeTestState()
        let now = Date()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let plan = state.addPlan(name: "今天新增愿望")!
        let habit = state.addHabit(name: "今天新增习惯", rhythm: .dailyGentle)!

        XCTAssertFalse(state.declutterDuePlans(now: now, includeCreatedToday: false).contains(where: { $0.id == plan.id }))
        XCTAssertTrue(state.declutterDuePlans(now: now, includeCreatedToday: true).contains(where: { $0.id == plan.id }))
        XCTAssertFalse(state.declutterDueHabits(now: now, includeCreatedToday: false).contains(where: { $0.id == habit.id }))
        XCTAssertTrue(state.declutterDueHabits(now: now, includeCreatedToday: true).contains(where: { $0.id == habit.id }))

        let after24h = now.addingTimeInterval(86_400 + 60)
        XCTAssertTrue(state.declutterDuePlans(now: after24h, includeCreatedToday: false).contains(where: { $0.id == plan.id }))
        XCTAssertTrue(state.declutterDueHabits(now: after24h, includeCreatedToday: false).contains(where: { $0.id == habit.id }))

        let pDesk = state.addPlan(name: "桌上愿望", isEasyToHandle: true)!
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: pDesk.id)
        state.returnPlanToGreenhouse(id: pDesk.id)
        XCTAssertNotNil(state.plans.first(where: { $0.id == pDesk.id })?.foggReviewedAtMs)

        let pParent = state.addPlan(name: "加子步愿望")!
        _ = state.addSubPlan(parentId: pParent.id, name: "第一步")
        XCTAssertNotNil(state.plans.first(where: { $0.id == pParent.id })?.foggReviewedAtMs)

        let pSnooze = state.addPlan(name: "胶囊愿望")!
        let futureMs = ms(now.addingTimeInterval(3 * 86_400))
        state.snoozePlanResurface(planId: pSnooze.id, resurfaceAtMs: futureMs)
        XCTAssertNotNil(state.plans.first(where: { $0.id == pSnooze.id })?.foggReviewedAtMs)
        _ = state.wakeResurfacePlan(planId: pSnooze.id, putOnTodayDesk: false)
        XCTAssertNotNil(state.plans.first(where: { $0.id == pSnooze.id })?.foggReviewedAtMs)
    }

    func testLocalSignalsAreNotLeakedIntoBackupJSON() throws {
        let state = makeTestState()
        state.smartCheckIn(.tense)
        let json = try state.exportBackupJSON()
        XCTAssertFalse(json.contains("manualTense"))
        XCTAssertFalse(json.contains("smart_now"))
        XCTAssertFalse(json.contains("smartSignals"))
    }

    // MARK: - 模块 1 & 4 新增算法验证

    func testHalfLifeDecayNaturallyReducesStrainAndActionCompletedRelievesTension() {
        let t0: Int64 = 1_800_000_000_000
        let signals: [SmartNowSignal] = [
            SmartNowSignal(kind: .quickSwitch, timestampMs: t0),
            SmartNowSignal(kind: .quickSwitch, timestampMs: t0 + 1_000),
            SmartNowSignal(kind: .cancelledAction, timestampMs: t0 + 2_000)
        ]

        let fresh = SmartNowEngine.assess(SmartNowInput(
            signals: signals,
            nowMs: t0 + 10_000,
            currentEnergy: .light,
            unfinishedTopCount: 1,
            staleCount: 0,
            completedTodayCount: 0,
            hour: 15
        ))
        let afterDecayed = SmartNowEngine.assess(SmartNowInput(
            signals: signals,
            nowMs: t0 + 16 * 60 * 1000,
            currentEnergy: .light,
            unfinishedTopCount: 1,
            staleCount: 0,
            completedTodayCount: 0,
            hour: 15
        ))
        XCTAssertGreaterThan(fresh.tensionScore, afterDecayed.tensionScore)

        let relieved = SmartNowEngine.assess(SmartNowInput(
            signals: signals + [
                SmartNowSignal(kind: .actionCompleted, timestampMs: t0 + 5_000),
                SmartNowSignal(kind: .actionCompleted, timestampMs: t0 + 8_000)
            ],
            nowMs: t0 + 10_000,
            currentEnergy: .light,
            unfinishedTopCount: 1,
            staleCount: 0,
            completedTodayCount: 2,
            hour: 15
        ))
        XCTAssertLessThan(relieved.tensionScore, fresh.tensionScore)
        XCTAssertGreaterThan(relieved.momentumScore, 0)
    }

    func testLastWriteWinsCalmOverrideBeatsEarlierMultipleTenseReportsFor30Minutes() {
        let state = makeTestState()
        let base = Date()
        // 连续两次焦虑自述后，点一次「还好」：Last-Write-Wins（而非按次数比大小）立刻归为平稳
        state.smartCheckIn(.tense, now: base)
        state.smartCheckIn(.anxious, now: base.addingTimeInterval(5))
        state.smartCheckIn(.calm, now: base.addingTimeInterval(10))

        let at11s = state.smartCurrentAssessment(nowMs: ms(base.addingTimeInterval(11)))
        XCTAssertEqual(at11s.mood, .calm)
        XCTAssertEqual(at11s.tensionScore, 0)
        XCTAssertNotNil(at11s.calmOverrideUntilMs)
        XCTAssertEqual(state.activeManualSmartCheckIn, .calm)

        // 29 分钟仍在保护期内
        let at29m = state.smartCurrentAssessment(nowMs: ms(base.addingTimeInterval(10 + 29 * 60)))
        XCTAssertEqual(at29m.mood, .calm)
    }

    func testTabPingPongRequiresSamePair3SwitchesWithin8SecondsWithoutInteraction() {
        let state = makeTestState()
        let t0: Int64 = 1_800_000_000_000

        // 正常逛各页面，绝不产生 quickSwitch
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0)
        state.smartRecordTabSwitch(from: "habits", to: "anchors", nowMs: t0 + 1_000)
        state.smartRecordTabSwitch(from: "anchors", to: "plans", nowMs: t0 + 2_000)
        XCTAssertFalse(state.smartSignals.contains { $0.kind == .quickSwitch })

        // 8 秒内同对往返 >= 3 次无交互才记 1 次犹豫
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 20_000)
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 21_500)
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 23_000)
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .quickSwitch }.count, 1)

        // 有点击操作后打断计数
        state.smartMarkUserInteraction()
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 31_000)
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 32_000)
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .quickSwitch }.count, 1)
    }

    func testForegroundThrottleDeduplicatesWithin15Seconds() {
        let state = makeTestState()
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        state.smartRecordAppForeground(now: t0)
        state.smartRecordAppForeground(now: t0.addingTimeInterval(3))
        state.smartRecordAppForeground(now: t0.addingTimeInterval(10))
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .appOpened }.count, 1)

        state.smartRecordAppForeground(now: t0.addingTimeInterval(16))
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .appOpened }.count, 2)
    }

    func testPersonal7DayBaselineIsNilWithoutHistoryAndPositiveDecoupled() {
        let t0: Int64 = 1_800_000_000_000
        XCTAssertNil(SmartNowEngine.compute7DayDailyBaseline(shineRecords: [], nowMs: t0))

        // 无历史但今日已点亮 12 次，只推高心流进展分，不推高压力分
        let highFlow = SmartNowEngine.assess(SmartNowInput(
            signals: [],
            nowMs: t0,
            currentEnergy: .light,
            unfinishedTopCount: 2,
            staleCount: 0,
            completedTodayCount: 12,
            hour: 15,
            coreHabitDueCount: 1,
            personalDailyBaseline: nil
        ))
        XCTAssertNil(highFlow.personalDailyBaseline)
        XCTAssertGreaterThan(highFlow.momentumScore, 50)
        XCTAssertEqual(highFlow.mood, .calm)
        XCTAssertEqual(highFlow.tensionScore, 0)
    }

    func testCuratedNowRoundCapsAtThreeToFourCards() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }
        for idx in 1...6 {
            let p = state.addPlan(name: "愿望 \(idx)", isEasyToHandle: true)!
            _ = state.markTinyAndPlacePlanOnTodayDesk(id: p.id)
            _ = state.addHabit(name: "习惯 \(idx)", rhythm: .dailyGentle)
        }
        state.setDailyEnergyLevel(.light)
        let round = state.smartCuratedNowRound(batchOffset: 0)
        XCTAssertGreaterThanOrEqual(round.items.count, 3)
        XCTAssertLessThanOrEqual(round.items.count, 4)
        XCTAssertGreaterThan(round.totalCount, round.limit)
    }
}
