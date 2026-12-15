import SwiftUI

/// 新建或编辑微习惯弹窗（森系视觉统一升级）
struct AddHabitSheet: View {
    var editingHabit: HabitItem? = nil

    @EnvironmentObject private var appState: AppState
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
    @FocusState private var isFocused: Bool

    private static let weekdayOptions: [(weekday: Int, short: String)] = [
        (2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")
    ]

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("写下一个低阻力、按自己节奏滋养的微习惯")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)

                    habitNameInputField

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
            .liquidSheetCanvasBackground()
            .navigationTitle(editingHabit == nil ? "新习惯" : "编辑习惯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear { loadHabitDraftIfEditing() }
        }
        .liquidGlassSheet(detents: [.height(490), .large], cornerRadius: 34)
    }

    private var habitNameInputField: some View {
        TextField("输入你的习惯...", text: $name)
            .font(.system(size: 15.5))
            .focused($isFocused)
            .submitLabel(.done)
            .onSubmit { submitHabit() }
            .padding(14)
            .liquidGlassCard(
                cornerRadius: 16,
                tint: isFocused ? BotanicalTheme.secondary : BotanicalTheme.primaryLight,
                interactive: false,
                shadowRadius: 8
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        isFocused ? BotanicalTheme.secondary.opacity(0.65) : Color.clear,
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
                Text("设为核心习惯（优先照看）")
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
            Text(editingHabit == nil ? "创建微习惯" : "保存修改")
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
            isFocused = true
        }
    }

    private var rhythmSelectorCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("滋养节奏")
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
                Text("本土微习惯配方（含毛伊习惯 · 点一下即填）")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Spacer()
                if selectedRecipe != nil {
                    Text("已套用配方")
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
                Text("推荐生活尾动作 A：\(recipe.anchorCue)（保存时若未另选锚点，将自动一并建好）")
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
                Text(recipe.isMauiHabit ? "福格毛伊习惯" : recipe.categoryTag)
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

    private var celebrationCueCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("ABC 配方补齐：微步 + 即刻庆祝 (B → C)")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("选填")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            TextField("30 秒起步微步 B（如：只清洁 1 颗牙）", text: $starterStep)
                .font(.system(size: 13))
                .padding(10)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            TextField("做完瞬间小庆祝 C（如：微笑点头「太棒了」）", text: $celebrationCue)
                .font(.system(size: 13))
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
                Text("绑定到生活锚点（可选）")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                if selectedAnchorId != nil {
                    Text("已设福格提示")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                }
            }

            if appState.anchors.isEmpty {
                Text("还没有锚点，保存后可在习惯卡片或「锚点」页随时绑上生活尾动作")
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
                                    Text(anchor.trimmedLifeCueAction ?? anchor.name)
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
