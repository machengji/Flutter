import SwiftUI

enum HabitDeclutterMode: Equatable {
    case due
    case cooling
}

/// 习惯轻装整理台面板（福格三要素 M/A/P + 30 秒起步微步 + 绑定生活锚点 + 弹性滋养节奏，每批 5 条，严禁展示总分母）
struct HabitDeclutterPanel: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @Binding var mode: HabitDeclutterMode
    @Binding var feedbackBanner: String?
    let dismissInputsSignal: Int

    @State private var batchIds: [String] = []
    @State private var handledIds: Set<String> = []
    @State private var activeHabitId: String? = nil

    @State private var isEditingMiniTitle: Bool = false
    @State private var miniTitleDraft: String = ""
    @State private var starterDraft: String = ""
    @State private var showRhythmPicker: Bool = false
    @State private var showHibernateConfirm: Bool = false
    @State private var lowMotivationBranchHabitId: String? = nil

    @State private var isAiShrinking: Bool = false
    @State private var aiShrinkError: String? = nil
    @State private var aiStarterSuggestions: [String] = []

    @FocusState private var isMiniTitleFocused: Bool
    @FocusState private var isStarterFocused: Bool

    private let maxBatchSize = 5

    private var liveBatchHabits: [HabitItem] {
        let lookup = Dictionary(uniqueKeysWithValues: appState.activeHabits.map { ($0.id, $0) })
        return batchIds.compactMap { id in
            guard !handledIds.contains(id), let habit = lookup[id] else { return nil }
            return habit
        }
    }

    private var coolingHabits: [HabitItem] {
        appState.declutterCoolingHabits().filter { !handledIds.contains($0.id) }
    }

    /// 锁定当前正在整理的习惯 ID：原地标动机、改小标题、写 30 秒起步微步、绑锚点或调轻节奏时卡片保持不动
    private var currentHabit: HabitItem? {
        if mode == .due {
            if let activeId = activeHabitId,
               !handledIds.contains(activeId),
               let live = appState.activeHabits.first(where: { $0.id == activeId }) {
                return live
            }
            return liveBatchHabits.first
        } else {
            if let activeId = activeHabitId,
               !handledIds.contains(activeId),
               let live = coolingHabits.first(where: { $0.id == activeId }) {
                return live
            }
            return coolingHabits.first
        }
    }

    private var batchProgressTuple: (current: Int, total: Int)? {
        guard mode == .due, !batchIds.isEmpty, let habit = currentHabit else { return nil }
        guard let idx = batchIds.firstIndex(of: habit.id) else { return nil }
        return (idx + 1, batchIds.count)
    }

    var body: some View {
        Group {
            if let habit = currentHabit {
                declutterCard(for: habit)
            } else {
                emptyDeclutterState
            }
        }
        .onAppear {
            syncQueueForCurrentMode()
        }
        .onChange(of: mode) { _ in
            syncQueueForCurrentMode()
        }
        .onChange(of: dismissInputsSignal) { _ in
            dismissInputs()
        }
    }

    // MARK: - 极简两步渐进习惯整理卡

    private func declutterCard(for habit: HabitItem) -> some View {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let addedDays = max(0, Int((nowMs - habit.createTime) / 86_400_000))
        let boundAnchors = appState.boundAnchors(forHabitId: habit.id)
        let breakdown = appState.habitFoggScoreBreakdown(for: habit)
        let isPositiveMotivation = (habit.motivationLevel == .strong || habit.motivationLevel == .medium)

        return VStack(alignment: .leading, spacing: 18) {
            cardMetaHeader(habit: habit, addedDays: addedDays, breakdown: breakdown)

            cardTitleArea(habit: habit, allowTitleEdit: isPositiveMotivation)

            motivationSelectorRow(habit: habit)

            if isPositiveMotivation {
                VStack(alignment: .leading, spacing: 16) {
                    Divider().opacity(0.35)

                    shrinkActionSection(habit: habit)

                    anchorBindingRow(habit: habit, boundAnchors: boundAnchors)

                    rhythmInlineSection(habit: habit)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Divider().opacity(0.35)

            cardFooterActions(habit: habit, breakdown: breakdown, isPositiveMotivation: isPositiveMotivation)
        }
        .padding(22)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
        )
        .id(habit.id)
        .transition(.asymmetric(
            insertion: .opacity.combined(with: .move(edge: .trailing)),
            removal: .opacity.combined(with: .move(edge: .leading))
        ))
    }

    private func cardMetaHeader(
        habit: HabitItem,
        addedDays: Int,
        breakdown: HabitFoggScoreBreakdown
    ) -> some View {
        HStack(spacing: 6) {
            Text(addedDays == 0 ? "今天创建" : "\(addedDays) 天前")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())

            Text(habit.rhythmDisplayLabel)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())

            if habit.isCoreHabit {
                Text("核心")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
            }

            if mode == .cooling {
                Text("\(appState.declutterCooldownDays(for: habit))天复检")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
            }

            Spacer()

            FoggTriadStatusPill(habitBreakdown: breakdown, showWhenAllOff: true)

            if let progress = batchProgressTuple, progress.total > 1 {
                Text("\(progress.current)/\(progress.total)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textHint)
            }
        }
    }

    private func cardTitleArea(habit: HabitItem, allowTitleEdit: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if isEditingMiniTitle {
                HStack(spacing: 8) {
                    TextField("改一个更轻的小版本…", text: $miniTitleDraft)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .focused($isMiniTitleFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            commitMiniTitle(habitId: habit.id)
                        }

                    Button("保存") {
                        commitMiniTitle(habitId: habit.id)
                    }
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primary)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)

                    Button("取消") {
                        isEditingMiniTitle = false
                        isMiniTitleFocused = false
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(BotanicalTheme.primary.opacity(0.32), lineWidth: 1)
                )
            } else {
                Text(habit.name)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, allowTitleEdit ? 0 : 6)
            }

            if let original = habit.originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !original.isEmpty,
               original != habit.name {
                Text("曾写下：\(original)")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            if let starter = habit.trimmedStarterStep {
                Text("30 秒起步：\(starter)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .lineLimit(2)
            }

            if habit.totalDays > 0 {
                Text("已温柔滋养 \(habit.totalDays) 次")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
        }
    }

    private func motivationSelectorRow(habit: HabitItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("现在有多想养？")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textSecondary)

            HStack(spacing: 9) {
                ForEach(PlanMotivationLevel.allCases) { level in
                    let isSelected = habit.motivationLevel == level
                    Button {
                        handleSelectMotivation(level, for: habit)
                    } label: {
                        Text(level.label)
                            .font(.system(size: 13.5, weight: isSelected ? .bold : .semibold))
                            .foregroundColor(
                                isSelected
                                    ? BotanicalTheme.onPrimary
                                    : (level == .strong ? BotanicalTheme.primaryDark : BotanicalTheme.textPrimary)
                            )
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(
                                isSelected
                                    ? (level == .low ? BotanicalTheme.textSecondary : BotanicalTheme.primary)
                                    : BotanicalTheme.surfaceMuted
                            )
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(
                                    isSelected ? Color.clear : BotanicalTheme.border,
                                    lineWidth: 0.85
                                )
                            )
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
            }

            if lowMotivationBranchHabitId == habit.id {
                lowMotivationBranchHabitCard(habit: habit)
            }
        }
    }

    private func lowMotivationBranchHabitCard(habit: HabitItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("先轻声分流一下：是真的不需要，还是看着偏重有点发怵？")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)

            HStack(spacing: 8) {
                Button("真不需要 · 14 天后看") {
                    SensoryFeedbackService.shared.selection()
                    appState.handleLowMotivationBranchForHabit(habitId: habit.id, choice: .trueDisinterest)
                    lowMotivationBranchHabitId = nil
                    advanceAfterAction(habitId: habit.id, banner: "「\(habit.name)」已标无感，14 天后再复检")
                }
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(BotanicalTheme.surface)
                .clipShape(Capsule())
                .buttonStyle(.plain)

                Button("其实是太重 · 缩到 30 秒") {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        lowMotivationBranchHabitId = nil
                        activeHabitId = habit.id
                        appState.handleLowMotivationBranchForHabit(habitId: habit.id, choice: .hiddenFearTooBig)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                        isStarterFocused = true
                    }
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.onPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(BotanicalTheme.primary)
                .clipShape(Capsule())
                .buttonStyle(.plain)
            }
        }
        .padding(11)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.85))
    }

    // MARK: - Step 2：原地展开缩步 + 绑定生活锚点 + 轻调滋养节奏

    private func shrinkActionSection(habit: HabitItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            shrinkHeaderRow(habit: habit)

            shrinkStarterInputRow(habit: habit)

            if let shrinkErr = aiShrinkError, !shrinkErr.isEmpty {
                Text(shrinkErr)
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.danger)
            }

            if !aiStarterSuggestions.isEmpty {
                shrinkAiSuggestionsBox(habit: habit)
            }
        }
        .onAppear {
            syncStarterDraft(from: habit)
        }
        .onChange(of: habit.id) { _ in
            syncStarterDraft(from: habit)
        }
    }

    private func shrinkHeaderRow(habit: HabitItem) -> some View {
        HStack(spacing: 8) {
            Text("缩减行动量")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            Spacer()

            if !isEditingMiniTitle {
                Button {
                    SensoryFeedbackService.shared.selection()
                    activeHabitId = habit.id
                    miniTitleDraft = habit.name
                    isEditingMiniTitle = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                        isMiniTitleFocused = true
                    }
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: "scissors")
                            .font(.system(size: 10, weight: .bold))
                        Text("改小标题")
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            Button {
                SensoryFeedbackService.shared.selection()
                activeHabitId = habit.id
                let next: Bool? = (habit.actionAbilityTiny == true) ? nil : true
                appState.updateHabitAbilityTiny(id: habit.id, isTiny: next)
            } label: {
                let isTiny = (habit.actionAbilityTiny == true)
                Text("已经很小了")
                    .font(.system(size: 11.5, weight: isTiny ? .bold : .semibold))
                    .foregroundColor(isTiny ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(isTiny ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private func shrinkStarterInputRow(habit: HabitItem) -> some View {
        let trimmedStarter = starterDraft.trimmingCharacters(in: .whitespacesAndNewlines)

        return HStack(spacing: 8) {
            Image(systemName: "plus")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)

            TextField(
                habit.trimmedStarterStep == nil ? "写 1 个 30 秒起步微步，回车即存…" : "修改 30 秒起步微步…",
                text: $starterDraft
            )
            .font(.system(size: 13))
            .foregroundColor(BotanicalTheme.textPrimary)
            .focused($isStarterFocused)
            .submitLabel(.done)
            .onSubmit {
                commitStarterStep(habitId: habit.id)
            }

            if !trimmedStarter.isEmpty && trimmedStarter != (habit.trimmedStarterStep ?? "") {
                Button("存入") {
                    commitStarterStep(habitId: habit.id)
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)
                .buttonStyle(.plain)
            } else if proStore.isPro && appState.isAiApiConfigured && trimmedStarter.isEmpty {
                Button {
                    triggerAiShrink(for: habit)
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
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isAiShrinking)
            }

            if habit.trimmedStarterStep != nil {
                Button {
                    SensoryFeedbackService.shared.selection()
                    activeHabitId = habit.id
                    starterDraft = ""
                    appState.updateHabitStarterStep(id: habit.id, starterStep: nil, markReviewed: true)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 38)
        .background(BotanicalTheme.surfaceMuted)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func shrinkAiSuggestionsBox(habit: HabitItem) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("点选一个最轻松的起步微步：")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)

            ForEach(aiStarterSuggestions, id: \.self) { step in
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    activeHabitId = habit.id
                    appState.updateHabitStarterStep(id: habit.id, starterStep: step, markReviewed: true)
                    starterDraft = step
                    feedbackBanner = "已写下 30 秒起步微步「\(step)」"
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
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(BotanicalTheme.primarySoft.opacity(0.35))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func anchorBindingRow(habit: HabitItem, boundAnchors: [AnchorItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("绑定生活锚点")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                if boundAnchors.isEmpty {
                    Text("选填")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textHint)
                }
            }

            if appState.anchors.isEmpty {
                Text("还没有生活锚点，可先在「锚点」页添加日常时刻。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(appState.anchors) { anchor in
                            let isBound = anchor.habitIds.contains(habit.id)
                            Button {
                                SensoryFeedbackService.shared.selection()
                                activeHabitId = habit.id
                                appState.toggleHabitAnchorBinding(anchorId: anchor.id, habitId: habit.id)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: isBound ? "checkmark.circle.fill" : (anchor.effectiveTriggerTrack == .lifeCue ? "leaf" : "clock"))
                                        .font(.system(size: 11, weight: .semibold))
                                    Text("\(anchor.displayTriggerBadge) \(anchor.trimmedLifeCueAction ?? anchor.name)")
                                        .font(.system(size: 12, weight: isBound ? .bold : .medium))
                                        .lineLimit(1)
                                }
                                .foregroundColor(isBound ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(isBound ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let primaryAnchor = boundAnchors.first {
                    HStack(spacing: 6) {
                        Image(systemName: "link.circle.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.anchorAccent)
                        Text(appState.foggFormulaText(for: habit, anchor: primaryAnchor))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.warmBg.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    private func rhythmInlineSection(habit: HabitItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("滋养节奏")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text(habit.rhythmDisplayLabel)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }

            rhythmOptionsStrip(for: habit)
        }
    }

    private func rhythmOptionsStrip(for habit: HabitItem) -> some View {
        let presets: [(label: String, rhythm: HabitRhythm)] = [
            ("随心", .freeform),
            ("每周 2 天", .weekly(2)),
            ("每周 3 天", .weekly(3)),
            ("工作日", .specificDays([2, 3, 4, 5, 6])),
            ("周末", .specificDays([7, 1])),
            ("每日轻润", .dailyGentle)
        ]

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(presets, id: \.label) { preset in
                    let isSelected = (habit.rhythm ?? .freeform) == preset.rhythm
                    Button {
                        SensoryFeedbackService.shared.selection()
                        activeHabitId = habit.id
                        appState.updateHabitRhythm(id: habit.id, rhythm: preset.rhythm)
                        feedbackBanner = "「\(habit.name)」已调整为\(preset.label)"
                    } label: {
                        Text(preset.label)
                            .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                            .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 底部去向操作（先养着 / 调轻节奏 / 先休眠）

    private func cardFooterActions(
        habit: HabitItem,
        breakdown: HabitFoggScoreBreakdown,
        isPositiveMotivation: Bool
    ) -> some View {
        VStack(spacing: 10) {
            if showRhythmPicker && !isPositiveMotivation {
                rhythmOptionsStrip(for: habit)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if showHibernateConfirm {
                Button {
                    confirmHibernateHabit(habit)
                } label: {
                    Text("确认去林间休眠 · 随时可唤醒")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 1))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                .transition(.opacity)
            }

            if isPositiveMotivation {
                positiveFooterActions(habit: habit, breakdown: breakdown)
            } else {
                neutralFooterActions(habit: habit)
            }
        }
    }

    @ViewBuilder
    private func positiveFooterActions(habit: HabitItem, breakdown: HabitFoggScoreBreakdown) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.markHabitDeclutterReviewed(id: habit.id)
            let cooldown = appState.declutterCooldownDays(for: habit)
            advanceAfterAction(habitId: habit.id, banner: "已记好「\(habit.name)」，\(cooldown) 天后再复检")
        } label: {
            HStack(spacing: 8) {
                Text("记好了，下一张")
                    .font(.system(size: 14.5, weight: .bold))
                if breakdown.hasAnyFoggSignal {
                    FoggTriadStatusPill(
                        habitBreakdown: breakdown,
                        compact: true,
                        showWhenAllOff: false,
                        onDarkSurface: true
                    )
                }
            }
            .foregroundColor(BotanicalTheme.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(BotanicalTheme.primaryGradient)
            .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

        HStack(spacing: 22) {
            Button("先养着") {
                SensoryFeedbackService.shared.selection()
                appState.markHabitDeclutterReviewed(id: habit.id)
                advanceAfterAction(habitId: habit.id, banner: "「\(habit.name)」先养着，7 天后再看")
            }
            .foregroundColor(BotanicalTheme.textSecondary)

            Button("先休眠") {
                SensoryFeedbackService.shared.lightTap()
                if showHibernateConfirm {
                    confirmHibernateHabit(habit)
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showHibernateConfirm = true
                    }
                }
            }
            .foregroundColor(BotanicalTheme.warmInk)
        }
        .font(.system(size: 12.5, weight: .semibold))
        .buttonStyle(.plain)
        .padding(.top, 2)
    }

    private func neutralFooterActions(habit: HabitItem) -> some View {
        HStack(spacing: 8) {
            Button {
                SensoryFeedbackService.shared.selection()
                appState.markHabitDeclutterReviewed(id: habit.id)
                advanceAfterAction(habitId: habit.id, banner: "「\(habit.name)」先养着，7 天后再看")
            } label: {
                Text("先养着")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                SensoryFeedbackService.shared.selection()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    showRhythmPicker.toggle()
                    showHibernateConfirm = false
                }
            } label: {
                Text("调轻节奏")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                SensoryFeedbackService.shared.lightTap()
                if showHibernateConfirm {
                    confirmHibernateHabit(habit)
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showHibernateConfirm = true
                        showRhythmPicker = false
                    }
                }
            } label: {
                Text("先休眠")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 小批次收工态（绝不展示总分母）

    private var emptyDeclutterState: some View {
        let nextDueExists = !appState.declutterDueHabits().isEmpty
        let coolingCount = appState.declutterCoolingHabits().count

        return VStack(spacing: 10) {
            Image("CanopyEmptyArchive")
                .resizable()
                .scaledToFit()
                .frame(width: 78, height: 78)

            Text(mode == .cooling ? "暂时没有可改标的习惯" : "这一小批习惯已经理清啦")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)

            Text(
                mode == .cooling
                    ? (coolingCount > 0 ? "本轮已整理过的习惯都看过啦，可再看一遍或回待整理队列。" : "暂时没有冷却中的已整理习惯。")
                    : "标记过的习惯会按「很想做 3 天 / 有点想 7 天 / 无感 14 天」自动冷却，不再反复堆满屏幕。"
            )
            .font(.system(size: 12.5))
            .foregroundColor(BotanicalTheme.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)

            emptyActionButtons(nextDueExists: nextDueExists, coolingCount: coolingCount)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 14)
        .background(BotanicalTheme.surface.opacity(0.86))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func emptyActionButtons(nextDueExists: Bool, coolingCount: Int) -> some View {
        HStack(spacing: 10) {
            if mode == .cooling && coolingCount > 0 {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        syncQueueForCurrentMode()
                        feedbackBanner = nil
                    }
                } label: {
                    Text("再看一遍")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            if nextDueExists {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        mode = .due
                        loadFreshDueBatch()
                        feedbackBanner = nil
                    }
                } label: {
                    Text("再来 5 条")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            } else if mode == .cooling {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        mode = .due
                        feedbackBanner = nil
                    }
                } label: {
                    Text("回待整理")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            if mode == .due && coolingCount > 0 {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        mode = .cooling
                        feedbackBanner = nil
                    }
                } label: {
                    Text("查看已整理")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 交互状态管理

    private func syncQueueForCurrentMode() {
        dismissInputs()
        if mode == .due {
            loadFreshDueBatch()
        } else {
            handledIds.removeAll()
            activeHabitId = appState.declutterCoolingHabits().first?.id
            resetCardTransientState()
        }
    }

    private func loadFreshDueBatch() {
        handledIds.removeAll()
        batchIds = Array(appState.declutterDueHabits().prefix(maxBatchSize).map(\.id))
        activeHabitId = batchIds.first
        resetCardTransientState()
    }

    private func syncStarterDraft(from habit: HabitItem) {
        starterDraft = habit.trimmedStarterStep ?? ""
    }

    private func handleSelectMotivation(_ level: PlanMotivationLevel, for habit: HabitItem) {
        SensoryFeedbackService.shared.selection()
        if level == .low {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                activeHabitId = habit.id
                showHibernateConfirm = false
                lowMotivationBranchHabitId = (lowMotivationBranchHabitId == habit.id) ? nil : habit.id
            }
        } else {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                activeHabitId = habit.id
                showHibernateConfirm = false
                lowMotivationBranchHabitId = nil
                let next: PlanMotivationLevel? = (habit.motivationLevel == level) ? nil : level
                appState.updateHabitMotivation(id: habit.id, level: next)
            }
        }
    }

    private func commitMiniTitle(habitId: String) {
        activeHabitId = habitId
        let trimmed = miniTitleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let currentName = appState.habits.first(where: { $0.id == habitId })?.name
        if !trimmed.isEmpty && trimmed != currentName {
            appState.applyHabitWarmthDowngrade(habitId: habitId, newMiniName: trimmed)
            SensoryFeedbackService.shared.lightTap()
            feedbackBanner = "已改小为「\(trimmed)」"
        }
        isEditingMiniTitle = false
        isMiniTitleFocused = false
    }

    private func commitStarterStep(habitId: String) {
        activeHabitId = habitId
        let trimmed = starterDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        appState.updateHabitStarterStep(id: habitId, starterStep: trimmed, markReviewed: true)
        SensoryFeedbackService.shared.lightTap()
        isStarterFocused = false
        UIApplication.shared.dismissKeyboard()
        feedbackBanner = "已写下 30 秒起步微步「\(trimmed)」"
    }

    private func confirmHibernateHabit(_ habit: HabitItem) {
        SensoryFeedbackService.shared.lightTap()
        appState.hibernateHabitFromDeclutter(id: habit.id)
        advanceAfterAction(habitId: habit.id, banner: "「\(habit.name)」已去林间休眠养根，随时可唤醒")
    }

    private func advanceAfterAction(habitId: String, banner: String) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            handledIds.insert(habitId)
            activeHabitId = (mode == .due) ? liveBatchHabits.first?.id : coolingHabits.first?.id
            resetCardTransientState()
            feedbackBanner = banner
        }
    }

    private func resetCardTransientState() {
        showRhythmPicker = false
        showHibernateConfirm = false
        lowMotivationBranchHabitId = nil
        isEditingMiniTitle = false
        miniTitleDraft = ""
        isAiShrinking = false
        aiShrinkError = nil
        aiStarterSuggestions = []
        isMiniTitleFocused = false
        isStarterFocused = false
        if let habit = currentHabit {
            starterDraft = habit.trimmedStarterStep ?? ""
        } else {
            starterDraft = ""
        }
    }

    private func dismissInputs() {
        isMiniTitleFocused = false
        isStarterFocused = false
        UIApplication.shared.dismissKeyboard()
    }

    private func triggerAiShrink(for habit: HabitItem) {
        if !proStore.isPro {
            appState.presentProPaywall(context: .aiHabitShrink)
            return
        }
        guard appState.requireAiApiConfigured() else { return }
        let targetHabitId = habit.id
        isAiShrinking = true
        aiShrinkError = nil
        Task {
            do {
                let steps = try await appState.previewAiHabitStarterSteps(habitId: targetHabitId)
                await MainActor.run {
                    guard currentHabit?.id == targetHabitId else { return }
                    isAiShrinking = false
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                        aiStarterSuggestions = Array(steps.prefix(3))
                    }
                }
            } catch {
                await MainActor.run {
                    guard currentHabit?.id == targetHabitId else { return }
                    isAiShrinking = false
                    aiShrinkError = error.localizedDescription
                }
            }
        }
    }
}
