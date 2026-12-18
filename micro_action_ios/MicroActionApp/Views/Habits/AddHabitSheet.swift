import SwiftUI

/// 新建或编辑微习惯弹窗（森系视觉统一升级）
struct AddHabitSheet: View {
    var editingHabit: HabitItem? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var starterStep: String = ""
    @State private var celebrationCue: String = ""
    @State private var selectedRecipe: TinyHabitRecipe? = nil
    @State private var isCoreHabit: Bool = false
    @State private var rhythmKind: HabitRhythmKind = .freeform
    @State private var weeklyTargetCount: Int = 3
    @State private var specificWeekdays: Set<Int> = [2, 4, 6]
    @State private var didChangeRhythm: Bool = false
    @State private var selectedAnchorId: String? = nil
    @State private var isAiShrinking: Bool = false
    @State private var aiShrinkError: String? = nil
    @State private var aiStarterSuggestions: [String] = []
    private enum HabitFormField: Hashable {
        case name
        case starterStep
        case celebrationCue
    }
    @FocusState private var focusedField: HabitFormField?

    private static let weekdayOptions: [(weekday: Int, short: String)] = [
        (2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")
    ]

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    habitNameInputField
                    starterStepCard

                    if editingHabit == nil {
                        recipeInspirationStrip
                    }

                    coreHabitToggleCard
                    rhythmSelectorCard
                    celebrationCueCard
                    anchorLinkSelectorCard
                    submitHabitButton
                }
                .padding(22)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .navigationTitle(editingHabit == nil ? "新习惯" : "编辑习惯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("下一项") {
                        switch focusedField {
                        case .name:
                            focusedField = .starterStep
                        case .starterStep:
                            focusedField = .celebrationCue
                        case .celebrationCue, .none:
                            focusedField = nil
                        }
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    Button("收起") {
                        focusedField = nil
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear { loadHabitDraftIfEditing() }
        }
        .liquidGlassSheet(detents: [.height(490), .large], cornerRadius: 34)
    }

    private var habitNameInputField: some View {
        let isNameFocused = focusedField == .name
        return TextField("想养成什么习惯？", text: $name)
            .font(.system(size: 15.5))
            .focused($focusedField, equals: .name)
            .submitLabel(.done)
            .onSubmit { submitHabit() }
            .padding(14)
            .liquidGlassCard(
                cornerRadius: 16,
                tint: isNameFocused ? BotanicalTheme.secondary : BotanicalTheme.primaryLight,
                interactive: false,
                shadowRadius: 8
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        isNameFocused ? BotanicalTheme.secondary.opacity(0.65) : Color.clear,
                        lineWidth: 1.6
                    )
            )
    }

    private var coreHabitToggleCard: some View {
        Toggle(isOn: $isCoreHabit) {
            HStack(spacing: 8) {
                Image(systemName: isCoreHabit ? "leaf.fill" : "leaf")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isCoreHabit ? BotanicalTheme.primary : BotanicalTheme.textSecondary)
                Text("设为重点习惯")
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textPrimary)
            }
        }
        .tint(Color(hex: 0xD96B27))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassCard(
            cornerRadius: 14,
            tint: isCoreHabit ? Color(hex: 0xD96B27) : BotanicalTheme.primaryLight,
            interactive: false,
            shadowRadius: 6
        )
    }

    private var submitHabitButton: some View {
        Button {
            submitHabit()
        } label: {
            Text(editingHabit == nil ? "添加习惯" : "保存修改")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(BotanicalTheme.secondaryGradient)
                .clipShape(Capsule())
                .shadow(color: BotanicalTheme.secondary.opacity(0.25), radius: 12, y: 5)
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    private func loadHabitDraftIfEditing() {
        if let existing = editingHabit {
            name = existing.name
            starterStep = existing.trimmedStarterStep ?? ""
            celebrationCue = existing.trimmedCelebrationCue ?? ""
            isCoreHabit = existing.isCoreHabit
            if let r = existing.rhythm {
                rhythmKind = r.kind
                weeklyTargetCount = max(1, min(6, r.weeklyTargetCount ?? 3))
                if let days = r.weekdays, !days.isEmpty {
                    specificWeekdays = Set(days)
                }
            }
            selectedAnchorId = appState.boundAnchors(forHabitId: existing.id).first?.id
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            focusedField = .name
        }
    }

    private var rhythmSelectorCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("频率")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text(currentSelectedRhythm.shortSummaryText)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }

            rhythmKindStrip

            if rhythmKind == .weeklyTarget {
                weeklyTargetSelectorRow
            } else if rhythmKind == .specificDays {
                specificDaysSelectorRow
            }

            Text(rhythmKind.subtitle)
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlassCard(
            cornerRadius: 14,
            tint: BotanicalTheme.primaryLight,
            interactive: false,
            shadowRadius: 6
        )
    }

    private var rhythmKindStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(HabitRhythmKind.allCases) { kind in
                    let selected = rhythmKind == kind
                    Button {
                        SensoryFeedbackService.shared.selection()
                        rhythmKind = kind
                        didChangeRhythm = true
                    } label: {
                        Text(kind.rawValue)
                            .font(.system(size: 12.5, weight: selected ? .bold : .medium))
                            .foregroundColor(selected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6.5)
                            .background(selected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var weeklyTargetSelectorRow: some View {
        HStack(spacing: 7) {
            Text("每周目标：")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
            ForEach([2, 3, 4, 5], id: \.self) { cnt in
                let selected = weeklyTargetCount == cnt
                Button {
                    SensoryFeedbackService.shared.selection()
                    weeklyTargetCount = cnt
                    didChangeRhythm = true
                } label: {
                    Text("\(cnt)天")
                        .font(.system(size: 12, weight: selected ? .bold : .medium))
                        .foregroundColor(selected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(selected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    private var specificDaysSelectorRow: some View {
        HStack(spacing: 6) {
            ForEach(Self.weekdayOptions, id: \.weekday) { opt in
                let active = specificWeekdays.contains(opt.weekday)
                Button {
                    SensoryFeedbackService.shared.selection()
                    didChangeRhythm = true
                    if active {
                        if specificWeekdays.count > 1 {
                            specificWeekdays.remove(opt.weekday)
                        }
                    } else {
                        specificWeekdays.insert(opt.weekday)
                    }
                } label: {
                    Text(opt.short)
                        .font(.system(size: 12, weight: active ? .bold : .medium))
                        .foregroundColor(active ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    private var recipeInspirationStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("常用模板（点一下即填）")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Spacer()
                if selectedRecipe != nil {
                    Text("已套用")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(TinyHabitRecipeCatalog.allRecipes) { recipe in
                        recipeChipButton(recipe)
                    }
                }
            }

            if let recipe = selectedRecipe {
                Text("保存时自动关联「\(recipe.anchorCue)」")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.warmInk)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlassCard(cornerRadius: 14, tint: BotanicalTheme.primary, interactive: false, shadowRadius: 6)
    }

    private func recipeChipButton(_ recipe: TinyHabitRecipe) -> some View {
        let isSelected = selectedRecipe?.id == recipe.id
        let fg: Color = isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary
        let subFg: Color = isSelected ? BotanicalTheme.onPrimary.opacity(0.86) : BotanicalTheme.textSecondary
        let bg: Color = isSelected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
        let borderCol: Color = recipe.isMauiHabit && !isSelected ? BotanicalTheme.gold.opacity(0.65) : Color.clear

        return Button {
            SensoryFeedbackService.shared.selection()
            withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                if isSelected {
                    selectedRecipe = nil
                } else {
                    selectedRecipe = recipe
                    name = recipe.title
                    starterStep = recipe.starterStep
                    celebrationCue = recipe.celebrationCue
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(recipe.categoryTag)
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(subFg)
                Text(recipe.title)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(fg)
                    .lineLimit(1)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(borderCol, lineWidth: 1.0))
        }
        .buttonStyle(.plain)
    }

    private var starterStepCard: some View {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasStarter = !starterStep.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                Text("30 秒起步微步")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Spacer()

                if hasStarter {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        starterStep = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(BotanicalTheme.textHint)
                    }
                    .buttonStyle(.plain)
                }

                if proStore.isPro && appState.isAiApiConfigured && !trimmedName.isEmpty {
                    Button {
                        triggerAiShrink()
                    } label: {
                        HStack(spacing: 3) {
                            if isAiShrinking {
                                ProgressView()
                                    .tint(BotanicalTheme.primary)
                                    .scaleEffect(0.65)
                            }
                            Text("AI 缩小")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(BotanicalTheme.primarySoft.opacity(0.9))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isAiShrinking)
                }
            }

            TextField("越简单越好，例如：只穿好运动鞋 / 只读 1 页书", text: $starterStep)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($focusedField, equals: .starterStep)
                .submitLabel(.next)
                .onSubmit { focusedField = .celebrationCue }
                .padding(10)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            if let shrinkErr = aiShrinkError, !shrinkErr.isEmpty {
                Text(shrinkErr)
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.danger)
            }

            if !aiStarterSuggestions.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("点选一个最轻松的起步微步：")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                    ForEach(aiStarterSuggestions, id: \.self) { step in
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            starterStep = step
                            withAnimation(.easeOut(duration: 0.2)) {
                                aiStarterSuggestions = []
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "leaf.fill")
                                    .font(.system(size: 10))
                                    .foregroundColor(BotanicalTheme.primary)
                                Text(step)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 4)
                                Text("采用")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.surface.opacity(0.92))
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
                .background(BotanicalTheme.primarySoft.opacity(0.32))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlassCard(cornerRadius: 14, tint: BotanicalTheme.primary, interactive: false, shadowRadius: 6)
    }

    private func triggerAiShrink() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        if !proStore.isPro {
            appState.presentProPaywall(context: .aiHabitShrink)
            return
        }
        guard appState.requireAiApiConfigured() else { return }
        isAiShrinking = true
        aiShrinkError = nil
        Task {
            do {
                let steps = try await appState.deepSeek.breakdownGoalToMicroSteps(
                    goalTitle: trimmedName,
                    isHabitShrink: true
                )
                await MainActor.run {
                    isAiShrinking = false
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                        aiStarterSuggestions = Array(steps.prefix(3))
                    }
                }
            } catch {
                await MainActor.run {
                    isAiShrinking = false
                    aiShrinkError = error.localizedDescription
                }
            }
        }
    }

    private var celebrationCueCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("做完后的小庆祝")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("选填")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            TextField("做完夸自己一句（如：点头说「不错」）", text: $celebrationCue)
                .font(.system(size: 13))
                .focused($focusedField, equals: .celebrationCue)
                .submitLabel(.done)
                .onSubmit { submitHabit() }
                .padding(10)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlassCard(cornerRadius: 14, tint: BotanicalTheme.gold, interactive: false, shadowRadius: 6)
    }

    private var anchorLinkSelectorCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("接在什么时候做（选填）")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                if selectedAnchorId != nil {
                    Text("已选")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                }
            }

            if appState.anchors.isEmpty {
                Text("暂无日常时刻，可去「锚点」页添加")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(appState.anchors) { anchor in
                            let selected = selectedAnchorId == anchor.id
                            Button {
                                SensoryFeedbackService.shared.selection()
                                selectedAnchorId = selected ? nil : anchor.id
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: anchor.effectiveTriggerTrack == .lifeCue ? "leaf.fill" : "clock.fill")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(anchor.name)
                                        .font(.system(size: 12, weight: selected ? .bold : .medium))
                                        .lineLimit(1)
                                }
                                .foregroundColor(selected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(selected ? BotanicalTheme.anchorAccent : BotanicalTheme.surfaceMuted)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlassCard(
            cornerRadius: 14,
            tint: BotanicalTheme.anchorAccent,
            interactive: false,
            shadowRadius: 6
        )
    }

    private var currentSelectedRhythm: HabitRhythm {
        switch rhythmKind {
        case .freeform: return .freeform
        case .weeklyTarget: return .weekly(weeklyTargetCount)
        case .specificDays: return .specificDays(Array(specificWeekdays))
        case .dailyGentle: return .dailyGentle
        }
    }

    private func submitHabit() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        if let existing = editingHabit {
            appState.updateHabitName(id: existing.id, newName: trimmed)
            appState.updateHabitStarterStep(id: existing.id, starterStep: starterStep)
            appState.updateHabitCelebrationCue(id: existing.id, celebrationCue: celebrationCue)
            appState.setCoreHabit(id: existing.id, value: isCoreHabit)
            if existing.rhythm != nil || didChangeRhythm {
                appState.updateHabitRhythm(id: existing.id, rhythm: currentSelectedRhythm)
            }
            if let oldPrimary = appState.boundAnchors(forHabitId: existing.id).first?.id,
               oldPrimary != selectedAnchorId {
                appState.toggleHabitAnchorBinding(anchorId: oldPrimary, habitId: existing.id)
            }
            if let newAnchorId = selectedAnchorId,
               !appState.boundAnchors(forHabitId: existing.id).contains(where: { $0.id == newAnchorId }) {
                appState.toggleHabitAnchorBinding(anchorId: newAnchorId, habitId: existing.id)
            }
        } else if let recipe = selectedRecipe, selectedAnchorId == nil {
            let customized = TinyHabitRecipe(
                id: recipe.id,
                categoryTag: recipe.categoryTag,
                title: trimmed,
                anchorCue: recipe.anchorCue,
                starterStep: starterStep.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? recipe.starterStep : starterStep,
                celebrationCue: celebrationCue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? recipe.celebrationCue : celebrationCue,
                roughWindow: recipe.roughWindow,
                defaultTime: recipe.defaultTime,
                isMauiHabit: recipe.isMauiHabit,
                storyNote: recipe.storyNote
            )
            _ = appState.addHabitFromRecipe(customized, rhythm: currentSelectedRhythm, isCoreHabit: isCoreHabit)
        } else if let created = appState.addHabit(name: trimmed, isCoreHabit: isCoreHabit, rhythm: currentSelectedRhythm) {
            appState.updateHabitStarterStep(id: created.id, starterStep: starterStep)
            appState.updateHabitCelebrationCue(id: created.id, celebrationCue: celebrationCue)
            if let aid = selectedAnchorId {
                appState.toggleHabitAnchorBinding(anchorId: aid, habitId: created.id)
            }
        }
        dismiss()
    }
}
