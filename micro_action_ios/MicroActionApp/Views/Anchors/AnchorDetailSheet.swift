import SwiftUI

/// 生活锚点详情内联视图（三段式：生活触发配方 C 位主卡 → 巩固与排障双卡 → 合并主执行的关联行动区）
struct AnchorDetailSheet: View {
    let anchorId: String
    var onClose: () -> Void = {}

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var showPlanPicker: Bool = false
    @State private var showHabitPicker: Bool = false
    @State private var showRecipeEditor: Bool = false
    @State private var showDeleteConfirm: Bool = false

    // 辅助时间提醒折叠态与草稿
    @State private var showTimedReminderConfig: Bool = false
    @State private var draftTime: Date = Calendar.current.date(bySettingHour: 21, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var timedConfigFeedback: String? = nil

    // 决策 2 & 决策 3：显式多选开关 + 合并自然想起勾选
    @State private var isBatchSelectionMode: Bool = false
    @State private var selectedPlanIds: Set<String> = []
    @State private var selectedHabitIds: Set<String> = []
    @State private var isNaturalRecallChecked: Bool = false

    // 脑海练一遍 + 排障
    @State private var showRehearsalCard: Bool = false
    @State private var showThreeRoundPractice: Bool = false
    @State private var rehearsalRemainingSec: Int = 15
    @State private var isRehearsalRunning: Bool = false
    @State private var rehearsalCompletedOnce: Bool = false
    @State private var rehearsalTask: Task<Void, Never>? = nil
    @State private var rehearsalLoopStep: Int = 0
    @State private var showPAMTroubleshoot: Bool = false

    // 毕业退铃反馈
    @State private var graduationFeedback: String? = nil
    @State private var graduationCueDraft: String = ""

    private var anchor: AnchorItem? {
        appState.anchors.first(where: { $0.id == anchorId })
    }

    var body: some View {
        Group {
            if let anchor {
                anchorBodyContent(anchor: anchor)
            }
        }
    }

    @ViewBuilder
    private func anchorBodyContent(anchor: AnchorItem) -> some View {
        let boundPlans = appState.ongoingPlans.filter { anchor.planIds.contains($0.id) }
        let boundHabits = appState.activeHabits.filter { anchor.habitIds.contains($0.id) }
        let scheduledBoundHabits = boundHabits.filter {
            let st = $0.dailyState()
            return st == .availableToday || st == .checkedToday
        }
        let boundUncheckedHabits = scheduledBoundHabits.filter { $0.dailyState() == .availableToday }
        let pendingTotal = boundPlans.count + boundUncheckedHabits.count
        let totalBoundCount = boundPlans.count + scheduledBoundHabits.count
        let doneBoundCount = scheduledBoundHabits.count - boundUncheckedHabits.count
        let progressRatio: Double = totalBoundCount > 0 ? Double(doneBoundCount) / Double(totalBoundCount) : 0.0

        anchorScrollContainer(
            anchor: anchor,
            boundPlans: boundPlans,
            boundHabits: boundHabits,
            boundUncheckedHabits: boundUncheckedHabits,
            pendingTotal: pendingTotal,
            totalBoundCount: totalBoundCount,
            doneBoundCount: doneBoundCount,
            progressRatio: progressRatio
        )
        .alert("确认删除该生活锚点？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                appState.deleteAnchor(id: anchor.id)
                onClose()
            }
        } message: {
            Text("确定删除「\(anchor.name)」吗？关联的愿望与习惯不会被删除。")
        }
        .sheet(isPresented: $showPlanPicker) {
            AnchorPlanBindSheet(anchorId: anchor.id)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showHabitPicker) {
            AnchorHabitBindSheet(anchorId: anchor.id)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showRecipeEditor) {
            AnchorRecipeEditorSheet(anchor: anchor)
        }
        .sheet(isPresented: $showPAMTroubleshoot) {
            PAMTroubleshootSheet(target: .anchor(anchorId: anchor.id))
        }
        .onDisappear {
            resetRehearsalState()
        }
        .onChange(of: anchorId) { _ in
            resetRehearsalState()
            showRehearsalCard = false
            showThreeRoundPractice = false
            showTimedReminderConfig = false
            timedConfigFeedback = nil
            isBatchSelectionMode = false
            selectedPlanIds.removeAll()
            selectedHabitIds.removeAll()
            isNaturalRecallChecked = false
        }
        .onChange(of: showRehearsalCard) { isVisible in
            if !isVisible {
                resetRehearsalState()
            }
        }
        .onChange(of: appState.lastCelebrationAtMs) { _ in
            selectedPlanIds.removeAll()
            selectedHabitIds.removeAll()
            isBatchSelectionMode = false
            isNaturalRecallChecked = false
        }
    }

    private func resetRehearsalState() {
        rehearsalTask?.cancel()
        rehearsalTask = nil
        isRehearsalRunning = false
        rehearsalRemainingSec = 15
        rehearsalCompletedOnce = false
        rehearsalLoopStep = 0
    }

    private func anchorScrollContainer(
        anchor: AnchorItem,
        boundPlans: [PlanItem],
        boundHabits: [HabitItem],
        boundUncheckedHabits: [HabitItem],
        pendingTotal: Int,
        totalBoundCount: Int,
        doneBoundCount: Int,
        progressRatio: Double
    ) -> some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 16) {
                // 第一区：生活触发配方 C 位主卡
                anchorHeroRecipeCard(
                    anchor: anchor,
                    pendingTotal: pendingTotal,
                    totalBoundCount: totalBoundCount,
                    doneBoundCount: doneBoundCount,
                    progressRatio: progressRatio
                )

                anchorStatusNoticeSection(anchor: anchor)

                if anchor.effectiveIsPearlAnchor {
                    pearlAnchorActionBar(anchor: anchor, boundHabits: boundHabits)
                }

                // 第二区：巩固与排障双功能卡（热区 >= 44pt）
                consolidationAndTroubleshootBar(anchor: anchor)

                if showRehearsalCard {
                    rehearsalPracticeCard(anchor: anchor, boundPlans: boundPlans, boundHabits: boundHabits)
                }

                // 第三区：关联行动执行区（决策 2 + 决策 3）
                anchorActionsHeaderRow(anchor: anchor, boundPlans: boundPlans, boundHabits: boundHabits)

                anchorBoundPlansSection(anchor: anchor, boundPlans: boundPlans)
                anchorBoundHabitsSection(anchor: anchor, boundHabits: boundHabits)

                anchorPrimaryExecutionDock(
                    anchor: anchor,
                    boundPlans: boundPlans,
                    boundHabits: boundHabits,
                    boundUncheckedHabits: boundUncheckedHabits,
                    pendingTotal: pendingTotal
                )
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 36)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder
    private func anchorStatusNoticeSection(anchor: AnchorItem) -> some View {
        if let graduationFeedback {
            Text(graduationFeedback)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else if anchor.canGraduateFromAlarm {
            anchorGraduationBanner(anchor: anchor)
        } else if anchor.isGraduatedFromAlarm {
            HStack(spacing: 8) {
                Image(systemName: "bell.slash.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Text(anchor.trimmedLifeCueAction.map { "已关闭闹钟，改由「\($0)」自然触发" } ?? "已关闭闹钟")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.primarySoft.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: - 第一区：生活触发配方 C 位主卡

    private func anchorHeroRecipeCard(
        anchor: AnchorItem,
        pendingTotal: Int,
        totalBoundCount: Int,
        doneBoundCount: Int,
        progressRatio: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                anchorHeroLeadingInfo(anchor: anchor)

                Spacer(minLength: 4)

                anchorHeroTrailingControls(
                    anchor: anchor,
                    pendingTotal: pendingTotal,
                    totalBoundCount: totalBoundCount,
                    doneBoundCount: doneBoundCount,
                    progressRatio: progressRatio
                )
            }

            // 双核心同权重槽位：日常动作后 + 眼前提醒物（点任一打开编辑器）
            HStack(spacing: 10) {
                recipeCoreSlotCard(
                    icon: "figure.walk",
                    title: "日常动作后",
                    valueText: anchor.trimmedLifeCueAction.map { "做完「\($0)」后" },
                    emptyHint: "填日常动作\n如：刷完牙后",
                    tint: BotanicalTheme.primaryDark,
                    bg: BotanicalTheme.primarySoft.opacity(0.68)
                )
                recipeCoreSlotCard(
                    icon: "eye.fill",
                    title: "眼前提醒物",
                    valueText: anchor.trimmedPhysicalCue.map { "看见「\($0)」" },
                    emptyHint: "填提醒物品\n如：桌面放书",
                    tint: BotanicalTheme.warmInk,
                    bg: BotanicalTheme.warmBg.opacity(0.88)
                )
            }

            // 有值时不再重复复读，仅双空时显示 1 句短引导
            recipeTriggerChainPreview(anchor: anchor)

            Divider()
                .overlay(BotanicalTheme.divider)

            // 单行折叠的「辅助时间提醒」
            auxiliaryTimedReminderRow(anchor: anchor)
        }
        .padding(18)
        .background(BotanicalTheme.anchorCardGradient)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BotanicalTheme.warmBorder, lineWidth: 1.0)
        )
        .shadow(color: BotanicalTheme.shadowLight, radius: 14, y: 6)
    }

    private func anchorHeroLeadingInfo(anchor: AnchorItem) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Button {
                    SensoryFeedbackService.shared.selection()
                    showRecipeEditor = true
                } label: {
                    HStack(spacing: 4.5) {
                        Image(systemName: anchor.inferredRoughWindow?.iconName ?? "leaf.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(anchor.inferredRoughWindow?.shortLabel ?? "随时触发")
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(BotanicalTheme.warmBorder, lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)

                if let naturalCount = anchor.naturalRecallCount, naturalCount > 0 {
                    Text("自然想起 \(naturalCount) 次")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
            }

            Text(anchor.name)
                .font(.system(size: 21, weight: .heavy, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineLimit(2)
        }
    }

    private func anchorHeroTrailingControls(
        anchor: AnchorItem,
        pendingTotal: Int,
        totalBoundCount: Int,
        doneBoundCount: Int,
        progressRatio: Double
    ) -> some View {
        HStack(spacing: 8) {
            if totalBoundCount > 0 {
                ZStack {
                    Circle()
                        .stroke(BotanicalTheme.borderStrong, lineWidth: 4.5)
                    Circle()
                        .trim(from: 0, to: CGFloat(progressRatio))
                        .stroke(
                            pendingTotal == 0 ? BotanicalTheme.primary : BotanicalTheme.anchorAccent,
                            style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: progressRatio)

                    if pendingTotal == 0 {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundColor(BotanicalTheme.primary)
                    } else {
                        Text("\(doneBoundCount)/\(totalBoundCount)")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.warmInk)
                    }
                }
                .frame(width: 44, height: 44)
            }

            Menu {
                Button {
                    SensoryFeedbackService.shared.selection()
                    showRecipeEditor = true
                } label: {
                    Label("编辑日常动作与提醒物", systemImage: "pencil")
                }

                if anchor.effectiveTriggerTrack != .lifeCue && anchor.hourAndMinute != nil {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.toggleAnchorReminder(id: anchor.id)
                    } label: {
                        Label(
                            anchor.reminderEnabled ? "静音辅助提醒" : "开启辅助提醒",
                            systemImage: anchor.reminderEnabled ? "bell.slash" : "bell.fill"
                        )
                    }
                }

                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    Label("删除锚点", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(BotanicalTheme.surface.opacity(0.86))
                    .clipShape(Circle())
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("更多操作")
        }
    }

    private func recipeCoreSlotCard(
        icon: String,
        title: String,
        valueText: String?,
        emptyHint: String,
        tint: Color,
        bg: Color
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            showRecipeEditor = true
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: icon)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(tint)
                    Text(title)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                    Spacer(minLength: 2)
                    Image(systemName: valueText == nil ? "plus.circle" : "pencil")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(tint.opacity(0.8))
                }

                if let valueText {
                    Text(valueText)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(tint)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(emptyHint)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineSpacing(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
            .background(valueText != nil ? bg : BotanicalTheme.surface.opacity(0.88))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        valueText != nil ? tint.opacity(0.28) : BotanicalTheme.border,
                        style: valueText != nil ? StrokeStyle(lineWidth: 1.0) : StrokeStyle(lineWidth: 1.0, dash: [4, 3])
                    )
            )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
    }

    @ViewBuilder
    private func recipeTriggerChainPreview(anchor: AnchorItem) -> some View {
        let cue = anchor.trimmedLifeCueAction
        let physical = anchor.trimmedPhysicalCue
        if cue == nil && physical == nil {
            HStack(spacing: 6) {
                Image(systemName: "lightbulb")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Text("填个动作或提醒物，不用闹钟也能想起")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.surface.opacity(0.75))
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
    }

    private func auxiliaryTimedReminderRow(anchor: AnchorItem) -> some View {
        let isTimed = anchor.effectiveTriggerTrack != .lifeCue && anchor.hourAndMinute != nil
        let statusSummary: String = {
            if !isTimed {
                return "未开启定时 · 纯生活动作触发"
            }
            if anchor.reminderEnabled {
                let alarmSuffix = anchor.alarmEnabled ? " · 闹钟连响" : ""
                return "已开启 · \(anchor.triggerTime) · \(anchor.scheduleLabel)\(alarmSuffix)"
            }
            return "已静音 · \(anchor.triggerTime) · \(anchor.scheduleLabel)"
        }()

        return VStack(alignment: .leading, spacing: 10) {
            Button {
                SensoryFeedbackService.shared.selection()
                if let hm = anchor.hourAndMinute,
                   let date = Calendar.current.date(bySettingHour: hm.hour, minute: hm.minute, second: 0, of: Date()) {
                    draftTime = date
                }
                timedConfigFeedback = nil
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    showTimedReminderConfig.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: !isTimed ? "bell.badge" : (anchor.reminderEnabled ? "bell.fill" : "bell.slash"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(isTimed && anchor.reminderEnabled ? BotanicalTheme.signal : BotanicalTheme.textSecondary)
                        .frame(width: 26, height: 26)
                        .background(isTimed && anchor.reminderEnabled ? BotanicalTheme.signalSoft : BotanicalTheme.surfaceMuted)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 1) {
                        Text("辅助时间提醒")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text(statusSummary)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Text(showTimedReminderConfig ? "收起" : (isTimed ? "调整" : "开启"))
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(BotanicalTheme.primarySoft.opacity(0.85))
                        .clipShape(Capsule())
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showTimedReminderConfig {
                auxiliaryTimedReminderExpandedBody(anchor: anchor, isTimed: isTimed)
            }
        }
    }

    private func auxiliaryTimedReminderExpandedBody(anchor: AnchorItem, isTimed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                DatePicker("提醒时刻", selection: $draftTime, displayedComponents: .hourAndMinute)
                    .font(.system(size: 13, weight: .semibold))
                    .tint(BotanicalTheme.primary)

                Button(isTimed ? "更新时间" : "开启定时") {
                    SensoryFeedbackService.shared.lightTap()
                    let hhmm = BotanicalTheme.timeHHmmFormatter.string(from: draftTime)
                    appState.enableAnchorTimedReminder(
                        anchorId: anchor.id,
                        triggerTime: hhmm,
                        reminderEnabled: true,
                        alarmEnabled: anchor.alarmEnabled
                    )
                    timedConfigFeedback = nil
                }
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(BotanicalTheme.onPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(BotanicalTheme.primary)
                .clipShape(Capsule())
                .buttonStyle(.plain)
            }

            if isTimed {
                // 重复周期快速切换
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(AnchorRepeatCycle.allCases, id: \.rawValue) { cycle in
                            let active = anchor.repeatCycle == cycle
                            Button {
                                SensoryFeedbackService.shared.selection()
                                var updated = anchor
                                updated.repeatCycle = cycle
                                appState.updateAnchor(updated)
                            } label: {
                                Text(cycle.rawValue)
                                    .font(.system(size: 11.5, weight: active ? .bold : .medium))
                                    .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if anchor.repeatCycle == .weekly {
                    let weekdays: [(Int, String)] = [(2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")]
                    HStack(spacing: 5) {
                        ForEach(weekdays, id: \.0) { wd, label in
                            let active = anchor.weeklyWeekday == wd
                            Button {
                                SensoryFeedbackService.shared.selection()
                                var updated = anchor
                                updated.weeklyWeekday = wd
                                appState.updateAnchor(updated)
                            } label: {
                                Text(label)
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 28)
                                    .background(active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("每周\(label)")
                        }
                    }
                } else if anchor.repeatCycle == .monthly {
                    HStack {
                        Text("每月触发日")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        Picker("每月几号", selection: Binding(
                            get: { anchor.monthlyDay },
                            set: { newDay in
                                var updated = anchor
                                updated.monthlyDay = newDay
                                appState.updateAnchor(updated)
                            }
                        )) {
                            ForEach(1...31, id: \.self) { day in
                                Text("\(day) 日").tag(day)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(BotanicalTheme.primaryDark)
                    }
                }

                Toggle(isOn: Binding(
                    get: { anchor.reminderEnabled },
                    set: { _ in
                        appState.toggleAnchorReminder(id: anchor.id)
                    }
                )) {
                    Text("到点通知提醒")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                }
                .tint(BotanicalTheme.primary)

                Toggle(isOn: Binding(
                    get: { anchor.alarmEnabled },
                    set: { _ in
                        appState.toggleAnchorAlarm(id: anchor.id)
                    }
                )) {
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("闹钟连响（轻响 3 次）")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(anchor.reminderEnabled ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                        if !anchor.reminderEnabled {
                            Text("请先开启上方「到点通知提醒」")
                                .font(.system(size: 10.5))
                                .foregroundColor(BotanicalTheme.textHint)
                        }
                    }
                }
                .tint(BotanicalTheme.anchorAccent)
                .disabled(!anchor.reminderEnabled)

                if let timedConfigFeedback {
                    Text(timedConfigFeedback)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.signal)
                }

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    if appState.disableAnchorTimedReminderToLifeCue(anchorId: anchor.id) {
                        timedConfigFeedback = nil
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            showTimedReminderConfig = false
                        }
                    } else {
                        timedConfigFeedback = "请先填「日常动作后」，再关闭定时"
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("关闭定时，只靠动作提醒")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(BotanicalTheme.primarySoft.opacity(0.85))
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    // MARK: - 第二区：巩固与排障双功能卡（热区 >= 44pt）

    private func consolidationAndTroubleshootBar(anchor: AnchorItem) -> some View {
        HStack(spacing: 10) {
            Button {
                SensoryFeedbackService.shared.selection()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    showRehearsalCard.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(showRehearsalCard ? BotanicalTheme.onPrimary : BotanicalTheme.primaryDark)
                        .frame(width: 30, height: 30)
                        .background(showRehearsalCard ? Color.white.opacity(0.22) : BotanicalTheme.primarySoft)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("脑海练一遍")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(showRehearsalCard ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                        Text(anchor.rehearsedAtMs != nil ? "已演练 · 点此巩固" : "15 秒预演 + 3 轮连练")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(showRehearsalCard ? BotanicalTheme.onPrimary.opacity(0.86) : BotanicalTheme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(showRehearsalCard ? BotanicalTheme.primary : BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(showRehearsalCard ? BotanicalTheme.primary : BotanicalTheme.border, lineWidth: 0.9)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .accessibilityLabel("脑海练一遍")

            Button {
                SensoryFeedbackService.shared.selection()
                showPAMTroubleshoot = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .frame(width: 30, height: 30)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("容易忘？找原因")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("15 秒找卡点")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(BotanicalTheme.warmBorder, lineWidth: 0.9)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .accessibilityLabel("容易忘，找原因")
        }
    }

    private func rehearsalPracticeCard(
        anchor: AnchorItem,
        boundPlans: [PlanItem],
        boundHabits: [HabitItem]
    ) -> some View {
        let stepText: String = {
            if let firstH = boundHabits.first {
                return firstH.starterStep?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                    ? (firstH.starterStep ?? firstH.name)
                    : firstH.name
            }
            if let firstP = boundPlans.first {
                return firstP.name
            }
            return "顺手做那一件 30 秒微步"
        }()

        let rehearsalSentence: String = {
            if let cue = anchor.trimmedLifeCueAction {
                return "做完「\(cue)」→「\(stepText)」"
            }
            return "「\(anchor.name)」→「\(stepText)」"
        }()

        let cueDisplayLead: String = {
            if let cue = anchor.trimmedLifeCueAction {
                return cue
            }
            if anchor.effectiveTriggerTrack != .lifeCue, !anchor.triggerTime.isEmpty {
                return "\(anchor.name) \(anchor.triggerTime)"
            }
            return anchor.name
        }()

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("脑海练一遍", systemImage: "lightbulb.fill")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Spacer()
                if anchor.rehearsedAtMs != nil || rehearsalCompletedOnce {
                    Text("已练过")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                }
            }

            Text(rehearsalSentence)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3)

            HStack(spacing: 10) {
                Button {
                    if isRehearsalRunning {
                        rehearsalTask?.cancel()
                        rehearsalTask = nil
                        isRehearsalRunning = false
                        rehearsalRemainingSec = 15
                    } else {
                        startRehearsalCountdown(anchorId: anchor.id)
                    }
                } label: {
                    Text(
                        isRehearsalRunning
                            ? "闭眼预演 \(rehearsalRemainingSec)s（点此停）"
                            : (rehearsalCompletedOnce ? "再来 15 秒" : "15 秒脑海预演")
                    )
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        showThreeRoundPractice.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(showThreeRoundPractice ? "收起连练" : "3 轮连练")
                            .font(.system(size: 12, weight: .semibold))
                        Image(systemName: showThreeRoundPractice ? "chevron.up" : "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            if showThreeRoundPractice {
                Divider().opacity(0.45)

                rehearsalThreeRoundSection(
                    anchor: anchor,
                    cueText: cueDisplayLead,
                    stepText: stepText,
                    celebrationText: boundHabits.first?.trimmedCelebrationCue ?? appState.pickCelebrationRitual(seed: anchor.habitIds.count)
                )
            }
        }
        .padding(14)
        .background(BotanicalTheme.surface.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 0.9)
        )
    }

    private func rehearsalThreeRoundSection(
        anchor: AnchorItem,
        cueText: String,
        stepText: String,
        celebrationText: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("顺手连练 3 次")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer()
                if let loops = anchor.rehearsalLoopCount, loops > 0 {
                    Text("已练 \(loops) 轮")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }
            }

            Text("「\(cueText)」→「\(stepText)」→ 夸自己「\(celebrationText)」")
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(2)

            HStack(spacing: 8) {
                ForEach(1...3, id: \.self) { round in
                    let done = rehearsalLoopStep >= round
                    let isNextStep = rehearsalLoopStep == round - 1
                    let fg: Color = done ? BotanicalTheme.onPrimary : (isNextStep ? BotanicalTheme.warmInk : BotanicalTheme.textHint)
                    let bg: Color = done ? BotanicalTheme.primary : (isNextStep ? BotanicalTheme.warmBg : BotanicalTheme.surfaceMuted)
                    Button {
                        guard isNextStep else { return }
                        SensoryFeedbackService.shared.lightTap()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                            rehearsalLoopStep = round
                        }
                        if round == 3 {
                            _ = appState.recordAnchorRehearsalLoop(anchorId: anchor.id)
                            SensoryFeedbackService.shared.microStepComplete()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 11))
                            Text("第 \(round) 轮")
                                .font(.system(size: 11.5, weight: .bold))
                        }
                        .foregroundColor(fg)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(bg)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(!isNextStep)
                }

                if rehearsalLoopStep >= 3 {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        rehearsalLoopStep = 0
                        Task {
                            // 第 3 轮已完成记次，盖章仅记海报足迹，不再重复 +1
                            await appState.celebrateAnchorRehearsalLoop(anchorId: anchor.id, recordLoopCount: false)
                        }
                    } label: {
                        Text("盖枚印章")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.goldInk)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(CardPressButtonStyle())
                }
            }
        }
    }

    // MARK: - 第三区：关联行动执行区（决策 2 + 决策 3）

    private func anchorActionsHeaderRow(
        anchor: AnchorItem,
        boundPlans: [PlanItem],
        boundHabits: [HabitItem]
    ) -> some View {
        let hasAnyBound = !boundPlans.isEmpty || !boundHabits.isEmpty
        return HStack(spacing: 8) {
            Text("关联行动")
                .font(.system(size: 16.5, weight: .heavy))
                .foregroundColor(BotanicalTheme.textPrimary)

            Spacer()

            if hasAnyBound {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        isBatchSelectionMode.toggle()
                        if !isBatchSelectionMode {
                            selectedPlanIds.removeAll()
                            selectedHabitIds.removeAll()
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isBatchSelectionMode ? "checkmark.circle.fill" : "checklist")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(isBatchSelectionMode ? "取消多选" : "多选")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(isBatchSelectionMode ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(isBatchSelectionMode ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 2)
    }

    @ViewBuilder
    private func anchorPrimaryExecutionDock(
        anchor: AnchorItem,
        boundPlans: [PlanItem],
        boundHabits: [HabitItem],
        boundUncheckedHabits: [HabitItem],
        pendingTotal: Int
    ) -> some View {
        let validSelectedPlanIds = boundPlans.map(\.id).filter { selectedPlanIds.contains($0) }
        let validSelectedHabitIds = boundHabits.map(\.id).filter { selectedHabitIds.contains($0) }
        let totalSelectedCount = validSelectedPlanIds.count + validSelectedHabitIds.count
        let pendingPlanIds = boundPlans.map(\.id)
        let pendingHabitIds = boundUncheckedHabits.map(\.id)

        if totalSelectedCount > 0 || pendingTotal > 0 || (!boundPlans.isEmpty || !boundHabits.isEmpty) {
            VStack(alignment: .leading, spacing: 10) {
                // 决策 2：旁配轻巧「这次是自然想起来的」开关（不设竞争双大按钮）
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                        isNaturalRecallChecked.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: isNaturalRecallChecked ? "checkmark.square.fill" : "square")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(isNaturalRecallChecked ? BotanicalTheme.warmInk : BotanicalTheme.textSecondary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("这次是自然想起来的")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(isNaturalRecallChecked ? BotanicalTheme.warmInk : BotanicalTheme.textPrimary)
                            Text("没靠闹钟，自己想起来的")
                                .font(.system(size: 10.5))
                                .foregroundColor(BotanicalTheme.textSecondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(isNaturalRecallChecked ? BotanicalTheme.warmBg : BotanicalTheme.surface.opacity(0.82))
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(isNaturalRecallChecked ? BotanicalTheme.warmBorder : BotanicalTheme.border, lineWidth: 0.8)
                    )
                }
                .buttonStyle(.plain)

                if totalSelectedCount > 0 {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        let pIds = validSelectedPlanIds
                        let hIds = validSelectedHabitIds
                        let natural = isNaturalRecallChecked
                        Task {
                            if natural {
                                await appState.celebrateNaturalRecallForAnchor(
                                    anchorId: anchor.id,
                                    planIds: pIds,
                                    habitIds: hIds,
                                    isPro: proStore.isPro
                                )
                            } else {
                                await appState.completeSelectedForAnchor(
                                    anchorId: anchor.id,
                                    planIds: pIds,
                                    habitIds: hIds,
                                    isPro: proStore.isPro
                                )
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isNaturalRecallChecked ? "sun.max.fill" : "seal.fill")
                                .font(.system(size: 15, weight: .bold))
                            Text(isNaturalRecallChecked ? "自然想起并做好选中 \(totalSelectedCount) 项" : "做好选中 \(totalSelectedCount) 项")
                                .font(.system(size: 14.5, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: BotanicalTheme.primary.opacity(0.24), radius: 10, y: 4)
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                } else if pendingTotal > 0 {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        let natural = isNaturalRecallChecked
                        Task {
                            if natural {
                                await appState.celebrateNaturalRecallForAnchor(
                                    anchorId: anchor.id,
                                    planIds: pendingPlanIds,
                                    habitIds: pendingHabitIds,
                                    isPro: proStore.isPro
                                )
                            } else {
                                await appState.completeAllForAnchor(anchorId: anchor.id, isPro: proStore.isPro)
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isNaturalRecallChecked ? "sun.max.fill" : "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .bold))
                            Text(isNaturalRecallChecked ? "自然想起并全部做好 (\(pendingTotal))" : "全部做好了 (\(pendingTotal))")
                                .font(.system(size: 14.5, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: BotanicalTheme.primary.opacity(0.22), radius: 10, y: 4)
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                } else if isNaturalRecallChecked {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        Task {
                            await appState.celebrateNaturalRecallForAnchor(
                                anchorId: anchor.id,
                                planIds: [],
                                habitIds: [],
                                isPro: proStore.isPro
                            )
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "sun.max.fill")
                                .font(.system(size: 15, weight: .bold))
                            Text("记 1 次自然想起")
                                .font(.system(size: 14.5, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.warmInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(BotanicalTheme.warmBorder, lineWidth: 1.0)
                        )
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
            }
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func anchorBoundPlansSection(anchor: AnchorItem, boundPlans: [PlanItem]) -> some View {
        if boundPlans.isEmpty {
            // 空关联折叠为单行轻胶囊（不再重复同时出现 +关联管理 与大虚线框）
            HStack {
                RoundedRectangle(cornerRadius: 2)
                    .fill(BotanicalTheme.primary)
                    .frame(width: 4, height: 15)
                Text("关联愿望")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Button {
                    SensoryFeedbackService.shared.selection()
                    showPlanPicker = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .bold))
                        Text("关联愿望")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primarySoft.opacity(0.8))
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(BotanicalTheme.surface.opacity(0.75))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else {
            sectionHeader(title: "关联愿望") {
                showPlanPicker = true
            }
            LazyVStack(spacing: 8) {
                ForEach(boundPlans) { plan in
                    boundPlanRowCard(anchorId: anchor.id, plan: plan)
                }
            }
        }
    }

    private func boundPlanRowCard(anchorId: String, plan: PlanItem) -> some View {
        let isPlanPicked = selectedPlanIds.contains(plan.id)
        return SwipeActionCardWrapper(
            enabled: true,
            actionTitle: "解绑",
            actionIcon: "link.badge.minus",
            actionTint: BotanicalTheme.danger,
            onTriggerAction: {
                appState.unbindPlanFromAnchor(anchorId: anchorId, planId: plan.id)
            }
        ) {
            HStack(spacing: 10) {
                // 决策 3：仅在开启右上角「多选」后才展示左侧圆圈
                if isBatchSelectionMode {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        if isPlanPicked {
                            selectedPlanIds.remove(plan.id)
                        } else {
                            selectedPlanIds.insert(plan.id)
                        }
                    } label: {
                        Image(systemName: isPlanPicked ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(isPlanPicked ? BotanicalTheme.primary : BotanicalTheme.textHint)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isPlanPicked ? "取消选择\(plan.name)" : "选择\(plan.name)")
                }

                Text(plan.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(2)
                Spacer()
                Button("完成") {
                    SensoryFeedbackService.shared.lightTap()
                    let natural = isNaturalRecallChecked
                    Task {
                        if natural {
                            await appState.celebrateNaturalRecallForAnchor(
                                anchorId: anchorId,
                                planIds: [plan.id],
                                habitIds: [],
                                isPro: proStore.isPro
                            )
                        } else {
                            await appState.togglePlanStatus(id: plan.id, isPro: proStore.isPro)
                        }
                    }
                }
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .lightweightListCard(cornerRadius: 18, tint: BotanicalTheme.primary)
        }
    }

    @ViewBuilder
    private func anchorBoundHabitsSection(anchor: AnchorItem, boundHabits: [HabitItem]) -> some View {
        if boundHabits.isEmpty {
            HStack {
                RoundedRectangle(cornerRadius: 2)
                    .fill(BotanicalTheme.primary)
                    .frame(width: 4, height: 15)
                Text("关联习惯")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Button {
                    SensoryFeedbackService.shared.selection()
                    showHabitPicker = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .bold))
                        Text("关联习惯")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primarySoft.opacity(0.8))
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(BotanicalTheme.surface.opacity(0.75))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else {
            sectionHeader(title: "关联习惯") {
                showHabitPicker = true
            }
            LazyVStack(spacing: 8) {
                ForEach(boundHabits) { habit in
                    boundHabitRowCard(anchor: anchor, habit: habit)
                }
            }
        }
    }

    private func boundHabitRowCard(anchor: AnchorItem, habit: HabitItem) -> some View {
        let todayCount = habit.todayCheckCount()
        let dState = habit.dailyState()
        let dotColor = habitDotColor(for: dState)
        let habitSubtitle = habitSubtitleText(habit: habit, dState: dState, todayCount: todayCount)
        let isHabitPicked = selectedHabitIds.contains(habit.id)
        let foggText = appState.foggFormulaText(for: habit, anchor: anchor)

        return SwipeActionCardWrapper(
            enabled: true,
            actionTitle: "解绑",
            actionIcon: "link.badge.minus",
            actionTint: BotanicalTheme.danger,
            onTriggerAction: {
                appState.unbindHabitFromAnchor(anchorId: anchor.id, habitId: habit.id)
            }
        ) {
            HStack(spacing: 10) {
                // 决策 3：仅在开启「多选」后才展示左侧圆圈
                if isBatchSelectionMode {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        if isHabitPicked {
                            selectedHabitIds.remove(habit.id)
                        } else {
                            selectedHabitIds.insert(habit.id)
                        }
                    } label: {
                        Image(systemName: isHabitPicked ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(isHabitPicked ? BotanicalTheme.primary : dotColor)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isHabitPicked ? "取消选择\(habit.name)" : "选择\(habit.name)")
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(habit.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(foggText)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .lineLimit(2)
                    Text(habitSubtitle)
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer()
                boundHabitCheckButton(anchorId: anchor.id, habit: habit, todayCount: todayCount, dState: dState)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .lightweightListCard(cornerRadius: 18, tint: BotanicalTheme.primary)
        }
    }

    private func boundHabitCheckButton(
        anchorId: String,
        habit: HabitItem,
        todayCount: Int,
        dState: HabitDailyState
    ) -> some View {
        let isDoneStyle = todayCount > 0 || dState == .cycleSatisfied
        let isMutedStyle = dState == .restingToday || dState == .offSchedule
        let buttonTitle = habitCheckButtonTitle(todayCount: todayCount, dState: dState)
        let foreground: Color = isDoneStyle
            ? BotanicalTheme.primaryDark
            : (isMutedStyle ? BotanicalTheme.textSecondary : .white)
        let background: Color = isDoneStyle
            ? BotanicalTheme.primarySoft
            : (isMutedStyle ? BotanicalTheme.surfaceMuted : BotanicalTheme.primary)

        return Button {
            SensoryFeedbackService.shared.lightTap()
            let natural = isNaturalRecallChecked
            Task {
                if natural {
                    await appState.celebrateNaturalRecallForAnchor(
                        anchorId: anchorId,
                        planIds: [],
                        habitIds: [habit.id],
                        isPro: proStore.isPro
                    )
                } else {
                    await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
                }
            }
        } label: {
            HStack(spacing: 4) {
                if isDoneStyle {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10.5, weight: .heavy))
                } else if dState == .restingToday {
                    Image(systemName: "moon.zzz")
                        .font(.system(size: 10.5, weight: .semibold))
                }
                Text(buttonTitle)
                    .font(.system(size: 12.5, weight: .bold))
            }
            .foregroundColor(foreground)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(background)
            .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
    }

    private func habitDotColor(for dState: HabitDailyState) -> Color {
        switch dState {
        case .checkedToday: return BotanicalTheme.primary
        case .cycleSatisfied: return BotanicalTheme.primary.opacity(0.45)
        case .restingToday, .offSchedule, .dormant: return BotanicalTheme.textHint.opacity(0.45)
        case .availableToday: return BotanicalTheme.anchorAccent.opacity(0.55)
        }
    }

    private func habitSubtitleText(
        habit: HabitItem,
        dState: HabitDailyState,
        todayCount: Int
    ) -> String {
        switch dState {
        case .checkedToday: return "今日已打卡 \(todayCount) 次 · 累计 \(habit.totalDays) 次"
        case .restingToday: return "今日安心留白 · 累计 \(habit.totalDays) 次"
        case .cycleSatisfied: return "本周已达 \(habit.rhythmDisplayLabel) · 累计 \(habit.totalDays) 次"
        case .offSchedule: return "\(habit.rhythmDisplayLabel) · 今日非计划"
        case .dormant: return "林间休眠中"
        case .availableToday: return "今日可照看 · 累计 \(habit.totalDays) 次"
        }
    }

    private func habitCheckButtonTitle(todayCount: Int, dState: HabitDailyState) -> String {
        if todayCount > 0 {
            return "已打卡 (\(todayCount))"
        }
        switch dState {
        case .restingToday: return "留白中"
        case .cycleSatisfied: return "已达标"
        case .offSchedule: return "顺手打卡"
        case .checkedToday, .availableToday, .dormant: return "打卡"
        }
    }

    private func anchorGraduationBanner(anchor: AnchorItem) -> some View {
        let count = anchor.naturalRecallCount ?? 0
        let hasCue = anchor.trimmedLifeCueAction != nil
        let cleanDraft = graduationCueDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let canGraduateNow = hasCue || !cleanDraft.isEmpty

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Image(systemName: "bell.slash.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(BotanicalTheme.goldInk)
                VStack(alignment: .leading, spacing: 2) {
                    Text("已自然想起 \(count) 次 · 可关闹钟")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                    if !hasCue {
                        Text("先写个日常动作")
                            .font(.system(size: 11))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }
                Spacer(minLength: 4)
                Button("关闭闹钟") {
                    SensoryFeedbackService.shared.microStepComplete()
                    let updatedCue = hasCue ? nil : cleanDraft
                    if appState.graduateAnchorFromAlarm(anchorId: anchor.id, updatedLifeCueAction: updatedCue) {
                        let cueLabel = updatedCue ?? anchor.trimmedLifeCueAction ?? anchor.name
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            graduationFeedback = "已关闹钟，改为「\(cueLabel)」触发"
                        }
                    }
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.onPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(canGraduateNow ? BotanicalTheme.primary : BotanicalTheme.textHint.opacity(0.45))
                .clipShape(Capsule())
                .disabled(!canGraduateNow)
                .buttonStyle(.plain)
            }

            if !hasCue {
                TextField("写个日常动作后（如：刷完牙后）", text: $graduationCueDraft)
                    .font(.system(size: 12.5))
                    .padding(9)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(12)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.gold.opacity(0.6), lineWidth: 1))
    }

    private func pearlAnchorActionBar(anchor: AnchorItem, boundHabits: [HabitItem]) -> some View {
        let calmStep = boundHabits.first?.trimmedStarterStep ?? boundHabits.first?.name ?? "深呼吸一次"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.info)
                Text("情绪急救 · \(anchor.trimmedPearlEmotionTag ?? "转念")")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.info)
                Spacer()
            }
            HStack(spacing: 8) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.triggerPearlAnchorToBirdVenting(anchorId: anchor.id)
                } label: {
                    Text("去小圆雀说两句")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(BotanicalTheme.info)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    Task {
                        await appState.celebratePearlShift(anchorId: anchor.id, calmActionText: calmStep)
                    }
                } label: {
                    Text("刚已转化 · 盖章留念")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(BotanicalTheme.info)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(BotanicalTheme.info.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(BotanicalTheme.info.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.info.opacity(0.24), lineWidth: 0.9))
    }

    private func startRehearsalCountdown(anchorId: String) {
        rehearsalTask?.cancel()
        SensoryFeedbackService.shared.lightTap()
        isRehearsalRunning = true
        rehearsalRemainingSec = 15
        rehearsalTask = Task { @MainActor in
            for sec in stride(from: 14, through: 0, by: -1) {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                rehearsalRemainingSec = sec
            }
            isRehearsalRunning = false
            rehearsalCompletedOnce = true
            appState.recordAnchorRehearsal(anchorId: anchorId)
            SensoryFeedbackService.shared.microStepComplete()
        }
    }

    private func sectionHeader(title: String, onAdd: @escaping () -> Void) -> some View {
        HStack {
            RoundedRectangle(cornerRadius: 2)
                .fill(BotanicalTheme.primary)
                .frame(width: 4, height: 16)
            Text(title)
                .font(.system(size: 15.5, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            Spacer()
            Button(action: onAdd) {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                    Text("管理")
                        .font(.system(size: 12.5, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft.opacity(0.75))
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
        }
    }
}

/// 唯一权威的触发配方编辑器（合并原单行编辑 / 换个时机 / 编辑配方）
private struct AnchorRecipeEditorSheet: View {
    let anchor: AnchorItem

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var cueAction: String = ""
    @State private var physicalCue: String = ""
    @State private var roughWindow: AnchorRoughWindow? = nil

    private let actionChips = [
        "早上刷完牙放下牙杯后",
        "烧开水等水响时",
        "合上电脑盖子后",
        "晚上躺进被窝前"
    ]
    private let physicalChips = [
        "床边放耳机",
        "枕边放书",
        "水杯摆键盘旁",
        "牙线放镜子旁"
    ]

    private var hasTimedSchedule: Bool {
        anchor.effectiveTriggerTrack != .lifeCue && anchor.hourAndMinute != nil
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedCue: String {
        cueAction.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedPhysical: String {
        physicalCue.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && (hasTimedSchedule || !trimmedCue.isEmpty)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    nameSection
                    cueActionSection
                    physicalCueSection
                    roughWindowSection
                    if !canSave && !hasTimedSchedule && trimmedCue.isEmpty {
                        Text("请先填日常动作")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.signal)
                    }
                    submitButton
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .navigationTitle("编辑提醒方式")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") {
                        let edited = trimmedName != anchor.name
                            || trimmedCue != (anchor.trimmedLifeCueAction ?? "")
                            || trimmedPhysical != (anchor.trimmedPhysicalCue ?? "")
                        if edited {
                            appState.smartRecordEditAbandoned()
                        }
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear {
                name = anchor.name
                cueAction = anchor.trimmedLifeCueAction ?? ""
                physicalCue = anchor.trimmedPhysicalCue ?? ""
                roughWindow = anchor.roughWindow
            }
        }
        .liquidGlassSheet(detents: [.medium, .large], cornerRadius: 34)
    }

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("锚点名称")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            TextField("例如：晨起喝水 / 睡前看书", text: $name)
                .font(.system(size: 14.5, weight: .medium))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.8))
        }
    }

    private var cueActionSection: some View {
        let validation = AnchorCueValidation.validate(cueAction)
        return VStack(alignment: .leading, spacing: 8) {
            Text("日常动作后")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
            TextField("如：刷完牙放下牙杯后", text: $cueAction)
                .font(.system(size: 14))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.8))

            if let message = validation.hintMessage, !validation.isEmpty {
                let iconName = validation.isSpecificTrailingAction ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                let tintColor: Color = validation.isSpecificTrailingAction ? BotanicalTheme.primary : BotanicalTheme.signal
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: iconName)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(tintColor)
                        .padding(.top, 2)
                    Text(message)
                        .font(.system(size: 11))
                        .foregroundColor(tintColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
                .background(tintColor.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(actionChips, id: \.self) { ex in
                        Button(ex) {
                            SensoryFeedbackService.shared.selection()
                            cueAction = ex
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var physicalCueSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("眼前提醒物")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)
            TextField("如：床边放耳机 / 枕边放书", text: $physicalCue)
                .font(.system(size: 14))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.8))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(physicalChips, id: \.self) { ex in
                        Button(ex) {
                            SensoryFeedbackService.shared.selection()
                            physicalCue = ex
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var roughWindowSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("大致时段（选填）")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                if roughWindow == nil {
                    Text("不限时段")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(BotanicalTheme.textHint)
                }
            }

            HStack(spacing: 6) {
                ForEach(AnchorRoughWindow.allCases) { win in
                    let active = roughWindow == win
                    Button {
                        SensoryFeedbackService.shared.selection()
                        roughWindow = active ? nil : win
                    } label: {
                        Text(win.shortLabel)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var submitButton: some View {
        Button {
            guard canSave else { return }
            SensoryFeedbackService.shared.lightTap()
            let nextTrack = AnchorItem.resolveQuickCaptureTrack(
                hasTimedTrigger: hasTimedSchedule,
                lifeCueAction: trimmedCue
            )
            appState.updateAnchorCueDetails(
                anchorId: anchor.id,
                name: trimmedName,
                triggerTrack: nextTrack,
                lifeCueAction: trimmedCue,
                roughWindow: roughWindow,
                physicalCue: trimmedPhysical,
                triggerTime: hasTimedSchedule ? anchor.triggerTime : "",
                reminderEnabled: hasTimedSchedule ? anchor.reminderEnabled : false,
                alarmEnabled: hasTimedSchedule ? anchor.alarmEnabled : false
            )
            dismiss()
        } label: {
            Text("保存")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(BotanicalTheme.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(canSave ? BotanicalTheme.primaryGradient : LinearGradient(colors: [BotanicalTheme.surfaceMuted], startPoint: .leading, endPoint: .trailing))
                .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        .disabled(!canSave)
    }
}

/// 锚点关联弹窗顶部搜索栏（绝不自动弹出键盘，支持一键清空）
private struct AnchorBindSearchBar: View {
    let placeholder: String
    @Binding var query: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)

            TextField(placeholder, text: $query)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textPrimary)
                .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    SensoryFeedbackService.shared.selection()
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .liquidGlassCard(cornerRadius: 15, tint: BotanicalTheme.primaryLight, interactive: true, shadowRadius: 6)
    }
}

/// 现代 Liquid Glass 风格「关联微行动愿望」多选弹窗
private struct AnchorPlanBindSheet: View {
    let anchorId: String
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var searchQuery: String = ""
    @State private var newPlanDraft: String = ""

    private var anchor: AnchorItem? {
        appState.anchors.first(where: { $0.id == anchorId })
    }

    private var filteredPlans: [PlanItem] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return appState.ongoingPlans }
        return appState.ongoingPlans.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    inlineCreateAndBindPlanBar

                    if appState.ongoingPlans.isEmpty {
                        emptyPlansPlaceholder
                    } else {
                        plansListContent
                    }
                }
                .padding(18)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(BotanicalTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("关联微行动愿望")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }

    private var inlineCreateAndBindPlanBar: some View {
        let canCreate = !newPlanDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return HStack(spacing: 8) {
            TextField("+ 新建 1 条愿望并直接绑定…", text: $newPlanDraft)
                .font(.system(size: 13.5))
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(BotanicalTheme.surface.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.8)
                )
                .submitLabel(.done)
                .onSubmit { createAndBindPlan() }

            Button("+ 新建并绑定") {
                createAndBindPlan()
            }
            .font(.system(size: 12.5, weight: .bold))
            .foregroundColor(canCreate ? BotanicalTheme.onPrimary : BotanicalTheme.textHint)
            .padding(.horizontal, 12)
            .frame(height: 40)
            .background(canCreate ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
            .clipShape(Capsule())
            .buttonStyle(.plain)
            .disabled(!canCreate)
        }
    }

    private func createAndBindPlan() {
        let trimmed = newPlanDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        if let created = appState.addPlan(name: trimmed) {
            appState.bindPlanToAnchor(anchorId: anchorId, planId: created.id)
            newPlanDraft = ""
        }
    }

    private var emptyPlansPlaceholder: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 32, weight: .light))
                .foregroundColor(BotanicalTheme.textHint)
            Text("暂无进行中的微行动愿望")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
            Text("可在上方新建，或稍后去愿望页添加")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textHint)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .padding(.horizontal, 20)
        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 10)
    }

    @ViewBuilder
    private var plansListContent: some View {
        AnchorBindSearchBar(placeholder: "搜索愿望名称...", query: $searchQuery)
            .padding(.bottom, 2)

        let boundCount = appState.ongoingPlans.filter { anchor?.planIds.contains($0.id) == true }.count
        HStack {
            Text("点击即可绑定或取消")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
            Spacer()
            Text("已关联 \(boundCount) 项")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft.opacity(0.75))
                .clipShape(Capsule())
        }
        .padding(.bottom, 4)

        if filteredPlans.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 26, weight: .light))
                    .foregroundColor(BotanicalTheme.textHint)
                Text("没有找到匹配的愿望")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Button("清空搜索") {
                    SensoryFeedbackService.shared.selection()
                    searchQuery = ""
                }
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft.opacity(0.8))
                .clipShape(Capsule())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        } else {
            ForEach(filteredPlans) { plan in
                planBindRow(plan: plan)
            }
        }
    }

    private func planBindRow(plan: PlanItem) -> some View {
        let isBound = anchor?.planIds.contains(plan.id) == true
        let subs = appState.directSubPlans(of: plan.id)
        let doneSubs = subs.filter { $0.status == .completed }.count

        return Button {
            SensoryFeedbackService.shared.selection()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                if isBound {
                    appState.unbindPlanFromAnchor(anchorId: anchorId, planId: plan.id)
                } else {
                    appState.bindPlanToAnchor(anchorId: anchorId, planId: plan.id)
                }
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isBound ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        .frame(width: 38, height: 38)
                    Image(systemName: isBound ? "checkmark" : "list.bullet.clipboard")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(isBound ? .white : BotanicalTheme.textSecondary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(plan.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                    Text(subs.isEmpty ? "微行动愿望" : "含 \(subs.count) 个微步骤 · 已完成 \(doneSubs)/\(subs.count)")
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }

                Spacer()

                Text(isBound ? "已关联" : "关联")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(isBound ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(isBound ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
            }
            .padding(12)
            .liquidGlassCard(cornerRadius: 16, tint: isBound ? BotanicalTheme.primaryLight : BotanicalTheme.surface, interactive: false, shadowRadius: isBound ? 12 : 6)
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
    }
}

/// 现代 Liquid Glass 风格「关联微习惯」多选弹窗
private struct AnchorHabitBindSheet: View {
    let anchorId: String
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var searchQuery: String = ""
    @State private var newHabitDraft: String = ""

    private var anchor: AnchorItem? {
        appState.anchors.first(where: { $0.id == anchorId })
    }

    private var filteredHabits: [HabitItem] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return appState.activeHabits }
        return appState.activeHabits.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    inlineCreateAndBindHabitBar

                    if appState.activeHabits.isEmpty {
                        emptyHabitsPlaceholder
                    } else {
                        habitsListContent
                    }
                }
                .padding(18)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(BotanicalTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("关联微习惯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }

    private var inlineCreateAndBindHabitBar: some View {
        let canCreate = !newHabitDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return HStack(spacing: 8) {
            TextField("+ 新建 1 条微习惯并直接绑定…", text: $newHabitDraft)
                .font(.system(size: 13.5))
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(BotanicalTheme.surface.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.8)
                )
                .submitLabel(.done)
                .onSubmit { createAndBindHabit() }

            Button("+ 新建并绑定") {
                createAndBindHabit()
            }
            .font(.system(size: 12.5, weight: .bold))
            .foregroundColor(canCreate ? BotanicalTheme.onPrimary : BotanicalTheme.textHint)
            .padding(.horizontal, 12)
            .frame(height: 40)
            .background(canCreate ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
            .clipShape(Capsule())
            .buttonStyle(.plain)
            .disabled(!canCreate)
        }
    }

    private func createAndBindHabit() {
        let trimmed = newHabitDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        if let created = appState.addHabit(name: trimmed) {
            appState.bindHabitToAnchor(anchorId: anchorId, habitId: created.id)
            newHabitDraft = ""
        }
    }

    private var emptyHabitsPlaceholder: some View {
        VStack(spacing: 10) {
            Image(systemName: "leaf")
                .font(.system(size: 32, weight: .light))
                .foregroundColor(BotanicalTheme.textHint)
            Text("暂无进行中的微习惯")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
            Text("可在上方新建，或稍后去习惯页添加")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textHint)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
        .padding(.horizontal, 20)
        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 10)
    }

    @ViewBuilder
    private var habitsListContent: some View {
        AnchorBindSearchBar(placeholder: "搜索习惯名称...", query: $searchQuery)
            .padding(.bottom, 2)

        let boundCount = appState.activeHabits.filter { anchor?.habitIds.contains($0.id) == true }.count
        HStack {
            Text("点击即可绑定或取消")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
            Spacer()
            Text("已关联 \(boundCount) 项")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft.opacity(0.75))
                .clipShape(Capsule())
        }
        .padding(.bottom, 4)

        if filteredHabits.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 26, weight: .light))
                    .foregroundColor(BotanicalTheme.textHint)
                Text("没有找到匹配的微习惯")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Button("清空搜索") {
                    SensoryFeedbackService.shared.selection()
                    searchQuery = ""
                }
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft.opacity(0.8))
                .clipShape(Capsule())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        } else {
            ForEach(filteredHabits) { habit in
                habitBindRow(habit: habit)
            }
        }
    }

    private func habitBindRow(habit: HabitItem) -> some View {
        let isBound = anchor?.habitIds.contains(habit.id) == true

        return Button {
            SensoryFeedbackService.shared.selection()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                if isBound {
                    appState.unbindHabitFromAnchor(anchorId: anchorId, habitId: habit.id)
                } else {
                    appState.bindHabitToAnchor(anchorId: anchorId, habitId: habit.id)
                }
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isBound ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        .frame(width: 38, height: 38)
                    Image(systemName: isBound ? "checkmark" : "leaf.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(isBound ? .white : BotanicalTheme.primary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(habit.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                    Text("已累计打卡 \(habit.totalDays) 次")
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }

                Spacer()

                Text(isBound ? "已关联" : "关联")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(isBound ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(isBound ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
            }
            .padding(12)
            .liquidGlassCard(cornerRadius: 16, tint: isBound ? BotanicalTheme.primaryLight : BotanicalTheme.surface, interactive: false, shadowRadius: isBound ? 12 : 6)
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
    }
}
