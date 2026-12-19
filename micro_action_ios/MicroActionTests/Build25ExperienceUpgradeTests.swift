import XCTest
@testable import MicroActionApp

@MainActor
final class Build25ExperienceUpgradeTests: XCTestCase {
    private func makeTestState() -> AppState {
        let id = UUID().uuidString
        let tempDir = FileManager.default.temporaryDirectory
        let storeURL = tempDir.appendingPathComponent("b25_store_\(id).json")
        let journalURL = tempDir.appendingPathComponent("b25_journal_\(id).json")
        let suiteName = "com.microaction.build25tests.\(id)"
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

    func testAddSubPlanAppendsInOrderAndSetFocusedSubPlanSwitchesHeroStep() {
        let state = makeTestState()
        let root = state.addPlan(name: "准备周末出行", isEasyToHandle: true)!
        let s1 = state.addSubPlan(parentId: root.id, name: "查车次")!
        let s2 = state.addSubPlan(parentId: root.id, name: "订住宿")!
        let s3 = state.addSubPlan(parentId: root.id, name: "列行李清单")!

        XCTAssertEqual(state.directSubPlans(of: root.id).map(\.id), [s1.id, s2.id, s3.id])
        XCTAssertEqual(state.todayDeskPresentation(for: state.plans.first(where: { $0.id == root.id })!).actionPlan.id, s1.id)

        state.setFocusedSubPlan(parentId: root.id, subPlanId: s3.id)
        XCTAssertEqual(state.directSubPlans(of: root.id).first?.id, s3.id)
        XCTAssertEqual(state.todayDeskPresentation(for: state.plans.first(where: { $0.id == root.id })!).actionPlan.id, s3.id)
    }

    func testSixEmotionSpectrumAndPositiveReasonTagSeparation() {
        XCTAssertEqual(SmartEmotionCheckIn.allCases, [.joyful, .calm, .tense, .anxious, .sad, .tired])
        XCTAssertTrue(SmartEmotionCheckIn.joyful.isPositive)
        XCTAssertTrue(SmartEmotionCheckIn.calm.isPositive)
        XCTAssertFalse(SmartEmotionCheckIn.tense.isPositive)
        XCTAssertFalse(SmartEmotionCheckIn.anxious.isPositive)
        XCTAssertFalse(SmartEmotionCheckIn.sad.isPositive)
        XCTAssertFalse(SmartEmotionCheckIn.tired.isPositive)

        let posTags = MoodReasonTag.tags(for: .joyful)
        let negTags = MoodReasonTag.tags(for: .sad)
        XCTAssertEqual(posTags.count, 6)
        XCTAssertEqual(negTags.count, 6)
        XCTAssertTrue(posTags.allSatisfy(\.isPositive))
        XCTAssertTrue(negTags.allSatisfy { !$0.isPositive })
        XCTAssertEqual(SmartEmotionCheckIn.analyticsOrderedCases.first, .joyful)
    }

    func testPositiveMoodJournalSavesAndCountsInAnalytics() {
        let state = makeTestState()
        let now = Date()
        state.smartCheckIn(.joyful, now: now)
        XCTAssertEqual(state.activeManualSmartCheckIn, .joyful)

        let entry = state.savePositiveMoodJournal(
            emotion: .joyful,
            reasonTags: [.smallWin, .tinyPleasure],
            noteText: "傍晚风很舒服，还喝到热拿铁",
            celebrationCue: "把这份轻盈留一秒",
            linkedAssetKind: .recordOnly,
            now: now
        )
        XCTAssertEqual(entry.emotion, .joyful)
        XCTAssertNil(state.pendingMoodReliefCelebration, "recordOnly 仅保存手记时绝不应触发庆祝海报")
        let snapshot = state.moodAnalyticsSnapshot(for: .week, now: now)
        XCTAssertGreaterThanOrEqual(snapshot.totalEmotionCount, 1)
        XCTAssertEqual(snapshot.distributions.first(where: { $0.emotion == .joyful })?.count, 1)
        XCTAssertEqual(snapshot.positiveReasons.first(where: { $0.tag == .smallWin })?.count, 1)
    }

    func testParseBirdCompanionAiReplyExtractsOptionalStepAndStripsTagLines() throws {
        let service = DeepSeekService()

        let pureChat = try service.parseBirdCompanionAiReply("听起来你今天真的挺开心的呀，是什么小事让你一下子松快了？")
        XCTAssertEqual(pureChat.replyText, "听起来你今天真的挺开心的呀，是什么小事让你一下子松快了？")
        XCTAssertNil(pureChat.suggestedStep)
        XCTAssertNil(pureChat.matchedPlanName)

        let withStep = try service.parseBirdCompanionAiReply("""
        这堆事挤一块确实让人发懵，先别急着一次想完。
        [STEP]先打开备忘录写下 1 个关键词
        [PLAN]整理桌面
        """)
        XCTAssertEqual(withStep.replyText, "这堆事挤一块确实让人发懵，先别急着一次想完。")
        XCTAssertEqual(withStep.suggestedStep, "先打开备忘录写下 1 个关键词")
        XCTAssertEqual(withStep.matchedPlanName, "整理桌面")
    }
}
