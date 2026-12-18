import XCTest
@testable import MicroActionApp

@MainActor
final class FoggBehaviorSuiteTests: XCTestCase {
    private func makeTestState() -> AppState {
        let id = UUID().uuidString
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("fogg_suite_test_\(id).json")
        let suiteName = "com.microaction.foggtests.\(id)"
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

    // MARK: - 100% 向后兼容旧 JSON 解码验证

    func testLegacyJsonBackwardCompatibility() throws {
        let legacyAnchorJSON = """
        {
          "id": "a1",
          "name": "早安喝水",
          "triggerTime": "08:00",
          "repeatCycle": "daily",
          "weeklyWeekday": 2,
          "monthlyDay": 1,
          "reminderEnabled": true,
          "alarmEnabled": true,
          "planIds": [],
          "habitIds": [],
          "createTime": 1700000000000
        }
        """
        let decodedAnchor = try JSONDecoder().decode(AnchorItem.self, from: Data(legacyAnchorJSON.utf8))
        XCTAssertNil(decodedAnchor.isPearlAnchor)
        XCTAssertNil(decodedAnchor.pearlEmotionTag)
        XCTAssertNil(decodedAnchor.graduatedFromAlarmAtMs)
        XCTAssertNil(decodedAnchor.rehearsalLoopCount)
        XCTAssertFalse(decodedAnchor.effectiveIsPearlAnchor)
        XCTAssertFalse(decodedAnchor.canGraduateFromAlarm)

        let legacyHabitJSON = """
        {
          "id": "h1",
          "name": "俯卧撑 1 个",
          "status": "active",
          "createTime": 1700000000000,
          "totalDays": 3,
          "completionHistory": [],
          "isPinned": false,
          "isCoreHabit": false
        }
        """
        let decodedHabit = try JSONDecoder().decode(HabitItem.self, from: Data(legacyHabitJSON.utf8))
        XCTAssertNil(decodedHabit.celebrationCue)
        XCTAssertNil(decodedHabit.gentleBaselineStep)
        XCTAssertNil(decodedHabit.grownFromHabitId)
        XCTAssertNil(decodedHabit.growthStageLevel)
        XCTAssertFalse(decodedHabit.isReadyForGentleGrowth)
    }

    // MARK: - 第一批：ABC 补全 C、连演、防社死试演、伪畏难分流、尾动作校验与毕业退铃、本土配方

    func testBatch1RecipeCueValidationGraduationAndRitualScenes() async {
        let state = makeTestState()

        // 1. 尾随动作校验：模糊时间段拦截 vs 具体收尾动作放行
        let vague = AnchorCueValidation.validate("晚上")
        XCTAssertFalse(vague.isEmpty)
        XCTAssertTrue(vague.isVagueTimeWindow)
        XCTAssertFalse(vague.isSpecificTrailingAction)

        let vagueBedtime = AnchorCueValidation.validate("睡前")
        XCTAssertTrue(vagueBedtime.isVagueTimeWindow)

        let concrete = AnchorCueValidation.validate("晚间刷完牙放好漱口杯后")
        XCTAssertFalse(concrete.isEmpty)
        XCTAssertTrue(concrete.isSpecificTrailingAction)
        XCTAssertFalse(concrete.isVagueTimeWindow)

        let concreteBefore = AnchorCueValidation.validate("晚上躺进被窝前")
        XCTAssertTrue(concreteBefore.isSpecificTrailingAction)
        XCTAssertFalse(concreteBefore.isVagueTimeWindow)

        // 2. 本土配方（含毛伊习惯）一键创建习惯 + 锚点 + C，且时段枚举绝不误回退成 morning
        let maui = TinyHabitRecipeCatalog.allRecipes.first(where: \.isMauiHabit)!
        let created = state.addHabitFromRecipe(maui)!
        XCTAssertEqual(created.habit.trimmedCelebrationCue, maui.celebrationCue)
        XCTAssertEqual(created.anchor.trimmedLifeCueAction, maui.anchorCue)
        XCTAssertEqual(created.anchor.roughWindow, .morning)
        XCTAssertTrue(state.foggABCFormulaText(for: created.habit, anchor: created.anchor).contains(maui.celebrationCue))

        let flossRecipe = TinyHabitRecipeCatalog.allRecipes.first(where: { $0.id == "recipe_floss" })!
        let flossCreated = state.addHabitFromRecipe(flossRecipe)!
        XCTAssertEqual(flossCreated.anchor.roughWindow, .night)

        // 3. 3 轮闭环连演（更新次数且盖章遵循挂起延迟落库）
        let loop1 = state.recordAnchorRehearsalLoop(anchorId: created.anchor.id)
        XCTAssertEqual(loop1, 1)
        await state.celebrateAnchorRehearsalLoop(anchorId: created.anchor.id)
        XCTAssertNotNil(state.activeCelebration)
        XCTAssertTrue(state.shineRecords.isEmpty) // 未盖章绝不写记录
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.shineRecords.first?.sourceKind, .rehearsalLoop)

        // 4. 庆祝动作场景分组防社死 & 试演（与 defaultCelebrationRituals 同源，试演绝不写记录）
        XCTAssertEqual(Set(AppState.defaultCelebrationRituals), Set(CelebrationRitualScene.all.presetRituals))
        let countBeforePreview = state.shineRecords.count
        state.setCelebrationRitualScene(.publicDiscrete)
        let picked = state.pickCelebrationRitual(seed: 3)
        XCTAssertTrue(CelebrationRitualScene.publicDiscrete.presetRituals.contains(picked))
        state.previewCelebrationRitual(picked)
        XCTAssertEqual(state.previewRitualText, picked)
        XCTAssertEqual(state.shineRecords.count, countBeforePreview)

        // 5. naturalRecallCount < 5 或无尾动作严禁毕业；>= 5 且具备尾动作才可毕业退铃
        let bareTimedAnchor = state.addAnchor(
            name: "纯定时闹钟",
            triggerTime: "21:00",
            repeatCycle: .daily,
            alarmEnabled: true,
            reminderEnabled: true,
            triggerTrack: .timedClock,
            lifeCueAction: nil
        )!
        if let bareIdx = state.anchors.firstIndex(where: { $0.id == bareTimedAnchor.id }) {
            state.anchors[bareIdx].naturalRecallCount = 5
        }
        XCTAssertFalse(state.graduateAnchorFromAlarm(anchorId: bareTimedAnchor.id))
        XCTAssertTrue(state.graduateAnchorFromAlarm(anchorId: bareTimedAnchor.id, updatedLifeCueAction: "关灯上床后"))

        let timedAnchor = state.addAnchor(
            name: "睡前放手机",
            triggerTime: "22:30",
            repeatCycle: .daily,
            alarmEnabled: true,
            reminderEnabled: true,
            triggerTrack: .dualTrack,
            lifeCueAction: "睡前插好充电线后"
        )!
        XCTAssertFalse(state.graduateAnchorFromAlarm(anchorId: timedAnchor.id))
        if let idx = state.anchors.firstIndex(where: { $0.id == timedAnchor.id }) {
            state.anchors[idx].naturalRecallCount = 5
        }
        XCTAssertTrue(state.graduateAnchorFromAlarm(anchorId: timedAnchor.id))
        let graduated = state.anchors.first(where: { $0.id == timedAnchor.id })!
        XCTAssertEqual(graduated.triggerTrack, .lifeCue)
        XCTAssertFalse(graduated.reminderEnabled)
        XCTAssertFalse(graduated.alarmEnabled)
        XCTAssertNotNil(graduated.graduatedFromAlarmAtMs)

        // 6. 暂时无感伪畏难分流
        let bigPlan = state.addPlan(name: "整理全年电子相册")!
        state.handleLowMotivationBranchForPlan(
            planId: bigPlan.id,
            choice: .hiddenFearTooBig,
            miniTitle: "先整理今天刚拍的 3 张照片",
            subStepTitle: "打开相册删掉 1 张模糊照"
        )
        let shrunk = state.plans.first(where: { $0.id == bigPlan.id })!
        XCTAssertEqual(shrunk.motivationLevel, .medium)
        XCTAssertEqual(shrunk.name, "先整理今天刚拍的 3 张照片")
        XCTAssertEqual(state.directSubPlans(of: bigPlan.id).count, 1)

        let disinterestHabit = state.addHabit(name: "练习手写英文花体")!
        state.handleLowMotivationBranchForHabit(habitId: disinterestHabit.id, choice: .trueDisinterest)
        XCTAssertEqual(state.habits.first(where: { $0.id == disinterestHabit.id })?.motivationLevel, .low)
    }

    // MARK: - 第二批：15秒 P→A→M 排障、珍珠锚点、温和生长/串联繁殖、3分钟闪电战

    func testBatch2PAMTreePearlGrowthAndFlashBlitz() async {
        let state = makeTestState()

        // 1. 15 秒 P→A→M 排障树（包含能力链 5 要素）
        XCTAssertEqual(PAMTroubleshootEngine.resolveForPrompt(hasCue: false, hasPhysicalCue: false).primarySuggestion, .switchAnchorCue)
        XCTAssertEqual(PAMTroubleshootEngine.resolveForPrompt(hasCue: true, hasPhysicalCue: false).primarySuggestion, .addPhysicalCue)
        XCTAssertEqual(AbilityChainFactor.allCases.count, 5)
        XCTAssertEqual(PAMTroubleshootEngine.resolveForAbility(factor: .routine).primarySuggestion, .switchAnchorCue)
        XCTAssertEqual(PAMTroubleshootEngine.resolveForAbility(factor: .mental).primarySuggestion, .shrinkStarterStep)
        XCTAssertEqual(PAMTroubleshootEngine.resolveForMotivation(isHiddenFear: false).primarySuggestion, .releaseOrCapsule)

        // 2. 珍珠锚点打通小圆雀
        let pearl = state.addPearlAnchor(
            name: "被催心慌转念",
            emotionTag: "被催发慌",
            lifeCueAction: "突然收到催促消息时",
            calmActionStep: "手按胸口呼气 3 秒"
        )!
        XCTAssertTrue(pearl.anchor.effectiveIsPearlAnchor)
        state.triggerPearlAnchorToBirdVenting(anchorId: pearl.anchor.id)
        XCTAssertTrue(state.shouldPresentBirdVenting)
        XCTAssertNotNil(state.pendingBirdVentingDraft)

        // 3. 习惯温和生长：真实打卡不足 7 次严禁生长（零造假）
        let habit = state.addHabit(name: "睡前看书 1 分钟")!
        state.updateHabitStarterStep(id: habit.id, starterStep: "翻开书读 1 句")
        let anchor = state.addAnchor(name: "插好手机充电线后", triggerTime: "22:30", repeatCycle: .daily, triggerTrack: .lifeCue, lifeCueAction: "插好手机充电线后")!
        state.toggleHabitAnchorBinding(anchorId: anchor.id, habitId: habit.id)
        XCTAssertFalse(state.growHabitGently(habitId: habit.id, grownTitle: "睡前看书 5 页"))

        if let hIdx = state.habits.firstIndex(where: { $0.id == habit.id }) {
            state.habits[hIdx].totalDays = 7
        }
        XCTAssertTrue(state.growHabitGently(habitId: habit.id, grownTitle: "睡前看书 5 分钟", grownStarterStep: "翻开读完 1 段"))
        let grown = state.habits.first(where: { $0.id == habit.id })!
        XCTAssertEqual(grown.gentleBaselineStep, "翻开书读 1 句")
        XCTAssertEqual(grown.growthStageLevel, 2)

        // 同锚点串联繁殖
        let chained = state.sproutChainedHabit(afterHabitId: habit.id, newName: "给桌面水杯续满温水", starterStep: "顺手倒半杯温水")!
        XCTAssertEqual(chained.grownFromHabitId, habit.id)
        XCTAssertTrue(state.anchors.first(where: { $0.id == anchor.id })!.habitIds.contains(chained.id))

        // 4. 3 分钟闪光闪电战：空完成严禁记录；勾选真实待办走延迟盖章后真正完成并记入 flashBlitz 足迹
        await state.completeFlashBlitzSession(completedItemTitles: [], durationSeconds: 90)
        XCTAssertNil(state.activeCelebration)

        let blitzPlan = state.addPlan(name: "把脏杯子放进厨房", isEasyToHandle: true)!
        await state.completeFlashBlitzSession(
            completedPlanIds: [blitzPlan.id],
            completedItemTitles: [blitzPlan.name, "回复那条短消息"],
            customTitles: ["回复那条短消息"],
            durationSeconds: 120
        )
        XCTAssertNotNil(state.activeCelebration)
        XCTAssertEqual(state.plans.first(where: { $0.id == blitzPlan.id })?.status, .ongoing)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertEqual(state.plans.first(where: { $0.id == blitzPlan.id })?.status, .completed)
        XCTAssertEqual(state.shineRecords.first?.sourceKind, .flashBlitz)
        XCTAssertEqual(
            CelebrationLibrary.computeAntiHustleBadgeTitle(stepNumberToday: 1, tier: .l3, sourceKind: .flashBlitz),
            "3 分钟闪光手"
        )
    }

    // MARK: - 第三批：轻解旧结、焦点地图找黄金行为、5 大改变技能与身份印记（零记录绝不伪造）

    func testBatch3OldKnotFocusMapSkillsIdentityAndBackup() async throws {
        let state = makeTestState()

        // 严格零记录校验：初始状态下所有技能真实行动数为 0、所有身份印记解锁数为 0
        let emptySnap = state.foggSkillsAndIdentitySnapshot
        XCTAssertEqual(emptySnap.activeSkillsCount, 0)
        XCTAssertEqual(emptySnap.unlockedIdentityCount, 0)
        XCTAssertTrue(emptySnap.skills.allSatisfy { $0.realActionCount == 0 })

        // 1. 轻解旧结（第 7 章）
        let knot = state.addOldKnot(
            knotTitle: "夜里在被窝反复刷短视频",
            triggerPrompt: "把手机带进卧室充电",
            strategy: .increaseFriction,
            actionPlan: "晚上 10 点把充电器插在客厅餐桌边"
        )!
        await state.celebrateOldKnotUntangled(id: knot.id)
        state.confirmPendingCelebration(collectedFortuneId: nil)
        XCTAssertTrue(state.oldKnots.first(where: { $0.id == knot.id })?.isUntangled == true)

        // 2. 焦点地图找黄金行为
        let candidates = [
            FocusMapCandidate(title: "午饭后立刻绕楼散步 3 分钟", impactScore: 5, feasibilityScore: 5),
            FocusMapCandidate(title: "办一张高价健身年卡", impactScore: 4, feasibilityScore: 2),
            FocusMapCandidate(title: "顺手看一眼手环步数", impactScore: 2, feasibilityScore: 5),
            FocusMapCandidate(title: "早起跑完 10 公里", impactScore: 3, feasibilityScore: 1)
        ]
        XCTAssertEqual(candidates[0].quadrant, .goldenBehavior)
        XCTAssertEqual(candidates[1].quadrant, .sweetDream)
        XCTAssertEqual(candidates[2].quadrant, .easyHabit)
        XCTAssertEqual(candidates[3].quadrant, .lowYield)

        let session = state.saveFocusMapSession(goalTitle: "保持下午清醒精力", candidates: candidates)!
        XCTAssertEqual(session.goldenCandidates.count, 1)
        let goldenId = session.goldenCandidates[0].id
        let convertedHabit = state.convertFocusCandidateToHabit(sessionId: session.id, candidateId: goldenId, starterStep: "起身走出工位")
        XCTAssertNotNil(convertedHabit)

        // 3. 真实操作后，技能与对应身份印记自然解锁
        let realSnap = state.foggSkillsAndIdentitySnapshot
        XCTAssertGreaterThan(realSnap.activeSkillsCount, 0)
        XCTAssertTrue(realSnap.identities.first(where: { $0.id == "id_knot_untangler" })?.isUnlocked == true)
        XCTAssertTrue(realSnap.identities.first(where: { $0.id == "id_golden_navigator" })?.isUnlocked == true)
        XCTAssertFalse(realSnap.identities.first(where: { $0.id == "id_celebrator" })?.isUnlocked == true)

        // 4. 备份导出导入完整性
        state.setCelebrationRitualScene(.publicDiscrete)
        let json = try state.exportBackupJSON()
        let restored = makeTestState()
        try restored.importBackupJSON(json)
        XCTAssertEqual(restored.celebrationRitualScene, .publicDiscrete)
        XCTAssertEqual(restored.oldKnots.count, 1)
        XCTAssertEqual(restored.focusMaps.count, 1)
        XCTAssertTrue(restored.oldKnots[0].isUntangled)
    }

    func testAnchorCueTrackResolutionAndPAMSecondarySuggestion() {
        let timedOnly = AnchorItem(
            name: "晚间定时",
            triggerTime: "21:30",
            repeatCycle: .daily,
            reminderEnabled: true,
            triggerTrack: .timedClock
        )
        // 补写生活尾动作时，有有效定时绝不锁死 .timedClock，应升级为 .dualTrack
        XCTAssertEqual(timedOnly.resolvedTrackForUpdatedCue("合上电脑盖子后"), .dualTrack)

        let lifeOnly = AnchorItem(
            name: "晨起洗漱",
            triggerTime: "",
            repeatCycle: .daily,
            reminderEnabled: false,
            triggerTrack: .lifeCue,
            lifeCueAction: "放回牙刷后"
        )
        XCTAssertEqual(lifeOnly.resolvedTrackForUpdatedCue("擦干双手后"), .lifeCue)

        // PAM 引擎次要建议均真实可读取
        let promptMissingCue = PAMTroubleshootEngine.resolveForPrompt(hasCue: false, hasPhysicalCue: false)
        XCTAssertEqual(promptMissingCue.secondarySuggestion, .addPhysicalCue)
        XCTAssertNotNil(promptMissingCue.secondaryActionTitle)

        let routineAbility = PAMTroubleshootEngine.resolveForAbility(factor: .routine)
        XCTAssertEqual(routineAbility.secondarySuggestion, .shrinkStarterStep)
        XCTAssertNotNil(routineAbility.secondaryActionTitle)
    }

    func testEmotionWeatherCareCountsTowardPearlShifterIdentity() {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        // 1. 无珍珠锚点时：2 条 .emotionWeatherCare 计入 lowBatteryRecords 但尚未满 3 条门槛
        let twoCareRecords = [
            ShineRecord(id: "ew-1", timestamp: nowMs - 2_000, title: "阵雨天也接住了自己", isGrand: false, sourceKind: .emotionWeatherCare),
            ShineRecord(id: "ew-2", timestamp: nowMs - 1_000, title: "累了也允许自己歇会儿", isGrand: false, sourceKind: .emotionWeatherCare)
        ]
        let snapTwo = FoggSkillsAndIdentityEngine.buildSnapshot(
            plans: [],
            habits: [],
            anchors: [],
            shineRecords: twoCareRecords,
            oldKnots: [],
            focusMaps: []
        )
        let pearlTwo = snapTwo.identities.first { $0.id == "id_pearl_shifter" }!
        XCTAssertEqual(pearlTwo.realEvidenceCount, 2)
        XCTAssertFalse(pearlTwo.isUnlocked)

        // 2. 3 条 .emotionWeatherCare 满足 lowBatteryRecords >= 3 即解锁「造珍珠行者」
        let threeCareRecords = twoCareRecords + [
            ShineRecord(id: "ew-3", timestamp: nowMs, title: "阵雨天也接住了自己", isGrand: false, sourceKind: .emotionWeatherCare)
        ]
        let snapThree = FoggSkillsAndIdentityEngine.buildSnapshot(
            plans: [],
            habits: [],
            anchors: [],
            shineRecords: threeCareRecords,
            oldKnots: [],
            focusMaps: []
        )
        let pearlThree = snapThree.identities.first { $0.id == "id_pearl_shifter" }!
        XCTAssertEqual(pearlThree.realEvidenceCount, 3)
        XCTAssertTrue(pearlThree.isUnlocked)

        // 3. 1 个珍珠锚点 + 1 条 .emotionWeatherCare 同样直接解锁「造珍珠行者」
        let pearlAnchor = AnchorItem(
            name: "情绪稳住锚点",
            triggerTime: "",
            repeatCycle: .daily,
            reminderEnabled: false,
            alarmEnabled: false,
            triggerTrack: .lifeCue,
            lifeCueAction: "感到心里发紧时",
            isPearlAnchor: true
        )
        let snapAnchorAndCare = FoggSkillsAndIdentityEngine.buildSnapshot(
            plans: [],
            habits: [],
            anchors: [pearlAnchor],
            shineRecords: [twoCareRecords[0]],
            oldKnots: [],
            focusMaps: []
        )
        let pearlAnchorItem = snapAnchorAndCare.identities.first { $0.id == "id_pearl_shifter" }!
        XCTAssertEqual(pearlAnchorItem.realEvidenceCount, 2)
        XCTAssertTrue(pearlAnchorItem.isUnlocked)
    }
}
