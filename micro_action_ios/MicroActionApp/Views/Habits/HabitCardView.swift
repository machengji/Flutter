import SwiftUI

/// 单条微习惯卡片（完整复刻原版 HabitCard 溪流青碧视觉、50x50 彩蝶蜕变打卡框与内嵌浅青操作托盘）
struct HabitCardView: View {
    let habit: HabitItem
    let isExpanded: Bool
    let onTap: () -> Void
    let onEdit: () -> Void
    var onStarterInputFocused: (() -> Void)? = nil
    var onQuickBindAnchor: (() -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @State private var showDeleteConfirm: Bool = false
    @State private var starterDraft: String = ""
    @State private var isAiShrinking: Bool = false
    @State private var aiShrinkError: String? = nil
    @State private var aiStarterSuggestions: [String] = []
    @State private var showAnchorBindDrawer: Bool = false
    @State private var showCreateAnchorForHabit: Bool = false
    @State private var knownAnchorIdsBeforeCreate: Set<String> = []
    @State private var showPAMTroubleshoot: Bool = false
    @State private var showGrowthSheet: Bool = false
    @State private var showBuiltinGuide: Bool = false
    @FocusState private var isStarterInputFocused: Bool

    private var isStopped: Bool { habit.status == .stopped }
    private var dailyState: HabitDailyState { habit.dailyState() }
    private var lastCompleteTime: Int64 { appState.lastCheckMs(for: habit) }
    private var todayCount: Int { appState.todayCheckCount(for: habit) }
    private var isLowEnergy: Bool { appState.dailyEnergyLevel == .low }
    private var plainRhythmLabel: String {
        switch habit.rhythm?.kind {
        case .none, .freeform: return "不限频次"
        case .dailyGentle: return "每天一次"
        case .weeklyTarget, .specificDays: return habit.rhythmDisplayLabel
        }
    }
    private var checkAccessibilityLabel: String {
        switch dailyState {
        case .dormant:
            return "\(habit.name)（已停用）"
        case .checkedToday:
            return "再次打卡 \(habit.name)"
        case .restingToday:
            return "取消休息并打卡 \(habit.name)"
        case .cycleSatisfied:
            return "本周目标已完成，再次打卡 \(habit.name)"
        case .offSchedule:
            return "今日非预定日，仍可顺手打卡 \(habit.name)"
        case .availableToday:
            return "打卡 \(habit.name)"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let boundAnchors = appState.boundAnchors(forHabitId: habit.id)
            let primaryCueLabel = boundAnchors.first?.trimmedLifeCueAction
            let primaryAnchorName = boundAnchors.first?.name
            let foggInfo = appState.habitFoggScoreBreakdown(for: habit)
            HabitCollapsedRowHeader(
                habit: habit,
                lastCompleteTime: lastCompleteTime,
                todayCount: todayCount,
                isExpanded: isExpanded,
                isLowEnergy: isLowEnergy,
                primaryAnchorCue: primaryCueLabel,
                primaryAnchorName: primaryAnchorName,
                foggBreakdown: (!isStopped && foggInfo.hasAnyFoggSignal) ? foggInfo : nil,
                showQuickBindAnchorPill: (!isStopped && boundAnchors.isEmpty && onQuickBindAnchor != nil),
                onQuickBindAnchor: onQuickBindAnchor,
                onCheck: {
                    SensoryFeedbackService.shared.lightTap()
                    Task {
                        await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
                    }
                },
                onTap: onTap
            )
            .equatable()

            // 无框一体式快捷操作延展区（基石习惯展开仍展示原理说明，并支持取消置顶、移出核心、停用或删除）
            if isExpanded {
                VStack(spacing: 8) {
                    Rectangle()
                        .fill(BotanicalTheme.primary.opacity(0.08))
                        .frame(height: 0.6)

                    if let guide = habit.builtinGuideText {
                        VStack(alignment: .leading, spacing: 5) {
                            Button {
                                withAnimation(.easeOut(duration: 0.18)) {
                                    showBuiltinGuide.toggle()
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "book.pages.fill")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(BotanicalTheme.warmInk)
                                    Text("为什么做这个")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundColor(BotanicalTheme.warmInk)
                                    Spacer()
                                    Image(systemName: showBuiltinGuide ? "chevron.up" : "chevron.down")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(BotanicalTheme.textHint)
                                }
                            }
                            .buttonStyle(CardPressButtonStyle())

                            if showBuiltinGuide {
                                Text(guide)
                                    .font(.system(size: 12))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .lineSpacing(3)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.warmBg.opacity(0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }

                    if let orig = habit.originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !orig.isEmpty, orig != habit.name {
                        Text("原版：\(orig)")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textHint)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if !isStopped {
                        // 第 1 块：C 位「30 秒起步微步」区（清晰标题 + 直接改 + AI 缩小）
                        starterStepEditorBlock(isDraftDirty: starterDraft.trimmingCharacters(in: .whitespacesAndNewlines) != (habit.trimmedStarterStep ?? ""))

                        // 第 2 块：单行「接在什么时候做」锚点条
                        habitAnchorFormulaCard(boundAnchors: boundAnchors)
                    }

                    // 第 3 块：底部清晰带字操作按钮（4 枚常用 / 停用态 3 枚）
                    bottomLabeledActionRow(resting: dailyState == .restingToday)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                .transition(
                    .asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.18).delay(0.05)),
                        removal: .opacity.animation(.easeOut(duration: 0.09))
                    )
                )
            }
        }
        .focusIslandCard(
            habit.isCoreHabit && !isStopped,
            cornerRadius: 19,
            tint: BotanicalTheme.habitAccent
        )
        .contextMenu {
            if !isStopped {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    Task {
                        await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
                    }
                } label: {
                    Label("打卡", systemImage: "checkmark.circle")
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    _ = appState.toggleHabitRestToday(id: habit.id)
                } label: {
                    Label(dailyState == .restingToday ? "取消休息" : "今天休息", systemImage: dailyState == .restingToday ? "sun.max" : "moon.zzz")
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.toggleCoreHabit(id: habit.id)
                } label: {
                    Label(habit.isCoreHabit ? "取消核心习惯" : "设为核心习惯", systemImage: habit.isCoreHabit ? "leaf" : "leaf.fill")
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.togglePinHabit(id: habit.id)
                } label: {
                    Label(habit.isPinned ? "取消置顶" : "置顶习惯", systemImage: habit.isPinned ? "pin.slash" : "pin")
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    showPAMTroubleshoot = true
                } label: {
                    Label("卡住了？找原因", systemImage: "wrench.and.screwdriver")
                }

                if habit.isReadyForGentleGrowth {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        showGrowthSheet = true
                    } label: {
                        Label("习惯加一点", systemImage: "arrow.triangle.branch")
                    }
                }
            }

            Button {
                SensoryFeedbackService.shared.selection()
                onEdit()
            } label: {
                Label("编辑习惯", systemImage: "pencil")
            }

            Button {
                SensoryFeedbackService.shared.selection()
                appState.toggleHabitStatus(id: habit.id)
            } label: {
                Label(isStopped ? "重新启用" : "暂停习惯", systemImage: isStopped ? "play.fill" : "pause.fill")
            }

            Divider()

            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Label("删除习惯", systemImage: "trash")
            }
        }
        .alert("确认删除习惯？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                appState.deleteHabit(id: habit.id)
            }
        } message: {
            Text("确定要删除「\(habit.name)」及历史打卡记录吗？此操作不可撤销。")
        }
        .sheet(isPresented: $showCreateAnchorForHabit, onDismiss: {
            if let newlyCreated = appState.anchors.first(where: { !knownAnchorIdsBeforeCreate.contains($0.id) }) {
                let alreadyBound = appState.boundAnchors(forHabitId: habit.id).contains(where: { $0.id == newlyCreated.id })
                if !alreadyBound {
                    appState.toggleHabitAnchorBinding(anchorId: newlyCreated.id, habitId: habit.id)
                }
            }
            knownAnchorIdsBeforeCreate = []
        }) {
            AddAnchorSheet()
        }
        .sheet(isPresented: $showPAMTroubleshoot) {
            PAMTroubleshootSheet(target: .habit(habitId: habit.id))
        }
        .sheet(isPresented: $showGrowthSheet) {
            HabitGentleGrowthSheet(habit: habit)
        }
    }

    private func starterStepEditorBlock(isDraftDirty: Bool) -> some View {
        let trimmedDraft = starterDraft.trimmingCharacters(in: .whitespacesAndNewlines)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.right.and.arrow.up.left")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                Text("30 秒起步微步")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Spacer()

                if habit.trimmedStarterStep != nil {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        starterDraft = ""
                        appState.updateHabitStarterStep(id: habit.id, starterStep: nil)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(BotanicalTheme.textHint)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(CardPressButtonStyle())
                    .accessibilityLabel("清除起步微步")
                }

                if proStore.isPro && appState.isAiApiConfigured {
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
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.primarySoft.opacity(0.85))
                        .clipShape(Capsule())
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CardPressButtonStyle())
                    .disabled(isAiShrinking)
                }
            }

            HStack(spacing: 6) {
                TextField(
                    "写下只需 30 秒就能开始的小动作",
                    text: $starterDraft
                )
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($isStarterInputFocused)
                .onChange(of: isStarterInputFocused) { focused in
                    if focused {
                        onStarterInputFocused?()
                    }
                }
                .submitLabel(.done)
                .onSubmit { saveStarterDraft() }

                if isDraftDirty && !trimmedDraft.isEmpty {
                    Button {
                        saveStarterDraft()
                    } label: {
                        Text("保存")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4.5)
                            .background(BotanicalTheme.primary)
                            .clipShape(Capsule())
                            .frame(minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(CardPressButtonStyle())
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 38)
            .background(BotanicalTheme.surface.opacity(0.95))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
            )

            if let baseline = habit.trimmedGentleBaselineStep {
                Text("累时保底：\(baseline)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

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
                            appState.updateHabitStarterStep(id: habit.id, starterStep: step)
                            starterDraft = step
                            withAnimation(.easeOut(duration: 0.2)) {
                                aiStarterSuggestions = []
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "leaf.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(BotanicalTheme.primary)
                                Text(step)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 4)
                                Text("采用")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.surface.opacity(0.92))
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(CardPressButtonStyle())
                    }
                }
                .padding(8)
                .background(BotanicalTheme.primarySoft.opacity(0.32))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(10)
        .background(BotanicalTheme.primarySoft.opacity(0.28))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.18), lineWidth: 0.85)
        )
        .onAppear {
            starterDraft = habit.trimmedStarterStep ?? ""
        }
        .onChange(of: habit.starterStep) { _ in
            if !isStarterInputFocused {
                starterDraft = habit.trimmedStarterStep ?? ""
            }
        }
    }

    @ViewBuilder
    private func habitAnchorFormulaCard(boundAnchors: [AnchorItem]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Image(systemName: "link.circle.fill")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.anchorAccent)

                if let firstAnchor = boundAnchors.first {
                    let cueTitle = firstAnchor.trimmedLifeCueAction ?? firstAnchor.name
                    let suffix = boundAnchors.count > 1 ? " 等 \(boundAnchors.count) 处" : ""
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        appState.pendingOpenedAnchorId = firstAnchor.id
                    } label: {
                        Text("在「\(cueTitle)」后\(suffix)")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(1)
                            .frame(minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(CardPressButtonStyle())
                } else {
                    Text("未绑定日常时刻")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                        showAnchorBindDrawer.toggle()
                    }
                } label: {
                    Text(showAnchorBindDrawer ? "收起" : (boundAnchors.isEmpty ? "绑一个" : "调整"))
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.anchorAccent)
                        .padding(.horizontal, 6)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(CardPressButtonStyle())
            }

            if showAnchorBindDrawer {
                VStack(alignment: .leading, spacing: 6) {
                    if !appState.anchors.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(appState.anchors) { anchor in
                                    let isBound = anchor.habitIds.contains(habit.id)
                                    Button {
                                        SensoryFeedbackService.shared.selection()
                                        appState.toggleHabitAnchorBinding(anchorId: anchor.id, habitId: habit.id)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: isBound ? "checkmark.circle.fill" : "plus.circle")
                                                .font(.system(size: 11, weight: .bold))
                                            Text(anchor.name)
                                                .font(.system(size: 11.5, weight: isBound ? .bold : .medium))
                                                .lineLimit(1)
                                        }
                                        .foregroundColor(isBound ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(isBound ? BotanicalTheme.primary : BotanicalTheme.surface)
                                        .clipShape(Capsule())
                                        .frame(minHeight: 36)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(CardPressButtonStyle())
                                }
                            }
                        }
                    }

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        knownAnchorIdsBeforeCreate = Set(appState.anchors.map(\.id))
                        showCreateAnchorForHabit = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .bold))
                            Text("新建并绑定")
                                .font(.system(size: 11.5, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CardPressButtonStyle())
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(BotanicalTheme.warmBg.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(BotanicalTheme.warmBorder, lineWidth: 0.75)
        )
    }

    @ViewBuilder
    private func bottomLabeledActionRow(resting: Bool) -> some View {
        if isStopped {
            HStack(spacing: 7) {
                labeledActionButton(
                    title: "重新启用",
                    icon: "play.fill",
                    foreground: BotanicalTheme.primaryDark,
                    background: BotanicalTheme.primarySoft.opacity(0.8),
                    border: BotanicalTheme.primary.opacity(0.24)
                ) {
                    appState.toggleHabitStatus(id: habit.id)
                }

                labeledActionButton(
                    title: "编辑",
                    icon: "pencil",
                    foreground: BotanicalTheme.textPrimary,
                    background: BotanicalTheme.surfaceMuted.opacity(0.9),
                    border: BotanicalTheme.border
                ) {
                    onEdit()
                }

                labeledActionButton(
                    title: "删除",
                    icon: "trash",
                    foreground: BotanicalTheme.danger,
                    background: BotanicalTheme.danger.opacity(0.10),
                    border: BotanicalTheme.danger.opacity(0.22)
                ) {
                    showDeleteConfirm = true
                }
            }
        } else {
            HStack(spacing: 7) {
                labeledActionButton(
                    title: "打卡",
                    icon: "checkmark",
                    foreground: BotanicalTheme.primaryDark,
                    background: BotanicalTheme.primarySoft.opacity(0.88),
                    border: BotanicalTheme.primary.opacity(0.28)
                ) {
                    Task {
                        await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
                    }
                }

                labeledActionButton(
                    title: resting ? "取消休息" : "今天休息",
                    icon: resting ? "sun.max" : "moon.zzz",
                    foreground: resting ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary,
                    background: resting ? BotanicalTheme.primarySoft.opacity(0.6) : BotanicalTheme.surfaceMuted.opacity(0.9),
                    border: resting ? BotanicalTheme.primary.opacity(0.24) : BotanicalTheme.border
                ) {
                    _ = appState.toggleHabitRestToday(id: habit.id)
                }

                labeledActionButton(
                    title: "编辑",
                    icon: "pencil",
                    foreground: BotanicalTheme.textPrimary,
                    background: BotanicalTheme.surfaceMuted.opacity(0.9),
                    border: BotanicalTheme.border
                ) {
                    onEdit()
                }

                Menu {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        showPAMTroubleshoot = true
                    } label: {
                        Label("卡住了？找原因", systemImage: "wrench.and.screwdriver")
                    }

                    if habit.isReadyForGentleGrowth {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            showGrowthSheet = true
                        } label: {
                            Label("习惯加一点", systemImage: "arrow.triangle.branch")
                        }
                    }

                    Menu {
                        Button("不限频次") {
                            appState.updateHabitRhythm(id: habit.id, rhythm: .freeform)
                        }
                        Divider()
                        Button("每周 2 天") {
                            appState.updateHabitRhythm(id: habit.id, rhythm: .weekly(2))
                        }
                        Button("每周 3 天") {
                            appState.updateHabitRhythm(id: habit.id, rhythm: .weekly(3))
                        }
                        Button("每周 4 天") {
                            appState.updateHabitRhythm(id: habit.id, rhythm: .weekly(4))
                        }
                        Button("每周 5 天") {
                            appState.updateHabitRhythm(id: habit.id, rhythm: .weekly(5))
                        }
                        Divider()
                        Button("工作日（周一至五）") {
                            appState.updateHabitRhythm(id: habit.id, rhythm: .specificDays([2, 3, 4, 5, 6]))
                        }
                        Button("周末（周六日）") {
                            appState.updateHabitRhythm(id: habit.id, rhythm: .specificDays([7, 1]))
                        }
                        Button("周一 / 三 / 五") {
                            appState.updateHabitRhythm(id: habit.id, rhythm: .specificDays([2, 4, 6]))
                        }
                        Divider()
                        Button("每天一次（随时可休息）") {
                            appState.updateHabitRhythm(id: habit.id, rhythm: .dailyGentle)
                        }
                    } label: {
                        Label("节奏：\(plainRhythmLabel)", systemImage: "leaf.arrow.triangle.circlepath")
                    }

                    Menu {
                        ForEach(PlanMotivationLevel.allCases) { level in
                            Button {
                                SensoryFeedbackService.shared.selection()
                                let next: PlanMotivationLevel? = (habit.motivationLevel == level) ? nil : level
                                appState.updateHabitMotivation(id: habit.id, level: next)
                            } label: {
                                Label(
                                    level.label,
                                    systemImage: habit.motivationLevel == level ? "checkmark" : "circle"
                                )
                            }
                        }
                        if habit.motivationLevel != nil {
                            Divider()
                            Button("清除标记") {
                                appState.updateHabitMotivation(id: habit.id, level: nil)
                            }
                        }
                    } label: {
                        Label("想不想做", systemImage: "heart")
                    }

                    Button {
                        SensoryFeedbackService.shared.selection()
                        let next: Bool? = (habit.actionAbilityTiny == true) ? nil : true
                        appState.updateHabitAbilityTiny(id: habit.id, isTiny: next)
                    } label: {
                        Label(
                            habit.actionAbilityTiny == true ? "取消「已经很小了」" : "标记「已经很小了」",
                            systemImage: habit.actionAbilityTiny == true ? "checkmark.circle.fill" : "circle"
                        )
                    }

                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.toggleCoreHabit(id: habit.id)
                    } label: {
                        Label(
                            habit.isCoreHabit ? "取消重点习惯" : "设为重点习惯",
                            systemImage: habit.isCoreHabit ? "leaf.fill" : "leaf"
                        )
                    }

                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.togglePinHabit(id: habit.id)
                    } label: {
                        Label(
                            habit.isPinned ? "取消置顶" : "置顶习惯",
                            systemImage: habit.isPinned ? "pin.slash" : "pin"
                        )
                    }

                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.toggleHabitStatus(id: habit.id)
                    } label: {
                        Label("停用习惯", systemImage: "pause.fill")
                    }

                    Divider()

                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("删除习惯", systemImage: "trash")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("更多")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(BotanicalTheme.surfaceMuted.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(BotanicalTheme.border, lineWidth: 0.9)
                    )
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
            }
        }
    }

    private func labeledActionButton(
        title: String,
        icon: String,
        foreground: Color,
        background: Color,
        border: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            action()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .foregroundColor(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(border, lineWidth: 0.9)
            )
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
    }

    private func saveStarterDraft() {
        let trimmed = starterDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        appState.updateHabitStarterStep(id: habit.id, starterStep: trimmed)
        isStarterInputFocused = false
        UIApplication.shared.dismissKeyboard()
    }

    private func triggerAiShrink() {
        if !proStore.isPro {
            appState.presentProPaywall(context: .aiHabitShrink)
            return
        }
        guard appState.requireAiApiConfigured() else { return }
        isAiShrinking = true
        aiShrinkError = nil
        Task {
            do {
                let steps = try await appState.previewAiHabitStarterSteps(habitId: habit.id)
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
}

/// 习惯收起态纯值 Equatable 隔离头部
private struct HabitCollapsedRowHeader: View, Equatable {
    let habit: HabitItem
    let lastCompleteTime: Int64
    let todayCount: Int
    let isExpanded: Bool
    let isLowEnergy: Bool
    let primaryAnchorCue: String?
    let primaryAnchorName: String?
    let foggBreakdown: HabitFoggScoreBreakdown?
    let showQuickBindAnchorPill: Bool
    let onQuickBindAnchor: (() -> Void)?
    let onCheck: () -> Void
    let onTap: () -> Void

    static func == (lhs: HabitCollapsedRowHeader, rhs: HabitCollapsedRowHeader) -> Bool {
        lhs.habit == rhs.habit &&
        lhs.lastCompleteTime == rhs.lastCompleteTime &&
        lhs.todayCount == rhs.todayCount &&
        lhs.isExpanded == rhs.isExpanded &&
        lhs.isLowEnergy == rhs.isLowEnergy &&
        lhs.primaryAnchorCue == rhs.primaryAnchorCue &&
        lhs.primaryAnchorName == rhs.primaryAnchorName &&
        lhs.foggBreakdown == rhs.foggBreakdown &&
        lhs.showQuickBindAnchorPill == rhs.showQuickBindAnchorPill
    }

    private var isStopped: Bool { habit.status == .stopped }
    private var dailyState: HabitDailyState { habit.dailyState() }
    private var plainRhythmLabel: String {
        switch habit.rhythm?.kind {
        case .none, .freeform: return "不限频次"
        case .dailyGentle: return "每天一次"
        case .weeklyTarget, .specificDays: return habit.rhythmDisplayLabel
        }
    }
    private var checkAccessibilityLabel: String {
        switch dailyState {
        case .dormant:
            return "\(habit.name)（已停用）"
        case .checkedToday:
            return "再次打卡 \(habit.name)"
        case .restingToday:
            return "取消休息并打卡 \(habit.name)"
        case .cycleSatisfied:
            return "本周目标已完成，再次打卡 \(habit.name)"
        case .offSchedule:
            return "今日非预定日，仍可顺手打卡 \(habit.name)"
        case .availableToday:
            return "打卡 \(habit.name)"
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            let highlightGold = habit.isCoreHabit
            let checkState: ArtisanCheckState = {
                switch dailyState {
                case .dormant: return .paused
                case .checkedToday: return .checked
                case .cycleSatisfied: return .cycleDone
                case .restingToday: return .resting
                case .offSchedule, .availableToday: return .unchecked
                }
            }()
            ArtisanCheckControl(
                shape: .circle,
                size: 21,
                state: checkState,
                tone: highlightGold ? .warmGold : .emerald,
                hitSize: 44,
                showsTapRipple: false,
                guardAgainstScrollTap: true,
                accessibilityLabel: checkAccessibilityLabel,
                action: onCheck
            )

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 5) {
                    if habit.isPinned && !isStopped {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.accentWarm)
                    }
                    Text(habit.name)
                        .font(BotanicalTypography.cardTitle)
                        .fontWeight(habit.isCoreHabit && !isStopped ? .semibold : .medium)
                        .foregroundColor(isStopped ? BotanicalTheme.textSecondary : BotanicalTheme.textPrimary)
                        .lineLimit(isExpanded ? nil : 2)
                        .fixedSize(horizontal: false, vertical: isExpanded)

                    if habit.isBuiltinLocked {
                        Text("基石")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.warning)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(BotanicalTheme.gold.opacity(0.18))
                            .overlay(
                                Capsule()
                                    .stroke(BotanicalTheme.gold.opacity(0.45), lineWidth: 0.6)
                            )
                            .clipShape(Capsule())
                    }
                }

                let statusText: String = {
                    switch dailyState {
                    case .dormant:
                        return "已停用"
                    case .checkedToday:
                        return "今天已完成"
                    case .restingToday:
                        return "今天休息"
                    case .cycleSatisfied:
                        return "本周已达 \(plainRhythmLabel)"
                    case .offSchedule:
                        return "今天休息"
                    case .availableToday:
                        if let rhythm = habit.rhythm, rhythm.kind == .weeklyTarget {
                            let target = max(1, min(6, rhythm.weeklyTargetCount ?? 3))
                            let doneDays = habit.weekCheckedUniqueDayCount()
                            return "本周 \(doneDays)/\(target) 天"
                        }
                        return plainRhythmLabel
                    }
                }()
                let subtitleText: String = {
                    if !isStopped, let starter = habit.starterStep, !starter.isEmpty {
                        if let cue = primaryAnchorCue, !isLowEnergy {
                            return "在「\(cue)」后 · \(starter)"
                        }
                        if let anchorName = primaryAnchorName, !isLowEnergy {
                            return "锚点「\(anchorName)」 · \(starter)"
                        }
                        return isLowEnergy ? "起步：\(starter)" : "\(statusText) · 起步：\(starter)"
                    }
                    if !isStopped, let cue = primaryAnchorCue {
                        return "\(statusText) · 在「\(cue)」后"
                    }
                    if !isStopped, let anchorName = primaryAnchorName {
                        return "\(statusText) · 锚点「\(anchorName)」"
                    }
                    return statusText
                }()
                let hasDetailedSubtitle = !isStopped && (habit.trimmedStarterStep != nil || primaryAnchorCue != nil || primaryAnchorName != nil)
                if hasDetailedSubtitle {
                    Text(subtitleText)
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary.opacity(0.85))
                        .lineLimit(isExpanded ? nil : 1)
                        .fixedSize(horizontal: false, vertical: isExpanded)
                        .truncationMode(.tail)

                    if let breakdown = foggBreakdown {
                        FoggTriadStatusPill(
                            habitBreakdown: breakdown,
                            compact: true,
                            showWhenAllOff: false
                        )
                        .padding(.top, 1.5)
                    }
                } else {
                    HStack(spacing: 5) {
                        Text(subtitleText)
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary.opacity(0.85))
                            .lineLimit(isExpanded ? nil : 1)
                            .fixedSize(horizontal: false, vertical: isExpanded)
                            .truncationMode(.tail)

                        if !isStopped, let breakdown = foggBreakdown {
                            FoggTriadStatusPill(
                                habitBreakdown: breakdown,
                                compact: true,
                                showWhenAllOff: false
                            )
                        }
                    }
                }
            }

            Spacer(minLength: 4)

            if showQuickBindAnchorPill, let onQuickBindAnchor {
                Button {
                    SensoryFeedbackService.shared.selection()
                    onQuickBindAnchor()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "link.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("挂锚点")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.anchorAccent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.75))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("为 \(habit.name) 挂载日常锚点")
            }

            if habit.totalDays > 0 {
                Text("\(habit.totalDays)次")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(isStopped ? BotanicalTheme.textHint : BotanicalTheme.primaryDark)
                    .monospacedDigit()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(isStopped ? BotanicalTheme.surfaceMuted : BotanicalTheme.primarySoft.opacity(0.85))
                    .clipShape(Capsule())
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
        }
        .padding(.leading, 6)
        .padding(.trailing, 11)
        .padding(.vertical, 6.5)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .accessibilityAddTraits(.isButton)
    }
}
