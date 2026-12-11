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
        XCTAssertGreaterThanOrEqual(totalCount, 10_000, "四大语料分片总计必须 >= 10,000 条")
        XCTAssertGreaterThanOrEqual(praise.count, 3500)
        XCTAssertGreaterThanOrEqual(sweet.count, 2500)
        XCTAssertGreaterThanOrEqual(joke.count, 2000)
        XCTAssertGreaterThanOrEqual(famous.count, 2000)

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
        XCTAssertEqual(state.celebrationRhythmMode, .alwaysFull)
        XCTAssertEqual(state.quoteSourceMode, .localOnly)

        let plan = state.addPlan(name: "喝一杯温水")!
        let signalBefore = state.dewdropFlightSignal
        await state.togglePlanStatus(id: plan.id)
        // L2 精装卡弹出时绝不提前抢跑发射飞行露珠
        XCTAssertEqual(state.dewdropFlightSignal, signalBefore)
        XCTAssertNotNil(state.activeCelebration)

        // 盖章确认升格不抢跑遮脸，待卡片收起回调时发射暖金露珠
        let ids = state.activeCelebration?.linkedShineRecordIds ?? []
        state.confirmCelebrationStamp(linkedShineRecordIds: ids, isReplay: false)
        XCTAssertEqual(state.dewdropFlightSignal, signalBefore)
        XCTAssertTrue(state.shineRecords.first(where: { ids.contains($0.id) })?.isGrand == true)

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
}
