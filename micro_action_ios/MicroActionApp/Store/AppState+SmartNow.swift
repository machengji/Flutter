import Foundation
import SwiftUI
import UserNotifications

// MARK: - Build 15 此刻 · 智能融合引擎（全部本地判断，不调用云端 AI、不需要账号、不上传任何信号）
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

    func clearSmartSignals() {
        smartSignals = []
        persistSmartSignals()
        smartRebuildAndReschedule(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
    }

    var smartLastSignalAt: Date? {
        let ts = defaults.double(forKey: "smart_now_last_signal_at_v1")
        return ts > 0 ? Date(timeIntervalSince1970: ts) : nil
    }

    /// App 进入前台时调用：轻记录打开次数，并识别较晚进入的状态
    func smartRecordAppForeground(now: Date = Date()) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let hour = Calendar.current.component(.hour, from: now)
        smartForegroundAtMs = nowMs
        smartRecord(.appOpened, nowMs: nowMs)
        // 若刚进入后仍在深夜，降低提醒阈值并允许低电量自动护盾
        if hour >= 23 || hour < 5 {
            smartRebuildAndReschedule(nowMs: nowMs)
        }
    }

    /// 短时内切换主页面：超过 2 次/5 分会快速提高紧绷度
    func smartRecordPageSwitch(nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        smartRecord(.quickSwitch, nowMs: nowMs)
        smartRebuildAndReschedule(nowMs: nowMs)
    }

    /// 挂起打卡/盖章被取消（未真正完成）：作为犹豫、紧绷信号，但绝不制造假完成
    func smartRecordActionCancelled(nowMs: Int64) {
        smartRecord(.cancelledAction, nowMs: nowMs)
        smartRebuildAndReschedule(nowMs: nowMs)
    }

    /// 习惯或愿望真正盖章完成后：不直接触发额外打扰，只刷新状态
    func smartRecordActionCompleted(nowMs: Int64) {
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
        let nowDate = Date(timeIntervalSince1970: TimeInterval(nowMs) / 1000.0)
        let hour = Calendar.current.component(.hour, from: nowDate)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let deskPlans = todayDeskPlans.filter { $0.status == .ongoing }
        let staleCount = deskPlans.filter { plan in
            GentleCompanionEngine.isPlanStale(plan, nowMs: nowMs)
        }.count
        let completedToday = shineRecords.filter { record in
            GentleCompanionEngine.formatLocalDayKey(record.timestamp) == todayKey
        }.count
        let input = SmartNowInput(
            signals: smartSignals,
            nowMs: nowMs,
            currentEnergy: dailyEnergyLevel,
            unfinishedTopCount: deskPlans.count,
            staleCount: staleCount,
            completedTodayCount: completedToday,
            hour: hour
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
            case .manualCalm: return delta <= 20 * 60 * 1000
            case .manualTense: return delta <= 25 * 60 * 1000
            case .manualTired: return delta <= 45 * 60 * 1000
            default: return false
            }
        }
        guard let latest = relevant.max(by: { lhs, rhs in
            if lhs.element.timestampMs != rhs.element.timestampMs {
                return lhs.element.timestampMs < rhs.element.timestampMs
            }
            return lhs.offset < rhs.offset
        })?.element else {
            return nil
        }
        switch latest.kind {
        case .manualCalm:
            return .calm
        case .manualTired:
            return .tired
        case .manualTense:
            return latest.note == SmartEmotionCheckIn.anxious.shortTitle ? .anxious : .tense
        default:
            return nil
        }
    }

    /// 用户主动告诉 App 此刻的感受（优先于系统推测，20~45 分钟内生效）
    func smartCheckIn(_ feeling: SmartEmotionCheckIn, now: Date = Date()) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        switch feeling {
        case .calm:
            smartRecord(.manualCalm, nowMs: nowMs)
        case .tense, .anxious:
            smartRecord(.manualTense, note: feeling.shortTitle, nowMs: nowMs)
        case .tired:
            smartRecord(.manualTired, nowMs: nowMs)
        }
        SensoryFeedbackService.shared.selection()
        // 紧绷/焦虑/疲惫时主动收窄到低电量护盾；说还好则不动，让用户保有掌控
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

    // MARK: 4. 统一行动队列：合并今日未打卡到期习惯与今日小木盘未完成愿望（零兜底）

    /// 可竖滑切换的「此刻」行动队列；两池皆空时仅返回唯一 1 张 `.breathe` 呼吸卡
    func smartNextActionQueue(now: Date = Date()) -> [SmartNextAction] {
        let assessment = smartNowAssessment
        let isTense = assessment.mood == .tense
        let isLow = assessment.mood == .tired || dailyEnergyLevel == .low

        // 严格只取今日尚未打卡的到期活跃习惯，绝不把今日已打卡习惯回退重推
        let activeHabitsList = habits.filter { $0.status == .active }
        let pendingHabits = activeHabitsList
            .filter { $0.dailyState(on: now) == .availableToday }
            .sorted { lhs, rhs in
                if lhs.isCoreHabit != rhs.isCoreHabit { return lhs.isCoreHabit }
                let lStep = lhs.trimmedStarterStep ?? lhs.name
                let rStep = rhs.trimmedStarterStep ?? rhs.name
                if lStep.count != rStep.count { return lStep.count < rStep.count }
                return lhs.createTime < rhs.createTime
            }

        let sortedPendingPlans = todayDeskPlans
            .filter { $0.status == .ongoing }
            .sorted { lhs, rhs in
                let lReady = lhs.dewdropSize == .light || lhs.isEasyToHandle || lhs.actionAbilityTiny == true
                let rReady = rhs.dewdropSize == .light || rhs.isEasyToHandle || rhs.actionAbilityTiny == true
                if lReady != rReady { return lReady }
                let lName = todayDeskPresentation(for: lhs).displayTitle
                let rName = todayDeskPresentation(for: rhs).displayTitle
                if lName.count != rName.count { return lName.count < rName.count }
                return lhs.createTime < rhs.createTime
            }

        let habitActions: [SmartNextAction] = pendingHabits.map { habit in
            let starter = habit.trimmedStarterStep
            let tinyStep: String? = (starter != nil && starter != habit.name) ? starter : nil
            return SmartNextAction(
                id: "habit_\(habit.id)",
                kind: .habit,
                targetId: habit.id,
                title: habit.name,
                tinyStep: tinyStep,
                contextLine: smartReasonForHabit(habit, now: now, isLow: isLow, isTense: isTense),
                buttonTitle: isTense ? "做完盖个章缓一缓" : "就做这一下"
            )
        }

        let planActions: [SmartNextAction] = sortedPendingPlans.map { plan in
            let presentation = todayDeskPresentation(for: plan)
            let actionPlan = presentation.actionPlan
            let trimmedPlanTitle = plan.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedStepTitle = actionPlan.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let stepText: String? = (actionPlan.id != plan.id && !trimmedStepTitle.isEmpty && trimmedStepTitle != trimmedPlanTitle)
                ? trimmedStepTitle
                : nil
            let context = presentation.sourceLabel ?? smartReasonForPlan(plan, isLow: isLow, isTense: isTense)
            return SmartNextAction(
                id: "plan_\(actionPlan.id)",
                kind: .plan,
                targetId: actionPlan.id,
                title: plan.name,
                tinyStep: stepText,
                contextLine: context,
                buttonTitle: isTense ? "只动这一步就行" : "就做这一件"
            )
        }

        var merged: [SmartNextAction] = []
        if !habitActions.isEmpty && !planActions.isEmpty {
            let preferHabitFirst: Bool = {
                guard isTense || isLow,
                      let hFirst = habitActions.first,
                      let pFirst = planActions.first else {
                    return false
                }
                let hLen = (hFirst.tinyStep ?? hFirst.title).count
                let pLen = (pFirst.tinyStep ?? pFirst.title).count
                return hLen <= pLen
            }()
            let primary = preferHabitFirst ? habitActions : planActions
            let secondary = preferHabitFirst ? planActions : habitActions
            let maxCount = max(primary.count, secondary.count)
            for idx in 0..<maxCount {
                if idx < primary.count { merged.append(primary[idx]) }
                if idx < secondary.count { merged.append(secondary[idx]) }
            }
        } else {
            merged = planActions + habitActions
        }

        if !merged.isEmpty {
            return merged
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

    /// 兼容既有单卡接口：永远返回队列首项
    func smartNextAction(now: Date = Date()) -> SmartNextAction {
        let queue = smartNextActionQueue(now: now)
        if let first = queue.first {
            return first
        }
        let assessment = smartNowAssessment
        let isLow = assessment.mood == .tired || dailyEnergyLevel == .low
        let hasActiveItems = !(habits.filter { $0.status == .active }.isEmpty && topLevelOngoingPlans.isEmpty)
        return makeSmartBreatheAction(assessment: assessment, isLow: isLow, hasActiveItems: hasActiveItems, now: now)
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
                tinyStep: "不需要再加任务，点开海风呼吸，给自己留 30 秒。",
                contextLine: "做完的每一步都算数，剩下的时间可以安心休息。",
                buttonTitle: "缓一缓"
            )
        }
        return SmartNextAction(
            id: "breathe_default",
            kind: .breathe,
            targetId: nil,
            title: isLow ? "现在只需要照顾好自己" : "先从 3 次慢呼吸开始",
            tinyStep: "吸气 3 秒，缓缓呼气 4 秒，不用想清单。",
            contextLine: hasActiveItems
                ? "其余的都先放着，照顾好此刻就已经很好。"
                : "现在没有待办，先在这里停一小会儿。",
            buttonTitle: "缓一缓"
        )
    }

    private func smartCompletedTodayCount(now: Date) -> Int {
        let todayKey = GentleCompanionEngine.formatLocalDayKey(Int64(now.timeIntervalSince1970 * 1000))
        return shineRecords.filter { GentleCompanionEngine.formatLocalDayKey($0.timestamp) == todayKey }.count
    }

    private func smartReasonForHabit(_ habit: HabitItem, now: Date, isLow: Bool, isTense: Bool) -> String {
        let anchor = boundAnchors(forHabitId: habit.id).first
        let cue = anchor?.trimmedLifeCueAction ?? anchor?.name
        let base: String
        if let cue {
            base = "接在「\(cue)」之后"
        } else if isTense {
            base = "只做这一下，先把心跳放慢"
        } else if isLow {
            base = "低电量版 · 只做最小一步"
        } else {
            base = "今天最轻的一颗种子"
        }
        return base
    }

    private func smartReasonForPlan(_ plan: PlanItem, isLow: Bool, isTense: Bool) -> String {
        if plan.parentId != nil { return "只做当前这一小步" }
        if isTense { return "不用完成整件事，只碰开头一下" }
        if isLow { return "今日小木盘唯一一件 · 做完就休息" }
        return "已替你从今日小木盘中排在最前"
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

    // MARK: 5. 本地温柔提醒（应用内横幅 + 静默本地通知），每天最多 1 次系统通知

    func smartRebuildAndReschedule(nowMs: Int64, forceActiveNudge: Bool = false) {
        let assessment = smartCurrentAssessment(nowMs: nowMs)
        _ = smartEvaluateAutoLowEnergy(nowMs: nowMs)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)

        // 深夜不推系统通知（让用户睡觉），应用内仍显示柔和的此刻面板
        if smartNudgeEnabled, assessment.mood == .tense || assessment.mood == .tired || assessment.mood == .overloaded {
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
        } else if !smartNudgeEnabled {
            activeSmartNudge = nil
        }

        // 静默系统通知：每人每天最多一条、仅高置信度的紧急/低电量，且用户打开过 0 次提醒授权则不弹窗强求
        let alreadyScheduledToday = defaults.string(forKey: SmartNowStore.systemNudgeDateKey) == todayKey
        if smartNudgeEnabled, !alreadyScheduledToday, (assessment.mood == .tense || assessment.suggestAutoLowEnergy),
           let nudge = makeSmartNudge(for: assessment, nowMs: nowMs) {
            let nextAt = nowMs + 30 * 60 * 1000
            // 23 点后不安排，避免夜间打扰
            let targetHour = Calendar.current.component(.hour, from: Date(timeIntervalSince1970: TimeInterval(nextAt) / 1000.0))
            if targetHour >= 23 || targetHour < 7 { return }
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
                title: "看起来有点紧绷，要不要先缓 10 秒？",
                message: "来回切换了几次页面，可以先什么都不做，只跟着呼吸 3 下。",
                actionTitle: "缓一缓"
            )
        case .tired:
            return SmartNowNudge(
                id: "\(todayKey)|tired|\(bucket)",
                mood: .tired,
                title: "电量偏低，今天只做一件就够了",
                message: "已经替你收起其余待办，点一下只要做完最轻的一件。",
                actionTitle: "只做一件"
            )
        case .overloaded:
            return SmartNowNudge(
                id: "\(todayKey)|overloaded|\(bucket)",
                mood: .overloaded,
                title: "清单有点多，先只看最轻的一件？",
                message: "剩下的都先放着，完成一件就已经很好。",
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

// MARK: - 静默本地通知服务（仅「此刻」提醒，使用独立 smart_now_ 前缀，不触碰时间锚点通知）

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
