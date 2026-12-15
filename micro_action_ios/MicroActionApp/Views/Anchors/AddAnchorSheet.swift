import SwiftUI

/// 新建或编辑时间锚点弹窗（支持每天/工作日/周末/每周/每月周期 + 附加闹钟强提醒）
struct AddAnchorSheet: View {
    var editingAnchor: AnchorItem? = nil

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var triggerTrack: AnchorTriggerTrack = .dualTrack
    @State private var lifeCueAction: String = ""
    @State private var roughWindow: AnchorRoughWindow = AnchorRoughWindow.current()
    @State private var physicalCue: String = ""
    @State private var selectedTime: Date = Calendar.current.date(bySettingHour: 22, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var repeatCycle: AnchorRepeatCycle = .daily
    @State private var weeklyWeekday: Int = Calendar.current.component(.weekday, from: Date())
    @State private var monthlyDay: Int = Calendar.current.component(.day, from: Date())
    @State private var alarmEnabled: Bool = false
    @State private var isPearlAnchor: Bool = false
    @State private var pearlEmotionTag: String = ""
    @State private var pearlCalmStep: String = ""

    private let cueActionExamples = ["刷完牙放下牙杯", "泡好温水/早茶", "合上电脑盖子", "站起身伸懒腰"]

    private let weekdayOptions: [(weekday: Int, short: String)] = [
        (2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")
    ]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("绑定一个自然发生的生活动作或固定时间点，不靠手机提醒也能想起来")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)

                    TextField("锚点名称（例如：晚间洗漱、午后回神、22:00 睡前）", text: $name)
                        .font(.system(size: 15))
                        .submitLabel(.done)
                        .onSubmit { submitAnchor() }
                        .padding(14)
                        .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.anchorAccent, interactive: false, shadowRadius: 8)

                    trackSelectorSection

                    if triggerTrack != .timedClock {
                        lifeCueInputSection
                    }

                    if triggerTrack != .lifeCue {
                        timedClockScheduleSection
                    }

                    submitAnchorButton
                }
                .padding(22)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle(editingAnchor == nil ? "新建锚点" : "编辑锚点")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear { loadEditingAnchorIfNeeded() }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }

    private var trackSelectorSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("触发方式")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textSecondary)

            HStack(spacing: 6) {
                ForEach(AnchorTriggerTrack.allCases) { track in
                    let selected = triggerTrack == track
                    let subtitleText: String = {
                        switch track {
                        case .lifeCue: return "免打扰自然想起"
                        case .dualTrack: return "动作+时间双保险"
                        case .timedClock: return "仅时间弹窗"
                        }
                    }()
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            triggerTrack = track
                        }
                    } label: {
                        VStack(spacing: 2) {
                            Text(track.shortTitle)
                                .font(.system(size: 12.5, weight: .bold))
                            Text(subtitleText)
                                .font(.system(size: 9.5, weight: .medium))
                                .opacity(0.85)
                        }
                        .foregroundColor(selected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(selected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var lifeCueInputSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("生活尾动作与视线提示（开勿扰也记得）")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)

            TextField("刚做完哪件顺手小事之后？（例如：刷完牙放下牙杯）", text: $lifeCueAction)
                .font(.system(size: 14))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.8))

            cueValidationBanner
            pearlAnchorToggleSection
            cueExampleStrip
            roughWindowSelector

            TextField("现实视线提示物（选填，例如：桌面水杯旁放书）", text: $physicalCue)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.8))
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
                        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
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

    private var roughWindowSelector: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("大致时段（小组件将按此时段静默露出）")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)

            HStack(spacing: 6) {
                ForEach(AnchorRoughWindow.allCases) { win in
                    let active = roughWindow == win
                    Button {
                        SensoryFeedbackService.shared.selection()
                        roughWindow = win
                    } label: {
                        Text(win.shortLabel)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(active ? BotanicalTheme.anchorAccent : BotanicalTheme.surfaceMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var timedClockScheduleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            DatePicker("提醒时间", selection: $selectedTime, displayedComponents: .hourAndMinute)
                .tint(BotanicalTheme.primary)
                .padding(14)
                .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)

            repeatCycleCard
            alarmToggleCard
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

    private var alarmToggleCard: some View {
        Toggle(isOn: $alarmEnabled) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: "alarm.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.anchorAccent)
                    Text("附加闹钟强提醒")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                }
                Text("到点开启时效性强提醒并连响 3 次，支持「5 分钟后再响」")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
        }
        .tint(BotanicalTheme.anchorAccent)
        .padding(14)
        .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.anchorAccent, interactive: false, shadowRadius: 6)
    }

    private var submitAnchorButton: some View {
        Button {
            submitAnchor()
        } label: {
            Text(editingAnchor == nil ? "创建锚点" : "保存锚点修改")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
                .shadow(color: BotanicalTheme.primary.opacity(0.25), radius: 12, y: 5)
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .padding(.top, 4)
    }

    private func loadEditingAnchorIfNeeded() {
        guard let existing = editingAnchor else { return }
        name = existing.name
        triggerTrack = existing.effectiveTriggerTrack
        lifeCueAction = existing.trimmedLifeCueAction ?? ""
        roughWindow = existing.inferredRoughWindow ?? AnchorRoughWindow.current()
        physicalCue = existing.trimmedPhysicalCue ?? ""
        repeatCycle = existing.repeatCycle
        weeklyWeekday = existing.weeklyWeekday
        monthlyDay = existing.monthlyDay
        alarmEnabled = existing.alarmEnabled
        isPearlAnchor = existing.effectiveIsPearlAnchor
        pearlEmotionTag = existing.trimmedPearlEmotionTag ?? ""
        if let hm = existing.hourAndMinute,
           let date = Calendar.current.date(bySettingHour: hm.hour, minute: hm.minute, second: 0, of: Date()) {
            selectedTime = date
        }
    }

    private func submitAnchor() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        let timeStr: String = {
            if triggerTrack == .lifeCue {
                return editingAnchor?.triggerTime ?? ""
            }
            return BotanicalTheme.timeHHmmFormatter.string(from: selectedTime)
        }()
        let trimmedCue = lifeCueAction.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPhysical = physicalCue.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveCue: String? = triggerTrack == .timedClock ? nil : (trimmedCue.isEmpty ? nil : trimmedCue)
        let effectiveWindow: AnchorRoughWindow? = triggerTrack == .timedClock ? nil : roughWindow
        let effectivePhysical: String? = trimmedPhysical.isEmpty ? nil : trimmedPhysical

        if var existing = editingAnchor {
            existing.name = trimmed
            existing.triggerTime = timeStr
            existing.repeatCycle = repeatCycle
            existing.weeklyWeekday = weeklyWeekday
            existing.monthlyDay = monthlyDay
            existing.alarmEnabled = triggerTrack == .lifeCue ? false : alarmEnabled
            if existing.alarmEnabled { existing.reminderEnabled = true }
            if triggerTrack == .lifeCue { existing.reminderEnabled = false }
            existing.triggerTrack = triggerTrack
            existing.lifeCueAction = effectiveCue
            existing.roughWindow = effectiveWindow
            existing.physicalCue = effectivePhysical
            existing.isPearlAnchor = isPearlAnchor ? true : nil
            let cleanEmotion = pearlEmotionTag.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.pearlEmotionTag = (isPearlAnchor && !cleanEmotion.isEmpty) ? cleanEmotion : nil
            appState.updateAnchor(existing)
        } else if isPearlAnchor {
            _ = appState.addPearlAnchor(
                name: trimmed,
                emotionTag: pearlEmotionTag,
                lifeCueAction: effectiveCue ?? trimmed,
                calmActionStep: pearlCalmStep,
                createHabit: !pearlCalmStep.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                triggerTrack: triggerTrack,
                triggerTime: timeStr,
                repeatCycle: repeatCycle,
                weeklyWeekday: weeklyWeekday,
                monthlyDay: monthlyDay,
                alarmEnabled: alarmEnabled,
                roughWindow: effectiveWindow,
                physicalCue: effectivePhysical
            )
        } else {
            _ = appState.addAnchor(
                name: trimmed,
                triggerTime: timeStr,
                repeatCycle: repeatCycle,
                weeklyWeekday: weeklyWeekday,
                monthlyDay: monthlyDay,
                alarmEnabled: triggerTrack == .lifeCue ? false : alarmEnabled,
                reminderEnabled: triggerTrack == .lifeCue ? false : true,
                triggerTrack: triggerTrack,
                lifeCueAction: effectiveCue,
                roughWindow: effectiveWindow,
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

    private var pearlAnchorToggleSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: $isPearlAnchor) {
                HStack(spacing: 6) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.info)
                    Text("设为「珍珠锚点」（突发烦躁/刷屏转微步）")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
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
                                if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    name = preset.emotionTag + "转念"
                                }
                                triggerTrack = .lifeCue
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

                TextField("情绪标签（如：被催发慌 / 刷屏停不下）", text: $pearlEmotionTag)
                    .font(.system(size: 12.5))
                    .padding(10)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                if editingAnchor == nil {
                    TextField("顺手转化小微步（如：站起来深呼吸 3 秒去倒水）", text: $pearlCalmStep)
                        .font(.system(size: 12.5))
                        .padding(10)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .padding(.top, 4)
    }
}
