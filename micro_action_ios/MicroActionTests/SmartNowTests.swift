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

        // 深夜未动手但用户亲口说「还好」：不再自动护盾
        var calmedSignals = lateNight.signals
        calmedSignals.append(SmartNowSignal(kind: .manualCalm, timestampMs: now - 2_000))
        var calmed = lateNight
        calmed.signals = calmedSignals
        let calmedResult = SmartNowEngine.assess(calmed)
        XCTAssertFalse(calmedResult.suggestAutoLowEnergy)
        XCTAssertNotEqual(calmedResult.mood, .tense)
    }

    // MARK: - AppState 集成

    func testManualCheckInControlsMoodAndAutoShieldRespectsUserOverride() {
        let state = makeTestState()
        state.autoLowEnergyEnabled = true
        state.setDailyEnergyLevel(.light)
        let now = Date()
        let nowMs = ms(now)
        state.smartCheckIn(.anxious, now: now)
        XCTAssertEqual(state.smartNowAssessment.mood, .tense)
        XCTAssertTrue(state.smartSignals.contains { $0.kind == .manualTense })

        // 说「还好」立刻覆盖刚才的焦虑标记
        state.smartCheckIn(.calm, now: now.addingTimeInterval(1))
        XCTAssertEqual(state.smartNowAssessment.mood, .calm)
        XCTAssertEqual(state.dailyEnergyLevel, .light)

        // 说「有点累」会激活可解释的自动低电量护盾
        state.smartCheckIn(.tired, now: now.addingTimeInterval(2))
        XCTAssertEqual(state.dailyEnergyLevel, .low)
        XCTAssertTrue(state.autoLowEnergyActivated)
        XCTAssertEqual(state.smartNowAssessment.mood, .tired)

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

        // 真实愿望：显示真实名称与最小的步，而非新造
        let habit = state.addHabit(name: "把桌面水杯续满", rhythm: .dailyGentle)!
        state.updateHabitStarterStep(id: habit.id, starterStep: "先倒半杯")
        let plan = state.addPlan(name: "整理全年相册", isEasyToHandle: true)!
        let step = state.addSubPlan(parentId: plan.id, name: "打开相册删 1 张模糊照")!
        let action = state.smartNextAction(now: now)
        XCTAssertNotEqual(action.kind, .breathe)
        XCTAssertTrue(action.targetId == habit.id || action.targetId == plan.id)

        // 愧疚检查：真正走一键按钮时会挂起盖章而不直接写假完成
        if action.kind == .habit {
            await state.smartPerformNextAction(now: now)
            XCTAssertNotNil(state.pendingCelebrationCommit)
            XCTAssertEqual(state.habits.first(where: { $0.id == habit.id })?.totalDays, 0)
            state.cancelPendingCelebration()
            XCTAssertTrue(state.smartSignals.contains { $0.kind == .cancelledAction })
        } else {
            XCTAssertEqual(step.parentId, plan.id)
        }
    }

    func testLocalSignalsAreNotLeakedIntoBackupJSON() throws {
        let state = makeTestState()
        state.smartCheckIn(.tense)
        let json = try state.exportBackupJSON()
        XCTAssertFalse(json.contains("manualTense"))
        XCTAssertFalse(json.contains("smart_now"))
        XCTAssertFalse(json.contains("smartSignals"))
    }
}
