import SwiftUI

/// 时间锚点详情内联视图（直接嵌入主页面内容区，共享主页面顶部唯一的「今日 +N」成长树胶囊与全局庆祝系统）
struct AnchorDetailSheet: View {
    let anchorId: String
    var onClose: () -> Void = {}

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var showPlanPicker: Bool = false
    @State private var showHabitPicker: Bool = false
    @State private var showEditSheet: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var showTimeEditor: Bool = false
    @State private var draftTime: Date = Date()

    // Build 13：局部多选合盖 + 15秒脑海预演 + 视线提示物内联编辑 + 无痛换锚
    @State private var selectedPlanIds: Set<String> = []
    @State private var selectedHabitIds: Set<String> = []
    @State private var showRehearsalCard: Bool = false
    @State private var rehearsalRemainingSec: Int = 15
    @State private var isRehearsalRunning: Bool = false
    @State private var rehearsalCompletedOnce: Bool = false
    @State private var rehearsalTask: Task<Void, Never>? = nil
    @State private var showLifeCueEditor: Bool = false
    @State private var lifeCueDraft: String = ""
    @State private var showPhysicalCueEditor: Bool = false
    @State private var physicalCueDraft: String = ""
    @State private var showPainlessTuneSheet: Bool = false
    @State private var rehearsalLoopStep: Int = 0
    @State private var showPAMTroubleshoot: Bool = false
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
            pendingTotal: pendingTotal,
            totalBoundCount: totalBoundCount,
            doneBoundCount: doneBoundCount,
            progressRatio: progressRatio
        )
        .alert("确认删除该时间锚点？", isPresented: $showDeleteConfirm) {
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
        .sheet(isPresented: $showEditSheet) {
            AddAnchorSheet(editingAnchor: anchor)
        }
        .sheet(isPresented: $showPainlessTuneSheet) {
            AnchorPainlessTuneSheet(anchor: anchor)
        }
        .sheet(isPresented: $showPAMTroubleshoot) {
            PAMTroubleshootSheet(target: .anchor(anchorId: anchor.id))
        }
        .onDisappear {
            rehearsalTask?.cancel()
            rehearsalTask = nil
        }
        .onChange(of: appState.lastCelebrationAtMs) { _ in
            selectedPlanIds.removeAll()
            selectedHabitIds.removeAll()
        }
    }

    private func anchorScrollContainer(
        anchor: AnchorItem,
        boundPlans: [PlanItem],
        boundHabits: [HabitItem],
        pendingTotal: Int,
        totalBoundCount: Int,
        doneBoundCount: Int,
        progressRatio: Double
    ) -> some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 18) {
                anchorHeroHeaderCard(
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

                mindTriggerEngineBar(anchor: anchor, boundPlans: boundPlans, boundHabits: boundHabits)

                if showRehearsalCard {
                    rehearsalPracticeCard(anchor: anchor, boundPlans: boundPlans, boundHabits: boundHabits)
                }

                anchorSelectionCompleteButton(
                    anchor: anchor,
                    boundPlans: boundPlans,
                    boundHabits: boundHabits,
                    pendingTotal: pendingTotal
                )

                anchorBoundPlansSection(anchor: anchor, boundPlans: boundPlans)
                anchorBoundHabitsSection(anchor: anchor, boundHabits: boundHabits)
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 36)
        }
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
                Text("已关闭闹钟，改由「\(anchor.trimmedLifeCueAction ?? anchor.name)」自然触发")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.primarySoft.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private func anchorHeroHeaderCard(
        anchor: AnchorItem,
        pendingTotal: Int,
        totalBoundCount: Int,
        doneBoundCount: Int,
        progressRatio: Double
    ) -> some View {
        VStack(spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                anchorHeroLeadingInfo(anchor: anchor)

                Spacer(minLength: 4)

                anchorHeroTrailingControls(
                    pendingTotal: pendingTotal,
                    totalBoundCount: totalBoundCount,
                    doneBoundCount: doneBoundCount,
                    progressRatio: progressRatio
                )
            }

            if showTimeEditor {
                anchorTimeEditorRow(anchor: anchor)
            }

            Divider()
                .overlay(BotanicalTheme.divider)

            // 日常触发动作行内编辑（即使未填也可原地添写）
            lifeCueInlineRow(anchor: anchor)

            // 现实视线提示物行（免手机提醒核心）
            physicalCueInlineRow(anchor: anchor)

            if anchor.effectiveTriggerTrack != .lifeCue {
                anchorAlarmToggleSection(anchor: anchor)
            }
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
        VStack(alignment: .leading, spacing: 8) {
            // 大号可点击时间或生活时段徽章 + 重复周期胶囊
            anchorTriggerTrackBadgeRow(anchor: anchor)

            Text(anchor.name)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineLimit(2)

            if let cue = anchor.trimmedLifeCueAction {
                Text("在「\(cue)」之后")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }

            if let naturalCount = anchor.naturalRecallCount, naturalCount > 0 {
                Text("想起 \(naturalCount) 次")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
            }
        }
    }

    private func anchorTriggerTrackBadgeRow(anchor: AnchorItem) -> some View {
        HStack(spacing: 8) {
            if anchor.effectiveTriggerTrack == .lifeCue {
                Button {
                    SensoryFeedbackService.shared.selection()
                    showEditSheet = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(anchor.displayTriggerBadge)
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.signalSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(BotanicalTheme.warmBorder, lineWidth: 0.9)
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))

                Text("免打扰")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(BotanicalTheme.surface.opacity(0.86))
                    .clipShape(Capsule())
            } else {
                Button {
                    SensoryFeedbackService.shared.selection()
                    if let hm = anchor.hourAndMinute,
                       let date = Calendar.current.date(bySettingHour: hm.hour, minute: hm.minute, second: 0, of: Date()) {
                        draftTime = date
                    }
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        showTimeEditor.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "clock.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(anchor.triggerTime)
                            .font(.system(size: 22, weight: .heavy, design: .rounded))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .rotationEffect(.degrees(showTimeEditor ? 180 : 0))
                            .opacity(0.65)
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.signalSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(BotanicalTheme.warmBorder, lineWidth: 0.9)
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))

                Text(anchor.scheduleLabel)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(BotanicalTheme.surface.opacity(0.86))
                    .clipShape(Capsule())
            }
        }
    }

    private func anchorHeroTrailingControls(
        pendingTotal: Int,
        totalBoundCount: Int,
        doneBoundCount: Int,
        progressRatio: Double
    ) -> some View {
        // 右侧今日节拍进度环 + 更多操作菜单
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
                            .foregroundColor(BotanicalTheme.warmInk)
                    }
                }
                .frame(width: 44, height: 44)
            }

            Menu {
                Button {
                    SensoryFeedbackService.shared.selection()
                    showEditSheet = true
                } label: {
                    Label("编辑锚点", systemImage: "pencil")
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
                    .frame(width: 30, height: 30)
                    .background(BotanicalTheme.surface.opacity(0.86))
                    .clipShape(Circle())
            }
        }
    }

    private func anchorTimeEditorRow(anchor: AnchorItem) -> some View {
        HStack(spacing: 12) {
            DatePicker("提醒时间", selection: $draftTime, displayedComponents: .hourAndMinute)
                .font(.system(size: 13.5, weight: .semibold))
                .tint(BotanicalTheme.primary)

            Button("保存") {
                SensoryFeedbackService.shared.lightTap()
                var updated = anchor
                updated.triggerTime = BotanicalTheme.timeHHmmFormatter.string(from: draftTime)
                appState.updateAnchor(updated)
                withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                    showTimeEditor = false
                }
            }
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(BotanicalTheme.onPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(BotanicalTheme.primaryGradient)
            .clipShape(Capsule())
        }
        .padding(11)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    @ViewBuilder
    private func anchorAlarmToggleSection(anchor: AnchorItem) -> some View {
        Divider()
            .overlay(BotanicalTheme.divider)

        // 融入 Hero 卡底部的附加闹钟强提醒轻量行
        Toggle(isOn: Binding(
            get: { anchor.alarmEnabled },
            set: { _ in
                appState.toggleAnchorAlarm(id: anchor.id)
            }
        )) {
            HStack(spacing: 9) {
                Image(systemName: anchor.alarmEnabled ? "alarm.fill" : "alarm")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.anchorAccent)
                    .frame(width: 28, height: 28)
                    .background(BotanicalTheme.signalSoft)
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: 1.5) {
                    Text("闹钟连响")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(anchor.alarmEnabled ? "到点轻响 3 次，可延后" : "到点时轻响 3 次")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
        }
        .tint(BotanicalTheme.anchorAccent)
    }

    @ViewBuilder
    private func anchorSelectionCompleteButton(
        anchor: AnchorItem,
        boundPlans: [PlanItem],
        boundHabits: [HabitItem],
        pendingTotal: Int
    ) -> some View {
        let validSelectedPlanIds = boundPlans.map(\.id).filter { selectedPlanIds.contains($0) }
        let validSelectedHabitIds = boundHabits.map(\.id).filter { selectedHabitIds.contains($0) }
        let totalSelectedCount = validSelectedPlanIds.count + validSelectedHabitIds.count

        if totalSelectedCount > 0 {
            Button {
                SensoryFeedbackService.shared.lightTap()
                let pIds = validSelectedPlanIds
                let hIds = validSelectedHabitIds
                Task {
                    await appState.completeSelectedForAnchor(
                        anchorId: anchor.id,
                        planIds: pIds,
                        habitIds: hIds,
                        isPro: proStore.isPro
                    )
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "seal.fill")
                        .font(.system(size: 15, weight: .bold))
                    Text("做好选中 \(totalSelectedCount) 项")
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
                Task {
                    await appState.completeAllForAnchor(anchorId: anchor.id, isPro: proStore.isPro)
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                    Text("全部做好了 (\(pendingTotal))")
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
        }
    }

    @ViewBuilder
    private func anchorBoundPlansSection(anchor: AnchorItem, boundPlans: [PlanItem]) -> some View {
        sectionHeader(title: "关联愿望") {
            showPlanPicker = true
        }

        if boundPlans.isEmpty {
            Button {
                SensoryFeedbackService.shared.selection()
                showPlanPicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 13.5, weight: .semibold))
                    Text("关联一个愿望")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundColor(BotanicalTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(BotanicalTheme.surface.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(BotanicalTheme.border.opacity(0.85), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
        } else {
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
                }
                .buttonStyle(.plain)

                Text(plan.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(2)
                Spacer()
                Button("完成") {
                    SensoryFeedbackService.shared.lightTap()
                    Task {
                        await appState.togglePlanStatus(id: plan.id, isPro: proStore.isPro)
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
        sectionHeader(title: "关联习惯") {
            showHabitPicker = true
        }

        if boundHabits.isEmpty {
            Button {
                SensoryFeedbackService.shared.selection()
                showHabitPicker = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 13.5, weight: .semibold))
                    Text("关联一个习惯")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundColor(BotanicalTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(BotanicalTheme.surface.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(BotanicalTheme.border.opacity(0.85), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
        } else {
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
                }
                .buttonStyle(.plain)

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
                boundHabitCheckButton(habit: habit, todayCount: todayCount, dState: dState)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .lightweightListCard(cornerRadius: 18, tint: BotanicalTheme.primary)
        }
    }

    private func boundHabitCheckButton(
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
            Task {
                await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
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

    private func lifeCueInlineRow(anchor: AnchorItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Image(systemName: "figure.walk")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(width: 28, height: 28)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: 1.5) {
                    Text("日常触发动作")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(anchor.trimmedLifeCueAction ?? "接在哪个日常动作后顺手想起（选填）")
                        .font(.system(size: 11.5))
                        .foregroundColor(anchor.trimmedLifeCueAction == nil ? BotanicalTheme.textSecondary : BotanicalTheme.primaryDark)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                Button(showLifeCueEditor ? "收起" : (anchor.trimmedLifeCueAction == nil ? "添写" : "修改")) {
                    SensoryFeedbackService.shared.selection()
                    lifeCueDraft = anchor.trimmedLifeCueAction ?? ""
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        showLifeCueEditor.toggle()
                    }
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
                .buttonStyle(.plain)
            }

            if showLifeCueEditor {
                let hasTime = !anchor.triggerTime.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                let trimmedDraft = lifeCueDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                let canSaveCue = hasTime || !trimmedDraft.isEmpty
                HStack(spacing: 8) {
                    TextField("例如：刷完牙放回牙刷后 / 坐上工位后", text: $lifeCueDraft)
                        .font(.system(size: 13))
                        .padding(10)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    Button("保存") {
                        guard canSaveCue else { return }
                        SensoryFeedbackService.shared.lightTap()
                        let nextTrack = AnchorItem.resolveQuickCaptureTrack(
                            hasTimedTrigger: hasTime,
                            lifeCueAction: trimmedDraft
                        )
                        appState.updateAnchorCueDetails(
                            anchorId: anchor.id,
                            triggerTrack: nextTrack,
                            lifeCueAction: trimmedDraft,
                            roughWindow: anchor.roughWindow,
                            physicalCue: anchor.physicalCue
                        )
                        withAnimation(.easeOut(duration: 0.2)) {
                            showLifeCueEditor = false
                        }
                    }
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(canSaveCue ? BotanicalTheme.onPrimary : BotanicalTheme.textHint)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(canSaveCue ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                    .disabled(!canSaveCue)
                }
            }
        }
    }

    private func physicalCueInlineRow(anchor: AnchorItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Image(systemName: "eye.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.gold)
                    .frame(width: 28, height: 28)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: 1.5) {
                    Text("提醒物品")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(anchor.trimmedPhysicalCue ?? "放在顺眼处提醒自己（选填）")
                        .font(.system(size: 11.5))
                        .foregroundColor(anchor.trimmedPhysicalCue == nil ? BotanicalTheme.textSecondary : BotanicalTheme.warmInk)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                Button(showPhysicalCueEditor ? "收起" : (anchor.trimmedPhysicalCue == nil ? "添写" : "修改")) {
                    SensoryFeedbackService.shared.selection()
                    physicalCueDraft = anchor.trimmedPhysicalCue ?? ""
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        showPhysicalCueEditor.toggle()
                    }
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(BotanicalTheme.warmBg)
                .clipShape(Capsule())
                .buttonStyle(.plain)
            }

            if showPhysicalCueEditor {
                HStack(spacing: 8) {
                    TextField("例如：水壶旁放维生素盒 / 枕头边放牙线", text: $physicalCueDraft)
                        .font(.system(size: 13))
                        .padding(10)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    Button("保存") {
                        SensoryFeedbackService.shared.lightTap()
                        let trimmed = physicalCueDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        appState.updateAnchorCueDetails(
                            anchorId: anchor.id,
                            triggerTrack: anchor.triggerTrack,
                            lifeCueAction: anchor.lifeCueAction,
                            roughWindow: anchor.roughWindow,
                            physicalCue: trimmed
                        )
                        withAnimation(.easeOut(duration: 0.2)) {
                            showPhysicalCueEditor = false
                        }
                    }
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(BotanicalTheme.primary)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func mindTriggerEngineBar(
        anchor: AnchorItem,
        boundPlans: [PlanItem],
        boundHabits: [HabitItem]
    ) -> some View {
        let pickedP = boundPlans.map(\.id).filter { selectedPlanIds.contains($0) }
        let pickedH = boundHabits.map(\.id).filter { selectedHabitIds.contains($0) }

        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    Task {
                        await appState.celebrateNaturalRecallForAnchor(
                            anchorId: anchor.id,
                            planIds: pickedP,
                            habitIds: pickedH,
                            isPro: proStore.isPro
                        )
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(pickedP.isEmpty && pickedH.isEmpty ? "我自然想起来了！" : "自然想起并勾完选中项")
                            .font(.system(size: 13, weight: .bold))
                            .lineLimit(1)
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(BotanicalTheme.warmBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(BotanicalTheme.gold.opacity(0.45), lineWidth: 0.9)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        showRehearsalCard.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "brain.head.profile")
                            .font(.system(size: 12, weight: .bold))
                        Text("练一遍")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 12)
                    .frame(height: 42)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            }

            HStack(spacing: 10) {
                Text("容易忘？")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button("找原因") {
                    SensoryFeedbackService.shared.selection()
                    showPAMTroubleshoot = true
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .buttonStyle(.plain)

                Button("换个时机") {
                    SensoryFeedbackService.shared.selection()
                    showPainlessTuneSheet = true
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.anchorAccent)
                .buttonStyle(.plain)
            }
        }
    }

    private func rehearsalPracticeCard(
        anchor: AnchorItem,
        boundPlans: [PlanItem],
        boundHabits: [HabitItem]
    ) -> some View {
        let cueText = anchor.trimmedLifeCueAction ?? anchor.name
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

            Text("闭眼想一遍：做完「\(cueText)」\(anchor.trimmedPhysicalCue.map { "看到「\($0)」" } ?? "")后，顺手去做「\(stepText)」。")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(4)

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
                            ? "闭眼预演中 \(rehearsalRemainingSec)s（点此停止）"
                            : (rehearsalCompletedOnce ? "再来 15 秒预演" : "开始 15 秒脑海预演")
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
            }

            Divider().opacity(0.45)

            rehearsalThreeRoundSection(
                anchor: anchor,
                cueText: cueText,
                stepText: stepText,
                celebrationText: boundHabits.first?.trimmedCelebrationCue ?? appState.pickCelebrationRitual(seed: anchor.habitIds.count)
            )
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
                Text("3 轮顺手连练")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer()
                if let loops = anchor.rehearsalLoopCount, loops > 0 {
                    Text("已练 \(loops) 轮")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }
            }

            Text("A「\(cueText)」→ B「\(stepText)」→ C「\(celebrationText)」")
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(2)

            HStack(spacing: 8) {
                ForEach(1...3, id: \.self) { round in
                    let done = rehearsalLoopStep >= round
                    let fg: Color = done ? BotanicalTheme.onPrimary : BotanicalTheme.warmInk
                    let bg: Color = done ? BotanicalTheme.primary : BotanicalTheme.warmBg
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                            rehearsalLoopStep = max(rehearsalLoopStep, round)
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
                }

                if rehearsalLoopStep >= 3 {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        Task {
                            await appState.celebrateAnchorRehearsalLoop(anchorId: anchor.id)
                        }
                    } label: {
                        Text("盖枚印章")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.gold)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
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
                    .foregroundColor(BotanicalTheme.gold)
                VStack(alignment: .leading, spacing: 2) {
                    Text("已自然想起 \(count) 次 · 可以关闭闹钟了")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                    Text(hasCue
                         ? "已形成习惯，可改为只靠日常动作提醒"
                         : "先写一句做完什么动作后想起")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer(minLength: 4)
                Button("关闭闹钟") {
                    SensoryFeedbackService.shared.microStepComplete()
                    let updatedCue = hasCue ? nil : cleanDraft
                    if appState.graduateAnchorFromAlarm(anchorId: anchor.id, updatedLifeCueAction: updatedCue) {
                        let cueLabel = updatedCue ?? anchor.trimmedLifeCueAction ?? anchor.name
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            graduationFeedback = "恭喜！已为你静默关闭铃声，改由「\(cueLabel)」自然接管"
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
                TextField("写一句顺手收尾动作接班（如：刷完牙放好杯子后）", text: $graduationCueDraft)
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
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            Spacer()
            Button(action: onAdd) {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                    Text("关联管理")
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
                        .foregroundColor(BotanicalTheme.textSecondary.opacity(0.65))
                }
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
            appState.updatePlanAbilityTiny(id: created.id, isTiny: true)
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
            Text("先去“愿望”页新建一个微行动愿望，再回来绑定时间锚点吧")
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
            Text("轻点卡片即可即时绑定或取消")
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
            Text("先去“习惯”页创建一个微习惯，再回来绑定时间锚点吧")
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
            Text("轻点卡片即可即时绑定或取消")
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

/// 忘了？无痛换锚 · 零内疚福格提示调优弹窗
private struct AnchorPainlessTuneSheet: View {
    let anchor: AnchorItem

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var cueAction: String = ""
    @State private var roughWindow: AnchorRoughWindow = .morning
    @State private var physicalCue: String = ""
    @State private var track: AnchorTriggerTrack = .dualTrack

    private let quickSwaps = ["早上刷完牙放下杯子后", "烧开水等水响时", "中午站起身倒水后", "晚上躺进被窝前"]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    cueActionSection
                    roughWindowSection
                    physicalCueSection
                    submitButton
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("换个时机")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("先不变") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear {
                track = anchor.effectiveTriggerTrack
                cueAction = anchor.trimmedLifeCueAction ?? ""
                roughWindow = anchor.inferredRoughWindow ?? AnchorRoughWindow.current()
                physicalCue = anchor.trimmedPhysicalCue ?? ""
            }
        }
        .liquidGlassSheet(detents: [.medium, .large], cornerRadius: 34)
    }

    private var cueActionSection: some View {
        let validation = AnchorCueValidation.validate(cueAction)
        return VStack(alignment: .leading, spacing: 8) {
            Text("换个更顺手的日常动作")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            TextField("例如：早上刷完牙放下杯子后", text: $cueAction)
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
                    ForEach(quickSwaps, id: \.self) { ex in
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

    private var roughWindowSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("调整时段")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            HStack(spacing: 6) {
                ForEach(AnchorRoughWindow.allCases) { win in
                    let active = roughWindow == win
                    Button {
                        SensoryFeedbackService.shared.selection()
                        roughWindow = win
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

    private var physicalCueSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("提醒物品（选填）")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            TextField("例如：水壶旁放维生素", text: $physicalCue)
                .font(.system(size: 14))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.8))
        }
    }

    private var submitButton: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            let nextTrack: AnchorTriggerTrack = (track == .timedClock) ? .dualTrack : track
            appState.updateAnchorCueDetails(
                anchorId: anchor.id,
                triggerTrack: nextTrack,
                lifeCueAction: cueAction,
                roughWindow: roughWindow,
                physicalCue: physicalCue
            )
            dismiss()
        } label: {
            Text("保存修改")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(BotanicalTheme.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
    }
}
