import XCTest
@testable import MicroActionApp

@MainActor
final class AppStateTests: XCTestCase {
    private func makeTestState() -> AppState {
        let id = UUID().uuidString
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("micro_action_test_\(id).json")
        let suiteName = "com.microaction.tests.\(id)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        isolatedDefaults.removePersistentDomain(forName: suiteName)
        addTeardownBlock {
            UserDefaults.standard.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempURL)
        }
        return AppState(
            store: LocalStoreService(customURL: tempURL),
            defaults: isolatedDefaults,
            preloadNetwork: false
        )
    }

    func testImmediateZeroMsCommitAndDismissNeverReverts() async {
        let state = makeTestState()
        let root = state.addPlan(name: "准备全面体检")!
        let sub1 = state.addSubPlan(parentId: root.id, name: "对比三家体检套餐")!
        let sub2 = state.addSubPlan(parentId: root.id, name: "预约周六上午体检")!

        // 子任务应自动前置到首页最上方，且保持录入正序
        let ordered = state.ongoingPlans
        XCTAssertEqual(ordered.first?.id, sub1.id)
        XCTAssertEqual(ordered[1].id, sub2.id)
        XCTAssertEqual(ordered.last?.id, root.id)
        XCTAssertEqual(sub1.groupColorIndex, sub2.groupColorIndex)

        // 0ms 立即落库：勾选瞬间即完成并写入 ShineRecord（isGrand 初始为 false）
        await state.togglePlanStatus(id: root.id)
        XCTAssertTrue(state.ongoingPlans.isEmpty)
        XCTAssertEqual(state.completedPlans.count, 3)
        XCTAssertEqual(state.shineRecords.count, 1)
        XCTAssertFalse(state.shineRecords[0].isGrand)
        XCTAssertNotNil(state.activeCelebration)
        XCTAssertEqual(state.activeCelebration?.stepNumberToday, 1)

        // 点 × 关闭庆祝卡绝不撤销任务完成与记录
        state.cancelPendingCelebration()
        XCTAssertNil(state.activeCelebration)
        XCTAssertEqual(state.completedPlans.count, 3)
        XCTAssertEqual(state.shineRecords.count, 1)
    }

    func testBatchStampUpgradeAndReplayDoesNotDuplicateRecord() async {
        let state = makeTestState()
        let p1 = state.addPlan(name: "整理桌面")!
        let p2 = state.addPlan(name: "喝一杯温水")!
        let anchor = state.addAnchor(name: "起床后", triggerTime: "08:00", repeatCycle: .daily)!
        state.bindPlanToAnchor(anchorId: anchor.id, planId: p1.id)
        state.bindPlanToAnchor(anchorId: anchor.id, planId: p2.id)

        await state.completeAllForAnchor(anchorId: anchor.id)
        XCTAssertEqual(state.shineRecords.count, 2)
        XCTAssertEqual(state.activeCelebration?.linkedShineRecordIds.count, 2)
        XCTAssertTrue(state.shineRecords.allSatisfy { !$0.isGrand })

        // 批量盖章升格所有关联 ShineRecord 为 isGrand = true
        let ids = state.activeCelebration?.linkedShineRecordIds ?? []
        state.confirmCelebrationStamp(linkedShineRecordIds: ids, isReplay: false)
        XCTAssertTrue(state.shineRecords.allSatisfy { $0.isGrand })

        // Replay 盖章绝不重复写入记录
        let countBefore = state.shineRecords.count
        state.confirmCelebrationStamp(linkedShineRecordIds: ids, isReplay: true)
        XCTAssertEqual(state.shineRecords.count, countBefore)
    }

    func testLayeredCelebrationRoutingAnd30sThrottle() {
        // 今日首胜 -> L2
        let firstWin = CelebrationLibrary.decideCelebrationRoute(
            CelebrationRouteInput(
                rhythmMode: .smart, sourceKind: .subStep, stepNumberToday: 1,
                previousTotalShine: 0, totalShineAfter: 1, isLastSubStep: false,
                habitTodayCountBefore: 0, msSinceLastCelebration: nil, explicitGrand: false
            )
        )
        XCTAssertEqual(firstWin.tier, .l2)

        // 30 秒内连打（第 2 步非里程碑）-> L1 节流
        let throttled = CelebrationLibrary.decideCelebrationRoute(
            CelebrationRouteInput(
                rhythmMode: .smart, sourceKind: .plan, stepNumberToday: 2,
                previousTotalShine: 1, totalShineAfter: 2, isLastSubStep: false,
                habitTodayCountBefore: 0, msSinceLastCelebration: 12_000, explicitGrand: false
            )
        )
        XCTAssertEqual(throttled.tier, .l1)

        // 今日第 3 步 -> L3 里程碑
        let daily3 = CelebrationLibrary.decideCelebrationRoute(
            CelebrationRouteInput(
                rhythmMode: .smart, sourceKind: .plan, stepNumberToday: 3,
                previousTotalShine: 2, totalShineAfter: 3, isLastSubStep: false,
                habitTodayCountBefore: 0, msSinceLastCelebration: 5_000, explicitGrand: false
            )
        )
        XCTAssertEqual(daily3.tier, .l3)
        XCTAssertEqual(daily3.milestoneLabel, "今日第 3 步")

        // 成长树 10 步生态里程碑 -> L3
        let eco10 = CelebrationLibrary.decideCelebrationRoute(
            CelebrationRouteInput(
                rhythmMode: .smart, sourceKind: .plan, stepNumberToday: 2,
                previousTotalShine: 9, totalShineAfter: 10, isLastSubStep: false,
                habitTodayCountBefore: 0, msSinceLastCelebration: 5_000, explicitGrand: false
            )
        )
        XCTAssertEqual(eco10.tier, .l3)
        XCTAssertEqual(eco10.milestoneLabel, "苔藓野菌已就位")
    }

    func testBackupExportImportAndLegacyOptionalFieldCompatibility() throws {
        let state = makeTestState()
        state.addPlan(name: "阅读一页书")
        state.addHabit(name: "早睡")
        state.setSpotlightRatios(rainbow: 65, fortune: 25)
        state.setThemeSkin(.auroraNight)
        state.setSoundPack(.royalChord)
        state.setCelebrationRhythmMode(.quietToast)
        state.setAppearanceMode(.dark)
        state.setCelebrationLayoutStyle(.classicFirework)

        let json = try state.exportBackupJSON()
        let restored = makeTestState()
        try restored.importBackupJSON(json)

        XCTAssertEqual(restored.plans.count, 1)
        XCTAssertTrue(restored.habits.contains(where: { $0.name == "早睡" }))
        XCTAssertEqual(restored.rainbowRatio, 65)
        XCTAssertEqual(restored.fortuneRatio, 25)
        XCTAssertEqual(restored.themeSkin, .auroraNight)
        XCTAssertEqual(restored.soundPack, .royalChord)
        XCTAssertEqual(restored.celebrationRhythmMode, .quietToast)
        XCTAssertEqual(restored.appearanceMode, .dark)
        XCTAssertEqual(restored.celebrationLayoutStyle, .classicFirework)
    }

    func testImportFlutterSchemaV2BackupJSON() throws {
        let flutterJSON = """
        {
          "schemaVersion": 2,
          "plans": [
            {"id":"p1","name":"整理桌面","status":"进行中","createTime":1700000000000,"isPinned":true}
          ],
          "habits": [
            {"id":"h1","name":"喝一杯水","status":"进行中","createTime":1700000000000,"totalDays":5,"completionHistory":[1700000000000]}
          ],
          "anchors": [
            {"id":"a1","name":"晨间起床","triggerTime":"07:30","repeatCycle":"每天","planIds":["p1"],"habitIds":["h1"],"isEnabled":true}
          ],
          "themeSkin": "sunset_gold"
        }
        """
        let state = makeTestState()
        try state.importBackupJSON(flutterJSON)
        XCTAssertEqual(state.plans.count, 1)
        XCTAssertEqual(state.plans.first?.name, "整理桌面")
        XCTAssertTrue(state.habits.contains(where: { $0.id == "h1" }))
        XCTAssertEqual(state.anchors.count, 1)
        XCTAssertEqual(state.themeSkin, .sunsetGold)
    }

    func testGentleCompanionEngineZeroFallbackAndFriction() {
        // 严格零兜底：空白输入返回空字符串/空数组
        XCTAssertEqual(GentleCompanionEngine.generateHabitTinyStarter(habitName: "   "), "")
        XCTAssertTrue(GentleCompanionEngine.generateMicroBreakdownSteps(planName: " ", level: .thirtySecond).isEmpty)

        // 正常输入返回 3 条确定性微步
        let steps = GentleCompanionEngine.generateMicroBreakdownSteps(planName: "整理书桌", level: .zeroPressure)
        XCTAssertEqual(steps.count, 3)
        XCTAssertTrue(steps[0].contains("整理书桌"))

        // 真实愿望阻力评估（停滞且无子步阻力更高）
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let staleBig = PlanItem(name: "完成年度体检报告归档与预约复查", createTime: nowMs - 5 * 86_400_000, isMainContradiction: true)
        let friction = GentleCompanionEngine.evaluatePlanFriction(plan: staleBig, directSubs: [], nowMs: nowMs)
        XCTAssertGreaterThanOrEqual(friction.score, 8)
    }

    func testDayPeriodAndForestTreeCatalog() {
        // 四段中文问候语：16:30 应为「午后好」，绝不为「晚安」
        XCTAssertEqual(DayPeriodEngine.greetingPrefix(totalMinutes: 8 * 60), "早安")
        XCTAssertEqual(DayPeriodEngine.greetingPrefix(totalMinutes: 16 * 60 + 30), "午后好")
        XCTAssertEqual(DayPeriodEngine.greetingPrefix(totalMinutes: 18 * 60), "傍晚好")
        XCTAssertEqual(DayPeriodEngine.greetingPrefix(totalMinutes: 22 * 60), "晚安")

        // 100 步 6 群落
        XCTAssertEqual(ForestTreeCatalog.stepsPerTree, 100)
        XCTAssertEqual(ForestTreeCatalog.speciesList.count, 6)
        XCTAssertEqual(ForestTreeCatalog.activeSpeciesIndex(forTotalShine: 0), 0)
        XCTAssertEqual(ForestTreeCatalog.activeSpeciesIndex(forTotalShine: 100), 0)
        XCTAssertEqual(ForestTreeCatalog.activeSpeciesIndex(forTotalShine: 101), 1)
        XCTAssertEqual(ForestTreeCatalog.activeSpeciesIndex(forTotalShine: 501), 5)
    }

    func testMicroQuotesBundleCleanAndSweetPoolEmpty() throws {
        struct BundleCorpusCheck: Decodable {
            let praise: [String]
            let healing: [String]
            let sweet: [String]
            let joke: [String]
            let witty: [String]
        }
        let appBundle = Bundle(for: AppState.self)
        guard let url = appBundle.url(forResource: "MicroQuotesBundle", withExtension: "zlib")
                ?? Bundle.main.url(forResource: "MicroQuotesBundle", withExtension: "zlib") else {
            XCTFail("Missing MicroQuotesBundle.zlib in app bundle")
            return
        }
        let compressed = try Data(contentsOf: url)
        let decompressed = try (compressed as NSData).decompressed(using: .zlib) as Data
        let corpus = try JSONDecoder().decode(BundleCorpusCheck.self, from: decompressed)

        XCTAssertTrue(corpus.sweet.isEmpty, "sweet 池必须彻底清空")
        XCTAssertGreaterThan(corpus.praise.count, 100)
        XCTAssertGreaterThan(corpus.healing.count, 1000)

        let forbiddenTerms = ["女朋友", "男朋友", "情话", "藏在心里", "满心欢喜", "保护他的自尊心", "分手", "失恋", "眼泪"]
        let allTexts = corpus.praise + corpus.healing + corpus.joke + corpus.witty
        for text in allTexts {
            for term in forbiddenTerms {
                XCTAssertFalse(text.contains(term), "语料包残留违禁词「\(term)」: \(text)")
            }
        }
    }

    func testHabitTinyStarterNonEmptyAndZeroFallback() {
        XCTAssertEqual(GentleCompanionEngine.generateHabitTinyStarter(habitName: "  "), "")
        let generated = GentleCompanionEngine.generateHabitTinyStarter(habitName: "每天阅读 10 页")
        XCTAssertTrue(generated.contains("每天阅读 10 页"))
        XCTAssertTrue(generated.contains("30 秒"))
    }
}
