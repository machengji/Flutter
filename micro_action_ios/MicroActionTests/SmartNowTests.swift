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
            SmartNowSignal(kind: .emptyReopen, timestampMs: now - 20 * 60 * 1000),
            SmartNowSignal(kind: .emptyReopen, timestampMs: now - 10 * 60 * 1000),
            SmartNowSignal(kind: .emptyReopen, timestampMs: now - 2 * 60 * 1000)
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
        XCTAssertEqual(result.switchCount, 3)
        XCTAssertEqual(result.cancelCount, 1)
        XCTAssertFalse(result.reasons.isEmpty)
        XCTAssertFalse(result.suggestAutoLowEnergy)
    }

    func testSingleWeakDimensionCannotTriggerTenseAlone() {
        let now: Int64 = 1_800_000_000_000
        // 即使有多次 quickSwitch + 普通切回前台 appOpened（无 emptyReopen、无取消、无连跳），单一弱维度封顶严格 < tenseThreshold
        var signals: [SmartNowSignal] = []
        for i in 0..<6 {
            signals.append(SmartNowSignal(kind: .quickSwitch, timestampMs: now - Int64(i * 40_000)))
        }
        let result = SmartNowEngine.assess(SmartNowInput(signals: signals, nowMs: now, hour: 15))
        XCTAssertNotEqual(result.mood, .tense)
        XCTAssertLessThan(result.tensionScore, SmartNowEngine.tenseThreshold)
    }

    func testCrossCorroborationTriggersTenseAndRanksDominantReasonFirst() {
        let now: Int64 = 1_800_000_000_000
        // 连跳卡片（权重极高）+ 少量编辑放弃，两个独立维度共同印证，且主因排在 reasons[0] 而不是硬编码页面折返
        let signals: [SmartNowSignal] = [
            SmartNowSignal(kind: .quickSwitch, timestampMs: now - 600_000), // 已大幅衰减
            SmartNowSignal(kind: .deckSkipBurst, timestampMs: now - 15_000),
            SmartNowSignal(kind: .deckSkipBurst, timestampMs: now - 5_000),
            SmartNowSignal(kind: .editAbandoned, timestampMs: now - 20_000)
        ]
        let result = SmartNowEngine.assess(SmartNowInput(signals: signals, nowMs: now, hour: 15))
        XCTAssertEqual(result.mood, .tense)
        XCTAssertEqual(result.dominantFeature, .deckSkipBurst)
        XCTAssertTrue(result.reasons.first?.contains("连跳") ?? false)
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

    func testTabPingPongRequiresSamePair4SwitchesWithin10SecondsWithoutInteractionAnd30sCooldown() {
        let state = makeTestState()
        let t0: Int64 = 1_800_000_000_000

        // 正常逛各页面，绝不产生 quickSwitch
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0)
        state.smartRecordTabSwitch(from: "habits", to: "anchors", nowMs: t0 + 1_000)
        state.smartRecordTabSwitch(from: "anchors", to: "plans", nowMs: t0 + 2_000)
        XCTAssertFalse(state.smartSignals.contains { $0.kind == .quickSwitch })

        // 停留 > 2.2s 的正常阅读切换也不记乒乓折返
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 10_000)
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 13_000)
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 16_000)
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 19_000)
        XCTAssertFalse(state.smartSignals.contains { $0.kind == .quickSwitch })

        // 10 秒内同对每跳 <2.2s 往返 >= 4 次且零交互才记 1 次犹豫
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 30_000)
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 31_000)
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 32_000)
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 33_000)
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .quickSwitch }.count, 1)

        // 30 秒冷却期内再次快速切换不刷屏
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 40_000)
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 41_000)
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 42_000)
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 43_000)
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .quickSwitch }.count, 1)

        // 过冷却期后若有交互打断也不误记
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 70_000)
        state.smartMarkUserInteraction()
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 71_000)
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: t0 + 72_000)
        state.smartRecordTabSwitch(from: "habits", to: "plans", nowMs: t0 + 73_000)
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

    // MARK: - 此刻相关性评分引擎、锚点匹配、跳过/撤回与零假理由

    func testAnchorCycleDistanceAndRoughWindowScoring() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }
        for anchor in state.anchors { state.deleteAnchor(id: anchor.id) }

        // 固定一个周三上午 08:30 的测试时刻
        let cal = Calendar.current
        let now = cal.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 8, minute: 30))!
        let crossMidnightNow = cal.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 23, minute: 50))!

        let nearClockAnchor = state.addAnchor(
            name: "晨间喝水",
            triggerTime: "08:45",
            repeatCycle: .daily,
            triggerTrack: .timedClock
        )!
        let roughMorningAnchor = state.addAnchor(
            name: "落床踩地",
            triggerTime: "",
            repeatCycle: .weekdays,
            triggerTrack: .lifeCue,
            lifeCueAction: "双脚踩地之后",
            roughWindow: .morning
        )!
        let nightOffAnchor = state.addAnchor(
            name: "睡前合书",
            triggerTime: "21:30",
            repeatCycle: .daily,
            triggerTrack: .timedClock
        )!
        let weekendAnchor = state.addAnchor(
            name: "周末散步",
            triggerTime: "08:35",
            repeatCycle: .weekends,
            triggerTrack: .timedClock
        )!
        let crossMidnightAnchor = state.addAnchor(
            name: "零点静心",
            triggerTime: "00:10",
            repeatCycle: .daily,
            triggerTrack: .timedClock
        )!

        // 周期与跨午夜分钟差校验
        XCTAssertTrue(roughMorningAnchor.matchesCycle(on: now, calendar: cal))
        XCTAssertFalse(weekendAnchor.matchesCycle(on: now, calendar: cal))
        XCTAssertNil(roughMorningAnchor.minutesDistanceToTrigger(from: now, calendar: cal))
        XCTAssertEqual(nearClockAnchor.minutesDistanceToTrigger(from: now, calendar: cal), 15)
        XCTAssertEqual(crossMidnightAnchor.minutesDistanceToTrigger(from: crossMidnightNow, calendar: cal), 20)

        let todayDeskKey = GentleCompanionEngine.formatLocalDayKey(ms(Date()))
        let pNear = state.addPlan(name: "近点愿望", isEasyToHandle: true, deskDateKey: todayDeskKey)!
        let pRough = state.addPlan(name: "晨起动作愿望", isEasyToHandle: true, deskDateKey: todayDeskKey)!
        let pNight = state.addPlan(name: "睡前愿望", isEasyToHandle: true, deskDateKey: todayDeskKey)!
        let pWeekend = state.addPlan(name: "周末愿望", isEasyToHandle: true, deskDateKey: todayDeskKey)!
        for p in [pNear, pRough, pNight, pWeekend] {
            if let idx = state.plans.firstIndex(where: { $0.id == p.id }) {
                state.plans[idx].actionAbilityTiny = true
                state.plans[idx].lastTouchedAtMs = nil
            }
        }
        state.rebuildCaches()
        state.togglePlanAnchorBinding(anchorId: nearClockAnchor.id, planId: pNear.id)
        state.togglePlanAnchorBinding(anchorId: roughMorningAnchor.id, planId: pRough.id)
        state.togglePlanAnchorBinding(anchorId: nightOffAnchor.id, planId: pNight.id)
        state.togglePlanAnchorBinding(anchorId: weekendAnchor.id, planId: pWeekend.id)

        let queue = state.smartNextActionQueue(now: now)
        let ids = queue.compactMap(\.targetId)
        XCTAssertEqual(ids, [pNear.id, pRough.id, pWeekend.id, pNight.id])

        let nearItem = queue.first { $0.targetId == pNear.id }
        let roughItem = queue.first { $0.targetId == pRough.id }
        let nightItem = queue.first { $0.targetId == pNight.id }
        let weekendItem = queue.first { $0.targetId == pWeekend.id }

        XCTAssertEqual(nearItem?.reasonBadge, "此刻锚点 · 08:45")
        XCTAssertEqual(roughItem?.reasonBadge, "晨起锚点")
        XCTAssertEqual(roughItem?.contextLine, "接在「双脚踩地之后」后")
        XCTAssertNil(nightItem?.reasonBadge)
        XCTAssertEqual(nightItem?.relevanceScore, -22)
        XCTAssertNil(weekendItem?.reasonBadge)
        XCTAssertEqual(weekendItem?.relevanceScore, 0)
    }

    func testUrgentPlansBuiltinHabitDemotionAndLowMotivation() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let cal = Calendar.current
        var nowComps = cal.dateComponents([.year, .month, .day], from: Date())
        nowComps.hour = 14
        nowComps.minute = 0
        let now = cal.date(from: nowComps)!
        let todayDeskKey = GentleCompanionEngine.formatLocalDayKey(ms(now))
        let yesterdayMs = ms(now.addingTimeInterval(-86_400))

        // 手动写入一个内置习惯（模拟种子）+ 一个普通核心习惯
        let builtinHabit = HabitItem(
            id: HabitItem.builtinCelebrateId,
            name: "每次小步完成立刻庆祝",
            status: .active,
            isPinned: false,
            isCoreHabit: true
        )
        let normalCoreHabit = state.addHabit(name: "睡前伸展", isCoreHabit: true, rhythm: .dailyGentle)!
        state.habits.append(builtinHabit)

        let urgentPlan = state.addPlan(
            name: "逾期重点愿望",
            dueDateMs: yesterdayMs,
            isMainContradiction: true,
            isEasyToHandle: true,
            deskDateKey: todayDeskKey
        )!
        let normalPlan = state.addPlan(name: "普通愿望", isEasyToHandle: true, deskDateKey: todayDeskKey)!
        let lowMotivationPlan = state.addPlan(name: "无感愿望", isEasyToHandle: true, deskDateKey: todayDeskKey)!
        for pid in [urgentPlan.id, normalPlan.id, lowMotivationPlan.id] {
            if let idx = state.plans.firstIndex(where: { $0.id == pid }) {
                state.plans[idx].actionAbilityTiny = true
                state.plans[idx].lastTouchedAtMs = nil
            }
        }
        if let idx = state.plans.firstIndex(where: { $0.id == lowMotivationPlan.id }) {
            state.plans[idx].motivationLevel = .low
        }
        state.rebuildCaches()

        let queue = state.smartNextActionQueue(now: now)
        let urgentAction = queue.first { $0.targetId == urgentPlan.id }!
        let normalAction = queue.first { $0.targetId == normalPlan.id }!
        let lowMotAction = queue.first { $0.targetId == lowMotivationPlan.id }!
        let coreHabitAction = queue.first { $0.targetId == normalCoreHabit.id }!
        let builtinAction = queue.first { $0.targetId == builtinHabit.id }!

        XCTAssertGreaterThan(urgentAction.relevanceScore, coreHabitAction.relevanceScore)
        XCTAssertEqual(urgentAction.reasonBadge, "已逾期")
        XCTAssertGreaterThan(coreHabitAction.relevanceScore, builtinAction.relevanceScore)
        XCTAssertEqual(builtinAction.relevanceScore, -25)
        XCTAssertLessThan(lowMotAction.relevanceScore, normalAction.relevanceScore)
        XCTAssertEqual(lowMotAction.relevanceScore, -45)
    }

    func testOverloadedMoodGrantsLightActionBonusAndCapsCuratedRoundAtThree() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let cal = Calendar.current
        var nowComps = cal.dateComponents([.year, .month, .day], from: Date())
        nowComps.hour = 14
        nowComps.minute = 0
        let now = cal.date(from: nowComps)!
        let todayDeskKey = GentleCompanionEngine.formatLocalDayKey(ms(now))
        state.setDailyEnergyLevel(.light)
        // 摆 6 个今日小木盘愿望触发 .overloaded
        for idx in 1...5 {
            let p = state.addPlan(
                name: "常规任务 \(idx)",
                isEasyToHandle: false,
                deskDateKey: todayDeskKey,
                dewdropSize: .deep
            )!
            if let i = state.plans.firstIndex(where: { $0.id == p.id }) {
                state.plans[i].isEasyToHandle = false
                state.plans[i].actionAbilityTiny = false
                state.plans[i].dewdropSize = .deep
                state.plans[i].lastTouchedAtMs = nil
            }
        }
        let lightPlan = state.addPlan(
            name: "超轻小步",
            isEasyToHandle: true,
            deskDateKey: todayDeskKey,
            dewdropSize: .light
        )!
        if let i = state.plans.firstIndex(where: { $0.id == lightPlan.id }) {
            state.plans[i].actionAbilityTiny = true
            state.plans[i].lastTouchedAtMs = nil
        }
        state.rebuildCaches()

        let assessment = state.smartCurrentAssessment(nowMs: ms(now))
        XCTAssertEqual(assessment.mood, .overloaded)

        let round = state.smartCuratedNowRound(batchOffset: 0, now: now)
        XCTAssertEqual(round.limit, 3)
        XCTAssertEqual(round.items.count, 3)
        XCTAssertEqual(round.items.first?.targetId, lightPlan.id)
        XCTAssertEqual(round.items.first?.reasonBadge, "最轻一步")
    }

    func testDeferUndoAndCrossDayResetMemory() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let cal = Calendar.current
        var day1Comps = cal.dateComponents([.year, .month, .day], from: Date())
        day1Comps.hour = 14
        day1Comps.minute = 0
        let day1 = cal.date(from: day1Comps)!
        let yesterday = cal.date(byAdding: .day, value: -1, to: day1)!
        let tomorrow = cal.date(byAdding: .day, value: 1, to: day1)!

        let p1 = state.addPlan(name: "置顶愿望", isEasyToHandle: true)!
        let p2 = state.addPlan(name: "普通愿望", isEasyToHandle: true)!
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: p1.id)
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: p2.id)
        if let idx = state.plans.firstIndex(where: { $0.id == p1.id }) {
            state.plans[idx].isPinned = true
        }
        let h1 = state.addHabit(name: "置顶习惯", rhythm: .dailyGentle)!
        if let hIdx = state.habits.firstIndex(where: { $0.id == h1.id }) {
            state.habits[hIdx].isPinned = true
        }
        state.rebuildCaches()

        // 模拟昨天跳过 P1：今天拉取队列时跨天自动清空，绝不沿用昨天跳过记录
        state.smartDeferAction(id: "plan_\(p1.id)", now: yesterday)
        let freshTodayQueue = state.smartNextActionQueue(now: day1)
        XCTAssertEqual(freshTodayQueue.first?.targetId, p1.id)

        // 今天跳过 P1 后沉底
        state.smartDeferAction(id: "plan_\(p1.id)", now: day1)
        let deferredQueue = state.smartNextActionQueue(now: day1)
        XCTAssertEqual(deferredQueue.last?.targetId, p1.id)
        XCTAssertLessThan(deferredQueue.last!.relevanceScore, 0)

        // 撤回跳过后回到首位
        state.smartUndoDeferAction(id: "plan_\(p1.id)", now: day1)
        let undoneQueue = state.smartNextActionQueue(now: day1)
        XCTAssertEqual(undoneQueue.first?.targetId, p1.id)

        // 今天跳过置顶习惯 h1，次日传入 tomorrow 时自动失效恢复正分
        state.smartDeferAction(id: "habit_\(h1.id)", now: day1)
        XCTAssertLessThan(state.smartNextActionQueue(now: day1).first { $0.targetId == h1.id }!.relevanceScore, 0)
        XCTAssertGreaterThan(state.smartNextActionQueue(now: tomorrow).first { $0.targetId == h1.id }!.relevanceScore, 0)
    }

    func testSubStepContextLineNoDuplicateAndZeroFakeReasonBadgeAndHourLearning() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let cal = Calendar.current
        let now = cal.date(from: DateComponents(year: 2026, month: 4, day: 15, hour: 8, minute: 30))!

        // 大愿望子步：contextLine 只显示步骤进度，不再拼接“来自 · 父愿望”（addSubPlan 默认新添在前，先建后续步再建第 1 步）
        let parentPlan = state.addPlan(name: "整理全年相册", isEasyToHandle: true)!
        _ = state.addSubPlan(parentId: parentPlan.id, name: "新建精选相册")!
        let s1 = state.addSubPlan(parentId: parentPlan.id, name: "删 1 张模糊照")!
        _ = state.placePlanOnTodayDesk(id: parentPlan.id)

        // 纯普通空白愿望：零假理由胶囊
        let plainPlan = state.addPlan(name: "普通小愿望", isEasyToHandle: true)!
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: plainPlan.id)
        if let idx = state.plans.firstIndex(where: { $0.id == plainPlan.id }) {
            state.plans[idx].lastTouchedAtMs = nil
        }
        state.rebuildCaches()

        // 习惯打卡时段学习：3 次 8 点左右打卡命中“常在这个点做”，2 次不足不给分
        let h1Time = cal.date(from: DateComponents(year: 2026, month: 4, day: 12, hour: 8, minute: 15))!
        let h2Time = cal.date(from: DateComponents(year: 2026, month: 4, day: 13, hour: 8, minute: 40))!
        let h3Time = cal.date(from: DateComponents(year: 2026, month: 4, day: 14, hour: 9, minute: 10))!
        let learnedHabit = HabitItem(
            name: "晨间读一页",
            status: .active,
            totalDays: 3,
            completionHistory: [ms(h1Time), ms(h2Time), ms(h3Time)],
            rhythm: .freeform
        )
        let shortHistoryHabit = HabitItem(
            name: "两次习惯",
            status: .active,
            totalDays: 2,
            completionHistory: [ms(h1Time), ms(h2Time)],
            rhythm: .freeform
        )
        state.habits.append(contentsOf: [learnedHabit, shortHistoryHabit])

        let queue = state.smartNextActionQueue(now: now)
        let subAction = queue.first { $0.targetId == s1.id }
        XCTAssertEqual(subAction?.title, "整理全年相册")
        XCTAssertEqual(subAction?.tinyStep, "删 1 张模糊照")
        XCTAssertEqual(subAction?.contextLine, "第 1/2 步")
        XCTAssertFalse(subAction?.contextLine.contains("来自") ?? true)

        let plainAction = queue.first { $0.targetId == plainPlan.id }
        XCTAssertNil(plainAction?.reasonBadge)
        XCTAssertEqual(plainAction?.relevanceScore, 0)

        let learnedAction = queue.first { $0.targetId == learnedHabit.id }
        XCTAssertEqual(learnedAction?.reasonBadge, "常在这个点做")
        XCTAssertEqual(learnedAction?.relevanceScore, 14)

        let shortAction = queue.first { $0.targetId == shortHistoryHabit.id }
        XCTAssertNil(shortAction?.reasonBadge)
        XCTAssertEqual(shortAction?.relevanceScore, 0)
    }

    func testChineseTextRoughWindowInferenceAndBreathBarScopePriority() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }
        for anchor in state.anchors { state.deleteAnchor(id: anchor.id) }

        // 明确中文时段词解析，无时段词严格返回 nil（零猜测兜底）
        XCTAssertEqual(AnchorItem.inferRoughWindow(fromText: "下午休息放松"), .noon)
        XCTAssertEqual(AnchorItem.inferRoughWindow(fromText: "下班做地铁"), .evening)
        XCTAssertEqual(AnchorItem.inferRoughWindow(fromText: "睡觉前"), .night)
        XCTAssertEqual(AnchorItem.inferRoughWindow(fromText: "早上做地铁"), .morning)
        XCTAssertNil(AnchorItem.inferRoughWindow(fromText: "喝口水"))

        let cal = Calendar.current
        var nowComps = cal.dateComponents([.year, .month, .day], from: Date())
        nowComps.hour = 15
        nowComps.minute = 0
        let at15 = cal.date(from: nowComps)!
        let todayDeskKey = GentleCompanionEngine.formatLocalDayKey(ms(at15))

        // 习惯页：绑定无固定时钟的纯动作锚点「下午休息放松」
        let afternoonAnchor = state.addAnchor(
            name: "下午休息放松",
            triggerTime: "",
            repeatCycle: .daily,
            triggerTrack: .lifeCue,
            lifeCueAction: "下午休息放松"
        )!
        XCTAssertEqual(afternoonAnchor.inferredRoughWindow, .noon)

        let relaxHabit = state.addHabit(name: "减负", rhythm: .freeform)!
        state.toggleHabitAnchorBinding(anchorId: afternoonAnchor.id, habitId: relaxHabit.id)

        // 普通今日愿望（未设到期日）
        let normalPlan = state.addPlan(name: "反重力拼车", isEasyToHandle: true, deskDateKey: todayDeskKey)!
        if let idx = state.plans.firstIndex(where: { $0.id == normalPlan.id }) {
            state.plans[idx].lastTouchedAtMs = nil
        }
        state.rebuildCaches()

        // 15:00 在习惯页：优先推命中「午后锚点」的「减负」习惯
        let habitPagePick = state.smartBreathBarAction(for: .habits, now: at15)
        XCTAssertEqual(habitPagePick.targetId, relaxHabit.id)
        XCTAssertEqual(habitPagePick.reasonBadge, "午后锚点")

        // 15:00 在愿望页：本页优先推「反重力拼车」愿望
        let planPagePick = state.smartBreathBarAction(for: .plans, now: at15)
        XCTAssertEqual(planPagePick.targetId, normalPlan.id)

        // 当愿望设为「今日到期」（score >= 46 且高于习惯分）：即使在习惯页也跨页及时提醒
        if let idx = state.plans.firstIndex(where: { $0.id == normalPlan.id }) {
            state.plans[idx].dueDateMs = ms(at15)
        }
        state.rebuildCaches()
        let urgentCrossPick = state.smartBreathBarAction(for: .habits, now: at15)
        XCTAssertEqual(urgentCrossPick.targetId, normalPlan.id)
        XCTAssertEqual(urgentCrossPick.reasonBadge, "今日到期")
    }

    func testSmartNowContextLineDoesNotBorrowAnchorNameAsCue() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }
        for anchor in state.anchors { state.deleteAnchor(id: anchor.id) }

        let cal = Calendar.current
        var nowComps = cal.dateComponents([.year, .month, .day], from: Date())
        nowComps.hour = 21
        nowComps.minute = 50
        let now = cal.date(from: nowComps)!
        let todayKey = GentleCompanionEngine.formatLocalDayKey(ms(now))

        let timedNoCue = state.addAnchor(
            name: "睡觉前",
            triggerTime: "22:00",
            repeatCycle: .daily,
            triggerTrack: .timedClock,
            lifeCueAction: nil
        )!
        let plan = state.addPlan(name: "涂护手霜", isEasyToHandle: true, deskDateKey: todayKey)!
        if let idx = state.plans.firstIndex(where: { $0.id == plan.id }) {
            state.plans[idx].actionAbilityTiny = true
        }
        state.togglePlanAnchorBinding(anchorId: timedNoCue.id, planId: plan.id)

        let queue = state.smartNextActionQueue(now: now)
        let item = queue.first { $0.targetId == plan.id }
        XCTAssertNotNil(item)
        XCTAssertFalse(item?.contextLine.contains("接在「睡觉前」后") ?? true)
        XCTAssertEqual(item?.contextLine, "锚点 22:00 · 睡觉前")
    }

    // MARK: - Build 19 下一代智能感知：在线校准、作息基线、空看/连跳/掌控信号、打扰偏好联动

    func testOnlineCalibrationAttenuatesFalsePositiveAndResetsOnClear() {
        let state = makeTestState()
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        let t0 = ms(base)
        // 制造一次高置信多维紧绷
        state.smartRecord(.deckSkipBurst, nowMs: t0 - 10_000)
        state.smartRecord(.deckSkipBurst, nowMs: t0 - 5_000)
        state.smartRecord(.editAbandoned, nowMs: t0 - 3_000)
        XCTAssertEqual(state.smartCurrentAssessment(nowMs: t0).mood, .tense)

        // 用户点「平稳」纠偏：主导维度权重大幅下调，个人门槛上移
        state.smartCheckIn(.calm, now: base)
        let calAfter = state.smartSensingCalibration
        XCTAssertLessThan(calAfter.weight(for: .deckSkipBurst), 0.85)
        XCTAssertEqual(calAfter.personalThresholdOffset, SmartSensingCalibration.falsePositiveStep)
        XCTAssertEqual(calAfter.falsePositiveCount, 1)

        // 清空本机记录一键重置校准与基线
        state.clearSmartSignals()
        let calReset = state.smartSensingCalibration
        XCTAssertEqual(calReset.falsePositiveCount, 0)
        XCTAssertEqual(calReset.personalThresholdOffset, 0)
        XCTAssertEqual(calReset.weight(for: .deckSkipBurst), 1.0)
    }

    func testPersonalRhythmBaselineRequires3DaysAndShiftsLateNightWindow() {
        let cal = Calendar.current
        let today = cal.date(from: DateComponents(year: 2026, month: 6, day: 10, hour: 23, minute: 20))!
        let todayMs = ms(today)

        // 仅 2 天历史：严格返回 nil（零兜底造假）
        let twoDaysSignals = [
            SmartNowSignal(kind: .appOpened, timestampMs: ms(cal.date(byAdding: .day, value: -1, to: today)!)),
            SmartNowSignal(kind: .appOpened, timestampMs: ms(cal.date(byAdding: .day, value: -2, to: today)!))
        ]
        XCTAssertNil(SmartNowEngine.computePersonalRhythmBaseline(signals: twoDaysSignals, shineRecords: [], nowMs: todayMs))

        // 满 3 天 23:20 正常活跃（无疲惫自述）：自适应延后晚间起点，23:20 不再误切低电量
        let threeDaysSignals = [
            SmartNowSignal(kind: .actionCompleted, timestampMs: ms(cal.date(byAdding: .day, value: -1, to: today)!)),
            SmartNowSignal(kind: .actionCompleted, timestampMs: ms(cal.date(byAdding: .day, value: -2, to: today)!)),
            SmartNowSignal(kind: .actionCompleted, timestampMs: ms(cal.date(byAdding: .day, value: -3, to: today)!))
        ]
        let baseline = SmartNowEngine.computePersonalRhythmBaseline(signals: threeDaysSignals, shineRecords: [], nowMs: todayMs)
        XCTAssertNotNil(baseline)
        XCTAssertEqual(baseline?.sampleDays, 3)
        XCTAssertGreaterThan(baseline?.adaptiveLateNightStartMinute ?? 0, 23 * 60 + 20)

        let nightOwlAssess = SmartNowEngine.assess(SmartNowInput(
            signals: threeDaysSignals,
            nowMs: todayMs,
            hour: 23,
            minute: 20,
            rhythmBaseline: baseline
        ))
        XCTAssertEqual(nightOwlAssess.mood, .calm)
        XCTAssertFalse(nightOwlAssess.suggestAutoLowEnergy)
    }

    func testBackgroundEmptyReopenAndDeckSkipAndAgencyFlow() {
        let state = makeTestState()
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)

        // 前台停留 8 秒无交互切后台 -> 记 1 次 emptyReopen
        state.smartRecordAppForeground(now: t0)
        state.smartRecordAppBackground(now: t0.addingTimeInterval(8))
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .emptyReopen }.count, 1)

        // 若期间有有效交互再切后台 -> 绝不误记 emptyReopen
        state.smartRecordAppForeground(now: t0.addingTimeInterval(25))
        state.smartMarkUserInteraction()
        state.smartRecordAppBackground(now: t0.addingTimeInterval(33))
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .emptyReopen }.count, 1)

        // 此刻连跳 3 次「稍后再看」 -> 记 1 次 deckSkipBurst
        state.smartRecordDeckSkip(nowMs: ms(t0.addingTimeInterval(50)))
        state.smartRecordDeckSkip(nowMs: ms(t0.addingTimeInterval(55)))
        state.smartRecordDeckSkip(nowMs: ms(t0.addingTimeInterval(60)))
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .deckSkipBurst }.count, 1)

        // 主动整理拆步注入正向掌控流
        state.smartRecordAgencyFlow(nowMs: ms(t0.addingTimeInterval(65)))
        XCTAssertEqual(state.smartSignals.filter { $0.kind == .agencyFlow }.count, 1)
    }

    func testQuietLevelLinkageSuppressesAutoTensionInQuietMode() {
        let now: Int64 = 1_800_000_000_000
        let signals = [
            SmartNowSignal(kind: .deckSkipBurst, timestampMs: now - 10_000),
            SmartNowSignal(kind: .cancelledAction, timestampMs: now - 5_000),
            SmartNowSignal(kind: .editAbandoned, timestampMs: now - 3_000)
        ]

        let gentle = SmartNowEngine.assess(SmartNowInput(signals: signals, nowMs: now, hour: 15, quietLevel: 0, smartNudgeEnabled: true))
        XCTAssertEqual(gentle.mood, .tense)

        // 仅关键时（quietLevel = 2）：门槛抬升 +14
        let criticalOnly = SmartNowEngine.assess(SmartNowInput(signals: signals, nowMs: now, hour: 15, quietLevel: 2, smartNudgeEnabled: true))
        XCTAssertEqual(criticalOnly.effectiveTenseThreshold, SmartNowEngine.tenseThreshold + 14)

        // 保持安静：绝不从后台行为误判紧绷
        let silenced = SmartNowEngine.assess(SmartNowInput(signals: signals, nowMs: now, hour: 15, quietLevel: 4, smartNudgeEnabled: false))
        XCTAssertEqual(silenced.mood, .calm)
        XCTAssertEqual(silenced.tensionScore, 0)
    }
}
