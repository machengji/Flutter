import SwiftUI

/// 新建或编辑生活锚点弹窗（默认关闭辅助时间提醒，主打「特定动作 + 关键物景 + 可选大致时段」，去三轨抽象术语）
struct AddAnchorSheet: View {
    var editingAnchor: AnchorItem? = nil

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var roughWindow: AnchorRoughWindow? = nil
    @State private var lifeCueAction: String = ""
    @State private var physicalCue: String = ""

    // 决策 4：辅助时间提醒默认关闭，需要手机响铃再手动打开；切换开关绝不抹除已填动作或物景
    @State private var useTimedTrigger: Bool = false
    @State private var selectedTime: Date = Calendar.current.date(bySettingHour: 22, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var repeatCycle: AnchorRepeatCycle = .daily
    @State private var weeklyWeekday: Int = Calendar.current.component(.weekday, from: Date())
    @State private var monthlyDay: Int = Calendar.current.component(.day, from: Date())
    @State private var reminderEnabled: Bool = true
    @State private var alarmEnabled: Bool = false

    // 可选情绪急救标记
    @State private var isPearlAnchor: Bool = false
    @State private var pearlEmotionTag: String = ""
    @State private var pearlCalmStep: String = ""

    private enum AnchorFormField: Hashable {
        case name
        case lifeCue
        case physicalCue
        case pearlTag
        case pearlStep
    }
    @FocusState private var focusedField: AnchorFormField?

    private let cueActionExamples = ["刷完牙放下牙杯后", "泡好温水端起杯时", "合上电脑盖子后", "晚上躺进被窝前"]
    private let physicalExamples = ["水杯摆键盘旁", "枕边放书", "床边放耳机", "牙线放镜子旁"]

    private let weekdayOptions: [(weekday: Int, short: String)] = [
        (2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")
    ]

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedCue: String {
        lifeCueAction.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedPhysical: String {
        physicalCue.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSubmit: Bool {
        guard !trimmedName.isEmpty else { return false }
        if isPearlAnchor && trimmedCue.isEmpty {
            return false
        }
        return useTimedTrigger || !trimmedCue.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    TextField("锚点名称（如：晨起喝水 / 睡前护脊）", text: $name)
                        .font(.system(size: 15))
                        .focused($focusedField, equals: .name)
                        .submitLabel(canSubmit ? .done : .next)
                        .onSubmit {
                            if canSubmit {
                                submitAnchor()
                            } else {
                                focusedField = .lifeCue
                            }
                        }
                        .padding(14)
                        .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.anchorAccent, interactive: false, shadowRadius: 8)

                    roughWindowSelector
                    lifeCueAndPhysicalSection
                    pearlAnchorSection
                    auxiliaryTimedReminderSection
                    submitAnchorButton
                }
                .padding(22)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .navigationTitle(editingAnchor == nil ? "新建锚点" : "编辑锚点")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") {
                        if !trimmedName.isEmpty || !trimmedCue.isEmpty || !trimmedPhysical.isEmpty {
                            appState.smartRecordEditAbandoned()
                        }
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear {
                loadEditingAnchorIfNeeded()
                if editingAnchor == nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        focusedField = .name
                    }
                }
            }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }

    private var roughWindowSelector: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("大致时段（选填）")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text(roughWindow == nil ? "不限" : roughWindow!.shortLabel)
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            HStack(spacing: 6) {
                ForEach(AnchorRoughWindow.allCases) { win in
                    let active = roughWindow == win
                    Button {
                        SensoryFeedbackService.shared.selection()
                        roughWindow = active ? nil : win
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: win.iconName)
                                .font(.system(size: 11, weight: .bold))
                            Text(win.shortLabel)
                                .font(.system(size: 12, weight: .bold))
                        }
                        .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(active ? BotanicalTheme.anchorAccent : BotanicalTheme.surfaceMuted)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var lifeCueAndPhysicalSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("日常动作后")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)

            TextField("接在日常动作后（如：刷完牙后）", text: $lifeCueAction)
                .font(.system(size: 14))
                .focused($focusedField, equals: .lifeCue)
                .submitLabel(.next)
                .onSubmit { focusedField = .physicalCue }
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.8))

            cueValidationBanner
            cueExampleStrip

            Divider().overlay(BotanicalTheme.divider)

            Text("眼前提醒物（选填）")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)

            TextField("如：水杯摆键盘旁 / 枕边放书", text: $physicalCue)
                .font(.system(size: 13.5))
                .focused($focusedField, equals: .physicalCue)
                .submitLabel(canSubmit ? .done : .next)
                .onSubmit {
                    if canSubmit {
                        submitAnchor()
                    } else if isPearlAnchor {
                        focusedField = .pearlTag
                    } else {
                        focusedField = nil
                    }
                }
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.8))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(physicalExamples, id: \.self) { ex in
                        Button(ex) {
                            SensoryFeedbackService.shared.selection()
                            physicalCue = ex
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
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.gold, interactive: false, shadowRadius: 6)
    }

    private var cueExampleStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(cueActionExamples, id: \.self) { ex in
                    Button(ex) {
                        SensoryFeedbackService.shared.selection()
                        lifeCueAction = ex
                        if trimmedName.isEmpty {
                            name = ex
                        }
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

    private var pearlAnchorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: $isPearlAnchor) {
                HStack(spacing: 6) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.info)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("情绪急救锚点")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("烦躁卡壳时提醒自己停一下")
                            .font(.system(size: 11))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }
            }
            .tint(BotanicalTheme.info)

            if isPearlAnchor {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(PearlTriggerCatalog.presets) { preset in
                            Button(preset.emotionTag) {
                                SensoryFeedbackService.shared.selection()
                                pearlEmotionTag = preset.emotionTag
                                lifeCueAction = preset.triggerCue
                                pearlCalmStep = preset.calmMicroStep
                                if trimmedName.isEmpty {
                                    name = preset.emotionTag + "转念"
                                }
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.info)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(BotanicalTheme.info.opacity(0.10))
                            .clipShape(Capsule())
                            .buttonStyle(.plain)
                        }
                    }
                }

                if trimmedCue.isEmpty {
                    Text("请先在上方填触发情景")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.signal)
                }

                TextField("情绪标签（如：被催发慌）", text: $pearlEmotionTag)
                    .font(.system(size: 12.5))
                    .focused($focusedField, equals: .pearlTag)
                    .submitLabel(editingAnchor == nil ? .next : .done)
                    .onSubmit {
                        if editingAnchor == nil {
                            focusedField = .pearlStep
                        } else if canSubmit {
                            submitAnchor()
                        } else {
                            focusedField = nil
                        }
                    }
                    .padding(10)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                if editingAnchor == nil {
                    TextField("顺手缓解动作（如：起身倒水）", text: $pearlCalmStep)
                        .font(.system(size: 12.5))
                        .focused($focusedField, equals: .pearlStep)
                        .submitLabel(.done)
                        .onSubmit {
                            if canSubmit {
                                submitAnchor()
                            } else {
                                focusedField = nil
                            }
                        }
                        .padding(10)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .padding(13)
        .background(BotanicalTheme.surface.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 0.8)
        )
    }

    private var auxiliaryTimedReminderSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(
                get: { useTimedTrigger },
                set: { next in
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                        useTimedTrigger = next
                    }
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: useTimedTrigger ? "bell.fill" : "bell.slash")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(useTimedTrigger ? BotanicalTheme.signal : BotanicalTheme.textSecondary)
                        Text("辅助时间提醒")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                    }
                    Text(useTimedTrigger ? "到点通知，不影响动作触发" : "默认关闭，需要响铃再开")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .tint(BotanicalTheme.primary)
            .padding(14)
            .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 6)

            if useTimedTrigger {
                DatePicker("提醒时间", selection: $selectedTime, displayedComponents: .hourAndMinute)
                    .tint(BotanicalTheme.primary)
                    .padding(14)
                    .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)

                repeatCycleCard

                Toggle(isOn: $reminderEnabled) {
                    Text("开启到点通知")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                }
                .tint(BotanicalTheme.primary)
                .padding(14)
                .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 6)
                .onChange(of: reminderEnabled) { enabled in
                    if !enabled { alarmEnabled = false }
                }

                Toggle(isOn: $alarmEnabled) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Image(systemName: "alarm.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(BotanicalTheme.anchorAccent)
                            Text("闹钟连响")
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundColor(reminderEnabled ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                        }
                        Text(reminderEnabled ? "到点连响 3 次，可延后 5 分钟" : "请先开启上方「到点通知」")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }
                .tint(BotanicalTheme.anchorAccent)
                .disabled(!reminderEnabled)
                .padding(14)
                .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.anchorAccent, interactive: false, shadowRadius: 6)
            }
        }
    }

    private var repeatCycleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("重复周期")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textSecondary)

            Picker("重复周期", selection: $repeatCycle) {
                ForEach(AnchorRepeatCycle.allCases, id: \.self) { cycle in
                    Text(cycle.rawValue).tag(cycle)
                }
            }
            .pickerStyle(.segmented)

            if repeatCycle == .weekly {
                HStack(spacing: 6) {
                    ForEach(weekdayOptions, id: \.weekday) { opt in
                        let active = weeklyWeekday == opt.weekday
                        Button {
                            SensoryFeedbackService.shared.selection()
                            weeklyWeekday = opt.weekday
                        } label: {
                            Text(opt.short)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(active ? .white : BotanicalTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 34)
                                .background(active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                    }
                }
                .padding(.top, 2)
                .transition(.opacity)
            } else if repeatCycle == .monthly {
                HStack {
                    Text("每月触发日期")
                        .font(.system(size: 13.5, weight: .semibold))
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
                .padding(.vertical, 6)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .transition(.opacity)
            }
        }
    }

    private var submitAnchorButton: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !trimmedName.isEmpty && !canSubmit && !isPearlAnchor {
                Text("请填触发动作，或开启时间提醒")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.signal)
            }

            Button {
                submitAnchor()
            } label: {
                Text(editingAnchor == nil ? "创建锚点" : "保存锚点修改")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(canSubmit ? BotanicalTheme.primaryGradient : LinearGradient(colors: [BotanicalTheme.surfaceMuted], startPoint: .leading, endPoint: .trailing))
                    .clipShape(Capsule())
                    .shadow(color: canSubmit ? BotanicalTheme.primary.opacity(0.25) : Color.clear, radius: 12, y: 5)
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .disabled(!canSubmit)
        }
        .padding(.top, 4)
    }

    private func loadEditingAnchorIfNeeded() {
        guard let existing = editingAnchor else { return }
        name = existing.name
        lifeCueAction = existing.trimmedLifeCueAction ?? ""
        roughWindow = existing.roughWindow
        physicalCue = existing.trimmedPhysicalCue ?? ""
        useTimedTrigger = existing.effectiveTriggerTrack != .lifeCue
        repeatCycle = existing.repeatCycle
        weeklyWeekday = existing.weeklyWeekday
        monthlyDay = existing.monthlyDay
        reminderEnabled = existing.effectiveTriggerTrack == .lifeCue ? true : existing.reminderEnabled
        alarmEnabled = existing.effectiveTriggerTrack == .lifeCue ? false : existing.alarmEnabled
        isPearlAnchor = existing.effectiveIsPearlAnchor
        pearlEmotionTag = existing.trimmedPearlEmotionTag ?? ""
        if let hm = existing.hourAndMinute,
           let date = Calendar.current.date(bySettingHour: hm.hour, minute: hm.minute, second: 0, of: Date()) {
            selectedTime = date
        }
    }

    private func submitAnchor() {
        guard canSubmit else { return }
        let trimmed = trimmedName
        SensoryFeedbackService.shared.lightTap()

        let resolvedTrack = AnchorItem.resolveQuickCaptureTrack(
            hasTimedTrigger: useTimedTrigger,
            lifeCueAction: trimmedCue
        )
        let resolvedTime = AnchorItem.resolveQuickCaptureTriggerTime(
            hasTimedTrigger: useTimedTrigger,
            formattedHHmm: BotanicalTheme.timeHHmmFormatter.string(from: selectedTime)
        )
        let effectiveCue: String? = trimmedCue.isEmpty ? nil : trimmedCue
        let effectivePhysical: String? = trimmedPhysical.isEmpty ? nil : trimmedPhysical
        let effectiveReminder = useTimedTrigger ? reminderEnabled : false
        let effectiveAlarm = (useTimedTrigger && effectiveReminder) ? alarmEnabled : false

        if var existing = editingAnchor {
            existing.name = trimmed
            existing.triggerTime = resolvedTime
            existing.repeatCycle = repeatCycle
            existing.weeklyWeekday = weeklyWeekday
            existing.monthlyDay = monthlyDay
            existing.reminderEnabled = effectiveReminder
            existing.alarmEnabled = effectiveAlarm
            existing.triggerTrack = resolvedTrack
            // 绝不因开关定时而抹除已填 lifeCueAction 或 physicalCue
            existing.lifeCueAction = effectiveCue
            existing.roughWindow = roughWindow
            existing.physicalCue = effectivePhysical
            existing.isPearlAnchor = isPearlAnchor ? true : nil
            let cleanEmotion = pearlEmotionTag.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.pearlEmotionTag = (isPearlAnchor && !cleanEmotion.isEmpty) ? cleanEmotion : nil
            appState.updateAnchor(existing)
        } else if isPearlAnchor, let effectiveCue {
            _ = appState.addPearlAnchor(
                name: trimmed,
                emotionTag: pearlEmotionTag,
                lifeCueAction: effectiveCue,
                calmActionStep: pearlCalmStep,
                createHabit: !pearlCalmStep.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                triggerTrack: resolvedTrack,
                triggerTime: resolvedTime,
                repeatCycle: repeatCycle,
                weeklyWeekday: weeklyWeekday,
                monthlyDay: monthlyDay,
                alarmEnabled: effectiveAlarm,
                reminderEnabled: effectiveReminder,
                roughWindow: roughWindow,
                physicalCue: effectivePhysical
            )
        } else {
            _ = appState.addAnchor(
                name: trimmed,
                triggerTime: resolvedTime,
                repeatCycle: repeatCycle,
                weeklyWeekday: weeklyWeekday,
                monthlyDay: monthlyDay,
                alarmEnabled: effectiveAlarm,
                reminderEnabled: effectiveReminder,
                triggerTrack: resolvedTrack,
                lifeCueAction: effectiveCue,
                roughWindow: roughWindow,
                physicalCue: effectivePhysical
            )
        }
        dismiss()
    }

    @ViewBuilder
    private var cueValidationBanner: some View {
        let validation = AnchorCueValidation.validate(lifeCueAction)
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
            .padding(9)
            .background(tintColor.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}
