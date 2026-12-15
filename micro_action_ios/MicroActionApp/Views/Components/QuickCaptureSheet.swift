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

    let initialKind: CaptureKind
    var onSaved: ((CaptureKind, _ shouldSwitchTab: Bool, _ toastMessage: String?) -> Void)? = nil

    @State private var selectedKind: CaptureKind
    @State private var title: String = ""
    @State private var sessionSavedCount: Int = 0
    @State private var lastSavedMessage: String? = nil

    // 愿望模式字段
    @State private var isMainContradiction: Bool = false
    @State private var isEasyToHandle: Bool = false
    @State private var putOnTodayDesk: Bool = false
    @State private var skipStaleHint: Bool = false
    @State private var dueDateMs: Int64? = nil
    @State private var priorityLevel: Int = 0
    @State private var categoryTag: String = ""
    @State private var dewdropSize: PlanDewdropSize? = nil
    @State private var originSpark: String = ""
    @State private var planNotes: String = ""
    @State private var showPlanSubSteps: Bool = false
    @State private var subStepDraft: String = ""
    @State private var stagedSubSteps: [String] = []
    @State private var gatePlanForDesk: PlanItem? = nil
    @State private var dismissAfterGate: Bool = false

    // 习惯模式字段
    @State private var starterStep: String = ""
    @State private var habitCelebrationCue: String = ""
    @State private var selectedHabitRecipe: TinyHabitRecipe? = nil
    @State private var isCoreHabit: Bool = false
    @State private var habitRhythmKind: HabitRhythmKind = .freeform
    @State private var habitWeeklyTarget: Int = 3
    @State private var habitSpecificWeekdays: Set<Int> = [2, 4, 6]

    // 锚点模式字段
    @State private var triggerDate: Date = Self.defaultNextHalfHourDate()
    @State private var repeatCycle: AnchorRepeatCycle = .daily
    @State private var weeklyWeekday: Int = Calendar.current.component(.weekday, from: Date())
    @State private var monthlyDay: Int = Calendar.current.component(.day, from: Date())
    @State private var reminderEnabled: Bool = true
    @State private var alarmEnabled: Bool = false
    @State private var showAnchorLinks: Bool = false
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

    private var canSubmit: Bool {
        !trimmedTitle.isEmpty
    }

    private var titlePlaceholder: String {
        switch selectedKind {
        case .plan: return "想轻轻推进的一件小愿望…"
        case .habit: return "想慢慢养成的日常微习惯…"
        case .anchor: return "时间节点名（如：洗完脸 / 晚饭后）"
        }
    }

    private var primaryButtonTitle: String {
        switch selectedKind {
        case .plan: return putOnTodayDesk ? "摆上今日小木盘" : "安心存入温室"
        case .habit: return "种下微习惯"
        case .anchor: return "落定时间锚点"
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
                        ZStack {
                            Rectangle().fill(.ultraThinMaterial)
                            BotanicalTheme.surface.opacity(0.84)
                        }
                        .ignoresSafeArea(edges: .bottom)
                    )
                    .overlay(alignment: .top) {
                        Divider().overlay(BotanicalTheme.divider)
                    }
            }
            .navigationTitle("随手快录")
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
                    targetDeskLabel: "今日小木盘",
                    onSubmitStarterStep: { step in
                        let res = appState.prepareAndPlacePlanOnTodayDesk(parentId: gatePlan.id, starterStepName: step)
                        finishQuickCaptureGate(plan: gatePlan, placement: res)
                    },
                    onMarkTinyDirect: {
                        let res = appState.markTinyAndPlacePlanOnTodayDesk(id: gatePlan.id)
                        finishQuickCaptureGate(plan: gatePlan, placement: res)
                    },
                    onCancel: {
                        if dismissAfterGate {
                            onSaved?(.plan, false, "「\(gatePlan.name)」已先安心存入灵感温室")
                            dismiss()
                        } else {
                            completeContinueAfterGate(message: "「\(gatePlan.name)」已先安心存入灵感温室")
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
                .buttonStyle(.plain)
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
            // 第 1 行：独立「生命六要素」6 枚莫兰迪胶囊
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
                    .buttonStyle(.plain)
                }
            }

            // 第 2 行：去向池 + 外部硬死线 + 优先级 + 露珠体量
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        putOnTodayDesk = false
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: "leaf.circle")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("灵感温室")
                                .font(.system(size: 11.5, weight: !putOnTodayDesk ? .bold : .medium))
                        }
                        .foregroundColor(!putOnTodayDesk ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(!putOnTodayDesk ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        SensoryFeedbackService.shared.selection()
                        putOnTodayDesk = true
                        skipStaleHint = false
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: "tray")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("今日小木盘")
                                .font(.system(size: 11.5, weight: putOnTodayDesk ? .bold : .medium))
                        }
                        .foregroundColor(putOnTodayDesk ? BotanicalTheme.warmInk : BotanicalTheme.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(putOnTodayDesk ? BotanicalTheme.signalSoft : BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        SensoryFeedbackService.shared.selection()
                        skipStaleHint.toggle()
                        if skipStaleHint {
                            putOnTodayDesk = false
                        }
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: "hourglass")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("静待时机")
                                .font(.system(size: 11.5, weight: skipStaleHint ? .bold : .medium))
                        }
                        .foregroundColor(skipStaleHint ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(skipStaleHint ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Divider()
                        .frame(height: 16)
                        .opacity(0.45)

                    dueOptionPill("今天", daysOffset: 0)
                    dueOptionPill("明天", daysOffset: 1)
                    dueOptionPill("本周", daysOffset: 3)

                    Divider()
                        .frame(height: 16)
                        .opacity(0.45)

                    ForEach([PlanPriority.high, PlanPriority.medium, PlanPriority.low], id: \.rawValue) { p in
                        let selected = priorityLevel == p.rawValue
                        Button {
                            SensoryFeedbackService.shared.selection()
                            priorityLevel = selected ? 0 : p.rawValue
                        } label: {
                            Text(p.shortBadge ?? p.label)
                                .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                                .foregroundColor(selected ? Color(hex: p.accentHex) : BotanicalTheme.textSecondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(selected ? Color(hex: p.accentHex).opacity(0.14) : BotanicalTheme.surfaceMuted)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    Divider()
                        .frame(height: 16)
                        .opacity(0.45)

                    ForEach(PlanDewdropSize.allCases) { size in
                        let selected = dewdropSize == size
                        Button {
                            SensoryFeedbackService.shared.selection()
                            dewdropSize = selected ? nil : size
                        } label: {
                            Text(size.shortLabel)
                                .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                                .foregroundColor(selected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(selected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    togglePill(
                        title: "主要矛盾",
                        icon: "flag.fill",
                        isOn: isMainContradiction,
                        tint: BotanicalTheme.accentWarm
                    ) {
                        isMainContradiction.toggle()
                    }
                    togglePill(
                        title: "很好处理",
                        icon: "wind",
                        isOn: isEasyToHandle,
                        tint: BotanicalTheme.primary
                    ) {
                        isEasyToHandle.toggle()
                    }
                }
            }

            TextField("此刻为什么想做？（选填 1 句，没劲时看）", text: $originSpark)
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
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(BotanicalTheme.warmBorder, lineWidth: 0.7)
                        )
                )

            TextField("可选备注…", text: $planNotes)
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
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(BotanicalTheme.border, lineWidth: 0.7)
                        )
                )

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
                        Text(stagedSubSteps.isEmpty ? "顺手拆子步（可选）" : "已拆 \(stagedSubSteps.count) 步")
                            .font(.system(size: 12.5, weight: .semibold))
                        Spacer()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
                .buttonStyle(.plain)

                if showPlanSubSteps {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            TextField("输入一步小动作，回车连续添入", text: $subStepDraft)
                                .font(.system(size: 13.5))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .focused($focusedField, equals: .subStep)
                                .submitLabel(.next)
                                .onSubmit {
                                    commitStagedSubStep()
                                }

                            Button("添一步") {
                                commitStagedSubStep()
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primary)
                            .disabled(subStepDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(BotanicalTheme.surfaceMuted)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(BotanicalTheme.border, lineWidth: 0.7)
                                )
                        )

                        if !stagedSubSteps.isEmpty {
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
                                    Button {
                                        stagedSubSteps.remove(at: idx)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.textSecondary)
                                            .frame(width: 24, height: 24)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                            }
                        }
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(BotanicalTheme.surface.opacity(0.65))
                    )
                }
            }
        }
    }

    // MARK: - 习惯配置区

    private var habitOptionsSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "figure.walk")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
                TextField("30 秒起步微步（可选，如：先喝一口水）", text: $starterStep)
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
                    title: "设为核心习惯",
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
                    Text("滋养节奏")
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
                            .buttonStyle(.plain)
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
                            .buttonStyle(.plain)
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
                            .buttonStyle(.plain)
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
                Text("本土微习惯配方（含毛伊习惯 · 轻点即填）")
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
                                Text(recipe.isMauiHabit ? "毛伊习惯 · \(recipe.title)" : recipe.title)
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
                            .buttonStyle(.plain)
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
                        Button("取消配方") {
                            SensoryFeedbackService.shared.selection()
                            selectedHabitRecipe = nil
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 4)
                }

                TextField("做完瞬间小庆祝 C（选填，如：嘴角上扬点头）", text: $habitCelebrationCue)
                    .font(.system(size: 13))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(BotanicalTheme.surfaceMuted.opacity(0.75))
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
        }
    }

    // MARK: - 锚点配置区

    private var anchorOptionsSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Text("触发时刻")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)

                DatePicker("", selection: $triggerDate, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.compact)

                Spacer()

                ForEach(
                    [("起床 08:00", 8, 0), ("午后 13:00", 13, 0), ("睡前 22:00", 22, 0)],
                    id: \.0
                ) { preset in
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        triggerDate = Self.dateForPreset(hour: preset.1, minute: preset.2)
                    } label: {
                        Text(preset.0)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(
                                Self.formatHHmm(triggerDate) == String(format: "%02d:%02d", preset.1, preset.2)
                                    ? BotanicalTheme.primary
                                    : BotanicalTheme.textSecondary
                            )
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                Capsule()
                                    .fill(BotanicalTheme.surfaceMuted)
                                    .overlay(
                                        Capsule()
                                            .stroke(BotanicalTheme.border, lineWidth: 0.7)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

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
                        .buttonStyle(.plain)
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
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(active ? Color.clear : BotanicalTheme.border, lineWidth: 0.7)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .transition(.opacity)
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
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.7)
                )
                .transition(.opacity)
            }

            HStack(spacing: 10) {
                togglePill(
                    title: "轻柔通知",
                    icon: "bell.fill",
                    isOn: reminderEnabled,
                    tint: BotanicalTheme.primary
                ) {
                    reminderEnabled.toggle()
                    if !reminderEnabled { alarmEnabled = false }
                }
                togglePill(
                    title: "强提醒闹钟",
                    icon: "alarm.fill",
                    isOn: alarmEnabled,
                    tint: BotanicalTheme.accentWarm
                ) {
                    alarmEnabled.toggle()
                    if alarmEnabled { reminderEnabled = true }
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 7) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        showAnchorLinks.toggle()
                    }
                } label: {
                    let count = selectedPlanIds.count + selectedHabitIds.count
                    HStack(spacing: 6) {
                        Image(systemName: showAnchorLinks ? "chevron.down" : "link")
                            .font(.system(size: 12, weight: .semibold))
                        Text(count == 0 ? "顺手关联愿望 / 习惯（可选）" : "已关联 \(count) 项微动作")
                            .font(.system(size: 12.5, weight: .semibold))
                        Spacer()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
                .buttonStyle(.plain)

                if showAnchorLinks {
                    anchorBindPicker
                }
            }
        }
    }

    private var anchorBindPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !appState.topLevelOngoingPlans.isEmpty {
                Text("进行中愿望")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(appState.topLevelOngoingPlans.prefix(8)) { plan in
                            let selected = selectedPlanIds.contains(plan.id)
                            togglePill(
                                title: plan.name,
                                icon: selected ? "checkmark" : "circle",
                                isOn: selected,
                                tint: BotanicalTheme.primary
                            ) {
                                if selected {
                                    selectedPlanIds.remove(plan.id)
                                } else {
                                    selectedPlanIds.insert(plan.id)
                                }
                            }
                        }
                    }
                }
            }

            if !appState.activeHabits.isEmpty {
                Text("日常微习惯")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(appState.activeHabits.prefix(8)) { habit in
                            let selected = selectedHabitIds.contains(habit.id)
                            togglePill(
                                title: habit.name,
                                icon: selected ? "checkmark" : "circle.dashed",
                                isOn: selected,
                                tint: BotanicalTheme.primary
                            ) {
                                if selected {
                                    selectedHabitIds.remove(habit.id)
                                } else {
                                    selectedHabitIds.insert(habit.id)
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(BotanicalTheme.surface.opacity(0.65))
        )
    }

    // MARK: - 底部主操作区

    private var actionFooterSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    saveAndContinue()
                } label: {
                    Text("保存并再添一条")
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundColor(canSubmit ? BotanicalTheme.textPrimary : BotanicalTheme.textSecondary.opacity(0.5))
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            Capsule()
                                .fill(BotanicalTheme.surfaceMuted)
                                .overlay(
                                    Capsule()
                                        .stroke(BotanicalTheme.border, lineWidth: 0.8)
                                )
                        )
                }
                .buttonStyle(.plain)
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
        .buttonStyle(.plain)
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
            let todayKey = putOnTodayDesk
                ? GentleCompanionEngine.formatLocalDayKey(Int64(Date().timeIntervalSince1970 * 1000))
                : nil
            if let created = appState.addPlan(
                name: name,
                dueDateMs: dueDateMs,
                isMainContradiction: isMainContradiction,
                skipStaleHint: putOnTodayDesk ? false : skipStaleHint,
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
                if putOnTodayDesk, todayKey != nil {
                    let placement = appState.placePlanOnTodayDesk(id: created.id)
                    switch placement {
                    case .needsStarterStep(let target):
                        dismissAfterGate = dismissOnCompletion
                        gatePlanForDesk = target
                        SensoryFeedbackService.shared.lightTap()
                        return .awaitingDeskGate
                    case .deskFull(_, let cap):
                        onSaved?(selectedKind, false, "今日小木盘已满 \(cap) 槽位，「\(created.name)」已先安心存入灵感温室")
                    case .placed, .alreadyOnDesk:
                        appState.pendingLocatePlanId = created.id
                        onSaved?(selectedKind, true, "已摆上今日小木盘")
                    }
                } else {
                    let msg = skipStaleHint ? "已安稳收进灵感温室 · 静待时机" : "已安心放进灵感温室"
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
            let hhmm = Self.formatHHmm(triggerDate)
            if var created = appState.addAnchor(
                name: name,
                triggerTime: hhmm,
                repeatCycle: repeatCycle,
                weeklyWeekday: weeklyWeekday,
                monthlyDay: monthlyDay,
                alarmEnabled: alarmEnabled
            ) {
                created.reminderEnabled = reminderEnabled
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
        .buttonStyle(.plain)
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
        putOnTodayDesk = false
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
        selectedPlanIds = []
        selectedHabitIds = []
    }
}
