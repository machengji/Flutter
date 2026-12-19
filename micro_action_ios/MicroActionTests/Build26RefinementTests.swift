import XCTest
@testable import MicroActionApp

@MainActor
final class Build26RefinementTests: XCTestCase {
    private func makeTestState() -> AppState {
        let id = UUID().uuidString
        let tempDir = FileManager.default.temporaryDirectory
        let storeURL = tempDir.appendingPathComponent("b26_store_\(id).json")
        let journalURL = tempDir.appendingPathComponent("b26_journal_\(id).json")
        let suiteName = "com.microaction.build26tests.\(id)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        isolatedDefaults.removePersistentDomain(forName: suiteName)

        addTeardownBlock {
            isolatedDefaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: storeURL)
            try? FileManager.default.removeItem(at: journalURL)
        }

        return AppState(
            store: LocalStoreService(customURL: storeURL),
            defaults: isolatedDefaults,
            preloadNetwork: false,
            moodJournalStore: MoodJournalStoreService(customURL: journalURL)
        )
    }

    func testTogglePlanStatusCompletesImmediatelyWithoutDoubleCount() async {
        let state = makeTestState()
        let root = state.addPlan(name: "整理相册", isEasyToHandle: true)!
        let sub = state.addSubPlan(parentId: root.id, name: "删掉 1 张糊片")!

        await state.togglePlanStatus(id: sub.id)
        XCTAssertEqual(state.plans.first(where: { $0.id == sub.id })?.status, .completed)
        XCTAssertNil(state.pendingCelebrationCommit)
        XCTAssertEqual(state.activeCelebration?.initialStamped, true)
        XCTAssertEqual(state.shineRecords.count, 1)

        // 关海报或附带松弛签绝不重复落库计步
        state.confirmPendingCelebration(collectedFortuneId: "b26-f1")
        XCTAssertEqual(state.shineRecords.count, 1)
        XCTAssertTrue(state.collectedFortuneIds.contains("b26-f1"))
    }

    func testApplyDefaultRecommendedTomorrowIfEmptyNeverOverridesManualPick() {
        let state = makeTestState()
        let now = Date()
        for idx in 1...4 {
            let p = state.addPlan(name: "微步候选 \(idx)", isEasyToHandle: true)!
            state.updatePlanMotivation(id: p.id, level: .strong)
            if let i = state.plans.firstIndex(where: { $0.id == p.id }) {
                state.plans[i].actionAbilityTiny = true
            }
        }
        state.rebuildCaches()

        let autoFilled = state.applyDefaultRecommendedTomorrowIfEmpty(now: now)
        XCTAssertEqual(autoFilled, 3)
        XCTAssertEqual(state.tomorrowScheduledDeskPlans(for: now).count, 3)

        // 若已存在手选/已排项，再次调用绝不覆盖
        let secondCall = state.applyDefaultRecommendedTomorrowIfEmpty(now: now)
        XCTAssertEqual(secondCall, 0)
    }

    func testSmartNowSuppressesFalseTensionFromFewTabSwitchesAndHonorsAiVerdict() {
        let nowMs: Int64 = 1_750_000_000_000
        let mildSwitches = [
            SmartNowSignal(kind: .quickSwitch, timestampMs: nowMs - 10_000),
            SmartNowSignal(kind: .quickSwitch, timestampMs: nowMs - 20_000)
        ]
        let localRes = SmartNowEngine.assess(
            SmartNowInput(
                signals: mildSwitches,
                nowMs: nowMs,
                completedTodayCount: 1,
                hour: 14
            )
        )
        XCTAssertEqual(localRes.mood, .calm)

        let calmVerdict = AiBehaviorStateVerdict(
            mood: "calm",
            headline: "节奏挺平稳",
            subline: "继续按自己的步调慢慢来就好。",
            suppressBanner: true,
            evaluatedAtMs: nowMs
        )
        let fused = SmartNowEngine.assess(
            SmartNowInput(
                signals: [
                    SmartNowSignal(kind: .cancelledAction, timestampMs: nowMs - 5_000),
                    SmartNowSignal(kind: .cancelledAction, timestampMs: nowMs - 10_000),
                    SmartNowSignal(kind: .cancelledAction, timestampMs: nowMs - 15_000)
                ],
                nowMs: nowMs,
                completedTodayCount: 0,
                hour: 14,
                aiVerdict: calmVerdict
            )
        )
        XCTAssertTrue(fused.suppressBannerByAi)
        XCTAssertEqual(fused.mood, .calm)
    }

    func testParseAiBehaviorStateVerdictStrictValidation() throws {
        let service = DeepSeekService()
        let parsed = try service.parseAiBehaviorStateVerdict(
            """
            {"m":"calm","h":"状态挺稳","s":"刚刚只是在翻看整理，不用紧张。","x":true}
            """,
            evaluatedAtMs: 1_750_000_000_000
        )
        XCTAssertEqual(parsed.mood, "calm")
        XCTAssertEqual(parsed.headline, "状态挺稳")
        XCTAssertTrue(parsed.suppressBanner)

        XCTAssertThrowsError(
            try service.parseAiBehaviorStateVerdict(
                """
                {"m":"calm","h":"疑似焦虑症","s":"需要放松","x":false}
                """
            )
        )
    }

    func testLocalAnalyticsUsesPlainLanguagePhaseTitle() {
        let snap = LocalAnalyticsEngine.analyze(plans: [], habits: [], anchors: [], records: [])
        XCTAssertEqual(snap.phaseTitle, "随时可以从 1 小步开始")
        XCTAssertFalse(snap.phaseTitle.contains("丰茂期"))
        XCTAssertFalse(snap.phaseTitle.contains("舒展期"))
        XCTAssertFalse(snap.phaseTitle.contains("静栖期"))
    }

    func testPlanningExplorationWindowSuppressesQuickSwitchPenalty() {
        let state = makeTestState()
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        state.markPlanningExplorationActivity(nowMs: nowMs)
        state.smartRecordTabSwitch(from: "plans", to: "habits", nowMs: nowMs + 1_000)
        state.smartRecordTabSwitch(from: "habits", to: "anchors", nowMs: nowMs + 2_000)
        state.smartRecordTabSwitch(from: "anchors", to: "plans", nowMs: nowMs + 3_000)
        XCTAssertFalse(state.smartSignals.contains { $0.kind == .quickSwitch })
    }
}
