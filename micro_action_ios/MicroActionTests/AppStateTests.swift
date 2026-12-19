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
            isolatedDefaults.removePersistentDomain(forName: suiteName)
            try? FileManager.default.removeItem(at: tempURL)
        }
        return AppState(
            store: LocalStoreService(customURL: tempURL),
            defaults: isolatedDefaults,
            preloadNetwork: false
        )
    }

    func testDeferredCommitUntilStampAndPureNestingOrder() async {
        let state = makeTestState()
        state.setPreferInstantPlanComplete(false)
        let root = state.addPlan(name: "准备全面体检")!
        let sub1 = state.addSubPlan(parentId: root.id, name: "对比三家体检套餐")!
        let sub2 = state.addSubPlan(parentId: root.id, name: "预约周六上午体检")!

        // Things 3 式纯嵌套：首页列表 topLevelOngoingPlans 仅展示顶层愿望，绝不平铺子任务
        XCTAssertEqual(state.topLevelOngoingPlans.map(\.id), [root.id])
        XCTAssertEqual(state.ongoingPlans.count, 3)
        // 父卡内部子任务保持拆解先后正序
        let directSubs = state.directSubPlans(of: root.id)
        XCTAssertEqual(directSubs.map(\.id), [sub1.id, sub2.id])
        XCTAssertEqual(sub1.groupColorIndex, sub2.groupColorIndex)

        // 首次勾选（未完成 -> 完成）：仅挂起待确认，绝不提前写入 completedPlans / shineRecords / collectedFortuneIds
        await state.togglePlanStatus(id: root.id)
        XCTAssertEqual(state.ongoingPlans.count, 3)
        XCTAssertTrue(state.completedPlans.isEmpty)
        XCTAssertTrue(state.shineRecords.isEmpty)
        XCTAssertNotNil(state.pendingCelebrationCommit)
        XCTAssertNotNil(state.activeCelebration)
        XCTAssertEqual(state.activeCelebration?.stepNumberToday, 1)

        // 未盖章点空白/关闭：安全暂缓，任务保持未完成
        state.cancelPendingCelebration()
        XCTAssertNil(state.activeCelebration)
        XCTAssertNil(state.pendingCelebrationCommit)
        XCTAssertEqual(state.ongoingPlans.count, 3)
        XCTAssertTrue(state.completedPlans.isEmpty)
        XCTAssertTrue(state.shineRecords.isEmpty)

        // 再次勾选并确认落印：真正完成父愿望及全部子步，写 ShineRecord(isGrand: true) 并记录当前松弛签
        await state.togglePlanStatus(id: root.id)
        state.confirmPendingCelebration(collectedFortuneId: "f-stamp-1")
        XCTAssertTrue(state.ongoingPlans.isEmpty)
        XCTAssertEqual(state.completedPlans.count, 3)
        XCTAssertEqual(state.shineRecords.count, 1)
        XCTAssertTrue(state.shineRecords[0].isGrand)
        XCTAssertTrue(state.collectedFortuneIds.contains("f-stamp-1"))

        // 已盖章收起海报：绝不撤销已完成状态与记录
        state.dismissActiveCelebration()
        XCTAssertNil(state.activeCelebration)
        XCTAssertEqual(state.completedPlans.count, 3)
        XCTAssertEqual(state.shineRecords.count, 1)

        // 已完成愿望再次点击取消完成：保持即时生效
        await state.togglePlanStatus(id: root.id)
        XCTAssertTrue(state.ongoingPlans.contains(where: { $0.id == root.id }))
    }

    func testBatchStampUpgradeAndReplayDoesNotDuplicateRecord() async {
        let state = makeTestState()
        let p1 = state.addPlan(name: "整理桌面")!
        let p2 = state.addPlan(name: "喝一杯温水")!
        let anchor = state.addAnchor(name: "起床后", triggerTime: "08:00", repeatCycle: .daily)!
        state.bindPlanToAnchor(anchorId: anchor.id, planId: p1.id)
        state.bindPlanToAnchor(anchorId: anchor.id, planId: p2.id)

        // 未盖章前，仅弹出海报并挂起 .anchorAll，不提前完成或写库
        await state.completeAllForAnchor(anchorId: anchor.id)
        XCTAssertTrue(state.shineRecords.isEmpty)
        XCTAssertEqual(state.topLevelOngoingPlans.count, 2)
        XCTAssertEqual(state.pendingCelebrationCommit, .anchorAll(anchorId: anchor.id, isPro: false))

        // 用户完成长按圆印章：批量落库并升格为 isGrand = true
        state.confirmPendingCelebration(collectedFortuneId: "f-batch-1")
        XCTAssertEqual(state.shineRecords.count, 2)
        XCTAssertTrue(state.shineRecords.allSatisfy { $0.isGrand })
        XCTAssertEqual(state.completedPlans.count, 2)
        XCTAssertTrue(state.collectedFortuneIds.contains("f-batch-1"))

        // Replay 盖章绝不重复写入记录与集邮
        let countBefore = state.shineRecords.count
        state.confirmCelebrationStamp(linkedShineRecordIds: state.shineRecords.map(\.id), isReplay: true)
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

        // 成长树 18 步第 1 阶生态里程碑 -> L3
        let eco18 = CelebrationLibrary.decideCelebrationRoute(
            CelebrationRouteInput(
                rhythmMode: .smart, sourceKind: .plan, stepNumberToday: 2,
                previousTotalShine: 17, totalShineAfter: 18, isLastSubStep: false,
                habitTodayCountBefore: 0, msSinceLastCelebration: 5_000, explicitGrand: false
            )
        )
        XCTAssertEqual(eco18.tier, .l3)
        XCTAssertEqual(eco18.milestoneLabel, "苔藓野菌已就位")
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
        XCTAssertEqual(restored.celebrationRhythmMode, .alwaysFull)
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

        // 180 步 6 群落
        XCTAssertEqual(ForestTreeCatalog.stepsPerTree, 180)
        XCTAssertEqual(ForestTreeCatalog.speciesList.count, 6)
        XCTAssertEqual(ForestTreeCatalog.activeSpeciesIndex(forTotalShine: 0), 0)
        XCTAssertEqual(ForestTreeCatalog.activeSpeciesIndex(forTotalShine: 180), 0)
        XCTAssertEqual(ForestTreeCatalog.activeSpeciesIndex(forTotalShine: 181), 1)
        XCTAssertEqual(ForestTreeCatalog.activeSpeciesIndex(forTotalShine: 901), 5)
    }

    func testFourQuotesShardsTenThousandCleanAndStructured() throws {
        let appBundle = Bundle(for: AppState.self)
        func loadDecompressed(_ name: String) throws -> Data {
            guard let url = appBundle.url(forResource: name, withExtension: "zlib")
                    ?? Bundle.main.url(forResource: name, withExtension: "zlib") else {
                XCTFail("Missing \(name).zlib in app bundle")
                throw NSError(domain: "QuotesTest", code: 404)
            }
            let compressed = try Data(contentsOf: url)
            return try (compressed as NSData).decompressed(using: .zlib) as Data
        }

        let praise = try JSONDecoder().decode([String].self, from: try loadDecompressed("QuotesPraise"))
        let sweet = try JSONDecoder().decode([String].self, from: try loadDecompressed("QuotesSweet"))
        let joke = try JSONDecoder().decode([String].self, from: try loadDecompressed("QuotesJoke"))
        let famous = try JSONDecoder().decode([FamousQuoteItem].self, from: try loadDecompressed("QuotesFamous"))

        let totalCount = praise.count + sweet.count + joke.count + famous.count
        XCTAssertGreaterThanOrEqual(totalCount, 1200, "四大精选纯中文语料分片总计必须 >= 1,200 条")
        XCTAssertGreaterThanOrEqual(praise.count, 500)
        XCTAssertGreaterThanOrEqual(sweet.count, 220)
        XCTAssertGreaterThanOrEqual(joke.count, 240)
        XCTAssertGreaterThanOrEqual(famous.count, 260)

        let forbiddenSymbols = ["⭐", "✨", "🌟", "💫", "🎉", "🎊", "👀", "🔥"]
        let globalForbidden = [
            "傻逼", "沙雕", "失恋", "分手", "前任", "不努力", "活该", "床单", "约炮",
            "毁灭", "战争", "卷死", "小愧疚", "苦作舟", "雪案萤窗", "蒋中正", "大决战", "丧失的过程",
            "白首方悔", "朽木不可雕", "粪土之墙", "美人不可见其夭", "葬楚宫", "中心是悼"
        ]
        let grammarBugs = [
            "因为因为", "正在在", "又在在", "总是总是", "总是从来", "其实其实",
            "了了，", "了了。", "它笑着说？", "上前一问才发现？", "走近一听它居然说？", "它淡定回应？", "平时总是"
        ]

        for text in praise + sweet + joke + famous.map(\.text) {
            for sym in forbiddenSymbols {
                XCTAssertFalse(text.contains(sym), "语料包含禁用符号「\(sym)」: \(text)")
            }
            for term in globalForbidden {
                XCTAssertFalse(text.contains(term), "语料包含违禁词「\(term)」: \(text)")
            }
            for bug in grammarBugs {
                XCTAssertFalse(text.contains(bug), "语料包含叠词语法病句「\(bug)」: \(text)")
            }
        }

        // 冷笑话双段拆分成功率必须 >= 99%，且严禁双问号导致笑点穿帮
        let splitSuccess = joke.filter {
            let parts = CelebrationLibrary.splitColdJoke($0)
            guard let punch = parts.punchline else { return false }
            return !punch.contains("？") && !punch.contains("?")
        }.count
        let splitRate = Double(splitSuccess) / Double(max(1, joke.count))
        XCTAssertGreaterThanOrEqual(splitRate, 0.99, "冷笑话可揭底拆分率偏低: \(splitRate)")

        // 名人名言必须 100% 具真实非空作者、非空规范出处、无双重书名号、无括号夹注与繁体「後」
        for item in famous {
            XCTAssertFalse(item.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(item.author.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertFalse(item.text.contains("（") || item.text.contains("("), "名人名言不应含括号夹注: \(item.text)")
            XCTAssertFalse(item.text.contains("後"), "名人名言应为简体中文: \(item.text)")
            let src = item.source?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            XCTAssertFalse(src.isEmpty, "名人名言缺少出处: \(item.text)")
            XCTAssertFalse(src.contains("《") || src.contains("》"), "出处不应自带书名号: \(src)")
        }

        // 验证 attributionLine 对外部来源自带书名号的防御归一化
        let nestedSample = FamousQuoteItem(text: "人间有味是清欢。", author: "苏轼", source: "《浣溪沙》")
        XCTAssertEqual(nestedSample.attributionLine, "—— 苏轼《浣溪沙》")
    }

    func testZeroGuiltAnalyticsNeverDecaysAndFourOfSevenIsFull() {
        let cal = Calendar.current
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 10
        comps.hour = 18
        comps.minute = 30
        let now = cal.date(from: comps)!
        let todayStart = cal.startOfDay(for: now)

        // 构造近 7 日活跃 4 天（含 3 天护根休息日），且今日 0 步的场景
        let activeOffsets = [-1, -2, -4, -6]
        let records: [ShineRecord] = activeOffsets.enumerated().map { idx, dayOff in
            let d = cal.date(byAdding: .day, value: dayOff, to: todayStart)!
            let ts = Int64(d.addingTimeInterval(10 * 3600).timeIntervalSince1970 * 1000)
            return ShineRecord(id: "r-\(idx)", timestamp: ts, title: "喝温水", isGrand: true)
        }

        let snap = LocalAnalyticsEngine.analyze(plans: [], habits: [], anchors: [], records: records, now: now)

        // 4/7 天呼吸感拿满 35/35 分
        let breathDim = snap.rhythmDimensions.first(where: { $0.id == "breath" })
        XCTAssertEqual(breathDim?.score, 35)
        // 日内轨迹绝不掉分（08:30 <= 12:00 <= 18:00 <= 此刻）
        let scores = snap.intradayPoints.compactMap(\.score)
        XCTAssertEqual(scores.count, 4)
        XCTAssertLessThanOrEqual(scores[0], scores[1])
        XCTAssertLessThanOrEqual(scores[1], scores[2])
        XCTAssertLessThanOrEqual(scores[2], scores[3])
        XCTAssertGreaterThanOrEqual(snap.todayDeltaScore, 0)

        // 清晨 07:30（早于 08:30）完成 1 步时，todayDeltaScore 必须真实大于 0
        var earlyComps = comps
        earlyComps.hour = 7
        earlyComps.minute = 30
        let earlyNow = cal.date(from: earlyComps)!
        let earlyRecordTs = Int64(earlyNow.addingTimeInterval(-600).timeIntervalSince1970 * 1000)
        let earlyRecords = records + [ShineRecord(id: "r-early", timestamp: earlyRecordTs, title: "早起喝温水", isGrand: true)]
        let earlySnap = LocalAnalyticsEngine.analyze(plans: [], habits: [], anchors: [], records: earlyRecords, now: earlyNow)
        XCTAssertGreaterThan(earlySnap.todayDeltaScore, 0, "08:30 前完成微步也必须计入今日涨幅")
    }

    func testEightDimensionCompanionReturnAndSelfCompassion() {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        // 第 7 维：久别 4 天零欠账软重启
        let returnSnapshot = CompanionBehaviorSnapshot(
            plans: [],
            directSubsByParentId: [:],
            habits: [],
            todayShineCount: 0,
            currentMinutes: 10 * 60,
            completedSubStepTitlesToday: [],
            lastCelebratedAtMs: nil,
            nowMs: nowMs,
            daysSinceLastAction: 4,
            energyLevel: .light
        )
        let returnAssess = GentleCompanionEngine.assessCompanionNeed(
            snapshot: returnSnapshot,
            state: CompanionEngineState(),
            ignoreGuards: false
        )
        XCTAssertTrue(returnAssess.eligible)
        XCTAssertEqual(returnAssess.primarySignal?.kind, .gentleReturnSoftReset)
        XCTAssertEqual(returnAssess.guidance?.primaryIntent, .softReset)

        // 第 8 维：低电量 + 今日未动手 -> 三步自我关怀安抚
        let lowEnergySnapshot = CompanionBehaviorSnapshot(
            plans: [],
            directSubsByParentId: [:],
            habits: [],
            todayShineCount: 0,
            currentMinutes: 14 * 60,
            completedSubStepTitlesToday: [],
            lastCelebratedAtMs: nil,
            nowMs: nowMs,
            daysSinceLastAction: 0,
            energyLevel: .low
        )
        let compassionAssess = GentleCompanionEngine.assessCompanionNeed(
            snapshot: lowEnergySnapshot,
            state: CompanionEngineState(),
            ignoreGuards: false
        )
        XCTAssertTrue(compassionAssess.eligible)
        XCTAssertEqual(compassionAssess.primarySignal?.kind, .selfCompassionBreak)
        XCTAssertEqual(compassionAssess.guidance?.primaryIntent, .compassionBreak)

        // 第 8 维（反复取消/犹豫路径）：非低电量下反复犹豫/取消 >= 4 次同样触发自我关怀三步卡
        var repeatCancelState = CompanionEngineState()
        repeatCancelState.recentHesitationTimestamps = [nowMs - 60_000, nowMs - 40_000, nowMs - 20_000, nowMs - 5_000]
        let repeatCancelSnapshot = CompanionBehaviorSnapshot(
            plans: [],
            directSubsByParentId: [:],
            habits: [],
            todayShineCount: 0,
            currentMinutes: 14 * 60,
            completedSubStepTitlesToday: [],
            lastCelebratedAtMs: nil,
            nowMs: nowMs,
            daysSinceLastAction: 0,
            energyLevel: .light
        )
        let repeatAssess = GentleCompanionEngine.assessCompanionNeed(
            snapshot: repeatCancelSnapshot,
            state: repeatCancelState,
            ignoreGuards: false
        )
        XCTAssertTrue(repeatAssess.eligible)
        XCTAssertEqual(repeatAssess.primarySignal?.kind, .selfCompassionBreak)
    }

    func testDefaultAlwaysFullRhythmAndWarmStampDewdrop() async {
        let state = makeTestState()
        state.setPreferInstantPlanComplete(false)
        XCTAssertEqual(state.celebrationRhythmMode, .alwaysFull)
        XCTAssertEqual(state.quoteSourceMode, .localOnly)

        let plan = state.addPlan(name: "喝一杯温水")!
        let signalBefore = state.dewdropFlightSignal
        await state.togglePlanStatus(id: plan.id)
        // L2 精装卡弹出时绝不提前抢跑写库或发射飞行露珠
        XCTAssertEqual(state.dewdropFlightSignal, signalBefore)
        XCTAssertTrue(state.shineRecords.isEmpty)
        XCTAssertNotNil(state.activeCelebration)

        // 盖章确认落库与升格，此时仍待卡片收起回调时再发射暖金露珠
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.dewdropFlightSignal, signalBefore)
        XCTAssertEqual(state.shineRecords.count, 1)
        XCTAssertTrue(state.shineRecords.first?.isGrand == true)

        state.launchWarmStampDewdropFlight(isReplay: true)
        XCTAssertEqual(state.dewdropFlightSignal, signalBefore)

        state.launchWarmStampDewdropFlight(isReplay: false)
        XCTAssertEqual(state.dewdropFlightSignal, signalBefore + 1)
        XCTAssertTrue(state.dewdropFlightWarmTone)
    }

    func testHabitTinyStarterNonEmptyAndZeroFallback() {
        XCTAssertEqual(GentleCompanionEngine.generateHabitTinyStarter(habitName: "  "), "")
        let generated = GentleCompanionEngine.generateHabitTinyStarter(habitName: "每天阅读 10 页")
        XCTAssertTrue(generated.contains("每天阅读 10 页"))
        XCTAssertTrue(generated.contains("30 秒"))
    }

    func testCanopy180SlotsAndLegacyTreeFloorProtection() {
        for species in ForestTreeCatalog.speciesList {
            let slots = ForestCanopyLayoutEngine.slots(forSpeciesId: species.id)
            XCTAssertEqual(slots.count, ForestTreeCatalog.stepsPerTree, "\(species.displayName) 叶槽必须达到 180")
        }

        let migrated = ForestTreeCatalog.computeProgress(
            totalShineCount: 250,
            activeTreeIndex: nil,
            legacyUnlockedTreeFloor: 3
        )
        XCTAssertEqual(migrated.totalTreesCount, 3, "老用户按旧 100 步已解锁第 3 棵树不得被锁回")
        XCTAssertEqual(migrated.activeTreeIndex, 1, "250 步在新 180 步规则下当前生长第 2 棵树")
    }

    func testFortyEightSeasonalFortunesAndZeroForbiddenTokens() {
        let slips = CelebrationLibrary.fortuneSlips
        XCTAssertEqual(slips.count, 48)
        XCTAssertEqual(Set(slips.map(\.id)).count, 48)
        for season in CelebrationLibrary.fortuneSeasons {
            XCTAssertEqual(slips.filter { $0.season == season }.count, 12, "\(season) 必须满 12 张")
        }

        let forbiddenSymbols = ["⭐", "✨", "🌟", "💫", "🎉", "🎊", "👀", "🔥"]
        for slip in slips {
            let joined = "\(slip.signTitle)\(slip.summary)\(slip.yiText)\(slip.jiText)"
            for sym in forbiddenSymbols {
                XCTAssertFalse(joined.contains(sym), "松弛签包含禁用符号: \(sym)")
            }
        }
    }

    func testMorningLightDailyCreditLimitAndFieldJournalDerivation() async {
        let state = makeTestState()
        XCTAssertFalse(state.hasCreditedMorningLightToday)
        let beforeCount = state.shineRecords.count

        let first = await state.celebrateFreely(
            title: "送给成长树的一缕晨光",
            sourceKind: .growthMorningLight,
            emitSensory: false
        )
        XCTAssertTrue(state.hasCreditedMorningLightToday)
        XCTAssertEqual(state.shineRecords.count, beforeCount + 1)
        XCTAssertEqual(first.linkedShineRecordIds.count, 1)

        // 同一日内再次送晨光：只给安抚体验，绝不继续刷树叶
        let second = await state.celebrateFreely(
            title: "送给成长树的一缕晨光",
            sourceKind: .growthMorningLight,
            emitSensory: false
        )
        XCTAssertEqual(state.shineRecords.count, beforeCount + 1)
        XCTAssertTrue(second.linkedShineRecordIds.isEmpty)

        // 记录集邮与佩戴信物
        state.recordCollectedFortune(id: "f-1")
        XCTAssertTrue(state.collectedFortuneIds.contains("f-1"))
        state.selectEquippedBirdToken("t-1")
        XCTAssertEqual(state.equippedBirdTokenId, "t-1")

        // 验证零记录下的博物志推导严格遵循真实计数，绝不兜底造假解锁
        let emptyJournal = FieldJournalEngine.buildSnapshot(
            shineRecords: [],
            plans: [],
            habits: [],
            anchors: [],
            collectedFortuneIds: []
        )
        XCTAssertEqual(emptyJournal.visitors.count, 24)
        XCTAssertEqual(emptyJournal.tokens.count, 24)
        XCTAssertEqual(emptyJournal.postcards.count, 24)
        XCTAssertEqual(emptyJournal.specimens.count, 18)
        XCTAssertEqual(emptyJournal.unlockedVisitorCount, 0)
        XCTAssertEqual(emptyJournal.unlockedTokenCount, 0)
        XCTAssertEqual(emptyJournal.unlockedPostcardCount, 0)
        XCTAssertEqual(emptyJournal.unlockedSpecimenCount, 0)
    }

    func testCelebrationSkinAndLayoutPersistence() throws {
        let suiteName = "com.microaction.tests.skin.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        isolatedDefaults.removePersistentDomain(forName: suiteName)

        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MicroActionTestsSkin-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let store = LocalStoreService(customURL: dir.appendingPathComponent("app_state.json"))
        let state = AppState(store: store, defaults: isolatedDefaults, preloadNetwork: false)

        // 新安装或升级迁移后默认使用「春风花瓣版」（.classicFirework）与「每步精美海报」（.alwaysFull）
        XCTAssertEqual(state.celebrationLayoutStyle, .classicFirework)
        XCTAssertEqual(state.celebrationRhythmMode, .alwaysFull)
        XCTAssertEqual(CelebrationLayoutStyle(fromRawCompat: "unknown_future_layout"), .classicFirework)

        // 依次切换 4 套皮肤并验证固定模式持久化与越界钳制
        for styleIdx in 0..<4 {
            state.setCelebrationPosterMode(isRandom: false, fixedIndex: styleIdx)
            XCTAssertFalse(state.isCelebrationRandomStyle)
            XCTAssertEqual(state.fixedCelebrationStyleIndex, styleIdx)
        }
        state.setCelebrationPosterMode(isRandom: false, fixedIndex: 1)
        state.setCelebrationLayoutStyle(.classicSpotlight)

        // 重新实例化同一持久源：迁移标记与配置已同步落盘，用户切换后的皮肤与布局必须永久保留不被重置
        let reloaded = AppState(store: store, defaults: isolatedDefaults, preloadNetwork: false)
        XCTAssertFalse(reloaded.isCelebrationRandomStyle)
        XCTAssertEqual(reloaded.fixedCelebrationStyleIndex, 1)
        XCTAssertEqual(reloaded.celebrationLayoutStyle, .classicSpotlight)
        XCTAssertEqual(reloaded.celebrationRhythmMode, .alwaysFull)

        // 切回随机轮换后再验证
        reloaded.setCelebrationPosterMode(isRandom: true)
        XCTAssertTrue(reloaded.isCelebrationRandomStyle)

        isolatedDefaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: dir)
    }

    func testPlanSortingPriorityAndBuiltinHabitUnlocked() {
        let state = makeTestState()
        let older = state.addPlan(name: "较早愿望")!
        let newer = state.addPlan(name: "较新愿望")!
        let pinned = state.addPlan(name: "置顶愿望")!
        let main = state.addPlan(name: "主要矛盾愿望", isMainContradiction: true)!
        state.togglePinPlan(id: pinned.id)

        // 严格按：主要矛盾 -> 手工置顶 -> createTime 倒序（新添加在前）
        let orderedIds = state.topLevelOngoingPlans.map(\.id)
        XCTAssertEqual(orderedIds, [main.id, pinned.id, newer.id, older.id])

        // 内置基石习惯不再强制霸榜置顶，且允许用户取消核心、停用或删除
        for builtin in state.habits where builtin.isBuiltinLocked {
            XCTAssertFalse(builtin.isPinned)
        }
        if let firstBuiltin = state.habits.first(where: { $0.isBuiltinLocked }) {
            state.toggleCoreHabit(id: firstBuiltin.id)
            XCTAssertFalse(state.habits.first(where: { $0.id == firstBuiltin.id })?.isCoreHabit ?? true)
            state.toggleHabitStatus(id: firstBuiltin.id)
            XCTAssertEqual(state.habits.first(where: { $0.id == firstBuiltin.id })?.status, .stopped)
            state.deleteHabit(id: firstBuiltin.id)
            XCTAssertFalse(state.habits.contains(where: { $0.id == firstBuiltin.id }))
        }

        // 新建核心习惯应排在前面
        let freshCore = state.addHabit(name: "晨起深呼吸", isCoreHabit: true)!
        XCTAssertEqual(state.coreHabits.first?.id, freshCore.id)
    }

    func testCascadeArchiveRestoreAndSubPlanDeleteUndo() {
        let state = makeTestState()
        let parent = state.addPlan(name: "整理书房")!
        let sub = state.addSubPlan(parentId: parent.id, name: "清空书桌一角")!
        let anchor = state.addAnchor(name: "晚间整理", triggerTime: "20:00", repeatCycle: .daily)!
        state.bindPlanToAnchor(anchorId: anchor.id, planId: sub.id)
        XCTAssertEqual(state.lastCreatedAnchorId, anchor.id)
        XCTAssertEqual(state.topLevelPlanId(for: sub.id), parent.id)

        // 归档父愿望时级联归档子步，消除孤儿
        state.archivePlan(id: parent.id)
        XCTAssertTrue(state.ongoingPlans.isEmpty)
        XCTAssertEqual(state.archivedPlans.count, 2)

        // 恢复归档父愿望时一并恢复子步
        state.restoreArchivedPlan(id: parent.id)
        XCTAssertEqual(state.ongoingPlans.count, 2)
        XCTAssertTrue(state.archivedPlans.isEmpty)

        // 删除子步并返回撤销快照，撤销后完整还原（含锚点绑定）
        let undoSnap = state.deleteSubPlanWithUndo(id: sub.id)
        XCTAssertNotNil(undoSnap)
        XCTAssertFalse(state.plans.contains(where: { $0.id == sub.id }))
        XCTAssertFalse(state.anchors.first(where: { $0.id == anchor.id })?.planIds.contains(sub.id) ?? true)

        if let undoSnap {
            state.restoreDeletedPlans(undoSnap)
            XCTAssertTrue(state.plans.contains(where: { $0.id == sub.id }))
            XCTAssertTrue(state.anchors.first(where: { $0.id == anchor.id })?.planIds.contains(sub.id) ?? false)
        }
    }

    func testLowEnergyLeafCandidatesAndBirdMoodRadarHonestBadge() async {
        let state = makeTestState()
        let parentWithSub = state.addPlan(name: "整理全年票据与合同归档")!
        let subEasy = state.addSubPlan(parentId: parentWithSub.id, name: "拿出信封")!
        state.toggleEasyToHandle(id: subEasy.id)
        let standaloneEasy = state.addPlan(name: "喝水", isEasyToHandle: true)!
        let standaloneLong = state.addPlan(name: "完成一份很长很长的项目季度总结")!
        let greenhouseOnly = state.addPlan(name: "温室里才有的事", isEasyToHandle: true)!

        // 零兜底红线：未摆上今日桌前，lowEnergyLeafCandidates 严格为空，绝不用温室项兜底
        XCTAssertTrue(state.lowEnergyLeafCandidates.isEmpty)

        _ = state.placePlanOnTodayDesk(id: parentWithSub.id)
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: standaloneEasy.id)
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: standaloneLong.id)

        let leaves = state.lowEnergyLeafCandidates
        // 有未完成子步的父目标绝不与子步重复出现，且温室项绝不越界出现在护盾中
        XCTAssertFalse(leaves.contains(where: { $0.id == parentWithSub.id }))
        XCTAssertFalse(leaves.contains(where: { $0.id == greenhouseOnly.id }))
        XCTAssertTrue(leaves.contains(where: { $0.id == subEasy.id }))
        XCTAssertTrue(leaves.contains(where: { $0.id == standaloneEasy.id }))
        XCTAssertTrue(leaves.contains(where: { $0.id == standaloneLong.id }))
        // 「很好处理」且名称更短的排最前
        XCTAssertEqual(leaves.first?.id, standaloneEasy.id)

        // 未配置 AI API Key 时，小圆雀情绪雷达明确标记为本地感知，绝不假装 AI
        await state.refreshBirdMoodRadar(force: true)
        XCTAssertEqual(state.birdMoodRadar?.source, .localPerception)
        XCTAssertEqual(state.birdMoodRadar?.source.badgeText, "小圆雀观察 · 本地感知")
    }

    func testHabitDeferredCommitAndCancelPreservesCounts() async {
        let state = makeTestState()
        let habit = state.addHabit(name: "喝半杯温水")!
        XCTAssertEqual(habit.todayCheckCount(), 0)

        // 打卡先挂起并弹出海报，绝不提前加次数或写 ShineRecord
        await state.checkHabit(id: habit.id)
        XCTAssertEqual(state.habits.first(where: { $0.id == habit.id })?.todayCheckCount(), 0)
        XCTAssertTrue(state.shineRecords.isEmpty)
        XCTAssertEqual(state.pendingCelebrationCommit, .habit(id: habit.id, isPro: false))

        // 未盖章取消：次数保持 0
        state.cancelPendingCelebration()
        XCTAssertEqual(state.habits.first(where: { $0.id == habit.id })?.todayCheckCount(), 0)
        XCTAssertTrue(state.shineRecords.isEmpty)

        // 再次打卡并盖章确认：真正落库 + 写入 grand ShineRecord
        await state.checkHabit(id: habit.id)
        state.confirmPendingCelebration(collectedFortuneId: "f-habit-1")
        XCTAssertEqual(state.habits.first(where: { $0.id == habit.id })?.todayCheckCount(), 1)
        XCTAssertEqual(state.shineRecords.count, 1)
        XCTAssertTrue(state.shineRecords[0].isGrand)
        XCTAssertTrue(state.collectedFortuneIds.contains("f-habit-1"))
    }

    // MARK: - Build 7 双池隔离、WIP 限流、归档无孤儿、动机保鲜 6 套机制

    func testBuild7DualPoolIsolationWipSwapCarryoverAndEveningClose() {
        let state = makeTestState()
        // 快录/添加默认直投温室，不挤占今日小木盘
        let p1 = state.addPlan(name: "阅读十分钟", categoryTag: LifeSixElement.growth.rawValue, dewdropSize: .light, originSpark: "每天保持一点好奇心")!
        let p2 = state.addPlan(name: "给阳台绿植浇水")!
        let p3 = state.addPlan(name: "整理桌面票据")!
        let p4 = state.addPlan(name: "散步二十分钟")!

        XCTAssertTrue(state.todayDeskPlans.isEmpty)
        XCTAssertEqual(state.greenhousePlans.count, 4)

        // 轻盈档位上限为 3，低电量档位上限为 1
        XCTAssertEqual(DailyEnergyLevel.light.deskCapacity, 3)
        XCTAssertEqual(DailyEnergyLevel.low.deskCapacity, 1)
        state.setDailyEnergyLevel(.light)
        XCTAssertEqual(state.placePlanOnTodayDesk(id: p1.id), .needsStarterStep(plan: p1))
        XCTAssertEqual(state.markTinyAndPlacePlanOnTodayDesk(id: p1.id), .placed)
        XCTAssertEqual(state.markTinyAndPlacePlanOnTodayDesk(id: p2.id), .placed)
        XCTAssertEqual(state.markTinyAndPlacePlanOnTodayDesk(id: p3.id), .placed)
        state.updatePlanAbilityTiny(id: p4.id, isTiny: true)

        // 第 4 件触发 1 进 1 出置换
        let fullResult = state.placePlanOnTodayDesk(id: p4.id)
        if case .deskFull(let currentDesk, let capacity) = fullResult {
            XCTAssertEqual(capacity, 3)
            XCTAssertEqual(currentDesk.count, 3)
        } else {
            XCTFail("满槽位应返回 .deskFull")
        }

        state.swapPlanOntoTodayDesk(incomingId: p4.id, outgoingId: p1.id)
        XCTAssertEqual(Set(state.todayDeskPlans.map(\.id)), Set([p2.id, p3.id, p4.id]))
        XCTAssertTrue(state.greenhousePlans.contains(where: { $0.id == p1.id }))

        // 晚间一键收桌：全部温柔放回温室
        let movedBack = state.clearTodayDeskToGreenhouse()
        XCTAssertEqual(movedBack, 3)
        XCTAssertTrue(state.todayDeskPlans.isEmpty)

        // 昨日余温识别与批量归位
        if let idx4 = state.plans.firstIndex(where: { $0.id == p4.id }) {
            let yesterdayMs = Int64(Date().timeIntervalSince1970 * 1000) - 86_400_000
            state.plans[idx4].deskDateKey = GentleCompanionEngine.formatLocalDayKey(yesterdayMs)
            state.rebuildCaches()
        }
        XCTAssertEqual(state.yesterdayCarryoverPlans.map(\.id), [p4.id])
        let returnedCarryover = state.returnAllCarryoverToGreenhouse()
        XCTAssertEqual(returnedCarryover, 1)
        XCTAssertTrue(state.yesterdayCarryoverPlans.isEmpty)
    }

    func testBuild7CascadeArchiveDeleteNoOrphansAndMindfulRelease() async {
        let state = makeTestState()
        let parent = state.addPlan(name: "家庭账本梳理")!
        let child = state.addSubPlan(parentId: parent.id, name: "导出上月流水")!
        let grandChild = state.addSubPlan(parentId: child.id, name: "核对水电煤")!

        // 归档父愿望应级联归档全部后代
        state.archivePlan(id: parent.id)
        XCTAssertEqual(state.archivedPlans.count, 3)

        // 校验 allDescendantIds 在已归档状态仍可找出全部后代
        let allArchivedDescendants = state.allDescendantIds(of: parent.id, includeArchived: true)
        XCTAssertEqual(allArchivedDescendants, Set([child.id, grandChild.id]))

        // 在冬眠留白匣中删除已归档父愿望：绝不能留下任何孤儿子/孙任务
        state.deletePlan(id: parent.id)
        XCTAssertTrue(state.plans.isEmpty)

        // 主动放下同样产生 .mindfulRelease 印章与 dropNote 留痕
        let toRelease = state.addPlan(name: "强迫自己看完一本枯燥教材")!
        await state.releasePlanMindfully(id: toRelease.id, note: "当下确实不需要", celebrate: true)
        let archivedReleased = state.archivedPlans.first(where: { $0.id == toRelease.id })
        XCTAssertNotNil(archivedReleased?.droppedAtMs)
        XCTAssertEqual(archivedReleased?.dropNote, "当下确实不需要")
        XCTAssertEqual(state.activeCelebration?.sourceKind, .mindfulRelease)
        XCTAssertEqual(state.activeCelebration?.badgeTitle, "轻装前行")
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertTrue(state.shineRecords.contains(where: { $0.title.contains(toRelease.name) }))
    }

    func testBuild7MotivationSixMechanismsAndWeightedDewdropCompatibility() async {
        let state = makeTestState()
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        // 1. 常温降档保留原热血标题
        let warmPlan = state.addPlan(name: "每周跑完三次五公里", originSpark: "想让精力更饱满")!
        state.applyWarmthDowngrade(planId: warmPlan.id, newMiniName: "换好鞋去楼下走十分钟")
        let downgraded = state.plans.first(where: { $0.id == warmPlan.id })
        XCTAssertEqual(downgraded?.name, "换好鞋去楼下走十分钟")
        XCTAssertEqual(downgraded?.originalWarmName, "每周跑完三次五公里")

        // 2. 时光胶囊未到期收纳至沉睡条，到期浮现并可唤醒
        let futureMs = nowMs + 7 * 86_400_000
        state.snoozePlanResurface(planId: warmPlan.id, resurfaceAtMs: futureMs)
        XCTAssertTrue(state.sleepingCapsulePlans.contains(where: { $0.id == warmPlan.id }))
        XCTAssertFalse(state.greenhousePlans.contains(where: { $0.id == warmPlan.id }))

        if let idx = state.plans.firstIndex(where: { $0.id == warmPlan.id }) {
            state.plans[idx].resurfaceAtMs = nowMs - 10_000
            state.rebuildCaches()
        }
        XCTAssertTrue(state.dueResurfacePlans.contains(where: { $0.id == warmPlan.id }))
        XCTAssertEqual(state.wakeResurfacePlan(planId: warmPlan.id, putOnTodayDesk: true), .placed)
        XCTAssertTrue(state.todayDeskPlans.contains(where: { $0.id == warmPlan.id }))

        // 3. 一键转为微习惯
        let toHabitPlan = state.addPlan(name: "睡前伸展肩颈")!
        let convertedHabit = state.convertPlanToHabit(planId: toHabitPlan.id, starterStep: "站起来转两次肩膀")
        XCTAssertNotNil(convertedHabit)
        XCTAssertEqual(convertedHabit?.starterStep, "站起来转两次肩膀")
        XCTAssertEqual(state.plans.first(where: { $0.id == toHabitPlan.id })?.status, .archived)

        // 4. 2 分钟试水温二选一结算 + 3 档露珠体量加权步数一致性
        let deepPlan = state.addPlan(name: "完成季度深度总结", dewdropSize: .deep)!
        await state.recordWarmupTrialResult(planId: deepPlan.id, keptGoing: true)
        XCTAssertEqual(state.activeCelebration?.sourceKind, .companionStillOnPath)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.shineRecords.count, 1)

        await state.togglePlanStatus(id: deepPlan.id)
        XCTAssertNotNil(state.activeCelebration)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertGreaterThanOrEqual(state.totalShineSteps, 4) // 1 试水温 + 3 深露
        let collectibles = EcoCollectibleCatalog.evaluate(
            shineRecords: state.shineRecords,
            plans: state.plans,
            habits: state.habits,
            anchors: state.anchors,
            collectedFortuneIds: state.collectedFortuneIds
        )
        XCTAssertTrue(collectibles.first(where: { $0.spec.id == "col_01" })?.isUnlocked ?? false)
    }

    // MARK: - Build 9 福格综合评分、零兜底次日排盘、不满意重选与全入口强制盖章庆祝

    func testBuild9FoggScoreAutoDeskRepickAndMandatoryCelebration() async {
        let state = makeTestState()
        let anchor = state.addAnchor(name: "晚饭后", triggerTime: "19:30", repeatCycle: .daily)!

        // 按时间先后添加 4 个愿望
        let pEarlyHigh = state.addPlan(name: "整理相册")!
        let pLateHigh = state.addPlan(name: "学做一道新菜")!
        let pUnmarked = state.addPlan(name: "未标记动机愿望")!
        let pNoInterest = state.addPlan(name: "暂时不想做")!
        let pBackup = state.addPlan(name: "给书桌换个灯")!

        // 1. 严守零兜底：未标记任何福格要素时，动机分与总分严格为 0，绝不伪造高分
        let unmarkedScore = state.foggScoreBreakdown(for: pUnmarked)
        XCTAssertFalse(unmarkedScore.hasAnyFoggSignal)
        XCTAssertEqual(unmarkedScore.motivationScore, 0)
        XCTAssertEqual(unmarkedScore.totalScore, 0)

        // 2. 设置动机、行动量缩减与锚点绑定：相同高动机下，先添加的 pEarlyHigh 时间序分更高
        state.updatePlanMotivation(id: pEarlyHigh.id, level: .strong)
        state.updatePlanMotivation(id: pLateHigh.id, level: .strong)
        state.updatePlanAbilityTiny(id: pLateHigh.id, isTiny: true)
        state.updatePlanMotivation(id: pNoInterest.id, level: .low)
        state.updatePlanMotivation(id: pBackup.id, level: .medium)
        state.updatePlanAbilityTiny(id: pBackup.id, isTiny: true)
        state.applyWarmthDowngrade(planId: pEarlyHigh.id, newMiniName: "删掉今天拍糊的 5 张照片")
        state.togglePlanAnchorBinding(anchorId: anchor.id, planId: pEarlyHigh.id)

        let earlyModel = state.plans.first(where: { $0.id == pEarlyHigh.id })!
        let lateModel = state.plans.first(where: { $0.id == pLateHigh.id })!
        let lowInterestModel = state.plans.first(where: { $0.id == pNoInterest.id })!
        let sEarly = state.foggScoreBreakdown(for: earlyModel)
        let sLate = state.foggScoreBreakdown(for: lateModel)
        let sLow = state.foggScoreBreakdown(for: lowInterestModel)
        XCTAssertTrue(sEarly.hasAnyFoggSignal)
        XCTAssertEqual(sEarly.motivationScore, 40)
        XCTAssertEqual(sEarly.abilityScore, 18)
        XCTAssertEqual(sEarly.promptScore, 20)
        XCTAssertGreaterThan(sEarly.timeOrderScore, sLate.timeOrderScore)
        XCTAssertGreaterThan(sEarly.totalScore, sLate.totalScore)
        // 明确标记「暂时无感」不叠加时间顺序助推分，总分严格为 6
        XCTAssertEqual(sLow.motivationScore, 6)
        XCTAssertEqual(sLow.timeOrderScore, 0)
        XCTAssertEqual(sLow.totalScore, 6)

        // 3. 自动排盘：高分愿望自动进入小木盘，排除「暂时无感」与未标记项
        let placed = state.autoPopulateTodayDeskIfNeeded()
        XCTAssertEqual(placed, 3)
        XCTAssertEqual(Set(state.todayDeskPlans.map(\.id)), Set([pEarlyHigh.id, pLateHigh.id, pBackup.id]))
        XCTAssertFalse(state.todayDeskPlans.contains(where: { $0.id == pNoInterest.id }))
        XCTAssertFalse(state.todayDeskPlans.contains(where: { $0.id == pUnmarked.id }))

        // 4. 不满意时一键换一批（未确认够小且无子步的 pUnmarked 被严格门禁拦截） & 手动重选
        let repickedEmpty = state.repickTodayDeskWithRecommendedBatch()
        XCTAssertTrue(repickedEmpty.isEmpty)
        state.updatePlanAbilityTiny(id: pUnmarked.id, isTiny: true)
        let repicked = state.repickTodayDeskWithRecommendedBatch()
        XCTAssertEqual(repicked.map(\.id), [pUnmarked.id])
        state.replaceTodayDeskPlans(selectedIds: [pEarlyHigh.id])
        XCTAssertEqual(state.todayDeskPlans.map(\.id), [pEarlyHigh.id])

        // 5. 全入口强制盖章庆祝：子步骤点击完成也必须进入庆祝仪式，未确认前绝不提前完成
        let sub = state.addSubPlan(parentId: pEarlyHigh.id, name: "打开相册最近项目")!
        await state.togglePlanStatus(id: sub.id)
        XCTAssertNotNil(state.activeCelebration)
        XCTAssertEqual(state.activeCelebration?.sourceKind, .subStep)
        XCTAssertEqual(state.plans.first(where: { $0.id == sub.id })?.status, .ongoing)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.plans.first(where: { $0.id == sub.id })?.status, .completed)

        // 6. 子步盖章完成后，父愿望当日退回温室并通关，清空今日小木盘
        XCTAssertTrue(state.lowEnergyLeafCandidates.isEmpty)
    }

    func testBuild9TomorrowDeskRecommendationPreviewAndBatchSchedule() {
        let state = makeTestState()
        let anchor = state.addAnchor(name: "早餐后", triggerTime: "08:30", repeatCycle: .daily)!

        // 按时间先后添加 6 条愿望
        let p1 = state.addPlan(name: "整理一周读书笔记")!
        let p2 = state.addPlan(name: "给窗台薄荷换土")!
        let p3 = state.addPlan(name: "联系口腔诊所预约")!
        let p4 = state.addPlan(name: "整理电脑桌面文件夹")!
        let pUnmarked = state.addPlan(name: "尚未标福格要素的愿望")!
        let pLowInterest = state.addPlan(name: "暂时无感的愿望")!
        let pTodayActive = state.addPlan(name: "今天正在做的小木盘任务")!

        // 零兜底：完全未标记福格要素前，明日推荐严格为空
        XCTAssertTrue(state.tomorrowDeskRecommendedCandidates().isEmpty)
        XCTAssertTrue(state.defaultTomorrowDeskRecommendedIds().isEmpty)

        // 给 pTodayActive 标高分并确认够小摆上今日小木盘：绝不应被明日推荐抢占
        state.updatePlanMotivation(id: pTodayActive.id, level: .strong)
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: pTodayActive.id)

        // 给温室中 4 条标不同福格三要素 + 1 条标暂时无感 + 1 条留白
        state.updatePlanMotivation(id: p1.id, level: .strong)
        state.applyWarmthDowngrade(planId: p1.id, newMiniName: "先打开读书笔记写 3 行")
        state.togglePlanAnchorBinding(anchorId: anchor.id, planId: p1.id)

        state.updatePlanMotivation(id: p2.id, level: .strong)
        state.updatePlanAbilityTiny(id: p2.id, isTiny: true)

        state.updatePlanMotivation(id: p3.id, level: .strong)
        state.updatePlanAbilityTiny(id: p3.id, isTiny: true)
        state.updatePlanMotivation(id: p4.id, level: .medium)
        state.updatePlanAbilityTiny(id: p4.id, isTiny: true)
        state.updatePlanMotivation(id: pLowInterest.id, level: .low)

        // 验证推荐排序与零兜底过滤（排除未标与暂时无感；includeTodayCarryover: false 排除今日盘，默认 true 纳入今日未完）
        let greenhouseOnlyRanked = state.tomorrowDeskRecommendedCandidates(includeTodayCarryover: false)
        XCTAssertEqual(greenhouseOnlyRanked.map(\.plan.id), [p1.id, p2.id, p3.id, p4.id])
        XCTAssertFalse(greenhouseOnlyRanked.contains(where: { $0.plan.id == pUnmarked.id }))
        XCTAssertFalse(greenhouseOnlyRanked.contains(where: { $0.plan.id == pLowInterest.id }))
        XCTAssertFalse(greenhouseOnlyRanked.contains(where: { $0.plan.id == pTodayActive.id }))

        let withTodayRanked = state.tomorrowDeskRecommendedCandidates()
        XCTAssertTrue(withTodayRanked.contains(where: { $0.plan.id == pTodayActive.id && $0.isFromTodayDesk }))
        XCTAssertFalse(withTodayRanked.contains(where: { $0.plan.id == pUnmarked.id }))
        XCTAssertFalse(withTodayRanked.contains(where: { $0.plan.id == pLowInterest.id }))

        // 明日默认容量独立固定 3 格，彻底与今日低电量解耦
        state.setDailyEnergyLevel(.light)
        XCTAssertEqual(state.tomorrowDeskCapacity(), 3)
        XCTAssertEqual(state.defaultTomorrowDeskRecommendedIds(), [p1.id, p2.id, p3.id])

        state.setDailyEnergyLevel(.low)
        XCTAssertEqual(state.tomorrowDeskCapacity(), 3)
        XCTAssertEqual(state.defaultTomorrowDeskRecommendedIds(), [p1.id, p2.id, p3.id])

        // 只有在明日页手动切「明天留 1 件」时才会变 1
        state.setTomorrowDeskCapacity(1)
        XCTAssertEqual(state.tomorrowDeskCapacity(), 1)
        XCTAssertEqual(state.defaultTomorrowDeskRecommendedIds(), [p1.id])
        state.setTomorrowDeskCapacity(3)

        // 切回轻盈模式，用户手动微调勾选（允许选 p1, p2, p4，混入未过门禁的 pUnmarked 仍被门禁拦截，且支持从今日直接挪入明天）
        state.setDailyEnergyLevel(.light)
        let written = state.replaceTomorrowDeskPlans(
            selectedIds: [p1.id, p2.id, p4.id, pUnmarked.id, pLowInterest.id],
            allowManualAnyGreenhouse: false
        )
        XCTAssertEqual(written, 3)
        let tomorrowKey = state.tomorrowDayKey()
        XCTAssertEqual(Set(state.tomorrowScheduledDeskPlans.map(\.id)), Set([p1.id, p2.id, p4.id]))
        XCTAssertEqual(state.plans.first(where: { $0.id == p1.id })?.deskDateKey, tomorrowKey)
        XCTAssertEqual(state.plans.first(where: { $0.id == p4.id })?.deskDateKey, tomorrowKey)
        XCTAssertNil(state.plans.first(where: { $0.id == p3.id })?.deskDateKey)
        XCTAssertNil(state.plans.first(where: { $0.id == pUnmarked.id })?.deskDateKey)
        XCTAssertNil(state.plans.first(where: { $0.id == pLowInterest.id })?.deskDateKey)
        XCTAssertTrue(state.todayDeskPlans.contains(where: { $0.id == pTodayActive.id }))

        // 再次进入预览时默认保留已预约明天的 3 条
        XCTAssertEqual(Set(state.defaultTomorrowDeskRecommendedIds()), Set([p1.id, p2.id, p4.id]))

        // 今日低电量不再覆盖明天容量；清空明日小木盘预约正常归零
        state.setDailyEnergyLevel(.low)
        XCTAssertEqual(state.tomorrowDeskCapacity(), 3)
        let cleared = state.replaceTomorrowDeskPlans(selectedIds: [])
        XCTAssertEqual(cleared, 0)
        XCTAssertTrue(state.tomorrowScheduledDeskPlans.isEmpty)

        // 单卡预约保留大任务强制门禁（未标够小且无子步返回 .needsStarterStep）；支持从今日未完成直接挪到明天（移除今日占用）
        state.setDailyEnergyLevel(.light)
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: pUnmarked.id), .needsStarterStep)
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: p1.id), .scheduled)
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: p1.id), .alreadyScheduled)
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: p2.id), .scheduled)
        XCTAssertEqual(state.movePlanToTomorrowDesk(id: pTodayActive.id), .scheduled)
        XCTAssertFalse(state.todayDeskPlans.contains(where: { $0.id == pTodayActive.id }))
        XCTAssertEqual(state.plans.first(where: { $0.id == pTodayActive.id })?.deskDateKey, tomorrowKey)
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: p4.id), .deskFull(capacity: 3))
        XCTAssertEqual(state.tomorrowScheduledDeskPlans.count, 3)

        // 退回一个并放进 p3，验证取消静默撤销：改为 .low 动机或解绑锚点后，用户排入明天的事项不会悄无声息消失
        state.unschedulePlanFromTomorrowDesk(id: pTodayActive.id)
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: p3.id), .scheduled)
        state.updatePlanMotivation(id: p3.id, level: .low)
        XCTAssertEqual(state.plans.first(where: { $0.id == p3.id })?.deskDateKey, tomorrowKey)
        XCTAssertTrue(state.tomorrowScheduledDeskPlans.contains(where: { $0.id == p3.id }))

        // 仅靠锚点信号（且已确认够小）预约的愿望在解绑锚点并清除能力标记后也不会静默撤销明日预约
        state.unschedulePlanFromTomorrowDesk(id: p3.id)
        let pAnchorOnly = state.addPlan(name: "睡前放好水杯")!
        state.updatePlanAbilityTiny(id: pAnchorOnly.id, isTiny: true)
        state.togglePlanAnchorBinding(anchorId: anchor.id, planId: pAnchorOnly.id)
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: pAnchorOnly.id), .scheduled)
        state.togglePlanAnchorBinding(anchorId: anchor.id, planId: pAnchorOnly.id)
        state.updatePlanAbilityTiny(id: pAnchorOnly.id, isTiny: nil)
        XCTAssertEqual(state.plans.first(where: { $0.id == pAnchorOnly.id })?.deskDateKey, tomorrowKey)

        // 退回 pAnchorOnly 后放入 p3，再验证次日零点自然流转成今日小木盘
        state.unschedulePlanFromTomorrowDesk(id: pAnchorOnly.id)
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: p3.id), .scheduled)

        let tomorrowDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date().addingTimeInterval(86_400)
        _ = state.autoPopulateTodayDeskIfNeeded(now: tomorrowDate)
        let tomorrowActualKey = GentleCompanionEngine.formatLocalDayKey(Int64(tomorrowDate.timeIntervalSince1970 * 1000))
        let tomorrowDeskIds = Set(
            state.plans
                .filter { $0.parentId == nil && $0.status == .ongoing && $0.deskDateKey == tomorrowActualKey }
                .map(\.id)
        )
        XCTAssertEqual(tomorrowDeskIds, Set([p1.id, p2.id, p3.id]))
    }

    // MARK: - Build 10 轻装整理按动机分档冷却复检（很想做 3 天 / 有点想和先放着 7 天 / 暂时无感 14 天）

    func testBuild10DeclutterMotivationCooldownAndBatch() {
        let state = makeTestState()
        let baseNow = Date()
        let dayMs: TimeInterval = 86_400

        let pUnmarked = state.addPlan(name: "全新未整理愿望")!
        let pStrong = state.addPlan(name: "很想做的愿望")!
        let pMedium = state.addPlan(name: "有点想的愿望")!
        let pSkip = state.addPlan(name: "仅先放着的愿望")!
        let pLow = state.addPlan(name: "暂时无感的愿望")!

        // 1. 全部未整理前均位于待整理队列，冷却队列为空
        XCTAssertEqual(state.declutterDuePlans(now: baseNow).count, 5)
        XCTAssertTrue(state.declutterCoolingPlans(now: baseNow).isEmpty)

        // 2. 分别标记动机与先放着
        state.updatePlanMotivation(id: pStrong.id, level: .strong)
        state.updatePlanMotivation(id: pMedium.id, level: .medium)
        state.markPlanDeclutterReviewed(id: pSkip.id, now: baseNow)
        state.updatePlanMotivation(id: pLow.id, level: .low)

        // 当日：只有未标记愿望留在待整理，其余 4 项进入冷却列表
        XCTAssertEqual(state.declutterDuePlans(now: baseNow).map(\.id), [pUnmarked.id])
        XCTAssertEqual(
            Set(state.declutterCoolingPlans(now: baseNow).map(\.id)),
            Set([pStrong.id, pMedium.id, pSkip.id, pLow.id])
        )

        // 第 2 天（+2d + 1h）：全部分档仍在冷却中
        let day2 = baseNow.addingTimeInterval(2 * dayMs + 3600)
        XCTAssertEqual(state.declutterDuePlans(now: day2).map(\.id), [pUnmarked.id])

        // 第 3 天（+3d + 1h）：很想做（3 天冷却）重新进入待整理队列；其余仍在冷却
        let day3 = baseNow.addingTimeInterval(3 * dayMs + 3600)
        let dueDay3 = Set(state.declutterDuePlans(now: day3).map(\.id))
        XCTAssertTrue(dueDay3.contains(pStrong.id))
        XCTAssertFalse(dueDay3.contains(pMedium.id))
        XCTAssertFalse(dueDay3.contains(pSkip.id))
        XCTAssertFalse(dueDay3.contains(pLow.id))

        // 第 6 天（+6d + 1h）：有点想与先放着（7 天冷却）仍未到期
        let day6 = baseNow.addingTimeInterval(6 * dayMs + 3600)
        let dueDay6 = Set(state.declutterDuePlans(now: day6).map(\.id))
        XCTAssertFalse(dueDay6.contains(pMedium.id))
        XCTAssertFalse(dueDay6.contains(pSkip.id))

        // 第 7 天（+7d + 1h）：有点想与先放着重新回到待整理队列，暂时无感仍在冷却
        let day7 = baseNow.addingTimeInterval(7 * dayMs + 3600)
        let dueDay7 = Set(state.declutterDuePlans(now: day7).map(\.id))
        XCTAssertTrue(dueDay7.contains(pMedium.id))
        XCTAssertTrue(dueDay7.contains(pSkip.id))
        XCTAssertFalse(dueDay7.contains(pLow.id))

        // 第 13 天（+13d + 1h）：暂时无感（14 天冷却）仍未到期
        let day13 = baseNow.addingTimeInterval(13 * dayMs + 3600)
        XCTAssertFalse(state.declutterDuePlans(now: day13).map(\.id).contains(pLow.id))

        // 第 14 天（+14d + 1h）：暂时无感重新回归待整理队列供复检
        let day14 = baseNow.addingTimeInterval(14 * dayMs + 3600)
        XCTAssertTrue(state.declutterDuePlans(now: day14).map(\.id).contains(pLow.id))
        XCTAssertTrue(state.declutterCoolingPlans(now: day14).isEmpty)
    }

    func testBuild10ManualTomorrowDeskFreePick() {
        let state = makeTestState()
        let pTodayActive = state.addPlan(name: "今天正在进行的任务")!
        let pStrong = state.addPlan(name: "高动机愿望")!
        let pUnmarked = state.addPlan(name: "尚未标动机的普通愿望")!
        let pLow = state.addPlan(name: "暂时无感愿望")!

        _ = state.markTinyAndPlacePlanOnTodayDesk(id: pTodayActive.id)
        state.updatePlanMotivation(id: pStrong.id, level: .strong)
        state.updatePlanAbilityTiny(id: pStrong.id, isTiny: true)
        state.updatePlanMotivation(id: pLow.id, level: .low)

        // 1. 可选列表包含全温室项（排除今日小木盘正在进行的任务），高分推荐排在最前，未标动机紧随其后且严格 0 分
        let selectable = state.tomorrowDeskSelectableCandidates()
        XCTAssertFalse(selectable.contains(where: { $0.plan.id == pTodayActive.id }))
        XCTAssertEqual(selectable.first?.plan.id, pStrong.id)
        let unmarkedEntry = selectable.first(where: { $0.plan.id == pUnmarked.id })
        XCTAssertNotNil(unmarkedEntry)
        XCTAssertFalse(unmarkedEntry?.score.hasAnyFoggSignal ?? true)
        XCTAssertEqual(unmarkedEntry?.score.totalScore, 0)
        XCTAssertEqual(selectable.last?.plan.id, pLow.id)

        // 2. 经严格门禁确认够小后，手动自由任选可直接把未标动机的愿望放进明天小木盘，不伪造动机分且不抢占今日任务
        state.updatePlanAbilityTiny(id: pUnmarked.id, isTiny: true)
        let written = state.replaceTomorrowDeskPlans(
            selectedIds: [pUnmarked.id, pStrong.id, pTodayActive.id],
            allowManualAnyGreenhouse: true
        )
        XCTAssertEqual(written, 2)
        let tomorrowKey = state.tomorrowDayKey()
        XCTAssertEqual(Set(state.tomorrowScheduledDeskPlans.map(\.id)), Set([pUnmarked.id, pStrong.id]))
        let reloadedUnmarked = state.plans.first(where: { $0.id == pUnmarked.id })!
        XCTAssertEqual(reloadedUnmarked.deskDateKey, tomorrowKey)
        XCTAssertNil(reloadedUnmarked.motivationLevel)
        XCTAssertEqual(state.foggScoreBreakdown(for: reloadedUnmarked).abilityScore, 18)
        XCTAssertTrue(state.todayDeskPlans.contains(where: { $0.id == pTodayActive.id }))

        // 3. 下次进入明日盘，默认预勾保留已手动选择的 pUnmarked 与 pStrong（第 3 槽位留空不强塞无评分项）
        let defaults = state.defaultTomorrowDeskRecommendedIds()
        XCTAssertEqual(Set(defaults), Set([pUnmarked.id, pStrong.id]))
    }

    func testBuild11ZeroGuiltHabitRhythmRestAndGentleReturn() async {
        let state = makeTestState()
        let cal = Calendar.current
        let now = Date()
        let todayStart = cal.startOfDay(for: now)
        let weekday = cal.component(.weekday, from: todayStart)
        let daysFromMonday = (weekday + 5) % 7
        let mondayStart = cal.date(byAdding: .day, value: -daysFromMonday, to: todayStart)!
        let tuesdayStart = cal.date(byAdding: .day, value: 1, to: mondayStart)!
        let wednesdayStart = cal.date(byAdding: .day, value: 2, to: mondayStart)!
        let sundayNoon = cal.date(byAdding: .hour, value: 12, to: cal.date(byAdding: .day, value: 6, to: mondayStart)!)!

        // 1. 新建传 .freeform 与历史 nil 兼容
        let hFree = state.addHabit(name: "随心喝口水", rhythm: .freeform)!
        let hLegacy = state.addHabit(name: "老习惯未设节奏")!
        XCTAssertEqual(hFree.rhythm?.kind, .freeform)
        XCTAssertNil(hLegacy.rhythm)
        XCTAssertEqual(hFree.dailyState(on: now, calendar: cal), .availableToday)
        XCTAssertEqual(hLegacy.dailyState(on: now, calendar: cal), .availableToday)
        XCTAssertNil(hFree.daysSinceLastCheck(referenceDate: now, calendar: cal))

        // 2. 每周 N 天按自然周（周一至周日）去重自然日数达标后返回 .cycleSatisfied
        var weeklyHabit = state.addHabit(name: "本周三次舒展", rhythm: .weekly(3))!
        let monTs1 = Int64(cal.date(byAdding: .hour, value: 9, to: mondayStart)!.timeIntervalSince1970 * 1000)
        let monTs2 = Int64(cal.date(byAdding: .hour, value: 20, to: mondayStart)!.timeIntervalSince1970 * 1000)
        let tueTs = Int64(cal.date(byAdding: .hour, value: 10, to: tuesdayStart)!.timeIntervalSince1970 * 1000)
        let wedTs = Int64(cal.date(byAdding: .hour, value: 10, to: wednesdayStart)!.timeIntervalSince1970 * 1000)
        weeklyHabit.completionHistory = [monTs1, monTs2, tueTs] // 3 次记录但仅 2 个自然日
        weeklyHabit.totalDays = 3
        XCTAssertEqual(weeklyHabit.weekCheckedUniqueDayCount(referenceDate: sundayNoon, calendar: cal), 2)
        XCTAssertEqual(weeklyHabit.dailyState(on: sundayNoon, calendar: cal), .availableToday)
        weeklyHabit.completionHistory.append(wedTs)
        weeklyHabit.totalDays = 4
        XCTAssertEqual(weeklyHabit.weekCheckedUniqueDayCount(referenceDate: sundayNoon, calendar: cal), 3)
        XCTAssertEqual(weeklyHabit.dailyState(on: sundayNoon, calendar: cal), .cycleSatisfied)

        // 3. 指定星期非预定日返回 .offSchedule
        let mwHabit = state.addHabit(name: "一三五练字", rhythm: .specificDays([2, 4, 6]))!
        XCTAssertEqual(mwHabit.dailyState(on: mondayStart, calendar: cal), .availableToday)
        XCTAssertEqual(mwHabit.dailyState(on: tuesdayStart, calendar: cal), .offSchedule)

        // 4. 主动留白绝不伪造 completionHistory / totalDays / shineRecords；真实打卡后清除留白
        let hRest = state.addHabit(name: "温柔留白测试", rhythm: .dailyGentle)!
        let toggledOn = state.toggleHabitRestToday(id: hRest.id, now: now)
        XCTAssertTrue(toggledOn)
        let restingHabit = state.habits.first(where: { $0.id == hRest.id })!
        XCTAssertEqual(restingHabit.dailyState(on: now, calendar: cal), .restingToday)
        XCTAssertTrue(restingHabit.completionHistory.isEmpty)
        XCTAssertEqual(restingHabit.totalDays, 0)
        XCTAssertTrue(state.shineRecords.isEmpty)

        await state.checkHabit(id: hRest.id)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        let afterCheckHabit = state.habits.first(where: { $0.id == hRest.id })!
        XCTAssertEqual(afterCheckHabit.dailyState(on: now, calendar: cal), .checkedToday)
        XCTAssertEqual(afterCheckHabit.totalDays, 1)
        XCTAssertEqual(state.shineRecords.count, 1)
        XCTAssertFalse(afterCheckHabit.isResting(on: now, calendar: cal))

        // 5. 断档 >=3 天再打卡触发「温柔回归 · 重新上路」，严格排除首次新建打卡
        let hBrandNew = state.addHabit(name: "全新首次习惯", rhythm: .freeform)!
        await state.checkHabit(id: hBrandNew.id)
        XCTAssertNotEqual(state.activeCelebration?.antiHustleBadgeTitle, "温柔回归 · 重新上路")
        state.cancelPendingCelebration()

        XCTAssertEqual(
            CelebrationLibrary.computeAntiHustleBadgeTitle(
                stepNumberToday: 1,
                tier: .grand,
                sourceKind: .habit,
                habitReturnGapDays: 4,
                date: now
            ),
            "温柔回归 · 重新上路"
        )
        let fourDaysAgoTs = Int64(cal.date(byAdding: .day, value: -4, to: todayStart)!.timeIntervalSince1970 * 1000)
        let hGap = state.addHabit(name: "久违回归习惯", rhythm: .freeform)!
        if let gapIdx = state.habits.firstIndex(where: { $0.id == hGap.id }) {
            state.habits[gapIdx].completionHistory = [fourDaysAgoTs]
            state.habits[gapIdx].totalDays = 1
        }
        XCTAssertEqual(state.habits.first(where: { $0.id == hGap.id })?.daysSinceLastCheck(referenceDate: now, calendar: cal), 4)
        await state.checkHabit(id: hGap.id)
        XCTAssertEqual(state.activeCelebration?.antiHustleBadgeTitle, "温柔回归 · 重新上路")
        state.cancelPendingCelebration()

        // 6. 休眠返回 .dormant 且 Widget 深链不打卡休眠习惯
        let shineCountBeforeDormant = state.shineRecords.count
        state.toggleHabitStatus(id: hFree.id)
        let dormantHabit = state.habits.first(where: { $0.id == hFree.id })!
        XCTAssertEqual(dormantHabit.dailyState(on: now, calendar: cal), .dormant)
        let handled = await state.handleWidgetDeepLink(
            URL(string: "microaction://complete-habit?id=\(hFree.id)")!
        )
        XCTAssertFalse(handled)
        XCTAssertEqual(state.shineRecords.count, shineCountBeforeDormant)
    }

    func testBuild11FolioMonthIndexColdHotShardsAndCollectibleFixes() {
        let cal = Calendar.current
        let now = Date()
        let currentYear = cal.component(.year, from: now)
        let coldYear = currentYear - 1

        var mComps = DateComponents()
        mComps.year = currentYear
        mComps.month = 3
        mComps.day = 5
        mComps.hour = 10
        let mar5 = cal.date(from: mComps)!
        mComps.day = 5
        mComps.hour = 14
        let mar5Afternoon = cal.date(from: mComps)!
        mComps.day = 18
        mComps.hour = 9
        let mar18 = cal.date(from: mComps)!

        let r1 = ShineRecord(id: "r1", timestamp: Int64(mar5.timeIntervalSince1970 * 1000), title: "早晨散步", isGrand: false, stepWeight: 1)
        let r2 = ShineRecord(id: "r2", timestamp: Int64(mar5Afternoon.timeIntervalSince1970 * 1000), title: "收尾工作", isGrand: false, stepWeight: 3)
        let r3 = ShineRecord(id: "r3", timestamp: Int64(mar18.timeIntervalSince1970 * 1000), title: "温柔盖章", isGrand: true, stepWeight: 2)

        // 1. ShineMonthIndex 按日聚合成「1 日 1 枝/叶」且增删保持 O(1) 一致性
        var idx = ShineMonthIndex.build(from: [r1, r2, r3], calendar: cal)
        XCTAssertEqual(idx.totalRecordCount, 3)
        XCTAssertEqual(idx.totalWeightedSteps, 6)
        let marBucket = idx.bucket(year: currentYear, month: 3)!
        XCTAssertEqual(marBucket.activeDayCount, 2)
        XCTAssertLessThanOrEqual(marBucket.days.count, 31)
        XCTAssertEqual(marBucket.days[0].botanicalTier, 2) // totalWeight = 4, hasGrand = false -> tier 2
        XCTAssertEqual(marBucket.days[1].botanicalTier, 3) // hasGrand = true -> tier 3

        let layoutNodes = FolioMonthLayoutCache.nodes(for: marBucket)
        XCTAssertEqual(layoutNodes.count, 2)
        for n in layoutNodes {
            XCTAssertGreaterThanOrEqual(n.normalizedPoint.x, 0.12)
            XCTAssertLessThanOrEqual(n.normalizedPoint.x, 0.88)
        }

        XCTAssertTrue(idx.remove(id: "r2"))
        XCTAssertEqual(idx.totalRecordCount, 2)
        XCTAssertEqual(idx.totalWeightedSteps, 3)
        XCTAssertEqual(idx.bucket(year: currentYear, month: 3)?.days.first?.botanicalTier, 1)

        // 2. 冷热按年分片 JSON 存储：往年冷数据自动拆入 shine_<coldYear>.json，重载后完整合并
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("shard_test_\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: tempDir)
        }
        let storeFile = tempDir.appendingPathComponent("micro_store.json")
        let shardFile = tempDir.appendingPathComponent("micro_store_shine_shards/shine_\(coldYear).json")

        var coldComps = DateComponents()
        coldComps.year = coldYear
        coldComps.month = 11
        coldComps.day = 12
        coldComps.hour = 15
        let coldDate = cal.date(from: coldComps)!
        let rCold = ShineRecord(id: "r_cold", timestamp: Int64(coldDate.timeIntervalSince1970 * 1000), title: "去年的微步", isGrand: true, stepWeight: 1)
        let rHot = ShineRecord(id: "r_hot", timestamp: Int64(now.timeIntervalSince1970 * 1000), title: "今年的微步", isGrand: true, stepWeight: 2)

        var snap = AppBackupData.empty
        snap.shineRecords = [rHot, rCold]
        let writerStore = LocalStoreService(customURL: storeFile)
        writerStore.save(snap)

        XCTAssertTrue(FileManager.default.fileExists(atPath: shardFile.path), "冷年分片 shine_\(coldYear).json 必须落盘")
        let rawHotData = try! Data(contentsOf: storeFile)
        let rawHotDecoded = try! JSONDecoder().decode(AppBackupData.self, from: rawHotData)
        XCTAssertEqual(rawHotDecoded.shineRecords.map(\.id), ["r_hot"], "热年主文件仅保留当年发光记录")

        let readerStore = LocalStoreService(customURL: storeFile)
        let loaded = readerStore.load()
        XCTAssertEqual(Set(loaded.shineRecords.map(\.id)), Set(["r_hot", "r_cold"]))

        // 3. EcoCollectibleCatalog 铭文加权不越界 + col_16 去重 + col_18 取消 6 签跳关
        let weighted20Recs = (0..<20).map { i in
            ShineRecord(
                id: "w_\(i)",
                timestamp: Int64(now.timeIntervalSince1970 * 1000) - Int64((20 - i) * 3600_000),
                title: "大步\(i)",
                isGrand: i < 5,
                stepWeight: 3
            )
        }
        let evaluated = EcoCollectibleCatalog.evaluate(
            shineRecords: Array(weighted20Recs.reversed()),
            plans: [],
            habits: [],
            anchors: [],
            collectedFortuneIds: Set(["f-1", "f-2", "f-3", "f-4", "f-5", "f-6"])
        )
        let col12 = evaluated.first(where: { $0.id == "col_12" })!
        XCTAssertTrue(col12.isUnlocked)
        XCTAssertNotNil(col12.inscribedStepText, "加权 60 步但仅 20 条记录时 col_12 铭文绝不能越界丢失")
        let col16 = evaluated.first(where: { $0.id == "col_16" })!
        XCTAssertFalse(col16.isUnlocked, "col_16 改为 12 次落印，与 col_06 已分离")
        let col18 = evaluated.first(where: { $0.id == "col_18" })!
        XCTAssertFalse(col18.isUnlocked, "仅集齐 6 张松弛签不得跳关解锁 col_18")
    }

    // MARK: - Build 12 大任务微步上盘、严格门禁、当天通关次日续接、手写收官与明日盘 1 进 1 出

    func testBuild12BigTaskMicroStepGateAndTomorrowSwap() async {
        let state = makeTestState()

        // 1. 严格门禁：无子步且未标「已经很小了」的愿望，手动上盘被拦截为 .needsStarterStep，自动排盘也绝对拦截
        let bigGoal = state.addPlan(name: "更新个人简历")!
        state.updatePlanMotivation(id: bigGoal.id, level: .strong)
        let liveBigGoal = state.plans.first(where: { $0.id == bigGoal.id })!
        XCTAssertFalse(state.isEligibleForTodayDesk(liveBigGoal))
        XCTAssertEqual(state.placePlanOnTodayDesk(id: bigGoal.id), .needsStarterStep(plan: liveBigGoal))
        XCTAssertTrue(state.rankedFoggCandidates(from: state.greenhousePlans).isEmpty)
        XCTAssertEqual(state.autoPopulateTodayDeskIfNeeded(), 0)

        // 2. 通过 5 秒轻窗「写第 1 条起手子步」上盘，并再添第 2 子步：前台只展示第 1 条未完成子步
        let firstPlacement = state.prepareAndPlacePlanOnTodayDesk(parentId: bigGoal.id, starterStepName: "先补今年项目")
        XCTAssertEqual(firstPlacement, .placed)
        let sub1 = state.directSubPlans(of: bigGoal.id).first!
        let sub2 = state.addSubPlan(parentId: bigGoal.id, name: "再找旧简历")!
        // addSubPlan 默认按自然顺序追加到末尾，前台展示第 1 条未完成子步（sub1）
        let presDay1 = state.todayDeskPresentation(for: state.plans.first(where: { $0.id == bigGoal.id })!)
        if case .activeSubStep(let parentName, let done, let total) = presDay1.kind {
            XCTAssertEqual(parentName, "更新个人简历")
            XCTAssertEqual(done, 0)
            XCTAssertEqual(total, 2)
        } else {
            XCTFail("有未完成子步时，今日小木盘投影应为 .activeSubStep")
        }
        let firstActionId = presDay1.actionPlan.id
        let secondActionId = (firstActionId == sub1.id) ? sub2.id : sub1.id

        // 3. 勾完第 1 子步并盖章庆祝：绝不自动勾父愿望，今日小木盘此槽立刻清空通关并退回温室
        await state.togglePlanStatus(id: firstActionId)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.plans.first(where: { $0.id == firstActionId })?.status, .completed)
        XCTAssertEqual(state.plans.first(where: { $0.id == bigGoal.id })?.status, .ongoing, "子步完成绝不自动完成父愿望")
        XCTAssertTrue(state.todayDeskPlans.isEmpty, "完成今日这一小步即当日通关，父愿望平稳退回温室")
        XCTAssertNil(state.plans.first(where: { $0.id == bigGoal.id })?.deskDateKey)

        // 4. 次日打开 App：保留福格评分自动续接排上第 2 子步
        let tomorrowDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date().addingTimeInterval(86_400)
        let day2Placed = state.autoPopulateTodayDeskIfNeeded(now: tomorrowDate)
        XCTAssertEqual(day2Placed, 1)
        let liveBigDay2 = state.plans.first(where: { $0.id == bigGoal.id })!
        let presDay2 = state.todayDeskPresentation(for: liveBigDay2)
        XCTAssertEqual(presDay2.actionPlan.id, secondActionId)

        // 5. 勾完最后 1 条子步并盖章后，父愿望依然 .ongoing（必须手动勾选完成），且次日以「待收官」形态放行上盘
        await state.togglePlanStatus(id: secondActionId)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        let liveAfterAllSubs = state.plans.first(where: { $0.id == bigGoal.id })!
        XCTAssertEqual(liveAfterAllSubs.status, .ongoing)
        XCTAssertTrue(state.isEligibleForTodayDesk(liveAfterAllSubs))
        let readyPres = state.todayDeskPresentation(for: liveAfterAllSubs)
        XCTAssertEqual(readyPres.kind, .readyToCloseParent(completedSubCount: 2))

        // 6. 标记「已经很小了」直接上盘 + 明日盘 1 进 1 出与手动锁定不被新整理高分偷换
        let t1 = state.addPlan(name: "喝温水")!
        let t2 = state.addPlan(name: "浇绿植")!
        let t3 = state.addPlan(name: "倒垃圾")!
        let t4 = state.addPlan(name: "拿快递")!
        state.updatePlanMotivation(id: t1.id, level: .medium)
        state.updatePlanAbilityTiny(id: t1.id, isTiny: true)
        state.updatePlanMotivation(id: t2.id, level: .medium)
        state.updatePlanAbilityTiny(id: t2.id, isTiny: true)
        state.updatePlanMotivation(id: t3.id, level: .medium)
        state.updatePlanAbilityTiny(id: t3.id, isTiny: true)
        state.updatePlanMotivation(id: t4.id, level: .strong)
        state.updatePlanAbilityTiny(id: t4.id, isTiny: true)

        // 手动锁定 t1, t2, t3 进明日盘后，即便 t4（strong）分数更高，defaultTomorrowDeskRecommendedIds 仍锁定保留 t1, t2, t3
        let writtenManual = state.replaceTomorrowDeskPlans(selectedIds: [t1.id, t2.id, t3.id], allowManualAnyGreenhouse: true)
        XCTAssertEqual(writtenManual, 3)
        XCTAssertEqual(Set(state.defaultTomorrowDeskRecommendedIds()), Set([t1.id, t2.id, t3.id]))

        // 显式触发明日盘 1 进 1 出置换（用 t4 换下 t3）
        XCTAssertTrue(state.swapPlanOntoTomorrowDesk(incomingId: t4.id, outgoingId: t3.id))
        XCTAssertEqual(Set(state.tomorrowScheduledDeskPlans.map(\.id)), Set([t1.id, t2.id, t4.id]))

        // markTinyAndPlacePlanOnTodayDesk 正常放行单步小事
        state.setDailyEnergyLevel(.light)
        let smallDirect = state.addPlan(name: "给电脑充上电")!
        XCTAssertEqual(state.markTinyAndPlacePlanOnTodayDesk(id: smallDirect.id), .placed)
        XCTAssertEqual(state.todayDeskPresentation(for: smallDirect).kind, .singleTiny)
    }

    func testBuild13DeskCompletionBonusDualAnchorsAndJoyCelebration() async throws {
        let state = makeTestState()
        state.setPreferInstantPlanComplete(false)
        state.setDailyEnergyLevel(.light)

        // 1. 今日小木盘完成 3 件满容量 + 温室未上盘直接勾完计入彩蛋加餐 +1 + 取消完成清理标记 + 级联子步不重复计入
        let p1 = state.addPlan(name: "喝一杯温水")!
        let p2 = state.addPlan(name: "回复一条消息")!
        let p3 = state.addPlan(name: "整理桌角三张纸")!
        let g1 = state.addPlan(name: "温室里顺手擦拭镜子")!
        for p in [p1, p2, p3, g1] {
            state.updatePlanMotivation(id: p.id, level: .medium)
            state.updatePlanAbilityTiny(id: p.id, isTiny: true)
        }

        XCTAssertEqual(state.placePlanOnTodayDesk(id: p1.id), .placed)
        XCTAssertEqual(state.placePlanOnTodayDesk(id: p2.id), .placed)
        XCTAssertEqual(state.placePlanOnTodayDesk(id: p3.id), .placed)

        await state.togglePlanStatus(id: p1.id)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        await state.togglePlanStatus(id: p2.id)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        await state.togglePlanStatus(id: p3.id)
        state.confirmPendingCelebration(collectedFortuneId: nil)

        XCTAssertEqual(state.todayDeskCompletedItems.count, 3)
        XCTAssertTrue(state.todayDeskPlans.isEmpty)
        XCTAssertEqual(state.todayDeskBonusCount, 0, "刚好满 3 件属于今日圆满封盘，不算超额加餐")

        // 温室未上盘愿望直接勾完 -> 计入今日温室直勾 & 彩蛋加餐 +1
        await state.togglePlanStatus(id: g1.id)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.todayGreenhouseCompletedItems.map(\.id), [g1.id])
        XCTAssertEqual(state.todayDeskBonusCount, 1)

        // 取消完成 p1 应清理 completedOnDeskDateKey
        await state.togglePlanStatus(id: p1.id)
        let revertedP1 = state.plans.first(where: { $0.id == p1.id })
        XCTAssertEqual(revertedP1?.status, .ongoing)
        XCTAssertNil(revertedP1?.completedOnDeskDateKey)
        XCTAssertEqual(state.todayDeskCompletedItems.count, 2)

        // 父愿望带子步整棵勾完：子步应标 isCascadeCompleted = true，不虚增彩蛋加餐计数
        let bigWithSub = state.addPlan(name: "整理相册")!
        let subA = state.addSubPlan(parentId: bigWithSub.id, name: "删重复截图")!
        let subB = state.addSubPlan(parentId: bigWithSub.id, name: "建季度文件夹")!
        await state.togglePlanStatus(id: bigWithSub.id)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.plans.first(where: { $0.id == subA.id })?.isCascadeCompleted, true)
        XCTAssertEqual(state.plans.first(where: { $0.id == subB.id })?.isCascadeCompleted, true)
        XCTAssertEqual(state.todayGreenhouseCompletedItems.map(\.id), [bigWithSub.id, g1.id])

        // 2. 模型向后兼容（旧 JSON 无新字段）+ 双轨锚点 + 双向配方 + 局部多选合盖 + 15秒排练 + 自然想起
        let legacyPlanJSON = """
        {"id":"legacy-p","name":"旧愿望","status":0,"createTime":1700000000000,"isPinned":false,"isMainContradiction":false,"decompositionLevel":0,"groupColorIndex":-1,"skipStaleHint":false,"isEasyToHandle":false,"priorityLevel":0}
        """.data(using: .utf8)!
        let decodedLegacyPlan = try JSONDecoder().decode(PlanItem.self, from: legacyPlanJSON)
        XCTAssertNil(decodedLegacyPlan.completedOnDeskDateKey)
        XCTAssertNil(decodedLegacyPlan.isCascadeCompleted)

        let legacyAnchorJSON = """
        {"id":"legacy-a","name":"旧时间锚点","triggerTime":"08:30","repeatCycle":"每天","weeklyWeekday":2,"monthlyDay":1,"reminderEnabled":true,"alarmEnabled":false,"planIds":[],"habitIds":[]}
        """.data(using: .utf8)!
        let decodedLegacyAnchor = try JSONDecoder().decode(AnchorItem.self, from: legacyAnchorJSON)
        XCTAssertNil(decodedLegacyAnchor.triggerTrack)
        XCTAssertNil(decodedLegacyAnchor.lifeCueAction)
        XCTAssertNil(decodedLegacyAnchor.roughWindow)
        XCTAssertNil(decodedLegacyAnchor.physicalCue)
        XCTAssertEqual(decodedLegacyAnchor.effectiveTriggerTrack, .timedClock)
        XCTAssertEqual(decodedLegacyAnchor.triggerTime, "08:30")

        let lifeAnchor = state.addAnchor(
            name: "晨间洗漱",
            triggerTime: "",
            repeatCycle: .daily,
            alarmEnabled: false,
            reminderEnabled: false,
            triggerTrack: .lifeCue,
            lifeCueAction: "刷完牙放下牙杯",
            roughWindow: .morning,
            physicalCue: "牙杯旁放牙线"
        )!
        XCTAssertEqual(lifeAnchor.triggerTime, "")
        XCTAssertNil(lifeAnchor.hourAndMinute)
        XCTAssertEqual(lifeAnchor.displayTriggerBadge, "晨起")
        let dualAnchor = state.addAnchor(
            name: "晚间合电脑",
            triggerTime: "21:30",
            repeatCycle: .daily,
            alarmEnabled: true,
            reminderEnabled: true,
            triggerTrack: .dualTrack,
            lifeCueAction: "合上电脑盖子",
            roughWindow: .night,
            physicalCue: "电脑旁放护手霜"
        )!
        XCTAssertEqual(dualAnchor.triggerTime, "21:30")
        XCTAssertTrue(dualAnchor.alarmEnabled)
        XCTAssertTrue(dualAnchor.reminderEnabled)

        let habit1 = state.addHabit(name: "使用牙线", isCoreHabit: true, rhythm: .dailyGentle)!
        state.updateHabitStarterStep(id: habit1.id, starterStep: "抽 1 根牙线")
        let habit2 = state.addHabit(name: "抹护手霜", isCoreHabit: false, rhythm: .freeform)!
        state.toggleHabitAnchorBinding(anchorId: lifeAnchor.id, habitId: habit1.id)
        state.toggleHabitAnchorBinding(anchorId: lifeAnchor.id, habitId: habit2.id)

        XCTAssertEqual(state.boundAnchors(forHabitId: habit1.id).map(\.id), [lifeAnchor.id])
        XCTAssertEqual(
            state.foggFormulaText(for: state.habits.first(where: { $0.id == habit1.id })!, anchor: lifeAnchor),
            "在「刷完牙放下牙杯」之后 → 先做「抽 1 根牙线」"
        )

        state.recordAnchorRehearsal(anchorId: lifeAnchor.id)
        XCTAssertNotNil(state.anchors.first(where: { $0.id == lifeAnchor.id })?.rehearsedAtMs)

        state.updateAnchorCueDetails(
            anchorId: lifeAnchor.id,
            triggerTrack: .lifeCue,
            lifeCueAction: "放好漱口杯",
            roughWindow: .morning,
            physicalCue: "镜子角落贴小绿点"
        )
        XCTAssertEqual(state.anchors.first(where: { $0.id == lifeAnchor.id })?.trimmedLifeCueAction, "放好漱口杯")
        XCTAssertEqual(state.anchors.first(where: { $0.id == lifeAnchor.id })?.trimmedPhysicalCue, "镜子角落贴小绿点")

        // 局部多选一次合盖（只勾 habit1，habit2 不被误勾）
        await state.completeSelectedForAnchor(anchorId: lifeAnchor.id, planIds: [], habitIds: [habit1.id])
        XCTAssertNotNil(state.activeCelebration)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.habits.first(where: { $0.id == habit1.id })?.totalDays, 1)
        XCTAssertEqual(state.habits.first(where: { $0.id == habit2.id })?.totalDays, 0)

        // 自然想起来了！高阶庆祝累计自然想起次数
        await state.celebrateNaturalRecallForAnchor(anchorId: lifeAnchor.id, planIds: [], habitIds: [habit2.id])
        state.confirmPendingCelebration(collectedFortuneId: nil)
        let updatedLifeAnchor = state.anchors.first(where: { $0.id == lifeAnchor.id })!
        XCTAssertEqual(updatedLifeAnchor.naturalRecallCount, 1)
        XCTAssertNotNil(updatedLifeAnchor.lastNaturalRecallMs)
        XCTAssertTrue(state.shineRecords.contains(where: { $0.sourceKind == .naturalRecallAnchor }))

        // 3. 去百分制洞察引擎：子步不充当顶层愿望，习惯不双倍计分
        let now = Date()
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let ongoingTop = PlanItem(id: "top-o", name: "顶层进行中愿望", status: .ongoing, createTime: nowMs - 86_400_000)
        let completedTop = PlanItem(id: "top-c", name: "顶层已完成愿望", status: .completed, createTime: nowMs - 86_400_000, completeTime: nowMs - 1_000)
        let completedChildA = PlanItem(id: "sub-a", name: "子步A", status: .completed, createTime: nowMs - 3_000, completeTime: nowMs - 2_000, parentId: ongoingTop.id)
        let completedChildB = PlanItem(id: "sub-b", name: "子步B", status: .completed, createTime: nowMs - 2_500, completeTime: nowMs - 1_500, parentId: ongoingTop.id)
        let habitRec = ShineRecord(id: "hr-1", timestamp: nowMs - 500, title: "使用牙线", isGrand: true, sourceKind: .habit)
        let trackedHabit = HabitItem(id: "h-track", name: "使用牙线", totalDays: 1, completionHistory: [nowMs - 500])
        let analyticsSnap = LocalAnalyticsEngine.analyze(
            plans: [ongoingTop, completedTop, completedChildA, completedChildB],
            habits: [trackedHabit],
            anchors: [],
            records: [habitRec],
            now: now
        )
        XCTAssertEqual(analyticsSnap.topOngoingCount, 1)
        XCTAssertEqual(analyticsSnap.topCompletedCount, 1)
        XCTAssertEqual(analyticsSnap.staleWishes.count, 1)
        XCTAssertEqual(analyticsSnap.todayHabitChecksCount, 1)
        XCTAssertEqual(analyticsSnap.todayStepsCount, 1)
        XCTAssertTrue(["暖阳丰茂期", "林荫稳步期", "清风漫步期", "微光舒展期", "初芽静栖期"].contains(analyticsSnap.phaseTitle))

        // 4. 高喜悦庆祝动作库 & 昨日真实高光零兜底 + 真实回放非空分支 & 随时为自己庆祝
        XCTAssertGreaterThanOrEqual(AppState.defaultCelebrationRituals.count, 16)
        XCTAssertNil(state.yesterdayRealHighlightRecord(), "无昨日真实记录时绝不伪造高光")

        let legacyShineJSON = """
        {"id":"legacy-s","timestamp":1700000000000,"title":"旧发光记录","isGrand":false,"colorSeed":2}
        """.data(using: .utf8)!
        let decodedLegacyShine = try JSONDecoder().decode(ShineRecord.self, from: legacyShineJSON)
        XCTAssertNil(decodedLegacyShine.sourceKind)

        let yestId = UUID().uuidString
        let yestURL = FileManager.default.temporaryDirectory.appendingPathComponent("micro_action_yest_\(yestId).json")
        let yestSuite = "com.microaction.tests.yest.\(yestId)"
        let yestDefaults = UserDefaults(suiteName: yestSuite)!
        yestDefaults.removePersistentDomain(forName: yestSuite)
        defer {
            yestDefaults.removePersistentDomain(forName: yestSuite)
            try? FileManager.default.removeItem(at: yestURL)
        }
        let todayStartMs = Int64(Calendar.current.startOfDay(for: now).timeIntervalSince1970 * 1000)
        let yestMidMs = todayStartMs - 12 * 3_600_000
        let yestNormal = ShineRecord(id: "y-norm", timestamp: yestMidMs, title: "昨日普通步", isGrand: false)
        let yestGrand = ShineRecord(id: "y-grand", timestamp: yestMidMs - 1_000, title: "昨日高光愿望", isGrand: true, sourceKind: .plan)
        let yestStore = LocalStoreService(customURL: yestURL)
        var yestBackup = AppBackupData.empty
        yestBackup.shineRecords = [yestNormal, yestGrand]
        yestStore.save(yestBackup)
        let yestState = AppState(store: yestStore, defaults: yestDefaults, preloadNetwork: false)
        XCTAssertEqual(yestState.yesterdayRealHighlightRecord(now: now)?.id, "y-grand")

        await state.presentPendingFreeCelebration(title: "今天开心放把烟花", sourceKind: .joyCelebration, emitSensory: false)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertTrue(state.shineRecords.contains(where: { $0.sourceKind == .joyCelebration && $0.title == "今天开心放把烟花" }))
    }

    // MARK: - 习惯轻装整理 · 福格三要素、分档冷却复检与零兜底

    func testHabitDeclutterFoggTriadCooldownAndZeroFallback() throws {
        // 1. 老版本习惯 JSON 向后兼容（缺省新增字段严格保持 nil）
        let legacyHabitJSON = """
        {"id":"legacy-h","name":"每天读书半小时","status":"进行中","createTime":1700000000000,"totalDays":3,"completionHistory":[1700000000000],"isPinned":false,"isCoreHabit":true}
        """.data(using: .utf8)!
        let decodedLegacyHabit = try JSONDecoder().decode(HabitItem.self, from: legacyHabitJSON)
        XCTAssertNil(decodedLegacyHabit.motivationLevel)
        XCTAssertNil(decodedLegacyHabit.actionAbilityTiny)
        XCTAssertNil(decodedLegacyHabit.foggReviewedAtMs)
        XCTAssertNil(decodedLegacyHabit.originalWarmName)
        XCTAssertNil(decodedLegacyHabit.lastTouchedAtMs)

        let state = makeTestState()
        let baseNow = Date()
        let dayMs: TimeInterval = 86_400

        let hUnmarked = state.addHabit(name: "全新核心习惯", isCoreHabit: true, rhythm: .dailyGentle)!
        let hStrong = state.addHabit(name: "每天早起跑五公里")!
        let hMedium = state.addHabit(name: "睡前拉伸十分钟")!
        let hSkip = state.addHabit(name: "先养着的习惯")!
        let hLow = state.addHabit(name: "暂时无感的习惯")!
        let anchor = state.addAnchor(
            name: "早晨刷牙后",
            triggerTime: "",
            repeatCycle: .daily,
            alarmEnabled: false,
            reminderEnabled: false,
            triggerTrack: .lifeCue,
            lifeCueAction: "放好漱口杯",
            roughWindow: .morning
        )!

        // 2. 严格零兜底：即使设为核心且每日节奏，未标任何福格要素前，三要素分与总分严格为 0
        let unmarkedBreakdown = state.habitFoggScoreBreakdown(for: hUnmarked)
        XCTAssertFalse(unmarkedBreakdown.hasAnyFoggSignal)
        XCTAssertEqual(unmarkedBreakdown.motivationScore, 0)
        XCTAssertEqual(unmarkedBreakdown.abilityScore, 0)
        XCTAssertEqual(unmarkedBreakdown.promptScore, 0)
        XCTAssertEqual(unmarkedBreakdown.timeOrderScore, 0)
        XCTAssertEqual(unmarkedBreakdown.totalScore, 0)

        // 3. 福格三要素打通：动机 + 改小标题保留原名 + 30 秒起步微步 + 绑定生活锚点
        state.updateHabitMotivation(id: hStrong.id, level: .strong)
        state.applyHabitWarmthDowngrade(habitId: hStrong.id, newMiniName: "换好运动鞋出门走两分钟")
        state.updateHabitStarterStep(id: hStrong.id, starterStep: "把跑鞋摆在门垫边", markReviewed: true)
        state.toggleHabitAnchorBinding(anchorId: anchor.id, habitId: hStrong.id)

        let strongModel = state.habits.first(where: { $0.id == hStrong.id })!
        XCTAssertEqual(strongModel.name, "换好运动鞋出门走两分钟")
        XCTAssertEqual(strongModel.originalWarmName, "每天早起跑五公里")
        XCTAssertEqual(strongModel.actionAbilityTiny, true)
        let strongBreakdown = state.habitFoggScoreBreakdown(for: strongModel)
        XCTAssertTrue(strongBreakdown.hasAnyFoggSignal)
        XCTAssertEqual(strongBreakdown.motivationScore, 40)
        XCTAssertEqual(strongBreakdown.abilityScore, 25)
        XCTAssertEqual(strongBreakdown.promptScore, 20)

        // 明确标「暂时无感」不叠加时间顺序助推分
        state.updateHabitMotivation(id: hLow.id, level: .low)
        let lowModel = state.habits.first(where: { $0.id == hLow.id })!
        let lowBreakdown = state.habitFoggScoreBreakdown(for: lowModel)
        XCTAssertEqual(lowBreakdown.motivationScore, 6)
        XCTAssertEqual(lowBreakdown.timeOrderScore, 0)
        XCTAssertEqual(lowBreakdown.totalScore, 6)

        // 4. 分档冷却复检（很想做 3 天 / 有点想和先养着 7 天 / 暂时无感 14 天）
        state.updateHabitMotivation(id: hMedium.id, level: .medium)
        state.markHabitDeclutterReviewed(id: hSkip.id, now: baseNow)

        let dueDay0 = Set(state.declutterDueHabits(now: baseNow).map(\.id))
        XCTAssertTrue(dueDay0.contains(hUnmarked.id))
        XCTAssertFalse(dueDay0.contains(hStrong.id))
        XCTAssertFalse(dueDay0.contains(hMedium.id))
        XCTAssertFalse(dueDay0.contains(hSkip.id))
        XCTAssertFalse(dueDay0.contains(hLow.id))

        let day3 = baseNow.addingTimeInterval(3 * dayMs + 3600)
        let dueDay3 = Set(state.declutterDueHabits(now: day3).map(\.id))
        XCTAssertTrue(dueDay3.contains(hStrong.id))
        XCTAssertFalse(dueDay3.contains(hMedium.id))
        XCTAssertFalse(dueDay3.contains(hSkip.id))
        XCTAssertFalse(dueDay3.contains(hLow.id))

        let day7 = baseNow.addingTimeInterval(7 * dayMs + 3600)
        let dueDay7 = Set(state.declutterDueHabits(now: day7).map(\.id))
        XCTAssertTrue(dueDay7.contains(hMedium.id))
        XCTAssertTrue(dueDay7.contains(hSkip.id))
        XCTAssertFalse(dueDay7.contains(hLow.id))

        let day14 = baseNow.addingTimeInterval(14 * dayMs + 3600)
        XCTAssertTrue(state.declutterDueHabits(now: day14).map(\.id).contains(hLow.id))

        // 5. 先休眠幂等移入林间休眠并退出待整理，重复调用仍保持休眠
        state.hibernateHabitFromDeclutter(id: hMedium.id, now: day7)
        state.hibernateHabitFromDeclutter(id: hMedium.id, now: day7)
        XCTAssertEqual(state.habits.first(where: { $0.id == hMedium.id })?.status, .stopped)
        XCTAssertFalse(state.declutterDueHabits(now: day14).contains(where: { $0.id == hMedium.id }))

        // 6. 改小标题与原名一致时为幂等空操作，绝不伪造降档留痕；清除动机/微步/锚点后分数严格归零
        state.applyHabitWarmthDowngrade(habitId: hUnmarked.id, newMiniName: hUnmarked.name)
        let unchangedUnmarked = state.habits.first(where: { $0.id == hUnmarked.id })!
        XCTAssertNil(unchangedUnmarked.originalWarmName)
        XCTAssertNil(unchangedUnmarked.actionAbilityTiny)
        XCTAssertFalse(state.habitFoggScoreBreakdown(for: unchangedUnmarked).hasAnyFoggSignal)

        state.updateHabitMotivation(id: hLow.id, level: nil)
        let clearedLow = state.habits.first(where: { $0.id == hLow.id })!
        XCTAssertFalse(state.habitFoggScoreBreakdown(for: clearedLow).hasAnyFoggSignal)
        XCTAssertEqual(state.habitFoggScoreBreakdown(for: clearedLow).totalScore, 0)

        // 冷却队列与排序模式切换校验
        XCTAssertTrue(state.declutterCoolingHabits(now: baseNow).contains(where: { $0.id == hStrong.id }))
        state.setHabitSortMode(.foggScore)
        XCTAssertEqual(state.habitSortMode, .foggScore)

        // 7. 备份导出导入完整保留习惯福格三要素字段
        let exported = try state.exportBackupJSON()
        let restored = makeTestState()
        try restored.importBackupJSON(exported)
        let restoredStrong = restored.habits.first(where: { $0.id == hStrong.id })!
        XCTAssertEqual(restoredStrong.motivationLevel, .strong)
        XCTAssertEqual(restoredStrong.originalWarmName, "每天早起跑五公里")
        XCTAssertEqual(restoredStrong.actionAbilityTiny, true)
        XCTAssertEqual(restoredStrong.starterStep, "把跑鞋摆在门垫边")
        XCTAssertNotNil(restoredStrong.foggReviewedAtMs)

        // 8. 显式清空起步微步、能力标记与解绑锚点后，仅剩动机分
        restored.updateHabitStarterStep(id: hStrong.id, starterStep: nil, markReviewed: true)
        restored.updateHabitAbilityTiny(id: hStrong.id, isTiny: nil)
        restored.toggleHabitAnchorBinding(anchorId: anchor.id, habitId: hStrong.id)
        let strippedStrong = restored.habits.first(where: { $0.id == hStrong.id })!
        let strippedBreakdown = restored.habitFoggScoreBreakdown(for: strippedStrong)
        XCTAssertEqual(strippedBreakdown.promptScore, 0)
        // 因为 originalWarmName != name 仍成立，abilityScore 保持 18（降档标题仍在），motivationScore 保持 40
        XCTAssertEqual(strippedBreakdown.motivationScore, 40)
        XCTAssertEqual(strippedBreakdown.abilityScore, 18)
    }

    func testTomorrowInlineCreateAndStarterGateAndQuickCaptureAnchorThreeElements() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for anchor in state.anchors { state.deleteAnchor(id: anchor.id) }

        // 1. 明日空槽原地新建直接标为够小并入槽（不弹门禁）
        let inlineTiny = state.createAndScheduleTinyPlanForTomorrow(name: "晨起倒一杯温水")
        XCTAssertNotNil(inlineTiny)
        XCTAssertEqual(inlineTiny?.actionAbilityTiny, true)
        XCTAssertEqual(inlineTiny?.deskDateKey, state.tomorrowDayKey())

        // 2. 大任务进明日盘保留强制门禁：未拆子步且未标够小时拦下，写完第 1 小步后成功入明日盘
        let bigGoal = state.addPlan(name: "整理全年书房与电子归档")!
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: bigGoal.id), .needsStarterStep)
        XCTAssertEqual(
            state.prepareAndPlacePlanOnTomorrowDesk(parentId: bigGoal.id, starterStepName: "先把桌角 5 本书放回书架"),
            .scheduled
        )
        XCTAssertEqual(state.tomorrowScheduledDeskPlans.count, 2)

        // 3. 快录锚点三要素自动解算轨道，严禁写假时间兜底
        XCTAssertEqual(
            AnchorItem.resolveQuickCaptureTrack(hasTimedTrigger: true, lifeCueAction: "刷完牙后"),
            .dualTrack
        )
        XCTAssertEqual(
            AnchorItem.resolveQuickCaptureTrack(hasTimedTrigger: true, lifeCueAction: "   "),
            .timedClock
        )
        XCTAssertEqual(
            AnchorItem.resolveQuickCaptureTrack(hasTimedTrigger: false, lifeCueAction: "合上笔记本时"),
            .lifeCue
        )
        XCTAssertEqual(
            AnchorItem.resolveQuickCaptureTriggerTime(hasTimedTrigger: false, formattedHHmm: "08:30"),
            ""
        )
        XCTAssertEqual(
            AnchorItem.resolveQuickCaptureTriggerTime(hasTimedTrigger: true, formattedHHmm: "08:30"),
            "08:30"
        )

        // 4. 纯生活动作锚点入库时 triggerTime 保持空字符串、roughWindow 不写假时段兜底、physicalCue 保留 + 支持原地绑定新习惯与愿望
        let cueAnchor = state.addAnchor(
            name: "洗完脸顺手用牙线",
            triggerTime: AnchorItem.resolveQuickCaptureTriggerTime(hasTimedTrigger: false, formattedHHmm: "08:30"),
            repeatCycle: .daily,
            alarmEnabled: false,
            reminderEnabled: false,
            triggerTrack: .lifeCue,
            lifeCueAction: "关掉水龙头后",
            roughWindow: nil,
            physicalCue: "牙线放在洗面台镜子左下角"
        )!
        XCTAssertEqual(cueAnchor.triggerTime, "")
        XCTAssertEqual(cueAnchor.effectiveTriggerTrack, .lifeCue)
        XCTAssertNil(cueAnchor.roughWindow)
        XCTAssertEqual(cueAnchor.displayTriggerBadge, "生活锚点")
        XCTAssertEqual(cueAnchor.physicalCue, "牙线放在洗面台镜子左下角")

        let boundHabit = state.addHabit(name: "用 1 根牙线")!
        state.bindHabitToAnchor(anchorId: cueAnchor.id, habitId: boundHabit.id)
        XCTAssertTrue(state.anchors.first(where: { $0.id == cueAnchor.id })?.habitIds.contains(boundHabit.id) == true)
    }

    func testLifeAnchorSortingCycleBoundaryJournalAlarmToggleAndMergedRecall() async throws {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }
        for anchor in state.anchors { state.deleteAnchor(id: anchor.id) }

        // 1. 纯生活动作锚点按 inferredRoughWindow 排序，且入库 roughWindow 仍严格为 nil（不写假数据）
        let nightCue = state.addAnchor(
            name: "夜里阅读",
            triggerTime: "",
            repeatCycle: .daily,
            alarmEnabled: false,
            reminderEnabled: false,
            triggerTrack: .lifeCue,
            lifeCueAction: "睡前合上手机后",
            roughWindow: nil,
            physicalCue: "枕边放书"
        )!
        let morningCue = state.addAnchor(
            name: "早起喝水",
            triggerTime: "",
            repeatCycle: .daily,
            alarmEnabled: false,
            reminderEnabled: false,
            triggerTrack: .lifeCue,
            lifeCueAction: "早晨刷完牙后",
            roughWindow: nil,
            physicalCue: "桌上放水杯"
        )!
        let noonCue = state.addAnchor(
            name: "午休走动",
            triggerTime: "",
            repeatCycle: .daily,
            alarmEnabled: false,
            reminderEnabled: false,
            triggerTrack: .lifeCue,
            lifeCueAction: "午饭放下筷子后",
            roughWindow: nil
        )!
        XCTAssertNil(nightCue.roughWindow)
        XCTAssertNil(morningCue.roughWindow)
        XCTAssertNil(noonCue.roughWindow)
        XCTAssertEqual(state.anchors.map(\.id), [morningCue.id, noonCue.id, nightCue.id])

        // 2. FieldJournalModels 计入纯生活动作锚点（不锁死 v-19 / t-10 / sp-7）
        let journal = FieldJournalEngine.buildSnapshot(
            shineRecords: [],
            plans: [],
            habits: [],
            anchors: state.anchors,
            collectedFortuneIds: []
        )
        XCTAssertEqual(journal.visitors.first(where: { $0.id == "v-19" })?.progressCurrent, 3)
        XCTAssertTrue(journal.visitors.first(where: { $0.id == "v-19" })?.isUnlocked == true)
        XCTAssertTrue(journal.tokens.first(where: { $0.id == "t-10" })?.isUnlocked == true)
        XCTAssertTrue(journal.specimens.first(where: { $0.id == "sp-7" })?.isUnlocked == true)

        // 3. toggleAnchorAlarm 不暗中强翻 reminderEnabled；关提醒联动关闹钟；关掉定时回归纯动作触发并保留动作/物景
        state.enableAnchorTimedReminder(
            anchorId: morningCue.id,
            triggerTime: "08:00",
            repeatCycle: .daily,
            reminderEnabled: true,
            alarmEnabled: false
        )
        state.toggleAnchorReminder(id: morningCue.id)
        let mutedMorning = state.anchors.first(where: { $0.id == morningCue.id })!
        XCTAssertFalse(mutedMorning.reminderEnabled)
        XCTAssertFalse(mutedMorning.alarmEnabled)

        // 提醒已关闭时，toggleAnchorAlarm 绝不能暗中强翻 reminderEnabled
        state.toggleAnchorAlarm(id: morningCue.id)
        let stillMuted = state.anchors.first(where: { $0.id == morningCue.id })!
        XCTAssertFalse(stillMuted.reminderEnabled)
        XCTAssertFalse(stillMuted.alarmEnabled)

        // 开启提醒与连响后，关闭提醒联动关闭连响
        state.toggleAnchorReminder(id: morningCue.id)
        state.toggleAnchorAlarm(id: morningCue.id)
        XCTAssertTrue(state.anchors.first(where: { $0.id == morningCue.id })!.alarmEnabled)
        state.toggleAnchorReminder(id: morningCue.id)
        XCTAssertFalse(state.anchors.first(where: { $0.id == morningCue.id })!.alarmEnabled)

        // 一键关掉定时回归纯动作触发，严格保留动作与物景
        XCTAssertTrue(state.disableAnchorTimedReminderToLifeCue(anchorId: morningCue.id))
        let revertedMorning = state.anchors.first(where: { $0.id == morningCue.id })!
        XCTAssertEqual(revertedMorning.effectiveTriggerTrack, .lifeCue)
        XCTAssertEqual(revertedMorning.triggerTime, "")
        XCTAssertFalse(revertedMorning.reminderEnabled)
        XCTAssertFalse(revertedMorning.alarmEnabled)
        XCTAssertEqual(revertedMorning.trimmedLifeCueAction, "早晨刷完牙后")
        XCTAssertEqual(revertedMorning.trimmedPhysicalCue, "桌上放水杯")

        // 4. 统一 matchesCycle 与整分钟边界（08:30 整点时 upcoming == 08:30，past != 08:30）
        let cal = Calendar.current
        var wedComps = DateComponents(year: 2026, month: 12, day: 16, hour: 8, minute: 30) // 周三
        let wed0830 = cal.date(from: wedComps)!
        wedComps.minute = 31
        let wed0831 = cal.date(from: wedComps)!
        let weekendTimed = AnchorItem(
            name: "周末定时",
            triggerTime: "08:30",
            repeatCycle: .weekends,
            reminderEnabled: true,
            triggerTrack: .timedClock
        )
        let weekdayTimed = AnchorItem(
            name: "工作日定时",
            triggerTime: "08:30",
            repeatCycle: .weekdays,
            reminderEnabled: true,
            triggerTrack: .timedClock
        )
        let targetsAtExactMin = AnchorItem.resolveTimedTargets(from: [weekendTimed, weekdayTimed], at: wed0830, calendar: cal)
        XCTAssertEqual(targetsAtExactMin.upcoming?.id, weekdayTimed.id)
        XCTAssertNil(targetsAtExactMin.past)
        let targetsAfterMin = AnchorItem.resolveTimedTargets(from: [weekendTimed, weekdayTimed], at: wed0831, calendar: cal)
        XCTAssertEqual(targetsAfterMin.past?.id, weekdayTimed.id)

        // 5. 未填 lifeCueAction 时，foggFormulaText 不得借用 anchor.name 伪装成「在「...」之后」
        let bareTimed = state.addAnchor(
            name: "睡前",
            triggerTime: "22:00",
            repeatCycle: .daily,
            alarmEnabled: false,
            reminderEnabled: true,
            triggerTrack: .timedClock,
            lifeCueAction: nil
        )!
        let stretchHabit = state.addHabit(name: "拉伸肩颈")!
        let bareFormula = state.foggFormulaText(for: stretchHabit, anchor: bareTimed)
        XCTAssertFalse(bareFormula.contains("在「睡前」之后"))
        XCTAssertTrue(bareFormula.contains("到点「睡前」"))

        // 6. 合并「自然想起」与全部做好：进度一次性推满且自然想起 +1、不重复记多余条目
        let linkedPlan = state.addPlan(name: "整理桌面")!
        let linkedHabit = state.addHabit(name: "喝两口水")!
        state.bindPlanToAnchor(anchorId: morningCue.id, planId: linkedPlan.id)
        state.bindHabitToAnchor(anchorId: morningCue.id, habitId: linkedHabit.id)
        let shineCountBefore = state.shineRecords.count
        await state.celebrateNaturalRecallForAnchor(
            anchorId: morningCue.id,
            planIds: [linkedPlan.id],
            habitIds: [linkedHabit.id]
        )
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.anchors.first(where: { $0.id == morningCue.id })?.naturalRecallCount, 1)
        XCTAssertEqual(state.plans.first(where: { $0.id == linkedPlan.id })?.status, .completed)
        XCTAssertEqual(state.habits.first(where: { $0.id == linkedHabit.id })?.totalDays, 1)
        XCTAssertEqual(state.shineRecords.count, shineCountBefore + 2)

        // 7. 无 lifeCueAction 的锚点触发自然想起时，记录为「自然想起锚点「...」」；且情绪急救静音定时不被强开通知
        await state.celebrateNaturalRecallForAnchor(anchorId: bareTimed.id)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.shineRecords.first?.title, "自然想起锚点「睡前」")

        let mutedPearl = state.addPearlAnchor(
            name: "情绪静音测试",
            emotionTag: "急躁",
            lifeCueAction: "感到肩颈发紧时",
            calmActionStep: "慢吐一口气",
            createHabit: false,
            triggerTrack: .dualTrack,
            triggerTime: "16:00",
            alarmEnabled: false,
            reminderEnabled: false
        )
        XCTAssertNotNil(mutedPearl)
        XCTAssertEqual(mutedPearl?.anchor.reminderEnabled, false)
        XCTAssertEqual(mutedPearl?.anchor.alarmEnabled, false)
    }

    // MARK: - Build 19 明日一键推荐（零兜底多维计分 / 空槽补满 / 满槽换一批 / 撤销还原 / 单槽替换 / 独立容量 / 试看海报不误报取消）

    func testBuild19TomorrowSmartRecommendZeroFallbackBatchSwapUndoAndSingleSwap() async {
        let state = makeTestState()
        let cal = Calendar.current
        let now = Date()
        let todayStart = cal.startOfDay(for: now)
        let overdueMs = Int64((cal.date(byAdding: .day, value: -1, to: todayStart) ?? now.addingTimeInterval(-86_400)).timeIntervalSince1970 * 1000)
        let tomorrowDueMs = Int64((cal.date(byAdding: .day, value: 1, to: todayStart) ?? now.addingTimeInterval(86_400)).timeIntervalSince1970 * 1000)
        let threeDaysDueMs = Int64((cal.date(byAdding: .day, value: 3, to: todayStart) ?? now.addingTimeInterval(3 * 86_400)).timeIntervalSince1970 * 1000)

        // 1. 严格零兜底：空白愿望与仅点过「已经很小了」无其他信号的愿望，均不参与自动推荐，绝不硬塞
        let plainA = state.addPlan(name: "空白愿望 A")!
        let plainTinyOnly = state.addPlan(name: "只标够小无其他信号")!
        state.updatePlanAbilityTiny(id: plainTinyOnly.id, isTiny: true)
        XCTAssertTrue(state.tomorrowDeskRecommendedCandidates(now: now).isEmpty)
        let emptyApply = state.applySmartTomorrowRecommendation(now: now)
        XCTAssertTrue(emptyApply.addedIds.isEmpty)
        XCTAssertNil(emptyApply.snapshot)
        XCTAssertTrue(state.tomorrowScheduledDeskPlans(for: now).isEmpty)

        // 2. 多维真实计分与大任务门禁：高分未拆步大愿望被门禁拦截，出现在 blockedHighSignal 轻提示中
        let bigUrgent = state.addPlan(name: "准备季度复盘大报告", dueDateMs: tomorrowDueMs, isMainContradiction: true, priorityLevel: PlanPriority.high.rawValue)!
        let blocked = state.tomorrowDeskBlockedHighSignalCandidates(now: now)
        XCTAssertEqual(blocked.map(\.plan.id), [bigUrgent.id])
        XCTAssertEqual(blocked.first?.score.totalScore, 32 + 28 + 24)
        XCTAssertFalse(state.tomorrowDeskRecommendedCandidates(now: now).contains(where: { $0.plan.id == bigUrgent.id }))

        // 3. 构造 5 条真实多维信号且过门禁的候选（含 1 条今日未完）
        let anchor = state.addAnchor(name: "喝完早茶", triggerTime: "09:00", repeatCycle: .daily)!

        // c1: 逾期(+35) + P1(+24) + 重点(+28) = 87
        let c1 = state.addPlan(name: "寄出重要合同", dueDateMs: overdueMs, isMainContradiction: true, priorityLevel: PlanPriority.high.rawValue)!
        state.updatePlanAbilityTiny(id: c1.id, isTiny: true)

        // c2: 明天到期(+32) + P2(+14) + 已有小步(+10) = 56
        let c2 = state.addPlan(name: "提交报销凭证", dueDateMs: tomorrowDueMs, priorityLevel: PlanPriority.medium.rawValue)!
        _ = state.addSubPlan(parentId: c2.id, name: "先拍发票照片")

        // c3: 今日未完(+18) + 很想做(+24) + 置顶(+15) = 57（但需手动置顶）
        let c3 = state.addPlan(name: "整理周报提纲")!
        state.updatePlanMotivation(id: c3.id, level: .strong)
        state.togglePinPlan(id: c3.id)
        _ = state.markTinyAndPlacePlanOnTodayDesk(id: c3.id)

        // c4: 近3天(+16) + P3(+6) + 锚点(+10) + 好上手(+8) = 40
        let c4 = state.addPlan(name: "浇阳台多肉", dueDateMs: threeDaysDueMs, isEasyToHandle: true, priorityLevel: PlanPriority.low.rawValue)!
        state.updatePlanAbilityTiny(id: c4.id, isTiny: true)
        state.togglePlanAnchorBinding(anchorId: anchor.id, planId: c4.id)

        // c5: 有点想(+12) + 更小版本(+10) = 22
        let c5 = state.addPlan(name: "写一篇长文章")!
        state.updatePlanMotivation(id: c5.id, level: .medium)
        state.applyWarmthDowngrade(planId: c5.id, newMiniName: "先写 3 句开头")
        state.updatePlanAbilityTiny(id: c5.id, isTiny: true)

        let ranked = state.tomorrowDeskRecommendedCandidates(includeTodayCarryover: true, now: now)
        XCTAssertEqual(ranked.map(\.plan.id), [c1.id, c3.id, c2.id, c4.id, c5.id])
        XCTAssertEqual(ranked[0].score.totalScore, 87)
        XCTAssertEqual(ranked[1].score.totalScore, 57)
        XCTAssertEqual(ranked[2].score.totalScore, 56)
        XCTAssertEqual(ranked[3].score.totalScore, 40)
        XCTAssertEqual(ranked[4].score.totalScore, 22)
        XCTAssertTrue(ranked[1].isFromTodayDesk)
        XCTAssertTrue(ranked[1].score.reasonBadges.contains("今日未完"))

        // 4. 有空槽时一键推荐补满（先手动放 c5 进槽，一键推荐尊重已有槽位，仅补入 c1 与 c3）
        XCTAssertEqual(state.schedulePlanForTomorrowDesk(id: c5.id, now: now), .scheduled)
        let fillRes = state.applySmartTomorrowRecommendation(includeTodayCarryover: true, now: now)
        XCTAssertFalse(fillRes.isBatchSwap)
        XCTAssertEqual(fillRes.addedIds, [c1.id, c3.id])
        XCTAssertEqual(Set(state.tomorrowScheduledDeskPlans(for: now).map(\.id)), Set([c5.id, c1.id, c3.id]))
        // 今日未完 c3 被挪到明天后不再占今日盘
        XCTAssertFalse(state.todayDeskPlans.contains(where: { $0.id == c3.id }))

        // 5. 3 秒撤销精确还原（含把今日未完 c3 还原回今日盘，保留原本就在明天的 c5）
        XCTAssertNotNil(fillRes.snapshot)
        state.restoreTomorrowDeskSnapshot(fillRes.snapshot!)
        XCTAssertEqual(state.tomorrowScheduledDeskPlans(for: now).map(\.id), [c5.id])
        XCTAssertTrue(state.todayDeskPlans.contains(where: { $0.id == c3.id }))

        // 6. 清空后一键推荐填满 [c1, c3, c2]，再连续点击「换一批」轮换到 [c4, c5]（不足 3 件不硬凑 plainA/plainTinyOnly！）
        state.unschedulePlanFromTomorrowDesk(id: c5.id)
        let batch1 = state.applySmartTomorrowRecommendation(includeTodayCarryover: true, now: now)
        XCTAssertEqual(batch1.appliedIds, [c1.id, c3.id, c2.id])
        let seenAfter1 = Set(batch1.appliedIds)

        let batch2 = state.applySmartTomorrowRecommendation(excludingBatchIds: seenAfter1, includeTodayCarryover: true, now: now)
        XCTAssertTrue(batch2.isBatchSwap)
        XCTAssertFalse(batch2.cycledToStart)
        XCTAssertEqual(batch2.appliedIds, [c4.id, c5.id])
        XCTAssertEqual(Set(state.tomorrowScheduledDeskPlans(for: now).map(\.id)), Set([c4.id, c5.id]))
        XCTAssertFalse(state.tomorrowScheduledDeskPlans(for: now).contains(where: { $0.id == plainA.id || $0.id == plainTinyOnly.id }))

        // 7. 单槽 1 进 1 出速换（用 c1 换下 c5）
        XCTAssertTrue(state.swapPlanOntoTomorrowDesk(incomingId: c1.id, outgoingId: c5.id, now: now))
        XCTAssertEqual(Set(state.tomorrowScheduledDeskPlans(for: now).map(\.id)), Set([c4.id, c1.id]))

        // 8. 明日独立容量（1/3 切换与今日低电量解耦）
        state.setDailyEnergyLevel(.low)
        XCTAssertEqual(state.tomorrowDeskCapacity(for: now), 3)
        state.setTomorrowDeskCapacity(1, now: now)
        XCTAssertEqual(state.tomorrowDeskCapacity(for: now), 1)
        state.setDailyEnergyLevel(.light)
        XCTAssertEqual(state.tomorrowDeskCapacity(for: now), 1)
        state.setTomorrowDeskCapacity(3, now: now)

        // 9. 「今日未完 → 全部挪到明天」+ 撤销恢复
        _ = state.replaceTomorrowDeskPlans(selectedIds: [], allowManualAnyGreenhouse: true, now: now)
        _ = state.placePlanOnTodayDesk(id: c2.id)
        let moveRes = state.moveTodayPlansToTomorrowDesk(now: now)
        XCTAssertTrue(moveRes.movedIds.contains(c2.id))
        XCTAssertTrue(state.tomorrowScheduledDeskPlans(for: now).contains(where: { $0.id == c2.id }))
        XCTAssertNotNil(moveRes.snapshot)
        state.restoreTomorrowDeskSnapshot(moveRes.snapshot!)
        XCTAssertTrue(state.todayDeskPlans.contains(where: { $0.id == c2.id }))

        // 10. 试看海报取消不再误记高权重 .cancelledAction 压力信号
        state.clearSmartSignals()
        await state.togglePlanStatus(id: c2.id)
        state.cancelPendingCelebration()
        XCTAssertFalse(state.smartSignals.contains(where: { $0.kind == .cancelledAction }))
    }

    // MARK: - Build 20：昨日真实高光严格过滤、情绪天气 4 重安全锁、每日 1 步上限、AI 白名单与关闭重置

    func testYesterdayRealHighlightRecordFiltersRitualsAndJoyCelebration() {
        let now = Date()
        let todayStartMs = Int64(Calendar.current.startOfDay(for: now).timeIntervalSince1970 * 1000)
        let yestMidMs = todayStartMs - 10 * 3_600_000

        // 1. 仅存在「今晚安稳收好小木盘」(.companionStillOnPath)、.joyCelebration 与 .emotionWeatherCare 时，严格返回 nil
        let id1 = UUID().uuidString
        let url1 = FileManager.default.temporaryDirectory.appendingPathComponent("yest_filter1_\(id1).json")
        let suite1 = "com.microaction.tests.yestfilter1.\(id1)"
        let defaults1 = UserDefaults(suiteName: suite1)!
        defaults1.removePersistentDomain(forName: suite1)
        addTeardownBlock {
            defaults1.removePersistentDomain(forName: suite1)
            try? FileManager.default.removeItem(at: url1)
        }
        let store1 = LocalStoreService(customURL: url1)
        var backup1 = AppBackupData.empty
        backup1.shineRecords = [
            ShineRecord(id: "r-companion", timestamp: yestMidMs, title: "今晚安稳收好小木盘", isGrand: true, sourceKind: .companionStillOnPath),
            ShineRecord(id: "r-joy", timestamp: yestMidMs - 1_000, title: "心情很好", isGrand: true, sourceKind: .joyCelebration),
            ShineRecord(id: "r-care", timestamp: yestMidMs - 2_000, title: "阵雨天也接住了自己", isGrand: false, sourceKind: .emotionWeatherCare)
        ]
        store1.save(backup1)
        let state1 = AppState(store: store1, defaults: defaults1, preloadNetwork: false)
        XCTAssertNil(state1.yesterdayRealHighlightRecord(now: now))

        // 2. 混入真实行动记录（如 .habit）后，严格忽略仪式与夸夸记录，仅返回真实行动记录
        let id2 = UUID().uuidString
        let url2 = FileManager.default.temporaryDirectory.appendingPathComponent("yest_filter2_\(id2).json")
        let suite2 = "com.microaction.tests.yestfilter2.\(id2)"
        let defaults2 = UserDefaults(suiteName: suite2)!
        defaults2.removePersistentDomain(forName: suite2)
        addTeardownBlock {
            defaults2.removePersistentDomain(forName: suite2)
            try? FileManager.default.removeItem(at: url2)
        }
        let store2 = LocalStoreService(customURL: url2)
        var backup2 = AppBackupData.empty
        backup2.shineRecords = backup1.shineRecords + [
            ShineRecord(id: "r-real-habit", timestamp: yestMidMs - 3_000, title: "睡前喝温水", isGrand: true, sourceKind: .habit)
        ]
        store2.save(backup2)
        let state2 = AppState(store: store2, defaults: defaults2, preloadNetwork: false)
        XCTAssertEqual(state2.yesterdayRealHighlightRecord(now: now)?.id, "r-real-habit")
    }

    func testEmotionWeatherCelebrationFourSafetyLocksAndDailyTreeCap() async {
        let state = makeTestState()
        // 故意设为极端刺激条件：全冷笑话配比、在线模式、AI 毒舌吐槽人设、居家雀跃微动作、自定义夸张语料
        state.setSpotlightRatios(rainbow: 0, fortune: 0)
        state.setQuoteSourceMode(.onlineFirst)
        state.setEnableAiCelebrationPraise(true)
        state.setAiPersona(.tsundereRoast)
        state.setCelebrationRitualScene(.homeJoy)
        state.addCustomAffirmation("测试专属高能欢呼 {action}")

        state.presentEmotionWeatherCelebration(for: .sad)
        for _ in 0..<50 where state.activeCelebration == nil {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }

        let firstPayload = state.activeCelebration!
        XCTAssertTrue(firstPayload.isGentleWeatherCare)
        XCTAssertFalse(firstPayload.treeStepAlreadyRecordedToday)
        // 安全锁 1：禁止抽中 .joke 与 .sweet
        XCTAssertEqual(firstPayload.contentKind, .praise)
        XCTAssertNil(firstPayload.sweetQuote)
        XCTAssertNil(firstPayload.jokeQuote)
        // 安全锁 2：禁止运行毒舌/霸总/冷笑话人设 AI 夸夸
        XCTAssertNil(firstPayload.aiQuote)
        XCTAssertEqual(firstPayload.praiseDimensionLabel, "情绪天气柔光")
        // 安全锁 3：微动作锁定睡前静心舒缓分组
        let pickedRitual = state.pickCelebrationRitual(seed: 0)
        XCTAssertTrue(CelebrationRitualScene.bedtimeCalm.presetRituals.contains(pickedRitual))
        // 安全锁 4：松弛签锁定雨雾冬藏卷
        let rainWinterIds: Set<String> = ["f-5", "f-11", "f-19"]
        let slip = firstPayload.fortuneSlip!
        XCTAssertTrue(slip.season == "冬藏卷" || rainWinterIds.contains(slip.id))

        // 盖章确认：当日首次记 1 步到成长树
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.shineRecords.count, 1)
        XCTAssertEqual(state.totalShineSteps, 1)
        XCTAssertEqual(state.shineRecords.first?.sourceKind, .emotionWeatherCare)
        XCTAssertTrue(state.hasRecordedEmotionWeatherCareToday())
        state.dismissActiveCelebration()

        // 同日第二次触发：treeStepAlreadyRecordedToday == true，盖章后树叶步数不重复加
        state.presentEmotionWeatherCelebration(for: .tired, customTitle: "累了就安心歇会儿")
        for _ in 0..<50 where state.activeCelebration == nil {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        let secondPayload = state.activeCelebration!
        XCTAssertEqual(secondPayload.actionTitle, "累了就安心歇会儿")
        XCTAssertTrue(secondPayload.treeStepAlreadyRecordedToday)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.shineRecords.count, 1)
        XCTAssertEqual(state.totalShineSteps, 1)
    }

    func testAiWhitelistRejectsForgedIdsAndDisableSwitchResetsImmediately() async throws {
        let originalConfig = AiApiConfig.load()
        addTeardownBlock {
            if originalConfig.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                AiApiConfig.clear()
            } else {
                originalConfig.save()
            }
        }
        AiApiConfig(baseURL: "https://example.com", apiKey: "sk-unit-test-only", model: "test-model").save()

        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let now = Date()
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let pReal = state.addPlan(name: "整理书桌一角", isEasyToHandle: true, deskDateKey: todayKey)!
        state.updatePlanMotivation(id: pReal.id, level: .strong)
        state.updatePlanAbilityTiny(id: pReal.id, isTiny: true)
        let pTomorrow = state.addPlan(name: "寄出一张明信片")!
        state.updatePlanMotivation(id: pTomorrow.id, level: .strong)
        state.updatePlanAbilityTiny(id: pTomorrow.id, isTiny: true)
        state.rebuildCaches()

        // 1. 行动舞台 AI 轻重排白名单校验：混入伪造 ID 时必须被拦截丢弃，仅保留真实候选 ID
        let candidates = state.smartNextActionQueue(now: now).filter { $0.kind != .breathe }
        let slice = Array(candidates.prefix(12))
        let bucket = Int64(now.timeIntervalSince1970) / 1800
        let moodLabel = state.activeManualSmartCheckIn?.shortTitle
            ?? state.smartCurrentAssessment(nowMs: nowMs).mood.shortLabel
        let energyLabel = state.dailyEnergyLevel.displayName
        let candidateFp = slice.map { "\($0.id)|\($0.title)|\($0.tinyStep ?? "")|\($0.relevanceScore)" }.joined(separator: ";")
        let nowFingerprint = "\(bucket)|\(moodLabel)|\(energyLabel)|\(candidateFp)"
        let validNowId = "plan_\(pReal.id)"

        struct NowCachePayload: Codable {
            let fingerprint: String
            let items: [AiNowRerankItem]
            let ts: Int64
        }
        let nowCache = NowCachePayload(
            fingerprint: nowFingerprint,
            items: [
                AiNowRerankItem(id: "forged_fake_id_999", reason: "伪造越界项", microStep: "捏造步骤"),
                AiNowRerankItem(id: validNowId, reason: "真实候选项", microStep: "只收 1 分钟")
            ],
            ts: nowMs
        )
        state.defaults.set(try JSONEncoder().encode(nowCache), forKey: "micro_ai_now_rerank_cache_v1")
        state.refreshAiNowRerankIfNeeded(candidates: candidates, now: now)
        XCTAssertNil(state.aiNowRerankMap["forged_fake_id_999"])
        XCTAssertEqual(state.aiNowRerankMap[validNowId]?.reason, "真实候选项")

        // 2. 明日推荐 AI 白名单校验：伪造 ID 被过滤丢弃，仅保留真实待选池 ID
        let tomorrowKey = state.tomorrowDayKey(referenceDate: now)
        let capacity = state.tomorrowDeskCapacity(for: now)
        let eligible = state.topLevelOngoingPlans
            .filter { plan in
                state.isEligibleForTodayDesk(plan)
                    && plan.motivationLevel != .low
                    && plan.deskDateKey != tomorrowKey
                    && (plan.resurfaceAtMs == nil || (plan.resurfaceAtMs ?? 0) <= nowMs)
            }
            .map { plan in
                (plan: plan, score: state.tomorrowRecommendScore(for: plan, includeTodayCarryover: true, now: now))
            }
            .sorted { lhs, rhs in
                if lhs.score.totalScore != rhs.score.totalScore { return lhs.score.totalScore > rhs.score.totalScore }
                if lhs.plan.createTime != rhs.plan.createTime { return lhs.plan.createTime < rhs.plan.createTime }
                return lhs.plan.id < rhs.plan.id
            }
        let tomorrowPoolFp = eligible.prefix(16).map { entry in
            let p = entry.plan
            return "\(p.id)|\(p.name)|\(p.dueDateMs ?? 0)|\(p.priorityLevel)|\(p.motivationLevel.map { String($0.rawValue) } ?? "")|\(p.deskDateKey ?? "")"
        }.joined(separator: ";")
        let tomorrowFingerprint = "\(tomorrowKey)|cap=\(capacity)|ex=|\(tomorrowPoolFp)"

        struct TomorrowCachePayload: Codable {
            let fingerprint: String
            let result: AiTomorrowPickResult
            let ts: Int64
        }
        let tomorrowCache = TomorrowCachePayload(
            fingerprint: tomorrowFingerprint,
            result: AiTomorrowPickResult(
                picks: [
                    AiTomorrowPickItem(id: "forged_tomorrow_id", reason: "伪造明日愿望"),
                    AiTomorrowPickItem(id: pTomorrow.id, reason: "真实待选愿望")
                ],
                summary: "明日轻柔精选"
            ),
            ts: nowMs
        )
        state.defaults.set(try JSONEncoder().encode(tomorrowCache), forKey: "micro_ai_tomorrow_pick_cache_v1")
        state.requestAiTomorrowRecommendation(now: now)
        XCTAssertEqual(state.aiTomorrowPick?.picks.map(\.id), [pTomorrow.id])
        XCTAssertFalse(state.aiTomorrowPick?.picks.contains(where: { $0.id == "forged_tomorrow_id" }) ?? true)

        // 3. 关闭 aiSmartEnhancementEnabled 后立即停用并重置全部 AI 增强槽位
        state.aiGoodnightCare = AiGoodnightCareResult(headline: "晚安", careLine: "辛苦了", stampTitle: "安稳歇息")
        state.aiEmotionWhisper = "阵雨天慢慢歇着"
        state.setAiSmartEnhancementEnabled(false)

        XCTAssertFalse(state.aiSmartEnhancementEnabled)
        XCTAssertFalse(state.isAiSmartEnhancementActive)
        XCTAssertTrue(state.aiNowRerankMap.isEmpty)
        XCTAssertNil(state.aiTomorrowPick)
        XCTAssertNil(state.aiGoodnightCare)
        XCTAssertNil(state.aiEmotionWhisper)

        state.refreshAiNowRerankIfNeeded(candidates: candidates, now: now)
        XCTAssertTrue(state.aiNowRerankMap.isEmpty)
        state.requestAiTomorrowRecommendation(now: now)
        XCTAssertNil(state.aiTomorrowPick)
        XCTAssertEqual(state.aiTomorrowError, "AI 智能增强已关闭，可在设置中开启")
        state.requestAiEmotionWeatherWhisper(for: .sad, now: now)
        XCTAssertNil(state.aiEmotionWhisper)
        XCTAssertEqual(state.aiEmotionWhisperError, "AI 智能增强已关闭，可在设置中开启")

        let troubleshootResult = await state.requestAiTroubleshootSteps(
            targetKey: "plan_\(pReal.id)",
            kind: "愿望",
            name: pReal.name,
            subs: [],
            stage: "觉得麻烦",
            factor: "没时间"
        )
        switch troubleshootResult {
        case .success:
            XCTFail("关闭 AI 智能增强后不应继续执行排障微步请求")
        case .failure(let error):
            XCTAssertEqual(error.localizedDescription, "AI 智能增强已关闭")
        }
    }

    func testLowEnergyRestingDayBoundaryAndAutoResets() {
        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }

        let cal = Calendar.current
        let today = Date()
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today)!
        let todayKey = state.todayDayKey(now: today)

        // 1. 进入休息态后同日保持，跨日自动复位 isLowEnergyResting 与 lowEnergyPinnedPlanId
        state.setDailyEnergyLevel(.low)
        state.selectLowEnergyPlan(id: "plan_pin_1")
        state.enterLowEnergyRest(now: today)
        XCTAssertTrue(state.isLowEnergyResting)
        XCTAssertEqual(state.lowEnergyRestingDayKey, todayKey)
        XCTAssertEqual(state.lowEnergyPinnedPlanId, "plan_pin_1")

        state.syncLowEnergyRestingDayBoundary(now: today)
        XCTAssertTrue(state.isLowEnergyResting)

        state.syncLowEnergyRestingDayBoundary(now: tomorrow)
        XCTAssertFalse(state.isLowEnergyResting)
        XCTAssertEqual(state.lowEnergyRestingDayKey, "")
        XCTAssertNil(state.lowEnergyPinnedPlanId)

        // 1b. exitLowEnergyRest 退出主动休息态
        state.enterLowEnergyRest(now: today)
        XCTAssertTrue(state.isLowEnergyResting)
        state.exitLowEnergyRest()
        XCTAssertFalse(state.isLowEnergyResting)

        // 2. 切回轻盈 (.light) 自动复位 isLowEnergyResting 与 isLowEnergyShieldBypassed
        state.enterLowEnergyRest(now: today)
        state.isLowEnergyShieldBypassed = true
        state.setDailyEnergyLevel(.light)
        XCTAssertFalse(state.isLowEnergyResting)
        XCTAssertFalse(state.isLowEnergyShieldBypassed)
        XCTAssertNil(state.lowEnergyPinnedPlanId)

        // 3. 新建今日桌面愿望或主动摆上今日桌面愿望时自动复位休息态与护盾旁路
        state.setDailyEnergyLevel(.low)
        state.enterLowEnergyRest(now: today)
        state.isLowEnergyShieldBypassed = true
        let createdDeskPlan = state.addPlan(name: "喝一口温水", isEasyToHandle: true, deskDateKey: todayKey)
        XCTAssertNotNil(createdDeskPlan)
        XCTAssertFalse(state.isLowEnergyResting)
        XCTAssertFalse(state.isLowEnergyShieldBypassed)

        let greenhousePlan = state.addPlan(name: "整理书签", isEasyToHandle: true)!
        state.enterLowEnergyRest(now: today)
        state.isLowEnergyShieldBypassed = true
        let placement = state.markTinyAndPlacePlanOnTodayDesk(id: greenhousePlan.id)
        XCTAssertEqual(placement, .placed)
        XCTAssertFalse(state.isLowEnergyResting)
        XCTAssertFalse(state.isLowEnergyShieldBypassed)

        // 4. swapPlanOntoTodayDesk 与 replaceTodayDeskPlans 主动换入/替换今日桌面时同样自动复位
        let swapIncoming = state.addPlan(name: "给绿植浇水", isEasyToHandle: true)!
        if let idx = state.plans.firstIndex(where: { $0.id == swapIncoming.id }) {
            state.plans[idx].actionAbilityTiny = true
        }
        state.rebuildCaches()
        state.enterLowEnergyRest(now: today)
        state.isLowEnergyShieldBypassed = true
        state.swapPlanOntoTodayDesk(incomingId: swapIncoming.id, outgoingId: greenhousePlan.id)
        XCTAssertFalse(state.isLowEnergyResting)
        XCTAssertFalse(state.isLowEnergyShieldBypassed)

        state.enterLowEnergyRest(now: today)
        state.isLowEnergyShieldBypassed = true
        state.replaceTodayDeskPlans(selectedIds: [greenhousePlan.id], now: today)
        XCTAssertFalse(state.isLowEnergyResting)
        XCTAssertFalse(state.isLowEnergyShieldBypassed)
    }

    func testDeepSeekLowEnergyDaytimeForbiddenTermsAndResponseParsing() throws {
        let service = DeepSeekService()

        // 1. 白天出现任意夜间禁词（晚安 / 早点睡 / 睡吧 / 今晚）严格抛 invalidJSON 拒绝兜底
        let forbiddenPayloads = [
            "{\"h\":\"晚安小站\",\"c\":\"先歇会儿吧\",\"t\":\"允许自己喘口气\"}",
            "{\"h\":\"午后歇一歇\",\"c\":\"累了就早点睡吧\",\"t\":\"允许自己喘口气\"}",
            "{\"h\":\"午后歇一歇\",\"c\":\"现在先睡吧\",\"t\":\"允许自己喘口气\"}",
            "{\"h\":\"今晚歇息\",\"c\":\"慢慢缓口气\",\"t\":\"允许自己喘口气\"}"
        ]
        for raw in forbiddenPayloads {
            XCTAssertThrowsError(try service.parseLowEnergyGoodnightCareResponse(raw, isEvening: false))
        }

        // 2. 白天合法结果正常解析，且 careLine 收敛至 <= 28 字、stampTitle <= 14 字
        let validDayRaw = """
        ```json
        {"h":"午后先歇一会儿","c":"此刻不用赶任何进度，喝口温水靠着椅子慢慢缓两分钟就完全足够啦","t":"允许自己此刻喘口气顺便放空一会"}
        ```
        """
        let dayResult = try service.parseLowEnergyGoodnightCareResponse(validDayRaw, isEvening: false)
        XCTAssertEqual(dayResult.headline, "午后先歇一会儿")
        XCTAssertEqual(dayResult.careLine.count, 28)
        XCTAssertEqual(dayResult.stampTitle.count, 14)

        // 3. 晚间允许晚安措辞正常解析
        let validEveningRaw = "{\"h\":\"今晚安稳收尾\",\"c\":\"忙碌一整天辛苦啦，今晚早点休息吧\",\"t\":\"今晚安稳歇息\"}"
        let eveningResult = try service.parseLowEnergyGoodnightCareResponse(validEveningRaw, isEvening: true)
        XCTAssertEqual(eveningResult.headline, "今晚安稳收尾")
        XCTAssertEqual(eveningResult.stampTitle, "今晚安稳歇息")
    }

    func testLowEnergyAiDayPhaseCacheIsolationAndStampTitlePassThrough() async throws {
        let originalConfig = AiApiConfig.load()
        addTeardownBlock {
            if originalConfig.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                AiApiConfig.clear()
            } else {
                originalConfig.save()
            }
        }
        AiApiConfig(baseURL: "https://example.com", apiKey: "sk-unit-test-only", model: "test-model").save()

        let state = makeTestState()
        for plan in state.plans { state.deletePlan(id: plan.id) }
        for habit in state.habits { state.deleteHabit(id: habit.id) }
        state.rebuildCaches()
        state.setDailyEnergyLevel(.low)
        state.enterLowEnergyRest()

        let cal = Calendar.current
        let baseDay = Date()
        let afternoon = cal.date(bySettingHour: 14, minute: 0, second: 0, of: baseDay)!
        let evening = cal.date(bySettingHour: 20, minute: 30, second: 0, of: baseDay)!
        let todayKey = state.todayDayKey(now: afternoon)

        let afternoonMs = Int64(afternoon.timeIntervalSince1970 * 1000)
        let eveningMs = Int64(evening.timeIntervalSince1970 * 1000)
        let dayMood = state.activeManualSmartCheckIn?.shortTitle
            ?? state.smartCurrentAssessment(nowMs: afternoonMs).mood.shortLabel
        let eveningMood = state.activeManualSmartCheckIn?.shortTitle
            ?? state.smartCurrentAssessment(nowMs: eveningMs).mood.shortLabel

        let dayFingerprint = "\(todayKey)|day|\(DailyEnergyLevel.low.rawValue)|\(dayMood)|0|"
        let eveningFingerprint = "\(todayKey)|evening|\(DailyEnergyLevel.low.rawValue)|\(eveningMood)|0|"

        struct GoodnightCacheEntry: Codable {
            let dayKey: String
            let dayPhase: String?
            let fingerprint: String
            let result: AiGoodnightCareResult
            let ts: Int64
        }

        let cacheMap: [String: GoodnightCacheEntry] = [
            "\(todayKey)|day": GoodnightCacheEntry(
                dayKey: todayKey,
                dayPhase: "day",
                fingerprint: dayFingerprint,
                result: AiGoodnightCareResult(
                    headline: "午后慢慢喘口气",
                    careLine: "现在不赶进度，先歇会儿就好",
                    stampTitle: "允许自己此刻喘口气"
                ),
                ts: afternoonMs
            ),
            "\(todayKey)|evening": GoodnightCacheEntry(
                dayKey: todayKey,
                dayPhase: "evening",
                fingerprint: eveningFingerprint,
                result: AiGoodnightCareResult(
                    headline: "今晚安稳收尾",
                    careLine: "忙完或不忙，今晚都早点歇息",
                    stampTitle: "今晚安稳歇息"
                ),
                ts: eveningMs
            )
        ]
        state.defaults.set(try JSONEncoder().encode(cacheMap), forKey: "micro_ai_goodnight_care_cache_v1")

        // 白天低电量庇护态命中白天缓存，绝不串出晚安话术
        state.refreshAiGoodnightCareIfNeeded(now: afternoon)
        XCTAssertEqual(state.aiGoodnightCare?.stampTitle, "允许自己此刻喘口气")
        XCTAssertEqual(state.aiGoodnightCare?.headline, "午后慢慢喘口气")

        // 切入晚间（>= 19:00）命中晚间相位缓存，互不串话
        state.refreshAiGoodnightCareIfNeeded(now: evening)
        XCTAssertEqual(state.aiGoodnightCare?.stampTitle, "今晚安稳歇息")
        XCTAssertEqual(state.aiGoodnightCare?.headline, "今晚安稳收尾")

        // stampTitle 真实透传到庆祝海报
        state.presentEmotionWeatherCelebration(
            for: .tired,
            customTitle: state.aiGoodnightCare?.stampTitle ?? "允许自己安心歇会儿"
        )
        for _ in 0..<50 where state.activeCelebration == nil {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(state.activeCelebration?.actionTitle, "今晚安稳歇息")
        state.cancelPendingCelebration()

        // 当 AI 未产出结果时保持静默 nil 且盖章回传预设温和标题
        state.aiGoodnightCare = nil
        state.presentEmotionWeatherCelebration(
            for: .tired,
            customTitle: state.aiGoodnightCare?.stampTitle ?? "允许自己安心歇会儿"
        )
        for _ in 0..<50 where state.activeCelebration == nil {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(state.activeCelebration?.actionTitle, "允许自己安心歇会儿")
        state.cancelPendingCelebration()
    }

    func testDeepSeekShortIndexRerankAndTomorrowParsingStrictWhitelist() throws {
        let service = DeepSeekService()
        let nowMap: [Int: String] = [
            1: "plan_uuid_real_1",
            2: "habit_uuid_real_2"
        ]

        // 1. 合法短序号（含字符串序号兼容）映射回真实 UUID，越界 0/99 与重复序号 1 严格过滤
        let validNowRaw = """
        {"items":[
          {"i":0,"r":"越界0","s":"不该出现"},
          {"i":1,"r":"先收这一小步","s":"打开文档看三行"},
          {"i":1,"r":"重复1号应跳过","s":null},
          {"i":"2","r":"顺手滋养习惯","s":"null"},
          {"i":99,"r":"越界99号","s":"不该出现"}
        ]}
        """
        let reranked = try service.parseRerankNowResponse(validNowRaw, indexToId: nowMap)
        XCTAssertEqual(reranked.map(\.id), ["plan_uuid_real_1", "habit_uuid_real_2"])
        XCTAssertEqual(reranked.first?.reason, "先收这一小步")
        XCTAssertEqual(reranked.first?.microStep, "打开文档看三行")
        XCTAssertNil(reranked.last?.microStep)

        // 全部越界严格抛错，零兜底
        let forgedNowRaw = #"{"items":[{"i":88,"r":"伪造项"}]}"#
        XCTAssertThrowsError(try service.parseRerankNowResponse(forgedNowRaw, indexToId: nowMap))

        // 2. 明日推荐短序号映射、safeCapacity 截断与越界/空总评拦截
        let tomorrowMap: [Int: String] = [
            1: "tomorrow_plan_a",
            2: "tomorrow_plan_b",
            3: "tomorrow_plan_c"
        ]
        let validTomorrowRaw = """
        {"picks":[
          {"i":99,"r":"越界"},
          {"i":2,"r":"今日未完顺手做"},
          {"i":1,"r":"小步最省力"},
          {"i":3,"r":"超容量的第3条"}
        ],"sum":"明天先轻收 2 件小事"}
        """
        let picked = try service.parseSelectTomorrowResponse(validTomorrowRaw, indexToId: tomorrowMap, safeCapacity: 2)
        XCTAssertEqual(picked.picks.map(\.id), ["tomorrow_plan_b", "tomorrow_plan_a"])
        XCTAssertEqual(picked.summary, "明天先轻收 2 件小事")

        let emptySumRaw = #"{"picks":[{"i":1,"r":"合法"}],"sum":""}"#
        XCTAssertThrowsError(try service.parseSelectTomorrowResponse(emptySumRaw, indexToId: tomorrowMap, safeCapacity: 2))
    }
}
