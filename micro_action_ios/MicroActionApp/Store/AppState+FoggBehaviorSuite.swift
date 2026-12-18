import Foundation

extension AppState {
    // MARK: - 第一批：ABC 补全 C / 本土配方 / 3 轮连演 / 毕业退铃 / 伪畏难分流

    func updateHabitCelebrationCue(id: String, celebrationCue: String?) {
        guard let idx = habits.firstIndex(where: { $0.id == id }) else { return }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let trimmed = celebrationCue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        habits[idx].celebrationCue = trimmed.isEmpty ? nil : trimmed
        habits[idx].lastTouchedAtMs = nowMs
        habits[idx].foggReviewedAtMs = nowMs
        persist()
    }

    /// 用本土配方灵感一键创建微习惯，并自动匹配或创建对应生活尾动作锚点
    @discardableResult
    func addHabitFromRecipe(
        _ recipe: TinyHabitRecipe,
        rhythm: HabitRhythm? = nil,
        isCoreHabit: Bool = false
    ) -> (habit: HabitItem, anchor: AnchorItem)? {
        guard let habit = addHabit(name: recipe.title, isCoreHabit: isCoreHabit, rhythm: rhythm) else {
            return nil
        }
        if let hIdx = habits.firstIndex(where: { $0.id == habit.id }) {
            let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
            habits[hIdx].starterStep = recipe.starterStep
            habits[hIdx].celebrationCue = recipe.celebrationCue
            habits[hIdx].actionAbilityTiny = true
            habits[hIdx].lastTouchedAtMs = nowMs
        }

        let cleanCue = recipe.anchorCue.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetAnchor: AnchorItem
        if let existingIdx = anchors.firstIndex(where: {
            $0.trimmedLifeCueAction == cleanCue || $0.name == cleanCue
        }) {
            if anchors[existingIdx].trimmedLifeCueAction == nil {
                anchors[existingIdx].lifeCueAction = cleanCue
                if anchors[existingIdx].triggerTrack == .timedClock {
                    anchors[existingIdx].triggerTrack = .dualTrack
                }
            }
            if anchors[existingIdx].roughWindow == nil {
                anchors[existingIdx].roughWindow = recipe.roughWindow
            }
            targetAnchor = anchors[existingIdx]
        } else {
            let created = addAnchor(
                name: recipe.anchorCue,
                triggerTime: recipe.defaultTime,
                repeatCycle: .daily,
                alarmEnabled: false,
                reminderEnabled: false,
                triggerTrack: .lifeCue,
                lifeCueAction: recipe.anchorCue,
                roughWindow: recipe.roughWindow,
                physicalCue: nil
            )
            guard let created else {
                persist()
                return nil
            }
            targetAnchor = created
        }

        if let aIdx = anchors.firstIndex(where: { $0.id == targetAnchor.id }),
           !anchors[aIdx].habitIds.contains(habit.id) {
            anchors[aIdx].habitIds.append(habit.id)
        }
        persist()
        refreshAnchorNotificationsSoon()

        guard let finalHabit = habits.first(where: { $0.id == habit.id }),
              let finalAnchor = anchors.first(where: { $0.id == targetAnchor.id }) else {
            return nil
        }
        return (finalHabit, finalAnchor)
    }

    /// 记录完成一轮「3 轮 A→B→C 闭环连演」，更新条件反射练习次数
    @discardableResult
    func recordAnchorRehearsalLoop(anchorId: String, now: Date = Date()) -> Int {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return 0 }
        anchors[idx].rehearsedAtMs = Int64(now.timeIntervalSince1970 * 1000)
        let updated = (anchors[idx].rehearsalLoopCount ?? 0) + 1
        anchors[idx].rehearsalLoopCount = updated
        persist()
        return updated
    }

    /// 3 轮闭环连演后自愿进入精装海报盖章，盖章后正式记录一次发光足迹
    func celebrateAnchorRehearsalLoop(
        anchorId: String,
        recordLoopCount: Bool = true,
        now: Date = Date()
    ) async {
        guard let anchor = anchors.first(where: { $0.id == anchorId }) else { return }
        if recordLoopCount {
            _ = recordAnchorRehearsalLoop(anchorId: anchorId, now: now)
        }
        let cueTitle = anchor.trimmedLifeCueAction.map { "「\($0)」" } ?? "锚点「\(anchor.name)」"
        let title = "完成 3 轮条件反射连演\(cueTitle)"
        stagePendingCelebration(.free(title: title, sourceKind: .rehearsalLoop))
        await dispatchLayeredCelebration(
            actionTitle: title,
            sourceKind: .rehearsalLoop,
            linkedRecordIds: [],
            previousTotalShine: totalShineSteps,
            estimatedStepDelta: 1,
            isLastSubStep: true,
            habitTodayCountBefore: 0,
            explicitGrand: true
        )
    }

    /// 当锚点已自然想起 >= 5 次时，毕业退铃为纯生活尾动作心智开关（严格校验条件，无生活尾动作绝不退成空锚点）
    @discardableResult
    func graduateAnchorFromAlarm(
        anchorId: String,
        updatedLifeCueAction: String? = nil,
        now: Date = Date()
    ) -> Bool {
        guard let idx = anchors.firstIndex(where: { $0.id == anchorId }) else { return false }
        guard anchors[idx].canGraduateFromAlarm else { return false }
        let candidateCue = updatedLifeCueAction?.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveCue = (candidateCue?.isEmpty == false) ? candidateCue : anchors[idx].trimmedLifeCueAction
        guard let effectiveCue, !effectiveCue.isEmpty else {
            return false
        }
        anchors[idx].lifeCueAction = effectiveCue
        anchors[idx].triggerTrack = .lifeCue
        anchors[idx].triggerTime = ""
        anchors[idx].reminderEnabled = false
        anchors[idx].alarmEnabled = false
        anchors[idx].graduatedFromAlarmAtMs = Int64(now.timeIntervalSince1970 * 1000)
        anchors = sortAnchorsByDayTime(anchors)
        persist()
        refreshAnchorNotificationsSoon()
        return true
    }

    /// 「暂时无感」伪畏难分流（愿望）：真没兴趣走 14 天冷却；若其实是太大了发怵，则改小或拆首步并保留温和动机
    func handleLowMotivationBranchForPlan(
        planId: String,
        choice: LowMotivationBranchChoice,
        miniTitle: String? = nil,
        subStepTitle: String? = nil
    ) {
        switch choice {
        case .trueDisinterest:
            updatePlanMotivation(id: planId, level: .low)
        case .hiddenFearTooBig:
            updatePlanMotivation(id: planId, level: .medium)
            if let mini = miniTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !mini.isEmpty {
                applyWarmthDowngrade(planId: planId, newMiniName: mini)
            }
            if let sub = subStepTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !sub.isEmpty {
                _ = addSubPlan(parentId: planId, name: sub)
                updatePlanAbilityTiny(id: planId, isTiny: true)
            }
        }
    }

    /// 「暂时无感」伪畏难分流（习惯）：真没兴趣走 14 天冷却；若其实是太大了发怵，则写入 30 秒微步或改小标题
    func handleLowMotivationBranchForHabit(
        habitId: String,
        choice: LowMotivationBranchChoice,
        miniTitle: String? = nil,
        starterStep: String? = nil
    ) {
        switch choice {
        case .trueDisinterest:
            updateHabitMotivation(id: habitId, level: .low)
        case .hiddenFearTooBig:
            updateHabitMotivation(id: habitId, level: .medium)
            if let mini = miniTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !mini.isEmpty {
                applyHabitWarmthDowngrade(habitId: habitId, newMiniName: mini)
            }
            if let step = starterStep?.trimmingCharacters(in: .whitespacesAndNewlines), !step.isEmpty {
                updateHabitStarterStep(id: habitId, starterStep: step, markReviewed: true)
                updateHabitAbilityTiny(id: habitId, isTiny: true)
            }
        }
    }

    // MARK: - 第二批：珍珠锚点（打通小圆雀） / 习惯温和生长与繁殖 / 3 分钟闪光闪电战

    /// 新建「珍珠锚点」：把负面情绪波动或突发卡壳触发点，转化为顺手微步与小圆雀出口
    @discardableResult
    func addPearlAnchor(
        name: String,
        emotionTag: String,
        lifeCueAction: String,
        calmActionStep: String,
        createHabit: Bool = true,
        triggerTrack: AnchorTriggerTrack = .lifeCue,
        triggerTime: String = "",
        repeatCycle: AnchorRepeatCycle = .daily,
        weeklyWeekday: Int = 2,
        monthlyDay: Int = 1,
        alarmEnabled: Bool = false,
        reminderEnabled: Bool? = nil,
        roughWindow: AnchorRoughWindow? = nil,
        physicalCue: String? = nil,
        celebrationCue: String? = nil
    ) -> (anchor: AnchorItem, habit: HabitItem?)? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCue = lifeCueAction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedCue.isEmpty else { return nil }

        let effectiveReminder = (triggerTrack == .lifeCue) ? false : (reminderEnabled ?? true)
        guard let created = addAnchor(
            name: trimmedName,
            triggerTime: triggerTrack == .lifeCue ? "" : triggerTime,
            repeatCycle: repeatCycle,
            weeklyWeekday: weeklyWeekday,
            monthlyDay: monthlyDay,
            alarmEnabled: triggerTrack == .lifeCue ? false : alarmEnabled,
            reminderEnabled: effectiveReminder,
            triggerTrack: triggerTrack,
            lifeCueAction: trimmedCue,
            roughWindow: roughWindow,
            physicalCue: physicalCue
        ) else { return nil }

        let cleanEmotion = emotionTag.trimmingCharacters(in: .whitespacesAndNewlines)
        if let idx = anchors.firstIndex(where: { $0.id == created.id }) {
            anchors[idx].isPearlAnchor = true
            anchors[idx].pearlEmotionTag = cleanEmotion.isEmpty ? nil : cleanEmotion
        }

        var linkedHabit: HabitItem? = nil
        let cleanCalm = calmActionStep.trimmingCharacters(in: .whitespacesAndNewlines)
        if createHabit && !cleanCalm.isEmpty {
            if let habit = addHabit(name: trimmedName, isCoreHabit: false, rhythm: .freeform),
               let hIdx = habits.firstIndex(where: { $0.id == habit.id }) {
                habits[hIdx].starterStep = cleanCalm
                let cleanCelebration = celebrationCue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                habits[hIdx].celebrationCue = cleanCelebration.isEmpty
                    ? "摸摸胸口长舒一口气，谢谢自己接住了这颗情绪沙粒"
                    : cleanCelebration
                habits[hIdx].actionAbilityTiny = true
                if let aIdx = anchors.firstIndex(where: { $0.id == created.id }) {
                    anchors[aIdx].habitIds.append(habit.id)
                }
                linkedHabit = habits[hIdx]
            }
        }

        persist()
        refreshAnchorNotificationsSoon()
        guard let updatedAnchor = anchors.first(where: { $0.id == created.id }) else { return nil }
        return (updatedAnchor, linkedHabit)
    }

    /// 将现成珍珠锚点的情绪上下文带入小圆雀倾诉弹窗
    func triggerPearlAnchorToBirdVenting(anchorId: String) {
        guard let anchor = anchors.first(where: { $0.id == anchorId }) else { return }
        let emotion = anchor.trimmedPearlEmotionTag ?? "有点烦躁"
        if let cue = anchor.trimmedLifeCueAction {
            pendingBirdVentingDraft = "【\(emotion)】刚才遇到「\(cue)」，想停一下和你说说"
        } else {
            pendingBirdVentingDraft = "【\(emotion)】触发了「\(anchor.name)」，想停一下和你说说"
        }
        shouldPresentBirdVenting = true
    }

    /// 珍珠锚点情绪转化成功后，走统一精装盖章庆祝记录
    func celebratePearlShift(anchorId: String, calmActionText: String) async {
        let trimmed = calmActionText.trimmingCharacters(in: .whitespacesAndNewlines)
        let title: String
        if !trimmed.isEmpty {
            title = trimmed
        } else if let anchor = anchors.first(where: { $0.id == anchorId }) {
            let label = anchor.trimmedLifeCueAction.map { "「\($0)」" } ?? "锚点「\(anchor.name)」"
            title = "把\(label)酿成一颗静心珍珠"
        } else {
            return
        }
        stagePendingCelebration(.free(title: title, sourceKind: .pearlShift))
        await dispatchLayeredCelebration(
            actionTitle: title,
            sourceKind: .pearlShift,
            linkedRecordIds: [],
            previousTotalShine: totalShineSteps,
            estimatedStepDelta: 1,
            isLastSubStep: true,
            habitTodayCountBefore: 0,
            explicitGrand: true
        )
    }

    func habitGrowthSuggestion(for habitId: String) -> HabitGrowthSuggestion? {
        guard let habit = habits.first(where: { $0.id == habitId }) else { return nil }
        let anchor = boundAnchors(forHabitId: habitId).first
        return HabitGrowthAdvisor.evaluate(habit: habit, linkedAnchor: anchor)
    }

    /// 习惯温和生长：保留老起手微步到 gentleBaselineStep，累时随时可退回保底
    @discardableResult
    func growHabitGently(
        habitId: String,
        grownTitle: String,
        grownStarterStep: String? = nil,
        now: Date = Date()
    ) -> Bool {
        let trimmedTitle = grownTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty,
              let idx = habits.firstIndex(where: { $0.id == habitId }),
              habits[idx].isReadyForGentleGrowth else {
            return false
        }
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        if habits[idx].gentleBaselineStep == nil {
            habits[idx].gentleBaselineStep = habits[idx].trimmedStarterStep ?? habits[idx].name
        }
        habits[idx].name = trimmedTitle
        if let step = grownStarterStep?.trimmingCharacters(in: .whitespacesAndNewlines), !step.isEmpty {
            habits[idx].starterStep = step
        }
        habits[idx].growthStageLevel = (habits[idx].growthStageLevel ?? 1) + 1
        habits[idx].lastTouchedAtMs = nowMs
        habits[idx].foggReviewedAtMs = nowMs
        persist()
        return true
    }

    /// 同锚点串联繁殖：用同一稳定尾随动作/锚点再轻轻长出下一颗微习惯
    @discardableResult
    func sproutChainedHabit(
        afterHabitId: String,
        newName: String,
        starterStep: String?,
        celebrationCue: String? = nil
    ) -> HabitItem? {
        guard let sourceHabit = habits.first(where: { $0.id == afterHabitId }) else { return nil }
        guard let created = addHabit(name: newName, isCoreHabit: false, rhythm: sourceHabit.rhythm) else {
            return nil
        }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if let hIdx = habits.firstIndex(where: { $0.id == created.id }) {
            let cleanStep = starterStep?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let cleanC = celebrationCue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            habits[hIdx].starterStep = cleanStep.isEmpty ? nil : cleanStep
            habits[hIdx].celebrationCue = cleanC.isEmpty ? nil : cleanC
            habits[hIdx].grownFromHabitId = sourceHabit.id
            habits[hIdx].actionAbilityTiny = !cleanStep.isEmpty
            habits[hIdx].lastTouchedAtMs = nowMs
        }

        // 将新习惯绑定到来源习惯所在的同一批锚点中，紧跟在来源习惯后
        for aIdx in anchors.indices {
            if let sourcePos = anchors[aIdx].habitIds.firstIndex(of: afterHabitId),
               !anchors[aIdx].habitIds.contains(created.id) {
                anchors[aIdx].habitIds.insert(created.id, at: sourcePos + 1)
            }
        }
        persist()
        refreshAnchorNotificationsSoon()
        return habits.first(where: { $0.id == created.id })
    }

    /// 为「3 分钟闪光闪电战」筛选真实适合快速连做的待办候选项（仅读取筛选，零虚构数据）
    func flashBlitzCandidates(limit: Int = 8) -> [PlanItem] {
        let ongoingNonCapsule = ongoingPlans.filter { plan in
            !plan.isSleepingInCapsule && plan.motivationLevel != .low
        }
        let sorted = ongoingNonCapsule.sorted { a, b in
            let aScore = (a.isEasyToHandle ? 2 : 0) + (a.dewdropSize == .light ? 2 : 0) + ((a.parentId?.isEmpty == false) ? 1 : 0)
            let bScore = (b.isEasyToHandle ? 2 : 0) + (b.dewdropSize == .light ? 2 : 0) + ((b.parentId?.isEmpty == false) ? 1 : 0)
            if aScore != bScore { return aScore > bScore }
            return a.createTime > b.createTime
        }
        return Array(sorted.prefix(max(1, limit)))
    }

    /// 完成一轮 3 分钟闪光闪电战后（至少真实勾完 1 项才触发盖章庆祝，并在盖章时同步完结勾选的真实待办，零空跑造假）
    func completeFlashBlitzSession(
        completedPlanIds: [String] = [],
        completedItemTitles: [String],
        customTitles: [String]? = nil,
        durationSeconds: Int,
        isPro: Bool = false
    ) async {
        let validTitles = completedItemTitles
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !validTitles.isEmpty || !completedPlanIds.isEmpty else { return }

        let totalCount = max(validTitles.count, completedPlanIds.count)
        let safeSecs = max(1, durationSeconds)
        let summaryTitle: String
        if validTitles.count == 1 {
            summaryTitle = "3 分钟闪电战 · \(validTitles[0])"
        } else if !validTitles.isEmpty {
            summaryTitle = "3 分钟闪电战连扫 \(validTitles.count) 件微步（用时 \(safeSecs) 秒）"
        } else {
            summaryTitle = "3 分钟闪电战连扫 \(totalCount) 件微步（用时 \(safeSecs) 秒）"
        }

        let resolvedCustomTitles = (customTitles ?? (completedPlanIds.isEmpty ? validTitles : []))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        stagePendingCelebration(
            .flashBlitz(
                planIds: completedPlanIds,
                customTitles: resolvedCustomTitles,
                summaryTitle: summaryTitle,
                isPro: isPro
            )
        )
        await dispatchLayeredCelebration(
            actionTitle: summaryTitle,
            sourceKind: .flashBlitz,
            linkedRecordIds: [],
            previousTotalShine: totalShineSteps,
            estimatedStepDelta: max(1, completedPlanIds.count + (resolvedCustomTitles.isEmpty ? 0 : 1)),
            isLastSubStep: true,
            habitTodayCountBefore: 0,
            explicitGrand: true
        )
    }

    // MARK: - 第三批：轻解旧结（第 7 章） / 焦点地图（黄金行为） / 5 大改变技能与身份印记

    @discardableResult
    func addOldKnot(
        knotTitle: String,
        triggerPrompt: String,
        strategy: OldKnotUntangleStrategy,
        actionPlan: String
    ) -> OldKnotRecord? {
        let cleanTitle = knotTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPlan = actionPlan.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, !cleanPlan.isEmpty else { return nil }
        let cleanPrompt = triggerPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let item = OldKnotRecord(
            knotTitle: cleanTitle,
            triggerPrompt: cleanPrompt,
            strategy: strategy,
            actionPlan: cleanPlan
        )
        oldKnots.insert(item, at: 0)
        persist()
        return item
    }

    func setOldKnotUntangled(id: String, isUntangled: Bool, now: Date = Date()) {
        guard let idx = oldKnots.firstIndex(where: { $0.id == id }) else { return }
        oldKnots[idx].isUntangled = isUntangled
        oldKnots[idx].untangledAtMs = isUntangled ? Int64(now.timeIntervalSince1970 * 1000) : nil
        persist()
    }

    func deleteOldKnot(id: String) {
        oldKnots.removeAll { $0.id == id }
        persist()
    }

    func celebrateOldKnotUntangled(id: String) async {
        guard let knot = oldKnots.first(where: { $0.id == id }) else { return }
        setOldKnotUntangled(id: id, isUntangled: true)
        let title = "轻解旧结「\(knot.knotTitle)」· \(knot.strategy.title)"
        stagePendingCelebration(.free(title: title, sourceKind: .oldKnotUntangled))
        await dispatchLayeredCelebration(
            actionTitle: title,
            sourceKind: .oldKnotUntangled,
            linkedRecordIds: [],
            previousTotalShine: totalShineSteps,
            estimatedStepDelta: 1,
            isLastSubStep: true,
            habitTodayCountBefore: 0,
            explicitGrand: true
        )
    }

    @discardableResult
    func saveFocusMapSession(goalTitle: String, candidates: [FocusMapCandidate]) -> FocusMapSession? {
        let cleanGoal = goalTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCandidates = candidates.filter {
            !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !cleanGoal.isEmpty, !cleanCandidates.isEmpty else { return nil }
        let session = FocusMapSession(goalTitle: cleanGoal, candidates: cleanCandidates)
        focusMaps.insert(session, at: 0)
        persist()
        return session
    }

    func deleteFocusMapSession(id: String) {
        focusMaps.removeAll { $0.id == id }
        persist()
    }

    @discardableResult
    func convertFocusCandidateToHabit(
        sessionId: String,
        candidateId: String,
        starterStep: String? = nil,
        celebrationCue: String? = nil,
        anchorId: String? = nil
    ) -> HabitItem? {
        guard let sIdx = focusMaps.firstIndex(where: { $0.id == sessionId }),
              let cIdx = focusMaps[sIdx].candidates.firstIndex(where: { $0.id == candidateId }) else {
            return nil
        }
        let candidate = focusMaps[sIdx].candidates[cIdx]
        guard let habit = addHabit(name: candidate.title, isCoreHabit: false, rhythm: .dailyGentle) else {
            return nil
        }
        if let hIdx = habits.firstIndex(where: { $0.id == habit.id }) {
            let cleanStep = starterStep?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let cleanCue = celebrationCue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            habits[hIdx].starterStep = cleanStep.isEmpty ? nil : cleanStep
            habits[hIdx].celebrationCue = cleanCue.isEmpty ? nil : cleanCue
            habits[hIdx].motivationLevel = .strong
            habits[hIdx].actionAbilityTiny = true
            habits[hIdx].foggReviewedAtMs = Int64(Date().timeIntervalSince1970 * 1000)
        }
        if let anchorId,
           let aIdx = anchors.firstIndex(where: { $0.id == anchorId }),
           !anchors[aIdx].habitIds.contains(habit.id) {
            anchors[aIdx].habitIds.append(habit.id)
        }
        focusMaps[sIdx].candidates[cIdx].convertedHabitId = habit.id
        persist()
        refreshAnchorNotificationsSoon()
        return habits.first(where: { $0.id == habit.id })
    }

    @discardableResult
    func convertFocusCandidateToPlan(
        sessionId: String,
        candidateId: String,
        putOnTodayDesk: Bool = true
    ) -> PlanItem? {
        guard let sIdx = focusMaps.firstIndex(where: { $0.id == sessionId }),
              let cIdx = focusMaps[sIdx].candidates.firstIndex(where: { $0.id == candidateId }) else {
            return nil
        }
        let session = focusMaps[sIdx]
        let candidate = session.candidates[cIdx]
        let deskKey = putOnTodayDesk ? GentleCompanionEngine.formatLocalDayKey(Int64(Date().timeIntervalSince1970 * 1000)) : nil
        guard let plan = addPlan(
            name: candidate.title,
            isEasyToHandle: true,
            deskDateKey: deskKey,
            dewdropSize: .light,
            originSpark: "源自焦点地图「\(session.goalTitle)」筛选的黄金行为"
        ) else {
            return nil
        }
        focusMaps[sIdx].candidates[cIdx].convertedPlanId = plan.id
        persist()
        return plan
    }

    /// 5 大改变技能与身份印记全量实时快照（严格只用真实数据推导，零记录零解锁）
    var foggSkillsAndIdentitySnapshot: FoggSkillsAndIdentitySnapshot {
        FoggSkillsAndIdentityEngine.buildSnapshot(
            plans: plans,
            habits: habits,
            anchors: anchors,
            shineRecords: shineRecords,
            oldKnots: oldKnots,
            focusMaps: focusMaps
        )
    }
}
