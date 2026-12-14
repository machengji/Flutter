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
    var onSavedKind: ((CaptureKind) -> Void)? = nil

    @State private var selectedKind: CaptureKind
    @State private var title: String = ""
    @State private var sessionSavedCount: Int = 0
    @State private var lastSavedMessage: String? = nil

    // 愿望模式字段
    @State private var isMainContradiction: Bool = false
    @State private var isEasyToHandle: Bool = false
    @State private var skipStaleHint: Bool = false
    @State private var dueDateMs: Int64? = nil
    @State private var priorityLevel: Int = 0
    @State private var categoryTag: String = ""
    @State private var planNotes: String = ""
    @State private var showPlanSubSteps: Bool = false
    @State private var subStepDraft: String = ""
    @State private var stagedSubSteps: [String] = []

    // 习惯模式字段
    @State private var starterStep: String = ""
    @State private var isCoreHabit: Bool = false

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
        case notes
        case subStep
        case starterStep
    }

    private static let habitInspirations: [(title: String, starter: String)] = [
        ("喝半杯温水", "先拧开水杯喝两小口"),
        ("桌边舒展肩颈", "抬起双肩放松呼气 2 次"),
        ("睡前翻纸质书", "先把书放到枕边翻开一页")
    ]

    init(initialKind: CaptureKind = .plan, onSavedKind: ((CaptureKind) -> Void)? = nil) {
        self.initialKind = initialKind
        self.onSavedKind = onSavedKind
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
        case .plan: return "添入愿望清单"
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

                    actionFooterSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 22)
            }
            .scrollDismissesKeyboard(.interactively)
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
                ToolbarItemGroup(placement: .keyboard) {
                    Button("关闭") {
                        focusedField = nil
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)

                    Spacer()

                    Button("保存") {
                        if canSubmit {
                            saveAndDismiss()
                        } else {
                            focusedField = nil
                        }
                    }
                    .fontWeight(.bold)
                    .foregroundColor(canSubmit ? BotanicalTheme.primaryDark : BotanicalTheme.textHint)
                }
            }
            .liquidSheetCanvasBackground()
            .accessibilityIdentifier("ui_snapshot_ready_quick_capture")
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
                    togglePill(
                        title: "等待时机",
                        icon: "hourglass",
                        isOn: skipStaleHint,
                        tint: BotanicalTheme.textSecondary
                    ) {
                        skipStaleHint.toggle()
                    }
                }
            }

            // 排期 + 优先级 + 清单标签紧凑一行
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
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

                    ForEach(["生活", "工作", "学习", "健康"], id: \.self) { tag in
                        let selected = categoryTag == tag
                        Button {
                            SensoryFeedbackService.shared.selection()
                            categoryTag = selected ? "" : tag
                        } label: {
                            Text("#\(tag)")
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
                    title: "设为每日核心习惯",
                    icon: "heart.circle.fill",
                    isOn: isCoreHabit,
                    tint: BotanicalTheme.accentWarm
                ) {
                    isCoreHabit.toggle()
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 7) {
                Text("微习惯灵感轻点填入")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Self.habitInspirations, id: \.title) { idea in
                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                title = idea.title
                                starterStep = idea.starter
                            } label: {
                                Text(idea.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6.5)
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
                    .padding(.horizontal, 16)
                    .padding(.vertical, 3)
                }
                .padding(.horizontal, -16)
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

    @discardableResult
    private func persistCurrentDraft() -> Bool {
        let name = trimmedTitle
        guard !name.isEmpty else { return false }

        switch selectedKind {
        case .plan:
            if let created = appState.addPlan(
                name: name,
                dueDateMs: dueDateMs,
                isMainContradiction: isMainContradiction,
                skipStaleHint: skipStaleHint,
                isEasyToHandle: isEasyToHandle,
                notes: planNotes,
                categoryTag: categoryTag,
                priorityLevel: priorityLevel
            ) {
                let extraDraft = subStepDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                let allSubs = extraDraft.isEmpty ? stagedSubSteps : stagedSubSteps + [extraDraft]
                for sub in allSubs {
                    _ = appState.addSubPlan(parentId: created.id, name: sub)
                }
                appState.pendingLocatePlanId = created.id
            }

        case .habit:
            if let created = appState.addHabit(name: name, isCoreHabit: isCoreHabit) {
                let starter = starterStep.trimmingCharacters(in: .whitespacesAndNewlines)
                if !starter.isEmpty {
                    appState.updateHabitStarterStep(id: created.id, starterStep: starter)
                }
                appState.pendingLocateHabitId = created.id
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
            }
        }

        SensoryFeedbackService.shared.lightTap()
        onSavedKind?(selectedKind)
        return true
    }

    private func saveAndDismiss() {
        guard persistCurrentDraft() else { return }
        dismiss()
    }

    private func saveAndContinue() {
        let savedName = trimmedTitle
        let savedKind = selectedKind
        guard persistCurrentDraft() else { return }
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

    private func resetFieldsForNextEntry() {
        title = ""
        isMainContradiction = false
        isEasyToHandle = false
        skipStaleHint = false
        dueDateMs = nil
        priorityLevel = 0
        categoryTag = ""
        planNotes = ""
        subStepDraft = ""
        stagedSubSteps = []
        starterStep = ""
        isCoreHabit = false
        selectedPlanIds = []
        selectedHabitIds = []
    }
}
