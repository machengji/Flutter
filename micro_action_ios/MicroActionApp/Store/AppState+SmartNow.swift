import Foundation
import SwiftUI
import UserNotifications

// MARK: - Build 15 行动 · 智能融合引擎（全部本地判断，不调用云端 AI、不需要账号、不上传任何信号）
// 信号来源：前台打开、短时切换页面、打卡/盖章前取消、翻看不行动、手动状态按钮、今日电量切换。
// 边界：只描述「使用节奏 + 用户自述」的混合推测，绝不做抑郁/焦虑症等医学诊断。

extension AppState {

    // MARK: 1. 记录与清理信号

    /// 记录一次轻量节奏信号（仅本地 UserDefaults，不写入主备份文件、不包含输入内容）
    func smartRecord(_ kind: SmartNowSignalKind, note: String? = nil, nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        let trimmedNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        let signal = SmartNowSignal(
            kind: kind,
            timestampMs: nowMs,
            note: (trimmedNote?.isEmpty ?? true) ? nil : trimmedNote
        )
        var next = smartSignals
        next.append(signal)
        // 去重噪音：短时间重复打开或重复取消不能刷爆判断
        let cutoff = nowMs - SmartNowStore.maxSignalAgeMs
        next = next.filter { $0.timestampMs >= cutoff }
        smartSignals = Array(next.suffix(SmartNowStore.maxStoredSignals))
        persistSmartSignals()
    }

    func persistSmartSignals() {
        SmartNowStore.saveSignals(smartSignals, to: defaults)
        // 同时保留到更小的本地观察数组，便于测试与隐私可见性检查
        if let data = try? JSONEncoder().encode(Array(smartSignals.suffix(80))) {
            defaults.set(data, forKey: "smart_now_context_signals_v1")
        }
        defaults.set(Date().timeIntervalSince1970, forKey: "smart_now_last_signal_at_v1")
    }

    private static let sessionInteractionAtKey = "smart_now_session_interaction_ms_v1"
    private static let lastTabSwitchRecordedAtKey = "smart_now_last_tab_switch_ms_v1"
    private static let deckSkipTimestampsKey = "smart_now_deck_skip_ms_v1"
    private static let planningExplorationUntilKey = "smart_now_planning_explore_until_ms_v1"
    private static let planningExplorationWindowMs: Int64 = 90_000

    private var smartSessionInteractionMs: Int64 {
        get { (defaults.object(forKey: Self.sessionInteractionAtKey) as? NSNumber)?.int64Value ?? 0 }
        set {
            if newValue > 0 {
                defaults.set(newValue, forKey: Self.sessionInteractionAtKey)
            } else {
                defaults.removeObject(forKey: Self.sessionInteractionAtKey)
            }
        }
    }

    private var smartLastTabSwitchRecordedMs: Int64 {
        get { (defaults.object(forKey: Self.lastTabSwitchRecordedAtKey) as? NSNumber)?.int64Value ?? 0 }
        set {
            if newValue > 0 {
                defaults.set(newValue, forKey: Self.lastTabSwitchRecordedAtKey)
            } else {
                defaults.removeObject(forKey: Self.lastTabSwitchRecordedAtKey)
            }
        }
    }

    private var smartDeckSkipTimestampsMs: [Int64] {
        get { (defaults.array(forKey: Self.deckSkipTimestampsKey) as? [NSNumber])?.map(\.int64Value) ?? [] }
        set {
            if newValue.isEmpty {
                defaults.removeObject(forKey: Self.deckSkipTimestampsKey)
            } else {
                defaults.set(newValue.map { NSNumber(value: $0) }, forKey: Self.deckSkipTimestampsKey)
            }
        }
    }

    private var smartPlanningExplorationUntilMs: Int64 {
        get { (defaults.object(forKey: Self.planningExplorationUntilKey) as? NSNumber)?.int64Value ?? 0 }
        set {
            if newValue > 0 {
                defaults.set(newValue, forKey: Self.planningExplorationUntilKey)
            } else {
                defaults.removeObject(forKey: Self.planningExplorationUntilKey)
            }
        }
    }

    /// 清空全部本机节奏信号与在线自学习校准（严禁保留隐式残留）
    func clearSmartSignals() {
        smartSignals = []
        calmOverrideUntilMs = nil
        smartTabSwitchBuffer = []
        smartLastForegroundRecordedMs = nil
        smartForegroundAtMs = nil
        smartSessionInteractionMs = 0
        smartLastTabSwitchRecordedMs = 0
        smartDeckSkipTimestampsMs = []
        smartPlanningExplorationUntilMs = 0
        SmartNowStore.clearSmartSignals(from: defaults)
        persistSmartSignals()
        smartRebuildAndReschedule(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
    }

    var smartLastSignalAt: Date? {
        let ts = defaults.double(forKey: "smart_now_last_signal_at_v1")
        return ts > 0 ? Date(timeIntervalSince1970: ts) : nil
    }

    var smartSensingCalibration: SmartSensingCalibration {
        SmartNowStore.loadCalibration(from: defaults)
    }

    func smartPersonalRhythmBaseline(nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) -> PersonalRhythmBaseline? {
        SmartNowEngine.computePersonalRhythmBaseline(signals: smartSignals, shineRecords: shineRecords, nowMs: nowMs)
    }

    /// App 进入前台时调用：15 秒节流去重（根治冷启 onAppear + scenePhase(.active) 双记）
    func smartRecordAppForeground(now: Date = Date()) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        if let lastRecorded = smartLastForegroundRecordedMs ?? smartSignals.last(where: { $0.kind == .appOpened })?.timestampMs,
           nowMs - lastRecorded >= 0,
           nowMs - lastRecorded < 15_000 {
            return
        }
        smartLastForegroundRecordedMs = nowMs
        smartForegroundAtMs = nowMs
        smartRecord(.appOpened, nowMs: nowMs)
        let assessment = smartCurrentAssessment(nowMs: nowMs)
        if assessment.mood != .calm {
            smartRebuildAndReschedule(nowMs: nowMs)
        }
    }

    /// App 退至后台时调用：若本次前台停留 < 30s 且没有任何真实交互，记为 1 次「反复空看」真实信号
    func smartRecordAppBackground(now: Date = Date()) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        guard let fgMs = smartForegroundAtMs else { return }
        smartForegroundAtMs = nil
        let dwellMs = nowMs - fgMs
        guard dwellMs >= 1_500 && dwellMs < 30_000 else { return }
        let interactedInSession = smartSessionInteractionMs >= fgMs
        if !interactedInSession {
            smartRecord(.emptyReopen, nowMs: nowMs)
            smartRebuildAndReschedule(nowMs: nowMs)
        }
    }

    /// 有效点击/滚动/查看详情/切筛选发生时清零页面折返缓冲并刷新交互心跳，避免正常浏览被误判为犹豫
    func smartMarkUserInteraction() {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        smartSessionInteractionMs = nowMs
        if !smartTabSwitchBuffer.isEmpty {
            smartTabSwitchBuffer = []
        }
    }

    /// 记录温和整理/规划浏览活动：清空折返缓冲并开启 90 秒浏览保护窗，避免把正常整理愿望/习惯/锚点计入紧绷
    func markPlanningExplorationActivity(nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        smartSessionInteractionMs = max(smartSessionInteractionMs, nowMs)
        smartTabSwitchBuffer = []
        smartPlanningExplorationUntilMs = max(smartPlanningExplorationUntilMs, nowMs + Self.planningExplorationWindowMs)
    }

    /// 「行动」舞台点击「稍后再看」连续跳过检测：2 分钟内连跳 >= 3 次记 1 次 deckSkipBurst
    func smartRecordDeckSkip(nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        smartMarkUserInteraction()
        let windowMs: Int64 = 120_000
        var skips = smartDeckSkipTimestampsMs.filter { nowMs - $0 >= 0 && nowMs - $0 <= windowMs }
        skips.append(nowMs)
        if skips.count >= 3 {
            smartDeckSkipTimestampsMs = []
            smartRecord(.deckSkipBurst, nowMs: nowMs)
            recordCompanionHesitation()
            smartRebuildAndReschedule(nowMs: nowMs)
        } else {
            smartDeckSkipTimestampsMs = skips
        }
    }

    /// 打开详情/拆步编辑后未保存直接放弃关闭
    func smartRecordEditAbandoned(nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        smartSessionInteractionMs = nowMs
        smartRecord(.editAbandoned, nowMs: nowMs)
        smartRebuildAndReschedule(nowMs: nowMs)
    }

    /// 撤销已完成愿望重新打开
    func smartRecordPlanReopened(nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        smartSessionInteractionMs = nowMs
        smartRecord(.planReopened, nowMs: nowMs)
        recordCompanionHesitation()
        smartRebuildAndReschedule(nowMs: nowMs)
    }

    /// 主动规划整理/拆小步/新建锚点等掌控动作：注入正向掌控减压流，绝不把认真整理误判为紧绷
    func smartRecordAgencyFlow(nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        smartMarkUserInteraction()
        smartRecord(.agencyFlow, nowMs: nowMs)
        smartRebuildAndReschedule(nowMs: nowMs)
    }

    /// 轻量状态检测：仅当 10 秒内同对页面每跳停留 < 2.2 秒、零有效交互往返 >= 4 次且距上次记录 >= 30 秒冷却，才记 1 次真实犹豫事件
    func smartRecordTabSwitch(
        from: String,
        to: String,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        guard from != to else { return }
        if smartPlanningExplorationUntilMs > nowMs {
            smartTabSwitchBuffer = []
            return
        }
        let windowMs: Int64 = 10_000
        let maxHopIntervalMs: Int64 = 2_200
        let cooldownMs: Int64 = 30_000

        if smartLastTabSwitchRecordedMs > 0,
           nowMs - smartLastTabSwitchRecordedMs >= 0,
           nowMs - smartLastTabSwitchRecordedMs < cooldownMs {
            smartTabSwitchBuffer = []
            return
        }

        let recent = smartTabSwitchBuffer.filter {
            nowMs - $0.timestampMs >= 0 && nowMs - $0.timestampMs <= windowMs
        }
        let targetPair = Set([from, to])
        let samePairOnly = recent.allSatisfy { Set([$0.from, $0.to]) == targetPair }
        let quickConsecutive = recent.last.map { (nowMs - $0.timestampMs) <= maxHopIntervalMs } ?? true
        var updated = (samePairOnly && quickConsecutive) ? recent : []
        updated.append((from: from, to: to, timestampMs: nowMs))

        if updated.count >= 4 {
            smartTabSwitchBuffer = []
            smartLastTabSwitchRecordedMs = nowMs
            smartRecord(.quickSwitch, note: "\(from)<->\(to)", nowMs: nowMs)
            recordCompanionHesitation()
            smartRebuildAndReschedule(nowMs: nowMs)
        } else {
            smartTabSwitchBuffer = updated
        }
    }

    /// 兼容调用方：保留显式记录入口（正常切 Tab 已改为 smartRecordTabSwitch 乒乓检测）
    func smartRecordPageSwitch(nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        smartRecord(.quickSwitch, nowMs: nowMs)
        smartRebuildAndReschedule(nowMs: nowMs)
    }

    /// 挂起打卡/盖章被取消（未真正完成）：作为犹豫、紧绷信号，但绝不制造假完成
    func smartRecordActionCancelled(nowMs: Int64) {
        smartRecord(.cancelledAction, nowMs: nowMs)
        smartRebuildAndReschedule(nowMs: nowMs)
    }

    /// 习惯或愿望真正盖章完成后：注入 20 分钟半衰期正向减压并清空犹豫缓冲
    func smartRecordActionCompleted(nowMs: Int64) {
        smartTabSwitchBuffer = []
        smartDeckSkipTimestampsMs = []
        smartSessionInteractionMs = nowMs
        RelaxationGuardService.shared.clearHesitationOnProgress()
        smartRecord(.actionCompleted, nowMs: nowMs)
        smartRebuildAndReschedule(nowMs: nowMs)
    }

    /// 用户手动切回轻盈：记录今天优先尊重手动选择，自动护盾当天不再抢回
    func smartRecordEnergyTurnedOff(nowMs: Int64) {
        smartRecord(.energyTurnedOff, nowMs: nowMs)
    }

    // MARK: 2. 状态推测（仅描述节奏 + 自述，非医学诊断）

    var smartNowAssessment: SmartNowAssessment {
        smartCurrentAssessment(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
    }

    func smartCurrentAssessment(nowMs: Int64) -> SmartNowAssessment {
        let validAiVerdict: AiBehaviorStateVerdict? = isAiSmartEnhancementActive
            ? SmartNowStore.loadAiBehaviorVerdict(from: defaults, nowMs: nowMs)
            : nil
        return evaluateSmartAssessment(nowMs: nowMs, aiVerdict: validAiVerdict)
    }

    /// 供后台 AI 联合研判门禁使用：纯本地行为打分（不叠加旧 AI verdict）
    func smartLocalBaseAssessment(nowMs: Int64) -> SmartNowAssessment {
        evaluateSmartAssessment(nowMs: nowMs, aiVerdict: nil)
    }

    private func evaluateSmartAssessment(
        nowMs: Int64,
        aiVerdict: AiBehaviorStateVerdict?
    ) -> SmartNowAssessment {
        let nowDate = Date(timeIntervalSince1970: TimeInterval(nowMs) / 1000.0)
        let cal = Calendar.current
        let hour = cal.component(.hour, from: nowDate)
        let minute = cal.component(.minute, from: nowDate)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        // 严格池隔离：仅看今日小木盘与今日到期核心习惯，剥离灵感温室与明日预约
        let deskPlans = todayDeskPlans.filter { $0.status == .ongoing }
        let staleCount = deskPlans.filter { plan in
            GentleCompanionEngine.isPlanStale(plan, nowMs: nowMs)
        }.count
        let coreHabitDueCount = activeHabits.filter {
            $0.isCoreHabit && $0.dailyState(on: nowDate) == .availableToday
        }.count
        let completedToday = shineRecords.filter { record in
            GentleCompanionEngine.formatLocalDayKey(record.timestamp) == todayKey
        }.count
        let personalBaseline = SmartNowEngine.compute7DayDailyBaseline(shineRecords: shineRecords, nowMs: nowMs)
        let rhythmBaseline = SmartNowEngine.computePersonalRhythmBaseline(
            signals: smartSignals,
            shineRecords: shineRecords,
            nowMs: nowMs
        )
        let calibration = SmartNowStore.loadCalibration(from: defaults)
        let companionState = RelaxationGuardService.shared.loadCompanionState()
        let input = SmartNowInput(
            signals: smartSignals,
            nowMs: nowMs,
            currentEnergy: dailyEnergyLevel,
            unfinishedTopCount: deskPlans.count,
            staleCount: staleCount,
            completedTodayCount: completedToday,
            hour: hour,
            minute: minute,
            coreHabitDueCount: coreHabitDueCount,
            personalDailyBaseline: personalBaseline,
            calmOverrideUntilMs: calmOverrideUntilMs,
            calibration: calibration,
            rhythmBaseline: rhythmBaseline,
            quietLevel: companionState.quietLevel,
            smartNudgeEnabled: smartNudgeEnabled && companionState.enabled,
            aiVerdict: aiVerdict
        )
        return SmartNowEngine.assess(input)
    }

    /// 返回当前仍在有效窗口期内的最近一次用户自述状态（精确区分紧绷与焦虑，未点过严格返回 nil）
    var activeManualSmartCheckIn: SmartEmotionCheckIn? {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let relevant = smartSignals.enumerated().filter { _, signal in
            let delta = nowMs - signal.timestampMs
            guard delta >= 0 else { return false }
            switch signal.kind {
            case .manualCalm, .manualJoyful: return delta < SmartNowEngine.calmOverrideMs
            case .manualTense: return delta <= SmartNowEngine.tenseManualWindowMs
            case .manualTired: return delta <= SmartNowEngine.tiredManualWindowMs
            case .manualSad: return delta <= SmartNowEngine.sadManualWindowMs
            default: return false
            }
        }
        guard let latest = relevant.max(by: { lhs, rhs in
            if lhs.element.timestampMs != rhs.element.timestampMs {
                return lhs.element.timestampMs < rhs.element.timestampMs
            }
            return lhs.offset < rhs.offset
        })?.element else {
            return (calmOverrideUntilMs ?? 0) > nowMs ? .calm : nil
        }
        switch latest.kind {
        case .manualJoyful:
            return .joyful
        case .manualCalm:
            return .calm
        case .manualTired:
            return .tired
        case .manualSad:
            return .sad
        case .manualTense:
            return latest.note == SmartEmotionCheckIn.anxious.shortTitle ? .anxious : .tense
        default:
            return nil
        }
    }

    func presentEmotionWeatherCare(for checkIn: SmartEmotionCheckIn) {
        aiEmotionWhisperInFlightKey = nil
        isLoadingAiEmotionWhisper = false
        aiEmotionWhisper = nil
        aiEmotionWhisperError = nil
        activeEmotionWeatherCare = checkIn
        SensoryFeedbackService.shared.playGentleHeartbeatPulse()
    }

    func dismissEmotionWeatherCare() {
        aiEmotionWhisperInFlightKey = nil
        isLoadingAiEmotionWhisper = false
        aiEmotionWhisper = nil
        aiEmotionWhisperError = nil
        activeEmotionWeatherCare = nil
    }

    /// 用户主动告诉 App 现在的感受（Last-Write-Wins 时间戳覆盖 + 本机在线自学习个人权重与阈值校准）
    func smartCheckIn(_ feeling: SmartEmotionCheckIn, now: Date = Date()) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let preAssessment = smartCurrentAssessment(nowMs: nowMs)
        smartTabSwitchBuffer = []
        smartSessionInteractionMs = nowMs
        SmartNowStore.saveAiBehaviorVerdict(nil, to: defaults)

        var calibration = SmartNowStore.loadCalibration(from: defaults)
        calibration.applyNaturalDecayIfNeeded(nowMs: nowMs)

        switch feeling {
        case .joyful:
            if preAssessment.mood == .tense || preAssessment.mood == .tired {
                calibration.recordFalsePositive(dominantFeature: preAssessment.dominantFeature, nowMs: nowMs)
                SmartNowStore.saveCalibration(calibration, to: defaults)
            }
            let untilMs = nowMs + SmartNowStore.calmOverrideDurationMs
            calmOverrideUntilMs = untilMs
            SmartNowStore.saveCalmOverrideUntilMs(untilMs, to: defaults)
            smartRecord(.manualJoyful, nowMs: nowMs)
        case .calm:
            if preAssessment.mood == .tense || preAssessment.mood == .tired {
                calibration.recordFalsePositive(dominantFeature: preAssessment.dominantFeature, nowMs: nowMs)
                SmartNowStore.saveCalibration(calibration, to: defaults)
            }
            let untilMs = nowMs + SmartNowStore.calmOverrideDurationMs
            calmOverrideUntilMs = untilMs
            SmartNowStore.saveCalmOverrideUntilMs(untilMs, to: defaults)
            smartRecord(.manualCalm, nowMs: nowMs)
        case .tense, .anxious:
            if preAssessment.mood == .calm && !preAssessment.activeDimensions.isEmpty {
                calibration.recordMissedPositive(mildFeatures: preAssessment.activeDimensions, nowMs: nowMs)
                SmartNowStore.saveCalibration(calibration, to: defaults)
            }
            calmOverrideUntilMs = nil
            SmartNowStore.saveCalmOverrideUntilMs(nil, to: defaults)
            smartRecord(.manualTense, note: feeling.shortTitle, nowMs: nowMs)
        case .sad:
            calmOverrideUntilMs = nil
            SmartNowStore.saveCalmOverrideUntilMs(nil, to: defaults)
            smartRecord(.manualSad, nowMs: nowMs)
        case .tired:
            if preAssessment.mood == .calm && !preAssessment.activeDimensions.isEmpty {
                calibration.recordMissedPositive(mildFeatures: preAssessment.activeDimensions, nowMs: nowMs)
                SmartNowStore.saveCalibration(calibration, to: defaults)
            }
            calmOverrideUntilMs = nil
            SmartNowStore.saveCalmOverrideUntilMs(nil, to: defaults)
            smartRecord(.manualTired, nowMs: nowMs)
        }
        if activeEmotionWeatherCare != nil || !feeling.isPositive {
            presentEmotionWeatherCare(for: feeling)
        } else {
            dismissEmotionWeatherCare()
            SensoryFeedbackService.shared.selection()
        }
        // 疲惫时主动收窄到低电量护盾；难过时不强制切低电量，说还好则不动，让用户保有掌控
        if feeling == .tired, autoLowEnergyEnabled, dailyEnergyLevel != .low {
            smartApplyAutoLowEnergyIfNeeded(nowMs: nowMs)
        }
        smartRebuildAndReschedule(nowMs: nowMs)
        // 已手动表达感受，立即清除当前顶部提醒避免重复说教
        activeSmartNudge = nil
    }

    // MARK: 3. 自动低电量护盾：可关闭、可解释、可随时切回

    /// 依据真实节奏判断是否自动切低电量；返回是否实际发生了切换
    @discardableResult
    func smartEvaluateAutoLowEnergy(nowMs: Int64) -> Bool {
        guard autoLowEnergyEnabled else { return false }
        guard dailyEnergyLevel == .light else { return false }
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        // 用户今天手动切回轻盈，尊重选择不抢回
        if defaults.string(forKey: SmartNowStore.manualLightDayKey) == todayKey { return false }
        let assessment = smartCurrentAssessment(nowMs: nowMs)
        guard assessment.suggestAutoLowEnergy else { return false }
        return smartApplyAutoLowEnergyIfNeeded(nowMs: nowMs)
    }

    @discardableResult
    private func smartApplyAutoLowEnergyIfNeeded(nowMs: Int64) -> Bool {
        guard dailyEnergyLevel == .light else { return false }
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        if defaults.string(forKey: SmartNowStore.autoLowEnergyDateKey) == todayKey,
           autoLowEnergyActivated { return false }
        dailyEnergyLevel = .low
        isLowEnergyShieldBypassed = false
        isLowEnergyResting = false
        autoLowEnergyActivated = true
        defaults.set(DailyEnergyLevel.low.rawValue, forKey: Self.dailyEnergyKey)
        defaults.set(todayKey, forKey: Self.dailyEnergyDateKey)
        defaults.set(todayKey, forKey: SmartNowStore.autoLowEnergyDateKey)
        defaults.set("\(todayKey)|\(DailyEnergyLevel.low.rawValue)", forKey: SmartNowStore.autoLowEnergyFlagKey)
        smartRecord(.autoLowEnergy, nowMs: nowMs)
        refreshCompanionAssessment()
        return true
    }

    func setSmartAutoLowEnergyEnabled(_ enabled: Bool) {
        autoLowEnergyEnabled = enabled
        defaults.set(enabled, forKey: SmartNowStore.autoLowEnergyKey)
        if !enabled {
            activeSmartNudge = nil
        }
        smartRebuildAndReschedule(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
    }

    func setSmartNudgeEnabled(_ enabled: Bool) {
        smartNudgeEnabled = enabled
        defaults.set(enabled, forKey: SmartNowStore.nudgeEnabledKey)
        if !enabled {
            activeSmartNudge = nil
            SmartNowNotificationService.shared.cancelAllSmartNotifications()
        } else {
            smartRebuildAndReschedule(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
        }
    }

    func dismissSmartNudge() {
        activeSmartNudge = nil
    }

    // MARK: 4. 统一行动队列：现在做相关性评分引擎（零兜底，仅从今日小木盘未完成愿望 + 今日未打卡活跃习惯选取）

    private func localDayKey(for date: Date) -> String {
        GentleCompanionEngine.formatLocalDayKey(Int64(date.timeIntervalSince1970 * 1000))
    }

    private func syncDeferredDay(now: Date) {
        let key = localDayKey(for: now)
        if smartDeferredDayKey != key {
            smartDeferredDayKey = key
            smartDeferredActionIds = []
            defaults.removeObject(forKey: SmartNowStore.deferredIdsKey)
            defaults.set(key, forKey: SmartNowStore.deferredDayKey)
        }
    }

    private func effectiveDeferredActionIds(for now: Date) -> [String] {
        let key = localDayKey(for: now)
        return smartDeferredDayKey == key ? smartDeferredActionIds : []
    }

    /// 只读查询当日有效的跳过 ID 列表（跨天自动视为空，不触发 @Published 变更）
    func smartDeferredActionIdsToday(now: Date = Date()) -> [String] {
        effectiveDeferredActionIds(for: now)
    }

    /// 当日「稍后再看」跳过沉底（跨天自动失效）
    func smartDeferAction(id: String, now: Date = Date()) {
        syncDeferredDay(now: now)
        smartDeferredActionIds.removeAll { $0 == id }
        smartDeferredActionIds.append(id)
        defaults.set(smartDeferredActionIds, forKey: SmartNowStore.deferredIdsKey)
        defaults.set(smartDeferredDayKey, forKey: SmartNowStore.deferredDayKey)
    }

    /// 撤回最近一次「稍后再看」跳过
    func smartUndoDeferAction(id: String, now: Date = Date()) {
        syncDeferredDay(now: now)
        smartDeferredActionIds.removeAll { $0 == id }
        defaults.set(smartDeferredActionIds, forKey: SmartNowStore.deferredIdsKey)
        defaults.set(smartDeferredDayKey, forKey: SmartNowStore.deferredDayKey)
    }

    /// 清空当日跳过记录
    func smartClearDeferredActions(now: Date = Date()) {
        let key = localDayKey(for: now)
        smartDeferredDayKey = key
        smartDeferredActionIds = []
        defaults.removeObject(forKey: SmartNowStore.deferredIdsKey)
        defaults.set(key, forKey: SmartNowStore.deferredDayKey)
    }

    private struct AnchorMatchEvaluation {
        let scoreDelta: Int
        let reason: (weight: Int, badge: String)?
        let bestAnchor: AnchorItem?
    }

    private struct ScoredSmartAction {
        let action: SmartNextAction
        let score: Int
        let deferredOrder: Int?
        let recentActivityMs: Int64
    }

    private func evaluateBoundAnchors(
        _ anchors: [AnchorItem],
        now: Date,
        calendar: Calendar
    ) -> AnchorMatchEvaluation {
        let todayAnchors = anchors.filter { $0.matchesCycle(on: now, calendar: calendar) }
        guard !todayAnchors.isEmpty else {
            return AnchorMatchEvaluation(scoreDelta: 0, reason: nil, bestAnchor: nil)
        }

        let currentWindow = AnchorRoughWindow.current(for: now, calendar: calendar)
        var bestScore = 0
        var bestDist = Int.max
        var bestReason: (weight: Int, badge: String)? = nil
        var bestAnchor: AnchorItem? = nil

        for anchor in todayAnchors {
            let dist = anchor.minutesDistanceToTrigger(from: now, calendar: calendar)
            let matchesWindow = (anchor.inferredRoughWindow == currentWindow)

            let score: Int
            let reason: (weight: Int, badge: String)?
            if let dist, dist <= 45 {
                score = 55
                reason = (55, "即将到点 · \(anchor.triggerTime)")
            } else if let dist, dist <= 90 {
                score = 32
                reason = (32, "临近锚点 · \(anchor.triggerTime)")
            } else if matchesWindow {
                score = 24
                let badgeLabel = (currentWindow == .noon && calendar.component(.hour, from: now) >= 14)
                    ? "午后锚点"
                    : "\(currentWindow.shortLabel)锚点"
                reason = (24, badgeLabel)
            } else {
                score = 0
                reason = nil
            }

            if score > bestScore || (score > 0 && score == bestScore && (dist ?? Int.max) < bestDist) {
                bestScore = score
                bestDist = dist ?? Int.max
                bestReason = reason
                bestAnchor = anchor
            }
        }

        if bestScore > 0 {
            return AnchorMatchEvaluation(scoreDelta: bestScore, reason: bestReason, bestAnchor: bestAnchor)
        }

        let allClearlyOffWindow = todayAnchors.allSatisfy { anchor in
            if let dist = anchor.minutesDistanceToTrigger(from: now, calendar: calendar) {
                return dist > 180 && anchor.inferredRoughWindow != currentWindow
            }
            if let rw = anchor.inferredRoughWindow {
                return rw != currentWindow
            }
            return false
        }

        if allClearlyOffWindow {
            return AnchorMatchEvaluation(scoreDelta: -22, reason: nil, bestAnchor: nil)
        }

        return AnchorMatchEvaluation(scoreDelta: 0, reason: nil, bestAnchor: todayAnchors.first)
    }

    /// 按现在做相关性评分排序的「行动」队列；两池皆空时仅返回唯一 1 张 `.breathe` 呼吸卡
    func smartNextActionQueue(now: Date = Date()) -> [SmartNextAction] {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let assessment = smartCurrentAssessment(nowMs: nowMs)
        let isStressed = assessment.mood == .tense
            || assessment.mood == .tired
            || assessment.mood == .overloaded
            || dailyEnergyLevel == .low
        let isLow = assessment.mood == .tired || dailyEnergyLevel == .low
        let cal = Calendar.current
        let currentHour = cal.component(.hour, from: now)
        let todayStart = cal.startOfDay(for: now)
        let activeDeferredIds = effectiveDeferredActionIds(for: now)

        // 严格只取今日尚未打卡的到期活跃习惯，绝不把今日已打卡习惯回退重推
        let activeHabitsList = habits.filter { $0.status == .active }
        let pendingHabits = activeHabitsList.filter { $0.dailyState(on: now) == .availableToday }
        let pendingPlans = todayDeskPlans.filter { $0.status == .ongoing }

        var scoredCandidates: [ScoredSmartAction] = []
        scoredCandidates.reserveCapacity(pendingPlans.count + pendingHabits.count)

        for plan in pendingPlans {
            let presentation = todayDeskPresentation(for: plan)
            let actionPlan = presentation.actionPlan
            let actionId = "plan_\(actionPlan.id)"
            let trimmedPlanTitle = plan.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedStepTitle = actionPlan.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let stepText: String? = (actionPlan.id != plan.id && !trimmedStepTitle.isEmpty && trimmedStepTitle != trimmedPlanTitle)
                ? trimmedStepTitle
                : nil

            var score = 0
            var reasonCandidates: [(weight: Int, badge: String)] = []

            // ① 当前时刻与周期（绑定锚点 + 提醒时间）
            var seenAnchorIds: Set<String> = []
            var planAnchors: [AnchorItem] = []
            for anchor in boundAnchors(forPlanId: plan.id) where seenAnchorIds.insert(anchor.id).inserted {
                planAnchors.append(anchor)
            }
            if actionPlan.id != plan.id {
                for anchor in boundAnchors(forPlanId: actionPlan.id) where seenAnchorIds.insert(anchor.id).inserted {
                    planAnchors.append(anchor)
                }
            }
            let anchorEval = evaluateBoundAnchors(planAnchors, now: now, calendar: cal)
            score += anchorEval.scoreDelta
            if let anchorReason = anchorEval.reason {
                reasonCandidates.append(anchorReason)
            }

            let candidateRemMs = [actionPlan.reminderTimeMs, plan.reminderTimeMs].compactMap { $0 }
            let hitsReminderNow = candidateRemMs.contains { remMs in
                let remDate = Date(timeIntervalSince1970: TimeInterval(remMs) / 1000.0)
                return cal.isDate(remDate, inSameDayAs: now) && abs(remDate.timeIntervalSince(now)) <= 3600
            }
            if hitsReminderNow {
                score += 50
                reasonCandidates.append((50, "到点提醒"))
            }

            // ② 截止日期
            if let dueMs = actionPlan.dueDateMs ?? plan.dueDateMs {
                let dueDate = Date(timeIntervalSince1970: TimeInterval(dueMs) / 1000.0)
                let dueDay = cal.startOfDay(for: dueDate)
                let dayDiff = cal.dateComponents([.day], from: todayStart, to: dueDay).day ?? 0
                if dayDiff < 0 {
                    score += 52
                    reasonCandidates.append((52, "已逾期"))
                } else if dayDiff == 0 {
                    score += 46
                    reasonCandidates.append((46, "今日到期"))
                } else if dayDiff == 1 {
                    score += 16
                    reasonCandidates.append((16, "明日到期"))
                }
            }

            // ③ 显式重要度与动机
            if plan.isMainContradiction {
                score += 40
                reasonCandidates.append((40, "重点优先"))
            }
            if plan.isPinned {
                score += 28
                reasonCandidates.append((28, "已置顶"))
            }
            let effectivePriority = PlanPriority(rawValue: max(plan.priorityLevel, actionPlan.priorityLevel)) ?? .none
            switch effectivePriority {
            case .high: score += 20
            case .medium: score += 12
            case .low: score += 6
            case .none: break
            }

            switch actionPlan.motivationLevel ?? plan.motivationLevel {
            case .strong:
                score += 20
                reasonCandidates.append((20, "很想做"))
            case .medium:
                score += 8
            case .low:
                score -= 45
            case nil:
                break
            }

            // ④ 推进惯性
            let prog = subProgress(of: plan.id)
            let isLastStep = (prog.total >= 2 && (prog.total - prog.completed) == 1)
                || {
                    if case .readyToCloseParent = presentation.kind { return true }
                    return false
                }()
            if isLastStep {
                score += 18
                reasonCandidates.append((18, "还差最后 1 步"))
            }
            if let touched = [actionPlan.lastTouchedAtMs, plan.lastTouchedAtMs].compactMap({ $0 }).max(),
               nowMs - touched >= 0,
               nowMs - touched <= 24 * 60 * 60 * 1000 {
                score += 10
            }

            // ⑤ 承压态轻行动
            let isTinyPlan = plan.dewdropSize == .light
                || plan.isEasyToHandle
                || plan.actionAbilityTiny == true
                || actionPlan.dewdropSize == .light
                || actionPlan.isEasyToHandle
                || actionPlan.actionAbilityTiny == true
            if isStressed && isTinyPlan {
                score += 22
                reasonCandidates.append((22, "最轻一步"))
            }

            // ⑥ 当日跳过沉底
            let deferredOrder = activeDeferredIds.firstIndex(of: actionId)
            if deferredOrder != nil {
                score -= 200
            }

            let bestBadge = reasonCandidates.max(by: { $0.weight < $1.weight })?.badge
            let contextLine: String = {
                if actionPlan.id != plan.id {
                    let currentStep = min(prog.completed + 1, max(1, prog.total))
                    return "第 \(currentStep)/\(max(1, prog.total)) 步"
                }
                if case .readyToCloseParent(let done) = presentation.kind {
                    return "子步已全完 (\(done)/\(done)) · 可亲手收官"
                }
                if let bestAnchor = anchorEval.bestAnchor {
                    if let cue = bestAnchor.trimmedLifeCueAction {
                        return "接在「\(cue)」后"
                    }
                    if bestAnchor.effectiveTriggerTrack != .lifeCue, !bestAnchor.triggerTime.isEmpty {
                        return "锚点 \(bestAnchor.triggerTime) · \(bestAnchor.name)"
                    }
                    return "锚点 · \(bestAnchor.name)"
                }
                return ""
            }()

            let action = SmartNextAction(
                id: actionId,
                kind: .plan,
                targetId: actionPlan.id,
                title: plan.name,
                tinyStep: stepText,
                contextLine: contextLine,
                buttonTitle: "做好了",
                reasonBadge: bestBadge,
                relevanceScore: score
            )
            scoredCandidates.append(
                ScoredSmartAction(
                    action: action,
                    score: score,
                    deferredOrder: deferredOrder,
                    recentActivityMs: max(plan.effectiveLastTouchedMs, actionPlan.effectiveLastTouchedMs)
                )
            )
        }

        for habit in pendingHabits {
            let actionId = "habit_\(habit.id)"
            let starter = habit.trimmedStarterStep
            let tinyStep: String? = (starter != nil && starter != habit.name) ? starter : nil

            var score = 0
            var reasonCandidates: [(weight: Int, badge: String)] = []

            // ① 当前时刻与周期
            let habitAnchors = boundAnchors(forHabitId: habit.id)
            let anchorEval = evaluateBoundAnchors(habitAnchors, now: now, calendar: cal)
            score += anchorEval.scoreDelta
            if let anchorReason = anchorEval.reason {
                reasonCandidates.append(anchorReason)
            }

            // ② 习惯节奏
            if let rhythm = habit.rhythm {
                switch rhythm.kind {
                case .specificDays:
                    score += 24
                    reasonCandidates.append((24, "今日指定"))
                case .weeklyTarget:
                    let target = max(1, min(6, rhythm.weeklyTargetCount ?? 3))
                    if habit.weekCheckedUniqueDayCount(referenceDate: now, calendar: cal) < target {
                        score += 22
                        reasonCandidates.append((22, "本周待达标"))
                    }
                case .dailyGentle:
                    score += 10
                case .freeform:
                    break
                }
            }

            // ③ 显式重要度与动机（严格降权内置常驻习惯）
            if habit.isPinned {
                score += 24
                reasonCandidates.append((24, "已置顶"))
            }
            if habit.isBuiltinLocked {
                score -= 25
            } else if habit.isCoreHabit {
                score += 22
                reasonCandidates.append((22, "核心习惯"))
            }

            switch habit.motivationLevel {
            case .strong:
                score += 20
                reasonCandidates.append((20, "很想做"))
            case .medium:
                score += 8
            case .low:
                score -= 45
            case nil:
                break
            }

            // ④ 真实打卡时段学习（不足 3 次严格 0 分）
            if habit.completionHistory.count >= 3 {
                let nearHourCount = habit.completionHistory.reduce(0) { partial, ts in
                    let h = cal.component(.hour, from: Date(timeIntervalSince1970: TimeInterval(ts) / 1000.0))
                    let diff = abs(h - currentHour)
                    let circularDiff = min(diff, 24 - diff)
                    return circularDiff <= 1 ? partial + 1 : partial
                }
                if Double(nearHourCount) / Double(habit.completionHistory.count) >= 0.4 {
                    score += 14
                    reasonCandidates.append((14, "常在这个点做"))
                }
            }

            // ⑤ 承压态轻行动
            let isTinyHabit = starter != nil || habit.actionAbilityTiny == true
            if isStressed && isTinyHabit {
                score += 22
                reasonCandidates.append((22, "最轻一步"))
            }

            // ⑥ 当日跳过沉底
            let deferredOrder = activeDeferredIds.firstIndex(of: actionId)
            if deferredOrder != nil {
                score -= 200
            }

            let bestBadge = reasonCandidates.max(by: { $0.weight < $1.weight })?.badge
            let contextLine = smartReasonForHabit(habit, now: now)

            let action = SmartNextAction(
                id: actionId,
                kind: .habit,
                targetId: habit.id,
                title: habit.name,
                tinyStep: tinyStep,
                contextLine: contextLine,
                buttonTitle: "做好了",
                reasonBadge: bestBadge,
                relevanceScore: score
            )
            scoredCandidates.append(
                ScoredSmartAction(
                    action: action,
                    score: score,
                    deferredOrder: deferredOrder,
                    recentActivityMs: habit.effectiveLastTouchedMs
                )
            )
        }

        // ⑦ 稳定平局规则：未跳过优先（已跳过按划走先后维持队尾）→ 总分降序 → 愿望略先于习惯 → 近期活跃时间降序 → id 升序
        let sorted = scoredCandidates.sorted { lhs, rhs in
            switch (lhs.deferredOrder, rhs.deferredOrder) {
            case (nil, .some):
                return true
            case (.some, nil):
                return false
            case let (.some(lo), .some(ro)):
                if lo != ro { return lo < ro }
                return lhs.action.id < rhs.action.id
            case (nil, nil):
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                if lhs.action.kind != rhs.action.kind {
                    return lhs.action.kind == .plan
                }
                if lhs.recentActivityMs != rhs.recentActivityMs {
                    return lhs.recentActivityMs > rhs.recentActivityMs
                }
                return lhs.action.id < rhs.action.id
            }
        }

        if !sorted.isEmpty {
            return sorted.map(\.action)
        }

        return [
            makeSmartBreatheAction(
                assessment: assessment,
                isLow: isLow,
                hasActiveItems: !(activeHabitsList.isEmpty && topLevelOngoingPlans.isEmpty),
                now: now
            )
        ]
    }

    /// 「行动」舞台单轮精选（3~5 张最顺手卡片，不再一次性倾倒全部队列）
    func smartCuratedNowRound(
        batchOffset: Int = 0,
        now: Date = Date()
    ) -> (items: [SmartNextAction], totalCount: Int, limit: Int) {
        let full = smartNextActionQueue(now: now)
        let realItems = full.filter { $0.kind != .breathe }
        guard !realItems.isEmpty else {
            return (full, full.count, 1)
        }
        let assessment = smartCurrentAssessment(nowMs: Int64(now.timeIntervalSince1970 * 1000))
        let limit = (assessment.mood == .tense || assessment.mood == .tired || assessment.mood == .overloaded || dailyEnergyLevel == .low) ? 3 : 4
        guard realItems.count > limit else {
            return (realItems, realItems.count, limit)
        }
        let normalizedOffset = ((batchOffset % realItems.count) + realItems.count) % realItems.count
        var picked: [SmartNextAction] = []
        picked.reserveCapacity(limit)
        for idx in 0..<limit {
            picked.append(realItems[(normalizedOffset + idx) % realItems.count])
        }
        return (picked, realItems.count, limit)
    }

    /// 兼容既有单卡接口：永远返回队列首项
    func smartNextAction(now: Date = Date()) -> SmartNextAction {
        let queue = smartNextActionQueue(now: now)
        if let first = queue.first {
            return first
        }
        let assessment = smartCurrentAssessment(nowMs: Int64(now.timeIntervalSince1970 * 1000))
        let isLow = assessment.mood == .tired || dailyEnergyLevel == .low
        let hasActiveItems = !(habits.filter { $0.status == .active }.isEmpty && topLevelOngoingPlans.isEmpty)
        return makeSmartBreatheAction(assessment: assessment, isLow: isLow, hasActiveItems: hasActiveItems, now: now)
    }

    /// 页面上下文感知的顶部呼吸条推荐：本页优先，但极紧急或正到点（score >= 46）可跨页提醒
    func smartBreathBarAction(for scope: DeclutterScope, now: Date = Date()) -> SmartNextAction {
        let queue = smartNextActionQueue(now: now)
        guard let globalBest = queue.first, globalBest.kind != .breathe else {
            return smartNextAction(now: now)
        }
        let deferredSet = Set(smartDeferredActionIdsToday(now: now))
        let preferredKind: SmartNextActionKind = (scope == .plans ? .plan : .habit)
        let sameScopeBest = queue.first { $0.kind == preferredKind && !deferredSet.contains($0.id) }
            ?? queue.first { $0.kind == preferredKind }

        guard let localBest = sameScopeBest else {
            return globalBest
        }
        if globalBest.kind != preferredKind,
           !deferredSet.contains(globalBest.id),
           globalBest.relevanceScore >= 46,
           globalBest.relevanceScore > localBest.relevanceScore {
            return globalBest
        }
        if !deferredSet.contains(localBest.id) || deferredSet.contains(globalBest.id) {
            return localBest
        }
        return globalBest
    }

    private func makeSmartBreatheAction(
        assessment: SmartNowAssessment,
        isLow: Bool,
        hasActiveItems: Bool,
        now: Date
    ) -> SmartNextAction {
        if assessment.mood == .calm && smartCompletedTodayCount(now: now) > 0 {
            return SmartNextAction(
                id: "breathe_done",
                kind: .breathe,
                targetId: nil,
                title: "今天已经点亮过了",
                tinyStep: "给自己留 30 秒慢呼吸",
                contextLine: "",
                buttonTitle: "歇一会"
            )
        }
        return SmartNextAction(
            id: "breathe_default",
            kind: .breathe,
            targetId: nil,
            title: isLow ? "先照顾好自己" : "做 3 次慢呼吸",
            tinyStep: "吸气 3 秒，缓缓呼气 4 秒",
            contextLine: "",
            buttonTitle: "歇一会"
        )
    }

    private func smartCompletedTodayCount(now: Date) -> Int {
        let todayKey = GentleCompanionEngine.formatLocalDayKey(Int64(now.timeIntervalSince1970 * 1000))
        return shineRecords.filter { GentleCompanionEngine.formatLocalDayKey($0.timestamp) == todayKey }.count
    }

    private func smartReasonForHabit(_ habit: HabitItem, now: Date = Date()) -> String {
        let cal = Calendar.current
        let anchorEval = evaluateBoundAnchors(boundAnchors(forHabitId: habit.id), now: now, calendar: cal)
        guard let anchor = anchorEval.bestAnchor else {
            return ""
        }
        if let cue = anchor.trimmedLifeCueAction {
            return "接在「\(cue)」后"
        }
        if anchor.effectiveTriggerTrack != .lifeCue, !anchor.triggerTime.isEmpty {
            return "锚点 \(anchor.triggerTime) · \(anchor.name)"
        }
        return "锚点 · \(anchor.name)"
    }

    /// 一键执行当前停留在舞台上的推荐卡：真正走原有盖章/庆祝流程，不制造假完成
    func smartPerformNextAction(_ action: SmartNextAction? = nil, now: Date = Date()) async {
        let resolvedAction = action ?? smartNextAction(now: now)
        activeSmartNudge = nil
        switch resolvedAction.kind {
        case .habit:
            if let id = resolvedAction.targetId {
                await checkHabit(id: id)
            }
        case .plan:
            if let id = resolvedAction.targetId {
                await togglePlanStatus(id: id)
            }
        case .breathe:
            selfCompassionInitialStep = 0
            withAnimation(BotanicalMotion.fluidSwitch) {
                showSelfCompassionBreak = true
            }
        }
    }

    // MARK: 4.5 Build 20 低电量森林庇护所状态、零兜底聚焦候选与本机 14 天情绪天气轨迹

    func enterLowEnergyRest(now: Date = Date()) {
        isLowEnergyResting = true
        lowEnergyRestingDayKey = todayDayKey(now: now)
        smartMarkUserInteraction()
    }

    func exitLowEnergyRest() {
        isLowEnergyResting = false
        smartMarkUserInteraction()
    }

    func selectLowEnergyPlan(id: String) {
        lowEnergyPinnedPlanId = id
        isLowEnergyResting = false
        smartMarkUserInteraction()
    }

    func syncLowEnergyRestingDayBoundary(now: Date = Date()) {
        if isLowEnergyResting && lowEnergyRestingDayKey != todayDayKey(now: now) {
            isLowEnergyResting = false
            lowEnergyRestingDayKey = ""
            lowEnergyPinnedPlanId = nil
        }
    }

    /// 低电量聚焦候选（严格零兜底）：仅返回 todayDeskPlans 当前未完成投影微步（最多 3 件供点选器使用）；
    /// 今日桌面无未完成愿望时，无论白天还是深夜一律返回空数组交由森林庇护所休息态接管，绝不跨池抓取任何习惯。
    func lowEnergyFocusCandidates(now: Date = Date()) -> [SmartNextAction] {
        let deskPlanActions = smartNextActionQueue(now: now).filter { $0.kind == .plan }
        guard !deskPlanActions.isEmpty else { return [] }
        return Array(deskPlanActions.prefix(3))
    }

    /// 低电量状态 A 主聚焦微步：优先返回匹配 lowEnergyPinnedPlanId（含所属顶层桌面愿望投影）的桌面未完成项，否则返回首项
    func primaryLowEnergyFocusAction(now: Date = Date()) -> SmartNextAction? {
        let candidates = lowEnergyFocusCandidates(now: now)
        guard !candidates.isEmpty else { return nil }
        if let pinnedId = lowEnergyPinnedPlanId?.trimmingCharacters(in: .whitespacesAndNewlines),
           !pinnedId.isEmpty {
            if let exactMatch = candidates.first(where: { $0.targetId == pinnedId || $0.id == pinnedId }) {
                return exactMatch
            }
            let resolvedRootId = topLevelPlanId(for: pinnedId)
            if let pinnedRoot = todayDeskPlans.first(where: { ($0.id == pinnedId || $0.id == resolvedRootId) && $0.status == .ongoing }) {
                let projectedId = todayDeskPresentation(for: pinnedRoot).actionPlan.id
                if let projectedMatch = candidates.first(where: { $0.targetId == projectedId }) {
                    return projectedMatch
                }
            }
        }
        return candidates.first
    }

    /// 晚安收尾判定：今日小木盘进行中愿望已空 且 当前时间处于 >= 21:30 或凌晨 < 05:00
    func isLowEnergyEveningWindDown(now: Date = Date()) -> Bool {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: now)
        let minute = cal.component(.minute, from: now)
        let isNightWindow = (hour == 21 && minute >= 30) || hour >= 22 || hour < 5
        let todayDeskOngoingEmpty = !todayDeskPlans.contains { $0.status == .ongoing }
        return todayDeskOngoingEmpty && isNightWindow
    }

    /// 近 N 天纯本机情绪天气轨迹摘要：只聚合本机 smartSignals 真实手选信号，绝不造假或计算晴天百分比
    func recentMoodWeatherSummary(days: Int = 14, now: Date = Date()) -> MoodWeatherSummary {
        guard days > 0 else {
            return MoodWeatherSummary(entries: [], hasRainToSunTransition: false)
        }
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: now)
        let windowStart = cal.date(byAdding: .day, value: -(days - 1), to: todayStart) ?? todayStart
        let startMs = Int64(windowStart.timeIntervalSince1970 * 1000)
        let endMs = Int64(now.timeIntervalSince1970 * 1000)

        func manualCheckIn(from signal: SmartNowSignal) -> SmartEmotionCheckIn? {
            switch signal.kind {
            case .manualJoyful:
                return .joyful
            case .manualCalm:
                return .calm
            case .manualTense:
                return signal.note == SmartEmotionCheckIn.anxious.shortTitle ? .anxious : .tense
            case .manualTired:
                return .tired
            case .manualSad:
                return .sad
            default:
                return nil
            }
        }

        let manualEvents: [(index: Int, signal: SmartNowSignal, checkIn: SmartEmotionCheckIn)] = smartSignals
            .enumerated()
            .compactMap { idx, sig in
                guard sig.timestampMs >= startMs, sig.timestampMs <= endMs,
                      let checkIn = manualCheckIn(from: sig) else {
                    return nil
                }
                return (idx, sig, checkIn)
            }
            .sorted { lhs, rhs in
                if lhs.signal.timestampMs != rhs.signal.timestampMs {
                    return lhs.signal.timestampMs < rhs.signal.timestampMs
                }
                return lhs.index < rhs.index
            }

        var grouped: [String: (latestCheckIn: SmartEmotionCheckIn, count: Int)] = [:]
        var seenRainOrFog = false
        var hasRainToSunTransition = false

        for event in manualEvents {
            let dayKey = GentleCompanionEngine.formatLocalDayKey(event.signal.timestampMs)
            let prevCount = grouped[dayKey]?.count ?? 0
            grouped[dayKey] = (latestCheckIn: event.checkIn, count: prevCount + 1)

            if !event.checkIn.isPositive {
                seenRainOrFog = true
            } else if event.checkIn.isPositive && seenRainOrFog {
                hasRainToSunTransition = true
            }
        }

        let entries = grouped
            .sorted { $0.key < $1.key }
            .map { dayKey, info in
                MoodWeatherDayEntry(dayKey: dayKey, checkIn: info.latestCheckIn, count: info.count)
            }

        return MoodWeatherSummary(entries: entries, hasRainToSunTransition: hasRainToSunTransition)
    }

    // MARK: 5. 本地温柔提醒（应用内横幅 + 静默本地通知），每天最多 1 次系统通知

    func smartRebuildAndReschedule(nowMs: Int64, forceActiveNudge: Bool = false) {
        let assessment = smartCurrentAssessment(nowMs: nowMs)
        _ = smartEvaluateAutoLowEnergy(nowMs: nowMs)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)

        // 深夜不推系统通知（让用户睡觉），应用内仍显示柔和的行动面板；若 AI 联合研判压制误报横幅则静默不打扰
        if smartNudgeEnabled,
           !assessment.suppressBannerByAi,
           assessment.mood == .tense || assessment.mood == .tired || assessment.mood == .overloaded || assessment.mood == .sad {
            if let nudge = makeSmartNudge(for: assessment, nowMs: nowMs), !smartNudgeSeen.contains(nudge.id) {
                let seenKey = SmartNowStore.seenKey
                // 仅当真正展示 nudge 时才写入 seen 并限制上限，绝不提前吞噬
                if forceActiveNudge && activeCelebration == nil && WelcomeLetterStore.shared.hasSeenLetter {
                    activeSmartNudge = nudge
                    smartNudgeSeen.append(nudge.id)
                    if smartNudgeSeen.count > SmartNowStore.maxSeenNudges {
                        smartNudgeSeen = Array(smartNudgeSeen.suffix(SmartNowStore.maxSeenNudges))
                    }
                    defaults.set(smartNudgeSeen, forKey: seenKey)
                }
            }
        } else if !smartNudgeEnabled || assessment.suppressBannerByAi {
            activeSmartNudge = nil
        }

        // 后台静默低频（2 小时冷却）AI 联合研判（仅疑似波动且无手动自述时触发）
        requestAiBehaviorStateReviewIfNeeded(now: Date(timeIntervalSince1970: TimeInterval(nowMs) / 1000.0))

        // 静默系统通知：每人每天最多一条、仅高置信度的紧急/低电量，且尊重个人自适应晚间起算点
        let alreadyScheduledToday = defaults.string(forKey: SmartNowStore.systemNudgeDateKey) == todayKey
        if smartNudgeEnabled, !alreadyScheduledToday, (assessment.mood == .tense || assessment.suggestAutoLowEnergy),
           let nudge = makeSmartNudge(for: assessment, nowMs: nowMs) {
            let nextAt = nowMs + 30 * 60 * 1000
            let targetDate = Date(timeIntervalSince1970: TimeInterval(nextAt) / 1000.0)
            let cal = Calendar.current
            let targetHour = cal.component(.hour, from: targetDate)
            let targetMin = targetHour * 60 + cal.component(.minute, from: targetDate)
            let lateStart = assessment.rhythmBaseline?.adaptiveLateNightStartMinute ?? (23 * 60)
            let inSilentNight: Bool = {
                if lateStart >= 24 * 60 {
                    return targetHour < 7 && targetMin >= (lateStart - 24 * 60)
                }
                return targetMin >= lateStart || targetHour < 7
            }()
            if inSilentNight { return }
            let defaultsRef = defaults
            SmartNowNotificationService.shared.scheduleSmartNudge(nudge, atMs: nextAt) { scheduled in
                if scheduled {
                    DispatchQueue.main.async {
                        defaultsRef.set(todayKey, forKey: SmartNowStore.systemNudgeDateKey)
                    }
                }
            }
        } else if !smartNudgeEnabled {
            SmartNowNotificationService.shared.cancelAllSmartNotifications()
        }
    }

    private func makeSmartNudge(for assessment: SmartNowAssessment, nowMs: Int64) -> SmartNowNudge? {
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let bucket = nowMs / (15 * 60 * 1000)
        switch assessment.mood {
        case .tense:
            return SmartNowNudge(
                id: "\(todayKey)|tense|\(bucket)",
                mood: .tense,
                title: "有点紧绷，先缓 10 秒？",
                message: "不急着做清单，先深呼吸 3 下。",
                actionTitle: "缓一缓"
            )
        case .sad:
            return SmartNowNudge(
                id: "\(todayKey)|sad|\(bucket)",
                mood: .sad,
                title: "心里像下了一场小阵雨",
                message: "不必急着赶路，允许自己先避避雨、歇一歇。",
                actionTitle: "抱抱自己"
            )
        case .tired:
            return SmartNowNudge(
                id: "\(todayKey)|tired|\(bucket)",
                mood: .tired,
                title: "今天只做一件就够了",
                message: "先做最轻的那一件。",
                actionTitle: "只做一件"
            )
        case .overloaded:
            return SmartNowNudge(
                id: "\(todayKey)|overloaded|\(bucket)",
                mood: .overloaded,
                title: "先只看眼前这 1 件",
                message: "做完这一件就已经很好。",
                actionTitle: "只看一件"
            )
        case .calm:
            return nil
        }
    }

    /// 兼容旧代码：当外部直接调用 setDailyEnergyLevel 时也会经此刷新
    func smartRefreshAfterManualStateChange() {
        smartRebuildAndReschedule(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
    }
}

// MARK: - 静默本地通知服务（仅「行动」提醒，使用独立 smart_now_ 前缀，不触碰时间锚点通知）

final class SmartNowNotificationService {
    static let shared = SmartNowNotificationService()
    private let center = UNUserNotificationCenter.current()
    private let identifier = "smart_now_gentle_nudge"

    private init() {}

    func scheduleSmartNudge(_ nudge: SmartNowNudge, atMs: Int64, completion: @escaping (Bool) -> Void) {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let delay = max(5, Double(atMs - nowMs) / 1000.0)
        guard delay <= 24 * 60 * 60 else { completion(false); return }
        center.getNotificationSettings { [weak self] settings in
            guard let self else { completion(false); return }
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
                completion(false)
                return
            }
            let content = UNMutableNotificationContent()
            content.title = nudge.title
            content.body = nudge.message
            content.sound = nil
            content.userInfo = ["smart_now_route": "fused_now"]
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
            let req = UNNotificationRequest(identifier: self.identifier, content: content, trigger: trigger)
            self.center.add(req) { error in
                DispatchQueue.main.async {
                    completion(error == nil)
                }
            }
        }
    }

    func cancelAllSmartNotifications() {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
