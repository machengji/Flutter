import XCTest
@testable import MicroActionApp

@MainActor
final class Build24VisualAndMoodTests: XCTestCase {
    private func makeTestState() -> AppState {
        let id = UUID().uuidString
        let tempDir = FileManager.default.temporaryDirectory
        let storeURL = tempDir.appendingPathComponent("b24_store_\(id).json")
        let journalURL = tempDir.appendingPathComponent("b24_journal_\(id).json")
        let suiteName = "com.microaction.build24tests.\(id)"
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

    func testSmartEmotionCheckInMapsAllFiveWeatherArtAndSceneAssets() {
        let expectedIcons: Set<String> = [
            "EmotionWeatherIconCalm",
            "EmotionWeatherIconTense",
            "EmotionWeatherIconAnxious",
            "EmotionWeatherIconSad",
            "EmotionWeatherIconTired"
        ]
        let expectedScenes: Set<String> = [
            "EmotionWeatherSceneCalm",
            "EmotionWeatherSceneTense",
            "EmotionWeatherSceneAnxious",
            "EmotionWeatherSceneSad",
            "EmotionWeatherSceneTired"
        ]

        let icons = Set(SmartEmotionCheckIn.allCases.map(\.weatherArtIconName))
        let scenes = Set(SmartEmotionCheckIn.allCases.map(\.weatherSceneAssetName))
        let analyticsIcons = Set(SmartEmotionCheckIn.allCases.map(\.analyticsArtIconName))

        XCTAssertEqual(icons, expectedIcons)
        XCTAssertEqual(analyticsIcons, expectedIcons)
        XCTAssertEqual(scenes, expectedScenes)
        XCTAssertEqual(FusedNowChannel.now.rawValue, "顺手做")
        XCTAssertEqual(FusedNowDeckFilter.recommended.rawValue, "顺手推荐")
    }

    func testHabitMomentSnapshotPrioritizesCurrentWindowCapsAtThreeAndRetiresDoneHabits() {
        let state = makeTestState()
        let cal = Calendar.current
        let morningNow = cal.date(from: DateComponents(year: 2026, month: 6, day: 18, hour: 8, minute: 30))!
        let todayMs = Int64(morningNow.timeIntervalSince1970 * 1000)

        let hMorning = HabitItem(id: "h-morning", name: "喝温水", isCoreHabit: true, gentleBaselineStep: "先抿两口温水")
        let hNoon = HabitItem(id: "h-noon", name: "午间起身伸展")
        let hDone = HabitItem(id: "h-done", name: "早间整理桌面", completionHistory: [todayMs])
        let hUnbound = HabitItem(id: "h-unbound", name: "随手记一句")

        state.habits = [hMorning, hNoon, hDone, hUnbound]
        state.anchors = [
            AnchorItem(
                id: "a-morning",
                name: "烧好热水时",
                triggerTime: "08:40",
                habitIds: [hMorning.id, hDone.id],
                triggerTrack: .lifeCue,
                lifeCueAction: "按下热水壶开关后",
                roughWindow: .morning
            ),
            AnchorItem(
                id: "a-noon",
                name: "午饭后散步",
                triggerTime: "12:30",
                habitIds: [hNoon.id],
                triggerTrack: .lifeCue,
                lifeCueAction: "放下筷子后",
                roughWindow: .noon
            )
        ]

        let snapshot = state.habitMomentSnapshot(at: morningNow, calendar: cal)
        XCTAssertEqual(snapshot.currentWindow, .morning)
        XCTAssertEqual(snapshot.featuredGroups.map(\.anchor.id), ["a-morning"])
        XCTAssertEqual(snapshot.featuredGroups.first?.pendingHabits.map(\.id), ["h-morning"])
        XCTAssertEqual(snapshot.otherWindowGroups.map(\.anchor.id), ["a-noon"])
        XCTAssertEqual(snapshot.todayCompletedHabits.map(\.id), ["h-done"])
        XCTAssertEqual(snapshot.unboundPendingHabits.map(\.id), ["h-unbound"])
        XCTAssertEqual(snapshot.lowEnergyFocus?.habit.id, "h-morning")
        XCTAssertEqual(snapshot.lowEnergyFocus?.anchor?.id, "a-morning")
    }

    func testHabitMomentSnapshotZeroFakeColdStartAndUnboundLimit() {
        let state = makeTestState()
        let now = Date()
        state.habits = (1...5).map { idx in
            HabitItem(id: "h-\(idx)", name: "纯自由习惯 \(idx)")
        }
        state.anchors = []

        let snapshot = state.habitMomentSnapshot(at: now)
        XCTAssertFalse(snapshot.hasAnyAnchorWithActiveHabits)
        XCTAssertTrue(snapshot.featuredGroups.isEmpty)
        XCTAssertEqual(snapshot.coldStartPreviewHabits.count, 3)
        XCTAssertEqual(snapshot.unboundPendingHabits.count, 5)
    }

    func testMoodAnalyticsSnapshotZeroFakeDataAndAccurateCountsAcrossPeriods() {
        let state = makeTestState()
        let cal = Calendar.current
        let now = cal.date(from: DateComponents(year: 2026, month: 6, day: 18, hour: 19, minute: 0))!
        let dayMinus2 = cal.date(byAdding: .day, value: -2, to: now)!
        let dayMinus1 = cal.date(byAdding: .day, value: -1, to: now)!
        let dayMinus10 = cal.date(byAdding: .day, value: -10, to: now)!

        // 仅有后台非手选信号时严格零数据
        state.smartRecord(.appOpened, nowMs: Int64(now.timeIntervalSince1970 * 1000))
        let empty = state.moodAnalyticsSnapshot(for: .week, now: now)
        XCTAssertFalse(empty.hasAnyData)
        XCTAssertEqual(empty.dailyPoints.count, 7)
        XCTAssertEqual(empty.recordedDaysCount, 0)
        XCTAssertNil(empty.dominantEmotion)

        // 注入跨天真实手选心情 + 手记 + 变轻松记录
        state.smartCheckIn(.anxious, now: dayMinus10)
        state.smartCheckIn(.sad, now: dayMinus2)
        state.smartCheckIn(.calm, now: dayMinus1)

        let entry = MoodReliefJournalEntry(
            createdAtMs: Int64(dayMinus2.addingTimeInterval(3600).timeIntervalSince1970 * 1000),
            emotion: .sad,
            reasonTags: [.overwhelmed, .drained],
            reasonText: "事情积在一起",
            chosenStrategy: .tinyMicroStep,
            tinyAction: "先写第一行",
            linkedAssetKind: .immediateMicroStepDone,
            afterMood: .calm,
            afterUpdatedAtMs: Int64(dayMinus1.timeIntervalSince1970 * 1000)
        )
        state.moodJournalEntries = [entry]

        let weekSnap = state.moodAnalyticsSnapshot(for: .week, now: now)
        XCTAssertTrue(weekSnap.hasAnyData)
        XCTAssertEqual(weekSnap.dailyPoints.count, 7)
        XCTAssertEqual(weekSnap.recordedDaysCount, 2)
        XCTAssertEqual(weekSnap.rainToSunTransitions, 1)
        XCTAssertEqual(weekSnap.topReasons.count, 2)
        XCTAssertEqual(weekSnap.totalStrategyChosenCount, 1)
        XCTAssertEqual(weekSnap.totalStrategyImprovedCount, 1)

        let twoWeekSnap = state.moodAnalyticsSnapshot(for: .twoWeeks, now: now)
        XCTAssertEqual(twoWeekSnap.dailyPoints.count, 14)
        XCTAssertEqual(twoWeekSnap.recordedDaysCount, 3)

        let monthSnap = state.moodAnalyticsSnapshot(for: .month, now: now)
        XCTAssertEqual(monthSnap.dailyPoints.count, 30)
        XCTAssertEqual(monthSnap.recordedDaysCount, 3)
    }
}
