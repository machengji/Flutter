import SwiftUI

/// 三合一精装快录面板（愿望 / 习惯 / 锚点一键互切、聚焦即录入、支持连续添录）
struct QuickCaptureSheet: View {
    enum CaptureKind: String, CaseIterable, Identifiable {
        case plan = "愿望"
        case habit = "习惯"
        case anchor = "锚点"

        var id: String { rawValue }

        var iconName: String {
            switch self {
            case .plan: return "leaf.fill"
            case .habit: return "circle.dashed.inset.filled"
            case .anchor: return "clock.badge.checkmark"
            }
        }
    }

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let initialKind: CaptureKind
    var onSaved: ((CaptureKind, _ shouldSwitchTab: Bool, _ toastMessage: String?) -> Void)? = nil

    @State private var selectedKind: CaptureKind
    @State private var title: String = ""
    @State private var sessionSavedCount: Int = 0
    @State private var lastSavedMessage: String? = nil

    private enum PlanCaptureDestination {
        case savePool
        case todayDesk
        case tomorrowDesk
    }

    // 愿望模式字段
    @State private var isMainContradiction: Bool = false
    @State private var isEasyToHandle: Bool = false
    @State private var planDestination: PlanCaptureDestination = .savePool
    @State private var skipStaleHint: Bool = false
    @State private var dueDateMs: Int64? = nil
    @State private var priorityLevel: Int = 0
    @State private var categoryTag: String = ""
    @State private var dewdropSize: PlanDewdropSize? = nil
    @State private var originSpark: String = ""
    @State private var planNotes: String = ""
    @State private var showPlanSubSteps: Bool = false
    @State private var showMorePlanOptions: Bool = false
    @State private var subStepDraft: String = ""
    @State private var stagedSubSteps: [String] = []
    @State private var gatePlanForDesk: PlanItem? = nil
    @State private var gateTargetDay: DeskTargetDay = .today
    @State private var dismissAfterGate: Bool = false

    // 习惯模式字段
    @State private var starterStep: String = ""
    @State private var habitCelebrationCue: String = ""
    @State private var selectedHabitRecipe: TinyHabitRecipe? = nil
    @State private var isCoreHabit: Bool = false
    @State private var habitRhythmKind: HabitRhythmKind = .freeform
    @State private var habitWeeklyTarget: Int = 3
    @State private var habitSpecificWeekdays: Set<Int> = [2, 4, 6]

    // 锚点模式字段（决策 4：默认关闭辅助时间提醒，主打「特定动作 + 关键物景 + 可选大致时段」）
    @State private var useTimedTrigger: Bool = false
    @State private var triggerDate: Date = Self.defaultNextHalfHourDate()
    @State private var anchorRoughWindow: AnchorRoughWindow? = nil
    @State private var anchorLifeCueAction: String = ""
    @State private var anchorPhysicalCue: String = ""
    @State private var repeatCycle: AnchorRepeatCycle = .daily
    @State private var weeklyWeekday: Int = Calendar.current.component(.weekday, from: Date())
    @State private var monthlyDay: Int = Calendar.current.component(.day, from: Date())
    @State private var reminderEnabled: Bool = true
    @State private var alarmEnabled: Bool = false
    @State private var showAnchorLinks: Bool = true
    @State private var anchorLinkSearchQuery: String = ""
    @State private var inlineBindDraft: String = ""
    @State private var inlineBindIsHabit: Bool = true
    @State private var selectedPlanIds: Set<String> = []
    @State private var selectedHabitIds: Set<String> = []

    private static let weekdayOptions: [(weekday: Int, short: String)] = [
        (2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")
    ]

    @FocusState private var focusedField: FocusTarget?

    private enum FocusTarget: Hashable {
        case title
        case spark
        case notes
        case subStep
        case starterStep
    }

    private static let habitInspirations: [(title: String, starter: String)] = [
        ("喝半杯温水", "先拧开水杯喝两小口"),
        ("桌边舒展肩颈", "抬起双肩放松呼气 2 次"),
        ("睡前翻纸质书", "先把书放到枕边翻开一页")
    ]

    init(
        initialKind: CaptureKind = .plan,
        onSaved: ((CaptureKind, _ shouldSwitchTab: Bool, _ toastMessage: String?) -> Void)? = nil
    ) {
        self.initialKind = initialKind
        self.onSaved = onSaved
        _selectedKind = State(initialValue: initialKind)
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedAnchorLifeCue: String {
        anchorLifeCueAction.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSubmit: Bool {
        guard !trimmedTitle.isEmpty else { return false }
        if selectedKind == .anchor {
            return useTimedTrigger || !trimmedAnchorLifeCue.isEmpty
        }
        return true
    }

    private var titlePlaceholder: String {
        switch selectedKind {
        case .plan: return "想做什么？"
        case .habit: return "想养成什么习惯？"
        case .anchor: return "给这个提醒起个好记的名字（如：晨起喝水 / 睡前护脊）"
        }
    }

    private var primaryButtonTitle: String {
        switch selectedKind {
        case .plan:
            switch planDestination {
            case .savePool: return "先存着"
            case .todayDesk: return "放到今天做"
            case .tomorrowDesk: return "放到明天做"
            }
        case .habit: return "添加习惯"
        case .anchor: return "添加锚点"
        }
    }

    private static func defaultNextHalfHourDate(now: Date = Date()) -> Date {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let currentHour = comps.hour ?? 9
        let currentMinute = comps.minute ?? 0
        var targetMinutes = ((currentMinute / 30) + 1) * 30
        var targetHour = currentHour
        if targetMinutes >= 60 {
            targetHour = (currentHour + 1) % 24
            targetMinutes = 0
        }
        var nextComps = comps
        nextComps.hour = targetHour
        nextComps.minute = targetMinutes
        nextComps.second = 0
        return cal.date(from: nextComps) ?? now.addingTimeInterval(1800)
    }

    private static func formatHHmm(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", comps.hour ?? 8, comps.minute ?? 0)
    }

    private static func dateForPreset(hour: Int, minute: Int) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return cal.date(from: comps) ?? Date()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    kindSwitcherRow

                    titleInputCard

                    if let lastSavedMessage {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(BotanicalTheme.primary)
                            Text(lastSavedMessage)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primary)
                            Spacer()
                            if sessionSavedCount > 0 {
                                Text("本轮已记 \(sessionSavedCount) 条")
                                    .font(.system(size: 11, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(BotanicalTheme.primary.opacity(0.10))
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    switch selectedKind {
                    case .plan:
                        planOptionsSection
                    case .habit:
                        habitOptionsSection
                    case .anchor:
                        anchorOptionsSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 14)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                actionFooterSection
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 10)
                    .background(
                        Group {
                            if reduceTransparency {
                                BotanicalTheme.surface
                            } else {
                                ZStack {
                                    Rectangle().fill(.ultraThinMaterial)
                                    BotanicalTheme.surface.opacity(0.84)
                                }
                            }
                        }
                        .ignoresSafeArea(edges: .bottom)
                    )
                    .overlay(alignment: .top) {
                        Divider().overlay(BotanicalTheme.divider)
                    }
            }
            .navigationTitle("记一条")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .liquidSheetCanvasBackground()
            .accessibilityIdentifier("ui_snapshot_ready_quick_capture")
            .sheet(item: $gatePlanForDesk) { gatePlan in
                TodayDeskStarterGateSheet(
                    plan: gatePlan,
                    targetDeskLabel: gateTargetDay == .tomorrow ? "明日三件事" : "今日小木盘",
                    targetDay: gateTargetDay,
                    onSubmitStarterStep: { step in
                        if gateTargetDay == .tomorrow {
                            let res = appState.prepareAndPlacePlanOnTomorrowDesk(parentId: gatePlan.id, starterStepName: step)
                            finishQuickCaptureTomorrowGate(plan: gatePlan, result: res)
                        } else {
                            let res = appState.prepareAndPlacePlanOnTodayDesk(parentId: gatePlan.id, starterStepName: step)
                            finishQuickCaptureGate(plan: gatePlan, placement: res)
                        }
                    },
                    onMarkTinyDirect: {
                        if gateTargetDay == .tomorrow {
                            let res = appState.markTinyAndPlacePlanOnTomorrowDesk(id: gatePlan.id)
                            finishQuickCaptureTomorrowGate(plan: gatePlan, result: res)
                        } else {
                            let res = appState.markTinyAndPlacePlanOnTodayDesk(id: gatePlan.id)
                            finishQuickCaptureGate(plan: gatePlan, placement: res)
                        }
                    },
                    onCancel: {
                        if dismissAfterGate {
                            onSaved?(.plan, false, "「\(gatePlan.name)」已先安心存入愿望池")
                            dismiss()
                        } else {
                            completeContinueAfterGate(message: "「\(gatePlan.name)」已先安心存入愿望池")
                        }
                    }
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
            .onAppear {
                if !UISnapshotLaunchConfig.isEnabled {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                        focusedField = .title
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .modifier(QuickCaptureSheetCornerRadiusModifier(radius: BotanicalRadius.sheet))
    }

    // MARK: - 顶部三胶囊切换

    private var kindSwitcherRow: some View {
        HStack(spacing: 8) {
            ForEach(CaptureKind.allCases) { kind in
                let isSelected = selectedKind == kind
                Button {
                    SensoryFeedbackService.shared.glassSwitchSnap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        selectedKind = kind
                    }
                    if !UISnapshotLaunchConfig.isEnabled {
                        focusedField = .title
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: kind.iconName)
                            .font(.system(size: 12, weight: .semibold))
                        Text(kind.rawValue)
                            .font(.system(size: 13.5, weight: isSelected ? .bold : .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .foregroundColor(isSelected ? BotanicalTheme.textPrimary : BotanicalTheme.textSecondary)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(BotanicalTheme.surfaceElevated)
                                .overlay(
                                    Capsule()
                                        .stroke(BotanicalTheme.primary.opacity(0.45), lineWidth: 1.0)
                                )
                                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.08), radius: 5, y: 2)
                        } else {
                            Capsule()
                                .fill(Color.clear)
                        }
                    }
                }
                .buttonStyle(CardPressButtonStyle())
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(BotanicalTheme.surfaceMuted)
                .overlay(
                    Capsule()
                        .stroke(BotanicalTheme.border, lineWidth: 0.7)
                )
        )
    }

    // MARK: - 主标题输入卡

    private var titleInputCard: some View {
        HStack(spacing: 10) {
            TextField(titlePlaceholder, text: $title)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($focusedField, equals: .title)
                .submitLabel(.done)
                .onSubmit {
                    if canSubmit {
                        saveAndDismiss()
                    }
                }

            if !title.isEmpty {
                Button {
                    title = ""
                    focusedField = .title
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(BotanicalTheme.textSecondary.opacity(0.7))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空标题")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(BotanicalTheme.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(
                            focusedField == .title ? BotanicalTheme.primary.opacity(0.55) : BotanicalTheme.border,
                            lineWidth: focusedField == .title ? 1.2 : 0.8
                        )
                )
        )
    }

    // MARK: - 愿望配置区

    private var planOptionsSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            planCategoryTagsRow
            planDestinationAndDueRow
            planMoreOptionsSection
        }
    }

    private var planCategoryTagsRow: some View {
        HStack(spacing: 5) {
            ForEach(LifeSixElement.allCases) { elem in
                let selected = categoryTag == elem.rawValue
                let accent = Color(hex: elem.accentHex)
                Button {
                    SensoryFeedbackService.shared.selection()
                    categoryTag = selected ? "" : elem.rawValue
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: elem.iconName)
                            .font(.system(size: 10, weight: .semibold))
                        Text(elem.rawValue)
                            .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundColor(selected ? accent : BotanicalTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(selected ? accent.opacity(0.15) : BotanicalTheme.surfaceMuted)
                            .overlay(
                                Capsule()
                                    .stroke(selected ? accent.opacity(0.50) : BotanicalTheme.border, lineWidth: 0.75)
                            )
                    )
                }
                .buttonStyle(CardPressButtonStyle())
            }
        }
    }

    private var planDestinationAndDueRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                togglePill(title: "今天做", icon: "tray", isOn: planDestination == .todayDesk, tint: BotanicalTheme.accentWarm) {
                    planDestination = .todayDesk
                    skipStaleHint = false
                }
                togglePill(title: "明天做", icon: "sunrise", isOn: planDestination == .tomorrowDesk, tint: BotanicalTheme.primaryDark) {
                    planDestination = .tomorrowDesk
                    skipStaleHint = false
                }
                togglePill(title: "先存着", icon: "leaf.circle", isOn: planDestination == .savePool, tint: BotanicalTheme.primary) {
                    planDestination = .savePool
                }
                Divider().frame(height: 16).opacity(0.45)
                dueOptionPill("今天", daysOffset: 0)
                dueOptionPill("明天", daysOffset: 1)
                dueOptionPill("本周", daysOffset: 3)
            }
        }
    }

    private var planMoreOptionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    showMorePlanOptions.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: showMorePlanOptions ? "chevron.down" : "slider.horizontal.3")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(showMorePlanOptions ? "收起更多设置" : "更多设置（重点 / 好做 / 拆小步）")
                        .font(.system(size: 12.5, weight: .semibold))
                    Spacer()
                }
                .foregroundColor(BotanicalTheme.textSecondary)
            }
            .buttonStyle(CardPressButtonStyle())

            if showMorePlanOptions {
                planAdvancedOptionsBody
            }
        }
    }

    private var planAdvancedOptionsBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    togglePill(title: "重点", icon: "flag.fill", isOn: isMainContradiction, tint: BotanicalTheme.accentWarm) {
                        isMainContradiction.toggle()
                    }
                    togglePill(title: "好做", icon: "bolt.fill", isOn: isEasyToHandle, tint: BotanicalTheme.primary) {
                        isEasyToHandle.toggle()
                    }
                    togglePill(title: "不催办", icon: "hourglass", isOn: skipStaleHint, tint: BotanicalTheme.primary) {
                        skipStaleHint.toggle()
                        if skipStaleHint { planDestination = .savePool }
                    }
                }
            }

            planExtraFieldsBlock
            planSubStepsToggleBlock
        }
    }

    private var planExtraFieldsBlock: some View {
        VStack(spacing: 8) {
            TextField("为什么想做？（选填）", text: $originSpark)
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($focusedField, equals: .spark)
                .submitLabel(.done)
                .onSubmit { focusedField = nil }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BotanicalTheme.warmBg.opacity(0.55))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.7))
                )

            TextField("备注（选填）", text: $planNotes)
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($focusedField, equals: .notes)
                .submitLabel(.done)
                .onSubmit { focusedField = nil }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BotanicalTheme.surfaceMuted.opacity(0.72))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.7))
                )
        }
    }

    private var planSubStepsToggleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    showPlanSubSteps.toggle()
                }
                if showPlanSubSteps && !UISnapshotLaunchConfig.isEnabled {
                    focusedField = .subStep
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: showPlanSubSteps ? "chevron.down" : "plus.circle")
                        .font(.system(size: 12, weight: .semibold))
                    Text(stagedSubSteps.isEmpty ? "拆几步小动作（选填）" : "已拆 \(stagedSubSteps.count) 步")
                        .font(.system(size: 12.5, weight: .semibold))
                    Spacer()
                }
                .foregroundColor(BotanicalTheme.textSecondary)
            }
            .buttonStyle(CardPressButtonStyle())

            if showPlanSubSteps {
                planSubStepsEditorCard
            }
        }
    }

    private var planSubStepsEditorCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                TextField("写一步小动作，回车添加", text: $subStepDraft)
                    .font(.system(size: 13.5))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .focused($focusedField, equals: .subStep)
                    .submitLabel(.next)
                    .onSubmit { commitStagedSubStep() }

                Button("添加") { commitStagedSubStep() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
                    .disabled(subStepDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(BotanicalTheme.surfaceMuted)
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.7))
            )

            ForEach(Array(stagedSubSteps.enumerated()), id: \.offset) { idx, step in
                HStack(spacing: 8) {
                    Text("\(idx + 1).")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)
                    Text(step)
                        .font(.system(size: 13))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    Button { stagedSubSteps.remove(at: idx) } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("删除子步骤")
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(BotanicalTheme.surface.opacity(0.65)))
    }

    // MARK: - 习惯配置区

    private var habitOptionsSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "figure.walk")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
                TextField("30 秒小开头（选填，如：先喝一口水）", text: $starterStep)
                    .font(.system(size: 13.5))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .focused($focusedField, equals: .starterStep)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(BotanicalTheme.surfaceMuted)
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(BotanicalTheme.border, lineWidth: 0.7)
                    )
            )

            HStack(spacing: 8) {
                togglePill(
                    title: "重点习惯",
                    icon: "heart.circle.fill",
                    isOn: isCoreHabit,
                    tint: BotanicalTheme.accentWarm
                ) {
                    isCoreHabit.toggle()
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("频率")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                    Spacer()
                    Text(currentHabitRhythm.shortSummaryText)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(HabitRhythmKind.allCases) { kind in
                            let selected = habitRhythmKind == kind
                            Button {
                                SensoryFeedbackService.shared.selection()
                                habitRhythmKind = kind
                            } label: {
                                Text(kind.rawValue)
                                    .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                                    .foregroundColor(selected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5.5)
                                    .background(selected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(CardPressButtonStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.horizontal, -16)

                if habitRhythmKind == .weeklyTarget {
                    HStack(spacing: 7) {
                        ForEach([2, 3, 4, 5], id: \.self) { cnt in
                            let selected = habitWeeklyTarget == cnt
                            Button {
                                SensoryFeedbackService.shared.selection()
                                habitWeeklyTarget = cnt
                            } label: {
                                Text("每周 \(cnt) 天")
                                    .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                                    .foregroundColor(selected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(selected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(CardPressButtonStyle())
                        }
                        Spacer()
                    }
                } else if habitRhythmKind == .specificDays {
                    HStack(spacing: 6) {
                        ForEach(Self.weekdayOptions, id: \.weekday) { opt in
                            let active = habitSpecificWeekdays.contains(opt.weekday)
                            Button {
                                SensoryFeedbackService.shared.selection()
                                if active {
                                    if habitSpecificWeekdays.count > 1 {
                                        habitSpecificWeekdays.remove(opt.weekday)
                                    }
                                } else {
                                    habitSpecificWeekdays.insert(opt.weekday)
                                }
                            } label: {
                                Text(opt.short)
                                    .font(.system(size: 11.5, weight: active ? .bold : .medium))
                                    .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                                    .frame(width: 28, height: 28)
                                    .background(active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(CardPressButtonStyle())
                        }
                        Spacer()
                    }
                }

                Text(habitRhythmKind.subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textSecondary.opacity(0.88))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(BotanicalTheme.surfaceMuted.opacity(0.75))
            )

            VStack(alignment: .leading, spacing: 7) {
                Text("常用模板（点一下即填）")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(TinyHabitRecipeCatalog.allRecipes) { recipe in
                            let isRecipeSelected = selectedHabitRecipe?.id == recipe.id
                            let strokeColor: Color = isRecipeSelected
                                ? BotanicalTheme.primary
                                : (recipe.isMauiHabit ? BotanicalTheme.gold.opacity(0.6) : BotanicalTheme.border)
                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                if isRecipeSelected {
                                    selectedHabitRecipe = nil
                                } else {
                                    title = recipe.title
                                    starterStep = recipe.starterStep
                                    habitCelebrationCue = recipe.celebrationCue
                                    selectedHabitRecipe = recipe
                                }
                            } label: {
                                Text(recipe.title)
                                    .font(.system(size: 12, weight: (recipe.isMauiHabit || isRecipeSelected) ? .bold : .medium))
                                    .foregroundColor(isRecipeSelected ? BotanicalTheme.primaryDark : (recipe.isMauiHabit ? BotanicalTheme.warmInk : BotanicalTheme.textPrimary))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6.5)
                                    .background(
                                        Capsule()
                                            .fill(isRecipeSelected ? BotanicalTheme.primarySoft : (recipe.isMauiHabit ? BotanicalTheme.warmBg : BotanicalTheme.surfaceMuted))
                                            .overlay(
                                                Capsule()
                                                    .stroke(strokeColor, lineWidth: isRecipeSelected ? 1.2 : 0.7)
                                            )
                                    )
                            }
                            .buttonStyle(CardPressButtonStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 3)
                }
                .padding(.horizontal, -16)

                if let recipe = selectedHabitRecipe {
                    HStack(spacing: 6) {
                        Text("将自动绑定「\(recipe.anchorCue)」")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.warmInk)
                        Spacer()
                        Button("取消") {
                            SensoryFeedbackService.shared.selection()
                            selectedHabitRecipe = nil
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .buttonStyle(CardPressButtonStyle())
                    }
                    .padding(.horizontal, 4)
                }

                TextField("做完夸自己一句（选填，如：微笑点头）", text: $habitCelebrationCue)
                    .font(.system(size: 13))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(BotanicalTheme.surfaceMuted.opacity(0.75))
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
        }
    }

    // MARK: - 锚点配置区（主角：可选大致时段 + 特定动作 + 关键物景 + 顺手做什么；辅助时间提醒默认关闭）

    private var anchorOptionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            anchorRoughWindowAndCueSection
            anchorPhysicalCueBlock
            anchorBindSection
            anchorAuxiliaryTimeSection
        }
    }

    private var anchorRoughWindowAndCueSection: some View {
        let validation = AnchorCueValidation.validate(anchorLifeCueAction)
        let actionPresets = ["刷完牙放回牙杯后", "烧开水等水响时", "合上电脑盖子后", "晚上坐到床边时"]

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("① 大致时段（可选）")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Spacer()
                if anchorRoughWindow == nil {
                    Text("再次点击可取消")
                        .font(.system(size: 10.5))
                        .foregroundColor(BotanicalTheme.textHint)
                }
            }

            HStack(spacing: 6) {
                ForEach(AnchorRoughWindow.allCases) { win in
                    let active = anchorRoughWindow == win
                    Button {
                        SensoryFeedbackService.shared.selection()
                        anchorRoughWindow = active ? nil : win
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: win.iconName)
                                .font(.system(size: 10.5, weight: .bold))
                            Text(win.shortLabel)
                                .font(.system(size: 12, weight: active ? .bold : .medium))
                        }
                        .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        )
                    }
                    .buttonStyle(CardPressButtonStyle())
                }
            }

            Text("② 特定触发动作")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)

            TextField("接在哪件日常动作之后（如：刷完牙放回牙杯后）", text: $anchorLifeCueAction)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(BotanicalTheme.surface.opacity(0.9))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.8)
                )

            if let message = validation.hintMessage, !validation.isEmpty {
                let iconName = validation.isSpecificTrailingAction ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                let tintColor: Color = validation.isSpecificTrailingAction ? BotanicalTheme.primary : BotanicalTheme.signal
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: iconName)
                        .font(.system(size: 11, weight: .bold))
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
                    ForEach(actionPresets, id: \.self) { ex in
                        Button(ex) {
                            SensoryFeedbackService.shared.selection()
                            anchorLifeCueAction = ex
                        }
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primarySoft.opacity(0.8))
                        .clipShape(Capsule())
                        .buttonStyle(CardPressButtonStyle())
                    }
                }
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(BotanicalTheme.surface.opacity(0.65))
        )
    }

    private var anchorAuxiliaryTimeSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            anchorTriggerTimeBlock

            if useTimedTrigger {
                anchorCycleAndAlarmBlock
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(BotanicalTheme.surface.opacity(0.65))
        )
    }

    private var anchorTriggerTimeBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                togglePill(
                    title: "辅助时间提醒",
                    icon: "bell",
                    isOn: useTimedTrigger,
                    tint: BotanicalTheme.primary
                ) {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        useTimedTrigger.toggle()
                    }
                }

                if !useTimedTrigger {
                    Text("默认不靠手机响铃，需要再打开")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textHint)
                        .lineLimit(1)
                }

                Spacer()

                if useTimedTrigger {
                    DatePicker("", selection: $triggerDate, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }
            }

            if useTimedTrigger {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(
                            [("晨起 08:00", 8, 0), ("午后 13:00", 13, 0), ("睡前 22:00", 22, 0)],
                            id: \.0
                        ) { preset in
                            let selected = Self.formatHHmm(triggerDate) == String(format: "%02d:%02d", preset.1, preset.2)
                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                triggerDate = Self.dateForPreset(hour: preset.1, minute: preset.2)
                            } label: {
                                Text(preset.0)
                                    .font(.system(size: 11.5, weight: selected ? .bold : .semibold))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .foregroundColor(selected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule()
                                            .fill(selected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                                            .overlay(
                                                Capsule()
                                                    .stroke(selected ? BotanicalTheme.primary.opacity(0.45) : BotanicalTheme.border, lineWidth: 0.75)
                                            )
                                    )
                            }
                            .buttonStyle(CardPressButtonStyle())
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var anchorCycleAndAlarmBlock: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(AnchorRepeatCycle.allCases, id: \.rawValue) { cycle in
                    let selected = repeatCycle == cycle
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        repeatCycle = cycle
                    } label: {
                        Text(cycle.rawValue)
                            .font(.system(size: 12, weight: selected ? .bold : .medium))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundColor(selected ? BotanicalTheme.primary : BotanicalTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(selected ? BotanicalTheme.primary.opacity(0.14) : BotanicalTheme.surfaceMuted)
                                    .overlay(
                                        Capsule()
                                            .stroke(selected ? BotanicalTheme.primary.opacity(0.45) : BotanicalTheme.border, lineWidth: 0.7)
                                    )
                            )
                    }
                    .buttonStyle(CardPressButtonStyle())
                }
            }
        }

        if repeatCycle == .weekly {
            HStack(spacing: 6) {
                ForEach(Self.weekdayOptions, id: \.weekday) { opt in
                    let active = weeklyWeekday == opt.weekday
                    Button {
                        SensoryFeedbackService.shared.selection()
                        weeklyWeekday = opt.weekday
                    } label: {
                        Text(opt.short)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .background(active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(CardPressButtonStyle())
                }
            }
        } else if repeatCycle == .monthly {
            HStack {
                Text("每月触发日期")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Picker("每月几号", selection: $monthlyDay) {
                    ForEach(1...31, id: \.self) { day in
                        Text("\(day) 日").tag(day)
                    }
                }
                .pickerStyle(.menu)
                .tint(BotanicalTheme.primaryDark)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }

        HStack(spacing: 10) {
            togglePill(title: "通知", icon: "bell.fill", isOn: reminderEnabled, tint: BotanicalTheme.primary) {
                reminderEnabled.toggle()
                if !reminderEnabled { alarmEnabled = false }
            }
            togglePill(title: "闹钟连响", icon: "alarm.fill", isOn: alarmEnabled, tint: BotanicalTheme.accentWarm) {
                alarmEnabled.toggle()
                if alarmEnabled { reminderEnabled = true }
            }
            Spacer()
        }
    }

    private var anchorPhysicalCueBlock: some View {
        let physicalPresets = ["水杯放桌角", "枕边放书", "床边放耳机", "牙线放镜子旁"]
        return VStack(alignment: .leading, spacing: 7) {
            Text("③ 关键物景（顺眼处提醒物）")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
            TextField("例如：水杯放键盘旁 / 枕边放书", text: $anchorPhysicalCue)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(BotanicalTheme.surface.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.8)
                )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(physicalPresets, id: \.self) { ex in
                        Button(ex) {
                            SensoryFeedbackService.shared.selection()
                            anchorPhysicalCue = ex
                        }
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                        .buttonStyle(CardPressButtonStyle())
                    }
                }
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(BotanicalTheme.surface.opacity(0.65))
        )
    }

    private var anchorBindSection: some View {
        let count = selectedPlanIds.count + selectedHabitIds.count
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    showAnchorLinks.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Text("④ 触发时顺手做什么")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    if count > 0 {
                        Text("已选 \(count) 项")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    Spacer()
                    Image(systemName: showAnchorLinks ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .buttonStyle(CardPressButtonStyle())

            if showAnchorLinks {
                anchorBindPicker
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(BotanicalTheme.surface.opacity(0.65))
        )
    }

    private var anchorBindPicker: some View {
        let keyword = anchorLinkSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filteredPlans = appState.topLevelOngoingPlans.filter {
            keyword.isEmpty || $0.name.lowercased().contains(keyword)
        }
        let filteredHabits = appState.activeHabits.filter {
            keyword.isEmpty || $0.name.lowercased().contains(keyword)
        }
        return VStack(alignment: .leading, spacing: 9) {
            anchorInlineCreateBindRow

            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textHint)
                TextField("搜已有愿望或微习惯…", text: $anchorLinkSearchQuery)
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textPrimary)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(BotanicalTheme.surfaceMuted.opacity(0.85))
            .clipShape(Capsule())

            if !filteredPlans.isEmpty {
                Text("进行中愿望")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(filteredPlans) { plan in
                            let selected = selectedPlanIds.contains(plan.id)
                            togglePill(
                                title: plan.name,
                                icon: selected ? "checkmark" : "circle",
                                isOn: selected,
                                tint: BotanicalTheme.primary
                            ) {
                                if selected { selectedPlanIds.remove(plan.id) } else { selectedPlanIds.insert(plan.id) }
                            }
                        }
                    }
                }
            }

            if !filteredHabits.isEmpty {
                Text("日常微习惯")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(filteredHabits) { habit in
                            let selected = selectedHabitIds.contains(habit.id)
                            togglePill(
                                title: habit.name,
                                icon: selected ? "checkmark" : "circle.dashed",
                                isOn: selected,
                                tint: BotanicalTheme.primary
                            ) {
                                if selected { selectedHabitIds.remove(habit.id) } else { selectedHabitIds.insert(habit.id) }
                            }
                        }
                    }
                }
            }
        }
    }

    private var anchorInlineCreateBindRow: some View {
        let canCreateInline = !inlineBindDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Button {
                    inlineBindIsHabit = true
                } label: {
                    Text("微习惯")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(inlineBindIsHabit ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(inlineBindIsHabit ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(CardPressButtonStyle())

                Button {
                    inlineBindIsHabit = false
                } label: {
                    Text("愿望")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(!inlineBindIsHabit ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(!inlineBindIsHabit ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(CardPressButtonStyle())

                Spacer()
            }

            HStack(spacing: 6) {
                TextField(inlineBindIsHabit ? "原地新建 1 条微习惯并绑定…" : "原地新建 1 条愿望并绑定…", text: $inlineBindDraft)
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(BotanicalTheme.surfaceMuted.opacity(0.85))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .submitLabel(.done)
                    .onSubmit {
                        createAndSelectInlineAnchorAction()
                    }

                Button("新建并绑定") {
                    createAndSelectInlineAnchorAction()
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(canCreateInline ? BotanicalTheme.onPrimary : BotanicalTheme.textHint)
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(canCreateInline ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .buttonStyle(CardPressButtonStyle())
                .disabled(!canCreateInline)
            }
        }
    }

    private func createAndSelectInlineAnchorAction() {
        let raw = inlineBindDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        if inlineBindIsHabit {
            if let habit = appState.addHabit(name: raw) {
                selectedHabitIds.insert(habit.id)
                inlineBindDraft = ""
            }
        } else if let plan = appState.addPlan(name: raw) {
            selectedPlanIds.insert(plan.id)
            inlineBindDraft = ""
        }
    }

    // MARK: - 底部主操作区

    private var actionFooterSection: some View {
        VStack(spacing: 10) {
            if selectedKind == .anchor && !trimmedTitle.isEmpty && !canSubmit {
                Text("请先填写「特定触发动作」（或打开上方「辅助时间提醒」）")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.signal)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 10) {
                Button {
                    saveAndContinue()
                } label: {
                    Text("保存并再添一条")
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundColor(canSubmit ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary.opacity(0.82))
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            Capsule()
                                .fill(canSubmit ? BotanicalTheme.primarySoft.opacity(0.75) : BotanicalTheme.surface.opacity(0.86))
                                .overlay(
                                    Capsule()
                                        .stroke(canSubmit ? BotanicalTheme.primary.opacity(0.38) : BotanicalTheme.borderStrong, lineWidth: 0.95)
                                )
                        )
                }
                .buttonStyle(CardPressButtonStyle())
                .frame(maxWidth: .infinity)
                .disabled(!canSubmit)

                ArtisanEditorialPillButton(
                    title: primaryButtonTitle,
                    preset: .primaryCTA,
                    isDisabled: !canSubmit,
                    expandsToFullWidth: true
                ) {
                    saveAndDismiss()
                } leading: {
                    Image(systemName: selectedKind.iconName)
                        .font(.system(size: 13, weight: .semibold))
                }
                .disabled(!canSubmit)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 8)
    }

    private func togglePill(
        title: String,
        icon: String,
        isOn: Bool,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: isOn ? .bold : .medium))
                    .lineLimit(1)
            }
            .foregroundColor(isOn ? tint : BotanicalTheme.textSecondary)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(isOn ? tint.opacity(0.14) : BotanicalTheme.surfaceMuted)
                    .overlay(
                        Capsule()
                            .stroke(isOn ? tint.opacity(0.50) : BotanicalTheme.border, lineWidth: 0.75)
                    )
            )
        }
        .buttonStyle(CardPressButtonStyle())
    }

    // MARK: - 数据提交

    private func commitStagedSubStep() {
        let trimmed = subStepDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            focusedField = nil
            return
        }
        stagedSubSteps.append(trimmed)
        subStepDraft = ""
        focusedField = .subStep
        DispatchQueue.main.async {
            focusedField = .subStep
        }
    }

    private enum PersistDraftOutcome {
        case failed
        case finished
        case awaitingDeskGate
    }

    @discardableResult
    private func persistCurrentDraft(dismissOnCompletion: Bool) -> PersistDraftOutcome {
        let name = trimmedTitle
        guard !name.isEmpty else { return .failed }

        switch selectedKind {
        case .plan:
            let assignToday = (planDestination == .todayDesk)
            let assignTomorrow = (planDestination == .tomorrowDesk)
            if let created = appState.addPlan(
                name: name,
                dueDateMs: dueDateMs,
                isMainContradiction: isMainContradiction,
                skipStaleHint: planDestination == .savePool ? skipStaleHint : false,
                isEasyToHandle: isEasyToHandle,
                notes: planNotes,
                categoryTag: categoryTag,
                priorityLevel: priorityLevel,
                deskDateKey: nil,
                dewdropSize: dewdropSize,
                originSpark: originSpark
            ) {
                let extraDraft = subStepDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                let allSubs = extraDraft.isEmpty ? stagedSubSteps : stagedSubSteps + [extraDraft]
                for sub in allSubs {
                    _ = appState.addSubPlan(parentId: created.id, name: sub)
                }
                if assignToday {
                    let placement = appState.placePlanOnTodayDesk(id: created.id)
                    switch placement {
                    case .needsStarterStep(let target):
                        dismissAfterGate = dismissOnCompletion
                        gateTargetDay = .today
                        gatePlanForDesk = target
                        SensoryFeedbackService.shared.lightTap()
                        return .awaitingDeskGate
                    case .deskFull(_, let cap):
                        onSaved?(selectedKind, false, "今日小木盘已满 \(cap) 槽位，「\(created.name)」已先安心存入愿望池")
                    case .placed, .alreadyOnDesk:
                        appState.pendingLocatePlanId = created.id
                        onSaved?(selectedKind, true, "已摆上今日小木盘")
                    }
                } else if assignTomorrow {
                    let placement = appState.schedulePlanForTomorrowDesk(id: created.id)
                    switch placement {
                    case .needsStarterStep:
                        dismissAfterGate = dismissOnCompletion
                        gateTargetDay = .tomorrow
                        gatePlanForDesk = created
                        SensoryFeedbackService.shared.lightTap()
                        return .awaitingDeskGate
                    case .deskFull(let cap):
                        onSaved?(selectedKind, false, "明天 \(cap) 件事已满，「\(created.name)」已先存进愿望池")
                    case .scheduled, .alreadyScheduled:
                        appState.pendingLocatePlanId = created.id
                        onSaved?(selectedKind, true, "已放入明天三件事")
                    case .ineligible:
                        onSaved?(selectedKind, false, "已安心存入愿望池")
                    }
                } else {
                    let msg = skipStaleHint ? "已安稳收进愿望池 · 静待时机" : "已安心放进愿望池"
                    onSaved?(selectedKind, false, msg)
                }
            }

        case .habit:
            if let recipe = selectedHabitRecipe {
                let customStarter = starterStep.trimmingCharacters(in: .whitespacesAndNewlines)
                let customCue = habitCelebrationCue.trimmingCharacters(in: .whitespacesAndNewlines)
                let mergedRecipe = TinyHabitRecipe(
                    id: recipe.id,
                    categoryTag: recipe.categoryTag,
                    title: name,
                    anchorCue: recipe.anchorCue,
                    starterStep: customStarter.isEmpty ? recipe.starterStep : customStarter,
                    celebrationCue: customCue.isEmpty ? recipe.celebrationCue : customCue,
                    roughWindow: recipe.roughWindow,
                    defaultTime: recipe.defaultTime,
                    isMauiHabit: recipe.isMauiHabit,
                    storyNote: recipe.storyNote
                )
                if let pair = appState.addHabitFromRecipe(mergedRecipe, rhythm: currentHabitRhythm, isCoreHabit: isCoreHabit) {
                    appState.pendingLocateHabitId = pair.habit.id
                    onSaved?(selectedKind, true, "已种下「\(pair.habit.name)」并绑定「\(pair.anchor.name)」")
                }
            } else if let created = appState.addHabit(
                name: name,
                isCoreHabit: isCoreHabit,
                rhythm: currentHabitRhythm
            ) {
                let starter = starterStep.trimmingCharacters(in: .whitespacesAndNewlines)
                if !starter.isEmpty {
                    appState.updateHabitStarterStep(id: created.id, starterStep: starter)
                }
                let cue = habitCelebrationCue.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cue.isEmpty {
                    appState.updateHabitCelebrationCue(id: created.id, celebrationCue: cue)
                }
                appState.pendingLocateHabitId = created.id
                onSaved?(selectedKind, true, nil)
            }

        case .anchor:
            let resolvedTrack = AnchorItem.resolveQuickCaptureTrack(
                hasTimedTrigger: useTimedTrigger,
                lifeCueAction: anchorLifeCueAction
            )
            let resolvedTime = AnchorItem.resolveQuickCaptureTriggerTime(
                hasTimedTrigger: useTimedTrigger,
                formattedHHmm: Self.formatHHmm(triggerDate)
            )
            let cleanLifeCue = trimmedAnchorLifeCue.isEmpty ? nil : trimmedAnchorLifeCue
            let cleanPhysical = anchorPhysicalCue.trimmingCharacters(in: .whitespacesAndNewlines)
            if var created = appState.addAnchor(
                name: name,
                triggerTime: resolvedTime,
                repeatCycle: repeatCycle,
                weeklyWeekday: weeklyWeekday,
                monthlyDay: monthlyDay,
                alarmEnabled: useTimedTrigger ? alarmEnabled : false,
                reminderEnabled: useTimedTrigger ? reminderEnabled : false,
                triggerTrack: resolvedTrack,
                lifeCueAction: cleanLifeCue,
                roughWindow: anchorRoughWindow,
                physicalCue: cleanPhysical.isEmpty ? nil : cleanPhysical
            ) {
                created.planIds = Array(selectedPlanIds)
                created.habitIds = Array(selectedHabitIds)
                appState.updateAnchor(created)
                appState.lastCreatedAnchorId = created.id
                onSaved?(selectedKind, true, nil)
            }
        }

        SensoryFeedbackService.shared.lightTap()
        return .finished
    }

    private func finishQuickCaptureTomorrowGate(plan: PlanItem, result: AppState.TomorrowDeskScheduleResult) {
        let toastMsg: String
        let shouldSwitch: Bool
        switch result {
        case .scheduled, .alreadyScheduled:
            appState.pendingLocatePlanId = plan.id
            toastMsg = "已放入明天三件事"
            shouldSwitch = true
        case .deskFull(let cap):
            toastMsg = "明天 \(cap) 件事已满，「\(plan.name)」已先存进愿望池"
            shouldSwitch = false
        case .needsStarterStep, .ineligible:
            toastMsg = "「\(plan.name)」已先安心存入愿望池"
            shouldSwitch = false
        }
        if dismissAfterGate {
            onSaved?(.plan, shouldSwitch, toastMsg)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                dismiss()
            }
        } else {
            onSaved?(.plan, shouldSwitch, nil)
            completeContinueAfterGate(message: toastMsg)
        }
    }

    private func finishQuickCaptureGate(plan: PlanItem, placement: AppState.DeskPlacementResult) {
        let toastMsg: String
        let shouldSwitch: Bool
        switch placement {
        case .placed, .alreadyOnDesk:
            appState.pendingLocatePlanId = plan.id
            toastMsg = "已摆上今日小木盘"
            shouldSwitch = true
        case .deskFull(_, let cap):
            toastMsg = "今日小木盘已满 \(cap) 槽位，「\(plan.name)」已先安心存入灵感温室"
            shouldSwitch = false
        case .needsStarterStep:
            toastMsg = "「\(plan.name)」已先安心存入灵感温室"
            shouldSwitch = false
        }
        if dismissAfterGate {
            onSaved?(.plan, shouldSwitch, toastMsg)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                dismiss()
            }
        } else {
            onSaved?(.plan, shouldSwitch, nil)
            completeContinueAfterGate(message: toastMsg)
        }
    }

    private func completeContinueAfterGate(message: String) {
        sessionSavedCount += 1
        withAnimation(.easeOut(duration: 0.2)) {
            lastSavedMessage = message
        }
        resetFieldsForNextEntry()
        if !UISnapshotLaunchConfig.isEnabled {
            focusedField = .title
        }
    }

    private func saveAndDismiss() {
        guard persistCurrentDraft(dismissOnCompletion: true) == .finished else { return }
        dismiss()
    }

    private func saveAndContinue() {
        let savedName = trimmedTitle
        let savedKind = selectedKind
        guard persistCurrentDraft(dismissOnCompletion: false) == .finished else { return }
        sessionSavedCount += 1
        withAnimation(.easeOut(duration: 0.2)) {
            lastSavedMessage = "已添入\(savedKind.rawValue)「\(savedName)」"
        }
        resetFieldsForNextEntry()
        if !UISnapshotLaunchConfig.isEnabled {
            focusedField = .title
        }
    }

    private func dueOptionPill(_ title: String, daysOffset: Int) -> some View {
        let targetDate = Calendar.current.date(byAdding: .day, value: daysOffset, to: Date()) ?? Date()
        let selected: Bool = {
            guard let dueDateMs else { return false }
            let current = Date(timeIntervalSince1970: TimeInterval(dueDateMs) / 1000.0)
            return Calendar.current.isDate(current, inSameDayAs: targetDate)
        }()
        return Button {
            SensoryFeedbackService.shared.selection()
            dueDateMs = selected ? nil : Int64(targetDate.timeIntervalSince1970 * 1000)
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                .foregroundColor(selected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(selected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
        }
        .buttonStyle(CardPressButtonStyle())
    }

    private var currentHabitRhythm: HabitRhythm {
        switch habitRhythmKind {
        case .freeform: return .freeform
        case .weeklyTarget: return .weekly(habitWeeklyTarget)
        case .specificDays: return .specificDays(Array(habitSpecificWeekdays))
        case .dailyGentle: return .dailyGentle
        }
    }

    private func resetFieldsForNextEntry() {
        title = ""
        isMainContradiction = false
        isEasyToHandle = false
        planDestination = .savePool
        skipStaleHint = false
        dueDateMs = nil
        priorityLevel = 0
        categoryTag = ""
        dewdropSize = nil
        originSpark = ""
        planNotes = ""
        subStepDraft = ""
        stagedSubSteps = []
        starterStep = ""
        isCoreHabit = false
        habitRhythmKind = .freeform
        habitWeeklyTarget = 3
        habitSpecificWeekdays = [2, 4, 6]
        useTimedTrigger = false
        anchorRoughWindow = nil
        anchorLifeCueAction = ""
        anchorPhysicalCue = ""
        anchorLinkSearchQuery = ""
        inlineBindDraft = ""
        selectedPlanIds = []
        selectedHabitIds = []
    }
}

private struct QuickCaptureSheetCornerRadiusModifier: ViewModifier {
    let radius: CGFloat

    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.presentationCornerRadius(radius)
        } else {
            content
        }
    }
}
