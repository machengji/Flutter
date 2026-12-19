import SwiftUI

enum DeclutterScope: String, CaseIterable, Identifiable {
    case plans = "愿望"
    case habits = "习惯"

    var id: String { rawValue }
}

/// 整理频道独立平级三段（不污染两域呼吸条使用的 DeclutterScope）
enum DeclutterWorkspaceTab: String, CaseIterable, Identifiable {
    case plans = "愿望"
    case habits = "习惯"
    case tomorrow = "明天"

    var id: String { rawValue }

    init(scope: DeclutterScope) {
        switch scope {
        case .plans: self = .plans
        case .habits: self = .habits
        }
    }
}

enum PlanDeclutterMode: Equatable {
    case due
    case cooling
}

private enum TomorrowPickFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case todayCarryover = "今日未完"
    case recommended = "有推荐理由"

    var id: String { rawValue }
}

/// 极简两步渐进轻装整理台弹窗包装（完整逻辑由 `DeclutterWorkspaceView` 承接，同时供整理舞台复用）
struct LightenDeclutterSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var activeTab: DeclutterWorkspaceTab
    @State private var mode: PlanDeclutterMode = .due
    @State private var habitMode: HabitDeclutterMode = .due
    @State private var includeCreatedToday: Bool = false
    @State private var dismissInputsSignal: Int = 0

    init(
        initialScope: DeclutterScope = .plans,
        initialTab: DeclutterWorkspaceTab? = nil
    ) {
        self._activeTab = State(initialValue: initialTab ?? DeclutterWorkspaceTab(scope: initialScope))
    }

    private var navigationTitleText: String {
        switch activeTab {
        case .plans:
            return mode == .cooling ? "已整理愿望" : "整理"
        case .habits:
            return habitMode == .cooling ? "已整理习惯" : "整理"
        case .tomorrow:
            return "明天安排"
        }
    }

    var body: some View {
        NavigationStack {
            DeclutterWorkspaceView(
                activeTab: $activeTab,
                mode: $mode,
                habitMode: $habitMode,
                includeCreatedToday: $includeCreatedToday,
                dismissInputsSignal: dismissInputsSignal,
                showCompactFilterStrip: true,
                onDismissStage: { dismiss() }
            )
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    leadingToolbarContent
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismissInputsSignal += 1
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.primary)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
                }
            }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: BotanicalRadius.sheet)
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    private var leadingToolbarContent: some View {
        switch activeTab {
        case .habits:
            if habitMode == .cooling {
                toolbarBackLabel("待整理") { habitMode = .due }
            } else if !appState.declutterCoolingHabits().isEmpty {
                toolbarIconLabel("已整理", icon: "leaf") { habitMode = .cooling }
            }
        case .plans:
            if mode == .cooling {
                toolbarBackLabel("待整理") { mode = .due }
            }
        case .tomorrow:
            EmptyView()
        }
    }

    private func toolbarBackLabel(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            dismissInputsSignal += 1
            action()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11.5, weight: .bold))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(BotanicalTheme.primaryDark)
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
    }

    private func toolbarIconLabel(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            dismissInputsSignal += 1
            action()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 12.5, weight: .bold))
            }
            .foregroundColor(BotanicalTheme.primaryDark)
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
    }
}

/// 可嵌入任意容器的「整理」核心工作区（平级三段：愿望 ｜ 习惯 ｜ 明天）
struct DeclutterWorkspaceView: View {
    @EnvironmentObject private var appState: AppState

    @Binding var activeTab: DeclutterWorkspaceTab
    @Binding var mode: PlanDeclutterMode
    @Binding var habitMode: HabitDeclutterMode
    @Binding var includeCreatedToday: Bool
    let dismissInputsSignal: Int
    var showCompactFilterStrip: Bool = true
    let onDismissStage: () -> Void

    @State private var habitDismissSignal: Int = 0
    @State private var batchIds: [String] = []
    @State private var handledIds: Set<String> = []
    @State private var activePlanId: String? = nil

    @State private var showSnoozePicker: Bool = false
    @State private var showReleaseNoteField: Bool = false
    @State private var releaseNote: String = ""
    @State private var lowMotivationBranchPlanId: String? = nil
    @State private var isEditingMiniTitle: Bool = false
    @State private var miniTitleDraft: String = ""
    @State private var starterSubDraft: String = ""
    @State private var feedbackBanner: String? = nil

    // MARK: - 明天安排状态（独立容量、零静默兜底、单槽速换、3 秒撤销）
    @State private var tomorrowSearchText: String = ""
    @State private var tomorrowPickFilter: TomorrowPickFilter = .all
    @State private var tomorrowSlotDrafts: [String] = ["", "", ""]
    @State private var replacingSlotPlanId: String? = nil
    @State private var recommendedSeenBatchIds: Set<String> = []
    @State private var tomorrowGatePlan: PlanItem? = nil
    @State private var tomorrowGateReplaceTargetId: String? = nil
    @State private var tomorrowSwapIncoming: PlanItem? = nil
    @State private var tomorrowUndoToast: TomorrowUndoBannerState? = nil
    @State private var tomorrowUndoSeq: Int = 0
    @State private var aiTomorrowSeenIds: Set<String> = []
    @State private var tomorrowAutoRecommendedInSession: Bool = false
    @State private var didUserClearTomorrowInSession: Bool = false

    @FocusState private var isMiniTitleFocused: Bool
    @FocusState private var isStarterSubFocused: Bool
    @FocusState private var isTomorrowSearchFocused: Bool
    @FocusState private var focusedTomorrowSlot: Int?

    private let maxBatchSize = 5

    private struct TomorrowUndoBannerState: Equatable {
        let id: Int
        let message: String
        let snapshot: AppState.TomorrowDeskSnapshot
    }

    private var tomorrowCapacity: Int {
        appState.tomorrowDeskCapacity()
    }

    private var liveBatchPlans: [PlanItem] {
        let lookup = Dictionary(uniqueKeysWithValues: appState.greenhousePlans.map { ($0.id, $0) })
        return batchIds.compactMap { id in
            guard !handledIds.contains(id), let plan = lookup[id] else { return nil }
            return plan
        }
    }

    private var coolingPlans: [PlanItem] {
        appState.declutterCoolingPlans().filter { !handledIds.contains($0.id) }
    }

    /// 锁定当前正在整理的愿望 ID：用户原地标动机、改小标题、写起手小步或绑日常动作时卡片保持不动，直到显式选择去向再切下一张
    private var currentPlan: PlanItem? {
        if mode == .due {
            if let activeId = activePlanId,
               !handledIds.contains(activeId),
               let live = appState.greenhousePlans.first(where: { $0.id == activeId }) {
                return live
            }
            return liveBatchPlans.first
        } else {
            if let activeId = activePlanId,
               !handledIds.contains(activeId),
               let live = coolingPlans.first(where: { $0.id == activeId }) {
                return live
            }
            return coolingPlans.first
        }
    }

    private var batchProgressTuple: (current: Int, total: Int)? {
        guard mode == .due, !batchIds.isEmpty, let plan = currentPlan else { return nil }
        guard let idx = batchIds.firstIndex(of: plan.id) else { return nil }
        return (idx + 1, batchIds.count)
    }

    var body: some View {
        mainScrollContent
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .onAppear {
                if mode == .due {
                    loadFreshDueBatch()
                } else {
                    handledIds.removeAll()
                    activePlanId = appState.declutterCoolingPlans().first?.id
                    resetCardTransientState()
                }
                if activeTab == .tomorrow {
                    autoFillRecommendedTomorrowIfNeeded()
                }
            }
            .onChange(of: includeCreatedToday) { _ in
                feedbackBanner = nil
                if mode == .due {
                    loadFreshDueBatch()
                }
            }
            .onChange(of: activeTab) { newTab in
                dismissAllInputs()
                replacingSlotPlanId = nil
                if newTab == .tomorrow {
                    autoFillRecommendedTomorrowIfNeeded()
                } else {
                    tomorrowUndoToast = nil
                }
            }
            .onChange(of: mode) { newMode in
                handledIds.removeAll()
                resetCardTransientState()
                feedbackBanner = nil
                if newMode == .due {
                    batchIds = Array(appState.declutterDuePlans(includeCreatedToday: includeCreatedToday).prefix(maxBatchSize).map(\.id))
                    activePlanId = batchIds.first
                } else {
                    activePlanId = appState.declutterCoolingPlans().first?.id
                }
            }
            .onChange(of: dismissInputsSignal) { _ in
                dismissAllInputs()
                habitDismissSignal += 1
            }
            .sheet(item: $tomorrowGatePlan) { gatePlan in
                tomorrowGateSheet(gatePlan: gatePlan)
            }
            .sheet(item: $tomorrowSwapIncoming) { incoming in
                tomorrowSwapSheet(incoming: incoming)
            }
    }

    private var mainScrollContent: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 14) {
                workspaceTabSegmentedBar

                if activeTab != .tomorrow && showCompactFilterStrip {
                    declutterFilterStrip
                }

                if let undoToast = tomorrowUndoToast, activeTab == .tomorrow {
                    tomorrowUndoBannerView(toast: undoToast)
                } else if let feedbackBanner {
                    declutterFeedbackBanner(text: feedbackBanner)
                }

                switch activeTab {
                case .plans:
                    if let plan = currentPlan {
                        declutterCard(for: plan)
                    } else {
                        emptyDeclutterState
                    }
                    declutterStepFlowFooter(
                        stepHint: "第 1 步 · 理完这批愿望就可以排明天",
                        buttonTitle: "下一步：排明天",
                        icon: "arrow.right"
                    ) {
                        switchWorkspaceTab(to: .tomorrow)
                    }
                case .tomorrow:
                    tomorrowWorkspaceSection
                    declutterStepFlowFooter(
                        stepHint: "第 2 步 · 明天已就位，顺手看一眼习惯与锚点",
                        buttonTitle: "下一步：习惯与锚点",
                        icon: "arrow.right"
                    ) {
                        switchWorkspaceTab(to: .habits)
                    }
                case .habits:
                    HabitDeclutterPanel(
                        mode: $habitMode,
                        feedbackBanner: $feedbackBanner,
                        includeCreatedToday: $includeCreatedToday,
                        dismissInputsSignal: habitDismissSignal
                    )
                    declutterAnchorOverviewCard
                    declutterStepFlowFooter(
                        stepHint: "第 3 步 · 全部理顺啦，轻装上阵",
                        buttonTitle: "整理好了 · 回到行动",
                        icon: "checkmark"
                    ) {
                        SensoryFeedbackService.shared.lightTap()
                        dismissAllInputs()
                        habitDismissSignal += 1
                        onDismissStage()
                    }
                }
            }
            .padding(18)
            .padding(.bottom, 28)
        }
    }

    private var declutterFilterStrip: some View {
        HStack(spacing: 8) {
            Button {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                    includeCreatedToday.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: includeCreatedToday ? "checkmark.circle.fill" : "clock")
                        .font(.system(size: 11, weight: .bold))
                    Text("含今天刚加的")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .foregroundColor(includeCreatedToday ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(includeCreatedToday ? BotanicalTheme.primary : BotanicalTheme.surface.opacity(0.84))
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(includeCreatedToday ? Color.clear : BotanicalTheme.border, lineWidth: 0.8)
                )
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            if activeTab == .plans {
                if mode == .cooling {
                    filterModeButton(title: "回待整理", isActive: true) {
                        switchToDueMode()
                    }
                } else if !appState.declutterCoolingPlans().isEmpty {
                    filterModeButton(title: "已整理", isActive: false) {
                        mode = .cooling
                    }
                }
            } else if activeTab == .habits {
                if habitMode == .cooling {
                    filterModeButton(title: "回待整理", isActive: true) {
                        habitDismissSignal += 1
                        habitMode = .due
                        feedbackBanner = nil
                    }
                } else if !appState.declutterCoolingHabits().isEmpty {
                    filterModeButton(title: "已整理", isActive: false) {
                        habitDismissSignal += 1
                        habitMode = .cooling
                        feedbackBanner = nil
                    }
                }
            }
        }
    }

    private func filterModeButton(title: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            appState.smartMarkUserInteraction()
            action()
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(isActive ? BotanicalTheme.onPrimary : BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(isActive ? BotanicalTheme.primary : BotanicalTheme.primarySoft)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func declutterFeedbackBanner(text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "leaf.circle.fill")
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.primary)
            Text(text)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(BotanicalTheme.primarySoft)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .transition(.opacity)
    }

    private func tomorrowGateSheet(gatePlan: PlanItem) -> some View {
        let lockedReplaceId = tomorrowGateReplaceTargetId
        return TodayDeskStarterGateSheet(
            plan: gatePlan,
            targetDeskLabel: "明天安排",
            targetDay: .tomorrow,
            onSubmitStarterStep: { step in
                _ = appState.addSubPlan(parentId: gatePlan.id, name: step)
                tomorrowGateReplaceTargetId = nil
                afterTomorrowGatePassed(planId: gatePlan.id, replacingOutgoingId: lockedReplaceId)
            },
            onMarkTinyDirect: {
                appState.updatePlanAbilityTiny(id: gatePlan.id, isTiny: true)
                tomorrowGateReplaceTargetId = nil
                afterTomorrowGatePassed(planId: gatePlan.id, replacingOutgoingId: lockedReplaceId)
            },
            onCancel: {
                tomorrowGateReplaceTargetId = nil
            }
        )
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func tomorrowSwapSheet(incoming: PlanItem) -> some View {
        let incomingPres = appState.todayDeskPresentation(for: incoming)
        let selectedSlots = appState.tomorrowScheduledDeskPlans.map { appState.todayDeskPresentation(for: $0) }
        return DeskSlotSwapSheet(
            title: "换掉哪一件？",
            subtitle: "明天已满 \(tomorrowCapacity) 件，点一件换下，把「\(incomingPres.displayTitle)」放进来。",
            currentSlots: selectedSlots,
            onPickOutgoing: { outgoingId in
                let outTitle = appState.plans.first(where: { $0.id == outgoingId })
                    .map { appState.todayDeskPresentation(for: $0).displayTitle } ?? ""
                let ok = appState.swapPlanOntoTomorrowDesk(incomingId: incoming.id, outgoingId: outgoingId)
                tomorrowSwapIncoming = nil
                if ok {
                    appState.smartRecordAgencyFlow()
                    withAnimation(.easeOut(duration: 0.2)) {
                        feedbackBanner = "已用「\(incomingPres.displayTitle)」换下「\(outTitle)」"
                    }
                }
            },
            onCancel: {
                tomorrowSwapIncoming = nil
            }
        )
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private var orderedFlowTabs: [DeclutterWorkspaceTab] {
        [.plans, .tomorrow, .habits]
    }

    private func workspaceFlowTitle(_ tab: DeclutterWorkspaceTab, tomorrowCount: Int, cap: Int) -> String {
        switch tab {
        case .plans: return "1 理愿望"
        case .tomorrow: return tomorrowCount > 0 ? "2 排明天 \(tomorrowCount)/\(cap)" : "2 排明天"
        case .habits: return "3 习惯与锚点"
        }
    }

    private func switchWorkspaceTab(to target: DeclutterWorkspaceTab) {
        guard activeTab != target else { return }
        SensoryFeedbackService.shared.selection()
        appState.smartMarkUserInteraction()
        appState.markPlanningExplorationActivity()
        dismissAllInputs()
        habitDismissSignal += 1
        withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
            activeTab = target
            feedbackBanner = nil
        }
    }

    private func autoFillRecommendedTomorrowIfNeeded() {
        guard !didUserClearTomorrowInSession,
              appState.tomorrowScheduledDeskPlans.isEmpty else { return }
        let applied = appState.applyDefaultRecommendedTomorrowIfEmpty()
        if applied > 0 {
            tomorrowAutoRecommendedInSession = true
            recommendedSeenBatchIds.formUnion(appState.tomorrowScheduledDeskPlans.map(\.id))
        }
    }

    private func declutterStepFlowFooter(
        stepHint: String,
        buttonTitle: String,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Text(stepHint)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                action()
            } label: {
                HStack(spacing: 5) {
                    Text(buttonTitle)
                        .font(.system(size: 12.5, weight: .bold))
                        .fixedSize(horizontal: true, vertical: false)
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.onPrimary)
                .padding(.horizontal, 13)
                .frame(height: 36)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(BotanicalTheme.surface.opacity(0.90))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.85)
        )
    }

    private var declutterAnchorOverviewCard: some View {
        let anchors = appState.anchors
        let boundCount = anchors.filter { !$0.habitIds.isEmpty || !$0.planIds.isEmpty }.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Text("生活锚点概览")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("共 \(anchors.count) 个 · 已绑定 \(boundCount) 个")
                    .font(.system(size: 11.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            if anchors.isEmpty {
                Text("还没有设置生活锚点，可随时在底部「锚点」页把小习惯挂在起床、午饭或睡前等日常节拍上。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(anchors.prefix(6)) { anchor in
                            let linkTotal = anchor.habitIds.count + anchor.planIds.count
                            HStack(spacing: 5) {
                                Text(anchor.name)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                                Text("\(linkTotal)项")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .monospacedDigit()
                                    .foregroundColor(linkTotal > 0 ? BotanicalTheme.primaryDark : BotanicalTheme.textHint)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(linkTotal > 0 ? BotanicalTheme.primarySoft.opacity(0.75) : BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.85)
        )
    }

    private var workspaceTabSegmentedBar: some View {
        let tomorrowCount = appState.tomorrowScheduledDeskPlans.count
        let cap = tomorrowCapacity
        return HStack(spacing: 4) {
            ForEach(orderedFlowTabs) { item in
                let isSelected = (activeTab == item)
                Button {
                    switchWorkspaceTab(to: item)
                } label: {
                    Text(workspaceFlowTitle(item, tomorrowCount: tomorrowCount, cap: cap))
                        .font(.system(size: 12, weight: isSelected ? .bold : .semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .padding(.horizontal, 4)
                        .background(isSelected ? BotanicalTheme.primary : Color.clear)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .frame(height: 38)
        .background(BotanicalTheme.surface.opacity(0.76))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.9), lineWidth: 0.8))
    }

    // MARK: - 极简两步渐进单卡

    private func declutterCard(for plan: PlanItem) -> some View {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let createdDays = max(0, Int((nowMs - plan.createTime) / 86_400_000))
        let directSubs = appState.directSubPlans(of: plan.id)
        let boundAnchors = appState.boundAnchors(forPlanId: plan.id)
        let breakdown = appState.foggScoreBreakdown(for: plan)
        let isPositiveMotivation = (plan.motivationLevel == .strong || plan.motivationLevel == .medium)

        return VStack(alignment: .leading, spacing: 18) {
            cardMetaHeader(plan: plan, createdDays: createdDays, breakdown: breakdown)

            cardTitleArea(plan: plan, allowTitleEdit: isPositiveMotivation)

            motivationSelectorRow(plan: plan)

            if isPositiveMotivation {
                VStack(alignment: .leading, spacing: 16) {
                    Divider().opacity(0.35)

                    shrinkActionSection(plan: plan, directSubs: directSubs)

                    anchorBindingRow(plan: plan, boundAnchors: boundAnchors)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Divider().opacity(0.35)

            cardFooterActions(plan: plan, breakdown: breakdown, isPositiveMotivation: isPositiveMotivation)
        }
        .padding(22)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
        )
        .id(plan.id)
        .transition(.asymmetric(
            insertion: .opacity.combined(with: .move(edge: .trailing)),
            removal: .opacity.combined(with: .move(edge: .leading))
        ))
    }

    private func cardMetaHeader(
        plan: PlanItem,
        createdDays: Int,
        breakdown: PlanFoggScoreBreakdown
    ) -> some View {
        HStack(spacing: 6) {
            Text(createdDays == 0 ? "今天添加" : "\(createdDays) 天前")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())

            if let tag = plan.categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines), !tag.isEmpty {
                Text("#\(tag)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
            }

            if mode == .cooling {
                Text("\(appState.declutterCooldownDays(for: plan))天复检")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
            }

            Spacer()

            FoggTriadStatusPill(breakdown: breakdown, showWhenAllOff: true)

            if let progress = batchProgressTuple, progress.total > 1 {
                Text("\(progress.current)/\(progress.total)")
                    .font(.system(size: 11.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textHint)
            }
        }
    }

    private func cardTitleArea(plan: PlanItem, allowTitleEdit: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if isEditingMiniTitle {
                HStack(spacing: 8) {
                    TextField("改一个更轻的小版本…", text: $miniTitleDraft)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .focused($isMiniTitleFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            commitMiniTitle(planId: plan.id)
                        }

                    Button("保存") {
                        commitMiniTitle(planId: plan.id)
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
                Text(plan.name)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, allowTitleEdit ? 0 : 6)
            }

            if let original = plan.originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !original.isEmpty,
               original != plan.name {
                Text("曾写下：\(original)")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            if let spark = plan.originSpark?.trimmingCharacters(in: .whitespacesAndNewlines),
               !spark.isEmpty {
                Text("当初：\(spark)")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .lineLimit(2)
            }
        }
    }

    private func motivationSelectorRow(plan: PlanItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("现在有多想做？")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textSecondary)

            HStack(spacing: 9) {
                ForEach(PlanMotivationLevel.allCases) { level in
                    let isSelected = plan.motivationLevel == level
                    Button {
                        handleSelectMotivation(level, for: plan)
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

            if lowMotivationBranchPlanId == plan.id {
                lowMotivationBranchCard(plan: plan)
            }
        }
    }

    private func lowMotivationBranchCard(plan: PlanItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("为什么不想做？")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)

            HStack(spacing: 8) {
                Button("真不需要了") {
                    SensoryFeedbackService.shared.selection()
                    appState.handleLowMotivationBranchForPlan(planId: plan.id, choice: .trueDisinterest)
                    appState.smartRecordAgencyFlow()
                    lowMotivationBranchPlanId = nil
                    advanceAfterAction(planId: plan.id, banner: "「\(plan.name)」已暂放一边")
                }
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(BotanicalTheme.surface)
                .clipShape(Capsule())
                .buttonStyle(.plain)

                Button("太大了想改小") {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        lowMotivationBranchPlanId = nil
                        activePlanId = plan.id
                        appState.handleLowMotivationBranchForPlan(planId: plan.id, choice: .hiddenFearTooBig)
                        miniTitleDraft = plan.name
                        isEditingMiniTitle = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                        isMiniTitleFocused = true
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

    // MARK: - Step 2：原地展开缩步 + 锚点（仅在选中「很想做 / 有点想」时出现）

    private func shrinkActionSection(plan: PlanItem, directSubs: [PlanItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            shrinkHeaderRow(plan: plan)
            shrinkStarterInputRow(plan: plan)
            if !directSubs.isEmpty {
                shrinkDirectSubsPreview(directSubs: directSubs)
            }
        }
    }

    private func shrinkHeaderRow(plan: PlanItem) -> some View {
        HStack(spacing: 8) {
            Text("改小一点")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            Spacer()

            if !isEditingMiniTitle {
                Button {
                    SensoryFeedbackService.shared.selection()
                    activePlanId = plan.id
                    miniTitleDraft = plan.name
                    isEditingMiniTitle = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                        isMiniTitleFocused = true
                    }
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: "scissors")
                            .font(.system(size: 10, weight: .bold))
                        Text("改短名字")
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
                appState.smartMarkUserInteraction()
                activePlanId = plan.id
                let next: Bool? = (plan.actionAbilityTiny == true) ? nil : true
                appState.updatePlanAbilityTiny(id: plan.id, isTiny: next)
            } label: {
                let isTiny = (plan.actionAbilityTiny == true)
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

    private func shrinkStarterInputRow(plan: PlanItem) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "plus")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)

            TextField("写第 1 小步，如“打开书”…", text: $starterSubDraft)
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($isStarterSubFocused)
                .submitLabel(.done)
                .onSubmit {
                    commitStarterSub(planId: plan.id)
                }

            if !starterSubDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button("存入") {
                    commitStarterSub(planId: plan.id)
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 38)
        .background(BotanicalTheme.surfaceMuted)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func shrinkDirectSubsPreview(directSubs: [PlanItem]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(directSubs.prefix(3)) { sub in
                HStack(spacing: 6) {
                    Circle()
                        .fill(BotanicalTheme.primary.opacity(0.65))
                        .frame(width: 5, height: 5)
                    Text(sub.name)
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            if directSubs.count > 3 {
                Text("共 \(directSubs.count) 个起手小步")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
            }
        }
        .padding(.top, 2)
    }

    private func anchorBindingRow(plan: PlanItem, boundAnchors: [AnchorItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("接在什么时候做")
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
                Text("暂无日常时刻，可去「锚点」页添加")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(appState.anchors) { anchor in
                            let isBound = anchor.planIds.contains(plan.id)
                            Button {
                                SensoryFeedbackService.shared.selection()
                                appState.smartMarkUserInteraction()
                                activePlanId = plan.id
                                appState.togglePlanAnchorBinding(anchorId: anchor.id, planId: plan.id)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: isBound ? "checkmark.circle.fill" : (anchor.effectiveTriggerTrack == .lifeCue ? "leaf" : "clock"))
                                        .font(.system(size: 11, weight: .semibold))
                                    Text("\(anchor.displayTriggerBadge) \(anchor.name)")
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
            }
        }
    }

    // MARK: - 底部去向操作（Step 1 大白话 3 选 1 / Step 2 主确定按钮 + 轻退路）

    private func cardFooterActions(
        plan: PlanItem,
        breakdown: PlanFoggScoreBreakdown,
        isPositiveMotivation: Bool
    ) -> some View {
        VStack(spacing: 10) {
            if showSnoozePicker {
                HStack(spacing: 8) {
                    snoozeOptionButton("下周末", days: nextWeekendDaysOffset(), plan: plan)
                    snoozeOptionButton("两周后", days: 14, plan: plan)
                    snoozeOptionButton("下个月", days: 30, plan: plan)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if showReleaseNoteField {
                VStack(spacing: 8) {
                    TextField("留一句告别的话（选填）…", text: $releaseNote)
                        .font(.system(size: 13))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                    Button {
                        confirmDropPlan(plan)
                    } label: {
                        Text("确认不做了 · 暂存归档")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.warmInk)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(BotanicalTheme.warmBg)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 1))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
                .transition(.opacity)
            }

            if isPositiveMotivation {
                positiveFooterActions(plan: plan, breakdown: breakdown)
            } else {
                neutralFooterActions(plan: plan)
            }
        }
    }

    @ViewBuilder
    private func positiveFooterActions(plan: PlanItem, breakdown: PlanFoggScoreBreakdown) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.markPlanDeclutterReviewed(id: plan.id)
            appState.smartRecordAgencyFlow()
            let cooldown = appState.declutterCooldownDays(for: plan)
            advanceAfterAction(planId: plan.id, banner: "已理好「\(plan.name)」，\(cooldown) 天后再看")
        } label: {
            HStack(spacing: 8) {
                Text("理好了，下一张")
                    .font(.system(size: 14.5, weight: .bold))
                if breakdown.hasAnyFoggSignal {
                    FoggTriadStatusPill(
                        breakdown: breakdown,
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

        HStack(spacing: 24) {
            Button("改天再看") {
                SensoryFeedbackService.shared.selection()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    showSnoozePicker.toggle()
                    showReleaseNoteField = false
                }
            }
            .foregroundColor(BotanicalTheme.primaryDark)

            Button("不做了") {
                SensoryFeedbackService.shared.lightTap()
                if showReleaseNoteField {
                    confirmDropPlan(plan)
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showReleaseNoteField = true
                        showSnoozePicker = false
                    }
                }
            }
            .foregroundColor(BotanicalTheme.warmInk)
        }
        .font(.system(size: 12.5, weight: .semibold))
        .buttonStyle(.plain)
        .padding(.top, 2)
    }

    private func neutralFooterActions(plan: PlanItem) -> some View {
        HStack(spacing: 8) {
            Button {
                SensoryFeedbackService.shared.selection()
                appState.markPlanDeclutterReviewed(id: plan.id)
                appState.smartRecordAgencyFlow()
                let cooldown = appState.declutterCooldownDays(for: plan)
                advanceAfterAction(planId: plan.id, banner: "「\(plan.name)」先放着，\(cooldown) 天后再看")
            } label: {
                Text("先放着")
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
                    showSnoozePicker.toggle()
                    showReleaseNoteField = false
                }
            } label: {
                Text("改天再看")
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
                if showReleaseNoteField {
                    confirmDropPlan(plan)
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showReleaseNoteField = true
                        showSnoozePicker = false
                    }
                }
            } label: {
                Text("不做了")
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

    // MARK: - 交互逻辑与批次冷却状态切换

    private func loadFreshDueBatch() {
        mode = .due
        handledIds.removeAll()
        batchIds = Array(appState.declutterDuePlans(includeCreatedToday: includeCreatedToday).prefix(maxBatchSize).map(\.id))
        activePlanId = batchIds.first
        resetCardTransientState()
    }

    private func switchToDueMode() {
        mode = .due
        handledIds.removeAll()
        batchIds = Array(appState.declutterDuePlans(includeCreatedToday: includeCreatedToday).prefix(maxBatchSize).map(\.id))
        activePlanId = batchIds.first
        resetCardTransientState()
        feedbackBanner = nil
    }

    private func handleSelectMotivation(_ level: PlanMotivationLevel, for plan: PlanItem) {
        SensoryFeedbackService.shared.selection()
        appState.smartMarkUserInteraction()
        if level == .low {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                activePlanId = plan.id
                lowMotivationBranchPlanId = (lowMotivationBranchPlanId == plan.id) ? nil : plan.id
            }
        } else {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                activePlanId = plan.id
                lowMotivationBranchPlanId = nil
                let next: PlanMotivationLevel? = (plan.motivationLevel == level) ? nil : level
                appState.updatePlanMotivation(id: plan.id, level: next)
            }
        }
    }

    private func commitMiniTitle(planId: String) {
        activePlanId = planId
        let trimmed = miniTitleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            appState.applyWarmthDowngrade(planId: planId, newMiniName: trimmed)
            appState.smartRecordAgencyFlow()
            SensoryFeedbackService.shared.lightTap()
            feedbackBanner = "已改成更小版本「\(trimmed)」"
        }
        isEditingMiniTitle = false
        isMiniTitleFocused = false
    }

    private func commitStarterSub(planId: String) {
        activePlanId = planId
        let trimmed = starterSubDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        _ = appState.addSubPlan(parentId: planId, name: trimmed)
        starterSubDraft = ""
        SensoryFeedbackService.shared.lightTap()
        feedbackBanner = "已写下起手小步「\(trimmed)」"
    }

    private func confirmDropPlan(_ plan: PlanItem) {
        let note = releaseNote
        let planId = plan.id
        let store = appState
        store.smartRecordAgencyFlow()
        resetCardTransientState()
        onDismissStage()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            await store.releasePlanMindfully(id: planId, note: note, celebrate: true)
        }
    }

    private func advanceAfterAction(planId: String, banner: String) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            handledIds.insert(planId)
            activePlanId = (mode == .due) ? liveBatchPlans.first?.id : coolingPlans.first?.id
            resetCardTransientState()
            feedbackBanner = banner
        }
    }

    private func resetCardTransientState() {
        showSnoozePicker = false
        showReleaseNoteField = false
        releaseNote = ""
        lowMotivationBranchPlanId = nil
        isEditingMiniTitle = false
        miniTitleDraft = ""
        starterSubDraft = ""
        isMiniTitleFocused = false
        isStarterSubFocused = false
    }

    private func snoozeOptionButton(_ label: String, days: Int, plan: PlanItem) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            let targetDate = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
            let targetMs = Int64(Calendar.current.startOfDay(for: targetDate).timeIntervalSince1970 * 1000) + 9 * 3_600_000
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                appState.snoozePlanResurface(planId: plan.id, resurfaceAtMs: targetMs)
                appState.smartRecordAgencyFlow()
                handledIds.insert(plan.id)
                activePlanId = (mode == .due) ? liveBatchPlans.first?.id : coolingPlans.first?.id
                resetCardTransientState()
                feedbackBanner = "「\(plan.name)」改为\(label)再看"
            }
        } label: {
            Text(label)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.primary.opacity(0.26), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private func nextWeekendDaysOffset() -> Int {
        let cal = Calendar.current
        let wd = cal.component(.weekday, from: Date())
        let daysToSat = (7 - wd + 7) % 7
        return daysToSat == 0 ? 7 : daysToSat
    }

    // MARK: - 整理 → 明天安排工作台（独立容量 + 零兜底一键推荐 + 单槽速换 + 原地直写 + 3 秒撤销）

    private func dismissAllInputs() {
        isMiniTitleFocused = false
        isStarterSubFocused = false
        isTomorrowSearchFocused = false
        focusedTomorrowSlot = nil
        UIApplication.shared.dismissKeyboard()
    }

    private func showTomorrowUndo(message: String, snapshot: AppState.TomorrowDeskSnapshot) {
        tomorrowUndoSeq += 1
        let seq = tomorrowUndoSeq
        withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
            feedbackBanner = nil
            tomorrowUndoToast = TomorrowUndoBannerState(id: seq, message: message, snapshot: snapshot)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
            if tomorrowUndoToast?.id == seq {
                withAnimation(.easeOut(duration: 0.22)) {
                    tomorrowUndoToast = nil
                }
            }
        }
    }

    private func tomorrowUndoBannerView(toast: TomorrowUndoBannerState) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.uturn.backward.circle.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)
            Text(toast.message)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .lineLimit(2)
            Spacer(minLength: 6)
            Button("撤销") {
                SensoryFeedbackService.shared.selection()
                appState.restoreTomorrowDeskSnapshot(toast.snapshot)
                withAnimation(.easeOut(duration: 0.2)) {
                    tomorrowUndoToast = nil
                    feedbackBanner = "已撤销刚才的明天安排"
                }
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(BotanicalTheme.onPrimary)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(BotanicalTheme.primary)
            .clipShape(Capsule())
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(BotanicalTheme.primarySoft)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 0.9)
        )
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    @ViewBuilder
    private var tomorrowWorkspaceSection: some View {
        let cap = tomorrowCapacity
        let scheduled = appState.tomorrowScheduledDeskPlans
        let allPickable = appState.tomorrowDeskAllPickableCandidates()
        let blockedHighSignal = appState.tomorrowDeskBlockedHighSignalCandidates(includeTodayCarryover: true)

        // 1. 顶部紧凑控制栏（计数 + 1/3 容量切换 + 本地 0ms 一键推荐/换一批 + AI 精选 + 清空）
        tomorrowControlHeaderCard(cap: cap, scheduled: scheduled)

        // 1.5 AI 语义精选独立结果条（严格零兜底：加载态 / 真实推荐与理由+总评+一键填入 / 失败可重试）
        if appState.isAiSmartEnhancementActive &&
            (appState.isLoadingAiTomorrowPick || appState.aiTomorrowPick != nil || appState.aiTomorrowError != nil) {
            aiTomorrowPickResultCard(scheduled: scheduled, cap: cap)
        }

        // 2. 1~3 号实感槽位（已填槽带理由 + ⇄ 单槽替换锁 + × 移出；空槽原地直写）
        tomorrowSlotsCard(cap: cap, scheduled: scheduled)

        // 3. 高分但未拆第 1 小步的大愿望轻提示（绝不绕过门禁，点一下走 5 秒门禁）
        if !blockedHighSignal.isEmpty {
            tomorrowBlockedHighSignalStrip(candidates: Array(blockedHighSignal.prefix(2)))
        }

        // 4. 下方超快手动挑选区（搜索 + 3 轻筛选 + 今日未完全部挪入 + 单点入槽/替换）
        tomorrowManualPickSection(
            allPickable: allPickable,
            scheduled: scheduled,
            cap: cap
        )
    }

    private func tomorrowControlHeaderCard(cap: Int, scheduled: [PlanItem]) -> some View {
        let isFull = scheduled.count >= cap
        let tomorrowKey = appState.tomorrowDayKey()
        let isAutoRecommendedBadgeVisible = !scheduled.isEmpty && (
            tomorrowAutoRecommendedInSession
            || scheduled.allSatisfy { $0.autoAssignedDeskDateKey == tomorrowKey }
        )
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "sunrise.fill")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    Text("明天安排 \(scheduled.count)/\(cap)")
                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.textPrimary)
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    let nextCap = (cap == 1) ? 3 : 1
                    appState.setTomorrowDeskCapacity(nextCap)
                    recommendedSeenBatchIds.removeAll()
                    aiTomorrowSeenIds.removeAll()
                    appState.aiTomorrowPick = nil
                    appState.aiTomorrowError = nil
                    withAnimation(.easeOut(duration: 0.2)) {
                        feedbackBanner = nextCap == 1 ? "明天先只留 1 件" : "明天恢复 3 个位置"
                    }
                } label: {
                    Text(cap == 1 ? "恢复3件" : "留1件")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.primarySoft.opacity(0.9))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                if !scheduled.isEmpty {
                    Button("清空") {
                        triggerClearTomorrowSlots(currentScheduled: scheduled)
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }

                Button {
                    triggerSmartTomorrowRecommend()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isFull ? "arrow.triangle.2.circlepath" : "checklist")
                            .font(.system(size: 11, weight: .bold))
                        Text(isFull ? "换一批" : "一键推荐")
                            .font(.system(size: 12, weight: .bold))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                if appState.isAiSmartEnhancementActive {
                    Button {
                        triggerAiTomorrowPick()
                    } label: {
                        HStack(spacing: 4) {
                            if appState.isLoadingAiTomorrowPick {
                                ProgressView()
                                    .tint(BotanicalTheme.warmInk)
                                    .scaleEffect(0.65)
                            } else {
                                Image(systemName: "lightbulb.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                            }
                            Text(appState.isLoadingAiTomorrowPick ? "挑选中" : "AI 精选")
                                .font(.system(size: 11.5, weight: .bold))
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.85))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    .disabled(appState.isLoadingAiTomorrowPick)
                }
            }

            if isAutoRecommendedBadgeVisible {
                HStack(spacing: 6) {
                    Image(systemName: "checklist")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    Text("自动推荐 · 可单槽轻换")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft.opacity(0.62))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if let replacingId = replacingSlotPlanId,
               let idx = scheduled.firstIndex(where: { $0.id == replacingId }) {
                let slotTitle = appState.todayDeskPresentation(for: scheduled[idx]).displayTitle
                HStack(spacing: 8) {
                    Image(systemName: "arrow.left.arrow.right.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(BotanicalTheme.warmInk)
                    Text("正在替换第 \(idx + 1) 格「\(slotTitle)」，点下方任意一项立即换入")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button("取消") {
                        SensoryFeedbackService.shared.selection()
                        replacingSlotPlanId = nil
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.surface.opacity(0.9))
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(BotanicalTheme.warmBg)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(BotanicalTheme.warmBorder, lineWidth: 0.85)
                )
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
        )
    }

    private func tomorrowSlotsCard(cap: Int, scheduled: [PlanItem]) -> some View {
        let slotCount = max(cap, scheduled.count)
        return VStack(spacing: 9) {
            ForEach(0..<slotCount, id: \.self) { index in
                let item = index < scheduled.count ? scheduled[index] : nil
                tomorrowSlotRow(index: index, plan: item)
            }
        }
    }

    @ViewBuilder
    private func tomorrowSlotRow(index: Int, plan: PlanItem?) -> some View {
        if let plan {
            let presentation = appState.todayDeskPresentation(for: plan)
            let score = appState.tomorrowRecommendScore(for: plan, includeTodayCarryover: false)
            let isReplacing = (replacingSlotPlanId == plan.id)
            HStack(spacing: 10) {
                Text("\(index + 1)")
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(isReplacing ? BotanicalTheme.warmInk : BotanicalTheme.onPrimary)
                    .frame(width: 24, height: 24)
                    .background(isReplacing ? BotanicalTheme.warmBg : BotanicalTheme.primary)
                    .clipShape(Circle())
                    .overlay(
                        Circle().stroke(isReplacing ? BotanicalTheme.warmInk.opacity(0.6) : Color.clear, lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(presentation.displayTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(2)

                    HStack(spacing: 5) {
                        if let src = presentation.sourceLabel {
                            Text("来自「\(src)」")
                                .font(.system(size: 11))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .lineLimit(1)
                        }
                        ForEach(Array(score.reasonBadges.prefix(2)), id: \.self) { badge in
                            Text(badge)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(BotanicalTheme.primarySoft.opacity(0.85))
                                .clipShape(Capsule())
                        }
                    }
                }

                Spacer(minLength: 4)

                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    dismissAllInputs()
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                        replacingSlotPlanId = isReplacing ? nil : plan.id
                    }
                } label: {
                    Image(systemName: "arrow.left.arrow.right.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(isReplacing ? BotanicalTheme.warmInk : BotanicalTheme.primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("替换明天第\(index + 1)件事")

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.smartMarkUserInteraction()
                    if replacingSlotPlanId == plan.id {
                        replacingSlotPlanId = nil
                    }
                    let snapshot = AppState.TomorrowDeskSnapshot(originalDeskDateKeys: [plan.id: plan.deskDateKey])
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                        appState.unschedulePlanFromTomorrowDesk(id: plan.id)
                    }
                    showTomorrowUndo(message: "已移出「\(presentation.displayTitle)」", snapshot: snapshot)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 19))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("移出明天第\(index + 1)件事")
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(isReplacing ? BotanicalTheme.warmBg.opacity(0.75) : BotanicalTheme.surface.opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isReplacing ? BotanicalTheme.warmInk.opacity(0.55) : BotanicalTheme.primary.opacity(0.28), lineWidth: isReplacing ? 1.3 : 0.95)
            )
        } else {
            tomorrowEmptySlotInputRow(index: index)
        }
    }

    private func tomorrowEmptySlotInputRow(index: Int) -> some View {
        let draftBinding = Binding<String>(
            get: { index < tomorrowSlotDrafts.count ? tomorrowSlotDrafts[index] : "" },
            set: { newVal in
                if index < tomorrowSlotDrafts.count {
                    tomorrowSlotDrafts[index] = newVal
                }
            }
        )
        let hasText = !draftBinding.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return HStack(spacing: 10) {
            Text("\(index + 1)")
                .font(.system(size: 12, weight: .bold))
                .monospacedDigit()
                .foregroundColor(BotanicalTheme.primaryDark)
                .frame(width: 24, height: 24)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Circle())

            TextField("写第 \(index + 1) 件明天小事，回车直接入槽…", text: draftBinding)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($focusedTomorrowSlot, equals: index)
                .submitLabel(.done)
                .onSubmit {
                    commitTomorrowInlineSlot(index: index)
                }

            if hasText {
                Button("入槽") {
                    commitTomorrowInlineSlot(index: index)
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.onPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(BotanicalTheme.primary)
                .clipShape(Capsule())
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(BotanicalTheme.surface.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    focusedTomorrowSlot == index ? BotanicalTheme.primary.opacity(0.6) : BotanicalTheme.primary.opacity(0.24),
                    style: StrokeStyle(lineWidth: 1, dash: focusedTomorrowSlot == index ? [] : [5, 4])
                )
        )
    }

    private func tomorrowBlockedHighSignalStrip(candidates: [AppState.TomorrowDeskCandidate]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "flag.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                Text("高优待拆第 1 步（写好 1 小步即可排进明天）")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
            }

            ForEach(candidates) { entry in
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.smartMarkUserInteraction()
                    tomorrowGateReplaceTargetId = replacingSlotPlanId
                    tomorrowGatePlan = entry.plan
                } label: {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.plan.name)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .lineLimit(1)

                            HStack(spacing: 5) {
                                ForEach(Array(entry.score.reasonBadges.prefix(3)), id: \.self) { badge in
                                    Text(badge)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(BotanicalTheme.warmInk)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(BotanicalTheme.surface.opacity(0.85))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        Spacer(minLength: 4)
                        Text("定第 1 步")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.warmInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(BotanicalTheme.surface)
                            .clipShape(Capsule())
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(BotanicalTheme.warmBg.opacity(0.85))
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(BotanicalTheme.warmBorder, lineWidth: 0.85)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func tomorrowManualPickSection(
        allPickable: [AppState.TomorrowDeskCandidate],
        scheduled: [PlanItem],
        cap: Int
    ) -> some View {
        let trimmedQuery = tomorrowSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let todayCount = allPickable.filter(\.isFromTodayDesk).count
        let filtered: [AppState.TomorrowDeskCandidate] = allPickable.filter { entry in
            switch tomorrowPickFilter {
            case .all:
                break
            case .todayCarryover:
                if !entry.isFromTodayDesk { return false }
            case .recommended:
                if !entry.score.hasRealSignal || entry.plan.motivationLevel == .low { return false }
            }
            guard !trimmedQuery.isEmpty else { return true }
            let pres = appState.todayDeskPresentation(for: entry.plan)
            return entry.plan.name.localizedCaseInsensitiveContains(trimmedQuery)
                || pres.displayTitle.localizedCaseInsensitiveContains(trimmedQuery)
                || (entry.plan.categoryTag?.localizedCaseInsensitiveContains(trimmedQuery) ?? false)
        }
        let todayRows = filtered.filter(\.isFromTodayDesk)
        let otherRows = filtered.filter { !$0.isFromTodayDesk }
        let replacingIndex = replacingSlotPlanId.flatMap { rid in scheduled.firstIndex(where: { $0.id == rid }) }
        let isFull = scheduled.count >= cap

        // 搜索框 + 3 轻筛选胶囊
        VStack(alignment: .leading, spacing: 9) {
            tomorrowControlSearchBar

            HStack(spacing: 6) {
                ForEach(TomorrowPickFilter.allCases) { filter in
                    let isSelected = (tomorrowPickFilter == filter)
                    let label = (filter == .todayCarryover && todayCount > 0)
                        ? "\(filter.rawValue) (\(todayCount))"
                        : filter.rawValue
                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.smartMarkUserInteraction()
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                            tomorrowPickFilter = filter
                        }
                    } label: {
                        Text(label)
                            .font(.system(size: 11.5, weight: isSelected ? .bold : .semibold))
                            .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surface.opacity(0.88))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.top, 2)

        if allPickable.isEmpty {
            Text("愿望池和今日列表暂无可挑项，直接在上方空槽输入即可。")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.surface.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else if filtered.isEmpty {
            Text(trimmedQuery.isEmpty ? "当前筛选下暂无条目。" : "没有匹配「\(trimmedQuery)」的愿望。")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.surface.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else {
            if !todayRows.isEmpty {
                HStack(spacing: 8) {
                    Text("今日未完 (\(todayRows.count))")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                    Spacer()
                    if !isFull && replacingIndex == nil {
                        Button("全部挪到明天") {
                            triggerMoveAllTodayToTomorrow()
                        }
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.8))
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)

                ForEach(todayRows) { entry in
                    tomorrowPickCandidateRow(
                        entry: entry,
                        isFull: isFull,
                        replacingIndex: replacingIndex
                    )
                }
            }

            if !otherRows.isEmpty {
                Text(tomorrowPickFilter == .recommended ? "有推荐理由 (\(otherRows.count))" : "愿望池 (\(otherRows.count))")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 2)
                    .padding(.top, todayRows.isEmpty ? 0 : 4)

                ForEach(otherRows) { entry in
                    tomorrowPickCandidateRow(
                        entry: entry,
                        isFull: isFull,
                        replacingIndex: replacingIndex
                    )
                }
            }
        }
    }

    private func tomorrowPickCandidateRow(
        entry: AppState.TomorrowDeskCandidate,
        isFull: Bool,
        replacingIndex: Int?
    ) -> some View {
        let pres = appState.todayDeskPresentation(for: entry.plan)
        let actionLabel: String = {
            if let rIdx = replacingIndex {
                return "换入第\(rIdx + 1)格"
            }
            if isFull {
                return "替换"
            }
            return entry.isFromTodayDesk ? "挪明天" : "放明天"
        }()

        return Button {
            handleTapTomorrowCandidate(entry)
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(pres.displayTitle)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 5) {
                        if entry.needsGate {
                            Text("需定第1步")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(BotanicalTheme.warmInk)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(BotanicalTheme.warmBg)
                                .clipShape(Capsule())
                        }
                        ForEach(Array(entry.score.reasonBadges.prefix(3)), id: \.self) { badge in
                            let isUrgent = (badge == "已逾期" || badge == "今天到期" || badge == "明天到期" || badge == "今日未完" || badge == "重点")
                            Text(badge)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(isUrgent ? BotanicalTheme.warmInk : BotanicalTheme.primaryDark)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(isUrgent ? BotanicalTheme.warmBg : BotanicalTheme.primarySoft.opacity(0.85))
                                .clipShape(Capsule())
                        }
                        if entry.score.reasonBadges.isEmpty && !entry.needsGate {
                            Text(entry.plan.motivationLevel == .low ? "暂时无感" : "手动可选")
                                .font(.system(size: 10.5))
                                .foregroundColor(BotanicalTheme.textHint)
                        }
                    }
                }

                Spacer(minLength: 6)

                Text(actionLabel)
                    .font(.system(size: 11.5, weight: .bold))
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundColor(replacingIndex != nil ? BotanicalTheme.warmInk : BotanicalTheme.primaryDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(replacingIndex != nil ? BotanicalTheme.warmBg : BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(BotanicalTheme.surface.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        replacingIndex != nil ? BotanicalTheme.warmBorder : BotanicalTheme.border,
                        lineWidth: 0.85
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var tomorrowControlSearchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)

            TextField("搜索愿望或今日未完…", text: $tomorrowSearchText)
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($isTomorrowSearchFocused)
                .submitLabel(.search)

            if !tomorrowSearchText.isEmpty {
                Button {
                    tomorrowSearchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 36)
        .background(BotanicalTheme.surfaceMuted)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    // MARK: - 明天安排交互动作

    private func commitTomorrowInlineSlot(index: Int) {
        guard index < tomorrowSlotDrafts.count else { return }
        let raw = tomorrowSlotDrafts[index].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        if let created = appState.createAndScheduleTinyPlanForTomorrow(name: raw) {
            tomorrowSlotDrafts[index] = ""
            focusedTomorrowSlot = nil
            replacingSlotPlanId = nil
            withAnimation(.easeOut(duration: 0.2)) {
                feedbackBanner = "已记入明天：「\(created.name)」"
            }
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                feedbackBanner = "明天位置已满"
            }
        }
    }

    private func triggerAiTomorrowPick() {
        SensoryFeedbackService.shared.lightTap()
        dismissAllInputs()
        replacingSlotPlanId = nil
        if let currentPick = appState.aiTomorrowPick {
            aiTomorrowSeenIds.formUnion(currentPick.picks.map(\.id))
            appState.requestAiTomorrowRecommendation(excludingIds: Array(aiTomorrowSeenIds))
        } else {
            appState.requestAiTomorrowRecommendation(excludingIds: Array(aiTomorrowSeenIds))
        }
    }

    private func applyAiTomorrowPicks(
        _ picks: [(plan: PlanItem, reason: String)],
        currentScheduled: [PlanItem]
    ) {
        guard !picks.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        dismissAllInputs()
        replacingSlotPlanId = nil

        let pickedIds = picks.map(\.plan.id)
        var originalKeys: [String: String?] = [:]
        for p in currentScheduled {
            originalKeys[p.id] = p.deskDateKey
        }
        for entry in picks {
            originalKeys[entry.plan.id] = entry.plan.deskDateKey
        }

        let applied = appState.replaceTomorrowDeskPlans(
            selectedIds: pickedIds,
            allowManualAnyGreenhouse: true,
            allowFromTodayDesk: true
        )
        if applied > 0 {
            aiTomorrowSeenIds.formUnion(pickedIds)
            appState.aiTomorrowPick = nil
            appState.aiTomorrowError = nil
            showTomorrowUndo(
                message: "已按 AI 精选填入 \(applied) 件到明天",
                snapshot: AppState.TomorrowDeskSnapshot(originalDeskDateKeys: originalKeys)
            )
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                feedbackBanner = "所选愿望暂时无法填入明天，请重试或手动挑选"
            }
        }
    }

    @ViewBuilder
    private func aiTomorrowPickResultCard(scheduled: [PlanItem], cap: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if appState.isLoadingAiTomorrowPick {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(BotanicalTheme.warmInk)
                        .scaleEffect(0.75)
                    Text("AI 正在结合到期时间与精力帮你精选明天…")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            } else if let pickResult = appState.aiTomorrowPick {
                let resolvedPicks: [(plan: PlanItem, reason: String)] = Array(
                    pickResult.picks.compactMap { item -> (plan: PlanItem, reason: String)? in
                        guard let plan = appState.plans.first(where: {
                            $0.id == item.id && $0.status == .ongoing && appState.isEligibleForTodayDesk($0)
                        }) else {
                            return nil
                        }
                        return (plan, item.reason)
                    }.prefix(cap)
                )

                HStack(alignment: .top, spacing: 8) {
                    HStack(spacing: 4) {
                        Image(systemName: "lightbulb.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("AI 精选")
                            .font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())

                    Text(pickResult.summary)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 4)

                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.aiTomorrowPick = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textHint)
                            .frame(width: 24, height: 24)
                            .background(BotanicalTheme.surfaceMuted)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭 AI 精选结果")
                }

                if resolvedPicks.isEmpty {
                    HStack(spacing: 8) {
                        Text("推荐的愿望状态已变更，请重新精选。")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        Button("重试") {
                            aiTomorrowSeenIds.removeAll()
                            appState.requestAiTomorrowRecommendation(excludingIds: [])
                        }
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .buttonStyle(.plain)
                    }
                } else {
                    VStack(spacing: 6) {
                        ForEach(resolvedPicks, id: \.plan.id) { entry in
                            let title = appState.todayDeskPresentation(for: entry.plan).displayTitle
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(BotanicalTheme.primary)
                                    .frame(width: 6, height: 6)
                                Text(title)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(entry.reason)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(BotanicalTheme.primarySoft)
                                    .clipShape(Capsule())
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(.vertical, 2)

                    HStack(spacing: 8) {
                        Button {
                            applyAiTomorrowPicks(resolvedPicks, currentScheduled: scheduled)
                        } label: {
                            Text("填入这 \(resolvedPicks.count) 件")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.onPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                                .background(BotanicalTheme.primaryGradient)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                        Button("换一批") {
                            aiTomorrowSeenIds.formUnion(resolvedPicks.map(\.plan.id))
                            appState.requestAiTomorrowRecommendation(excludingIds: Array(aiTomorrowSeenIds))
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }
            } else if let err = appState.aiTomorrowError, !err.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(BotanicalTheme.warmInk)
                    Text(err)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button("重试") {
                        SensoryFeedbackService.shared.lightTap()
                        aiTomorrowSeenIds.removeAll()
                        appState.requestAiTomorrowRecommendation(excludingIds: [])
                    }
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(BotanicalTheme.warmBorder, lineWidth: 0.9)
        )
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func triggerSmartTomorrowRecommend() {
        SensoryFeedbackService.shared.lightTap()
        dismissAllInputs()
        replacingSlotPlanId = nil
        let result = appState.applySmartTomorrowRecommendation(
            excludingBatchIds: recommendedSeenBatchIds,
            includeTodayCarryover: true
        )
        if let snapshot = result.snapshot, !result.addedIds.isEmpty {
            if result.cycledToStart {
                recommendedSeenBatchIds = Set(result.appliedIds)
            } else {
                recommendedSeenBatchIds.formUnion(result.appliedIds)
            }
            let msg: String
            if result.isBatchSwap {
                msg = result.cycledToStart
                    ? "已轮换回首组推荐（\(result.appliedIds.count) 件）"
                    : "已为你换一批推荐（\(result.appliedIds.count) 件）"
            } else {
                msg = "已按真实标记补入 \(result.addedIds.count) 件"
            }
            showTomorrowUndo(message: msg, snapshot: snapshot)
        } else {
            let rankedCount = appState.tomorrowDeskRecommendedCandidates(includeTodayCarryover: true).count
            withAnimation(.easeOut(duration: 0.2)) {
                tomorrowUndoToast = nil
                if rankedCount == 0 {
                    feedbackBanner = "暂无带优先级/到期/动机标记的推荐项，可直接从下方挑或原地写"
                } else {
                    feedbackBanner = "目前只有这 \(rankedCount) 件带标记的推荐项，可从下方手动挑"
                }
            }
        }
    }

    private func triggerClearTomorrowSlots(currentScheduled: [PlanItem]) {
        SensoryFeedbackService.shared.selection()
        dismissAllInputs()
        replacingSlotPlanId = nil
        recommendedSeenBatchIds.removeAll()
        tomorrowAutoRecommendedInSession = false
        didUserClearTomorrowInSession = true
        var originalKeys: [String: String?] = [:]
        for p in currentScheduled {
            originalKeys[p.id] = p.deskDateKey
        }
        _ = appState.replaceTomorrowDeskPlans(selectedIds: [], allowManualAnyGreenhouse: true)
        showTomorrowUndo(
            message: "已清空明天安排",
            snapshot: AppState.TomorrowDeskSnapshot(originalDeskDateKeys: originalKeys)
        )
    }

    private func triggerMoveAllTodayToTomorrow() {
        SensoryFeedbackService.shared.lightTap()
        dismissAllInputs()
        replacingSlotPlanId = nil
        let res = appState.moveTodayPlansToTomorrowDesk()
        if let snapshot = res.snapshot, !res.movedIds.isEmpty {
            let suffix = res.remainingCount > 0 ? "（余 \(res.remainingCount) 件待处理）" : ""
            showTomorrowUndo(
                message: "已将 \(res.movedIds.count) 件今日未完挪到明天\(suffix)",
                snapshot: snapshot
            )
        } else if !res.blockedIds.isEmpty,
                  let firstBlocked = appState.plans.first(where: { $0.id == res.blockedIds[0] }) {
            tomorrowGateReplaceTargetId = nil
            tomorrowGatePlan = firstBlocked
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                feedbackBanner = "明天位置已满，点上方 ⇄ 可单槽替换"
            }
        }
    }

    private func handleTapTomorrowCandidate(_ entry: AppState.TomorrowDeskCandidate) {
        SensoryFeedbackService.shared.selection()
        appState.smartMarkUserInteraction()
        appState.markPlanningExplorationActivity()
        dismissAllInputs()

        if entry.needsGate || !appState.isEligibleForTodayDesk(entry.plan) {
            tomorrowGateReplaceTargetId = replacingSlotPlanId
            tomorrowGatePlan = entry.plan
            return
        }

        if let outgoingId = replacingSlotPlanId {
            let incomingTitle = appState.todayDeskPresentation(for: entry.plan).displayTitle
            let outPlan = appState.plans.first(where: { $0.id == outgoingId })
            let outTitle = outPlan.map { appState.todayDeskPresentation(for: $0).displayTitle } ?? ""
            var originalKeys: [String: String?] = [entry.plan.id: entry.plan.deskDateKey]
            if let outPlan {
                originalKeys[outPlan.id] = outPlan.deskDateKey
            }
            if appState.swapPlanOntoTomorrowDesk(incomingId: entry.plan.id, outgoingId: outgoingId) {
                appState.smartRecordAgencyFlow()
                replacingSlotPlanId = nil
                tomorrowAutoRecommendedInSession = false
                showTomorrowUndo(
                    message: "已用「\(incomingTitle)」换下「\(outTitle)」",
                    snapshot: AppState.TomorrowDeskSnapshot(originalDeskDateKeys: originalKeys)
                )
            }
            return
        }

        let res = appState.movePlanToTomorrowDesk(id: entry.plan.id)
        switch res {
        case .scheduled:
            appState.smartRecordAgencyFlow()
            let title = appState.todayDeskPresentation(for: entry.plan).displayTitle
            let snapshot = AppState.TomorrowDeskSnapshot(originalDeskDateKeys: [entry.plan.id: entry.plan.deskDateKey])
            showTomorrowUndo(
                message: entry.isFromTodayDesk ? "已将「\(title)」挪到明天" : "已放入明天：「\(title)」",
                snapshot: snapshot
            )
        case .alreadyScheduled:
            break
        case .needsStarterStep:
            tomorrowGateReplaceTargetId = nil
            tomorrowGatePlan = entry.plan
        case .deskFull:
            tomorrowSwapIncoming = entry.plan
        case .ineligible:
            withAnimation(.easeOut(duration: 0.2)) {
                feedbackBanner = "暂时无法放入明天"
            }
        }
    }

    private func afterTomorrowGatePassed(planId: String, replacingOutgoingId: String?) {
        guard let livePlan = appState.plans.first(where: { $0.id == planId }) else { return }
        if let outgoingId = replacingOutgoingId {
            let incomingTitle = appState.todayDeskPresentation(for: livePlan).displayTitle
            let outTitle = appState.plans.first(where: { $0.id == outgoingId })
                .map { appState.todayDeskPresentation(for: $0).displayTitle } ?? ""
            if appState.swapPlanOntoTomorrowDesk(incomingId: livePlan.id, outgoingId: outgoingId) {
                appState.smartRecordAgencyFlow()
                replacingSlotPlanId = nil
                withAnimation(.easeOut(duration: 0.2)) {
                    feedbackBanner = "已用「\(incomingTitle)」换下「\(outTitle)」"
                }
            }
            return
        }

        let res = appState.movePlanToTomorrowDesk(id: livePlan.id)
        switch res {
        case .scheduled:
            appState.smartRecordAgencyFlow()
            let title = appState.todayDeskPresentation(for: livePlan).displayTitle
            withAnimation(.easeOut(duration: 0.2)) {
                feedbackBanner = "已放入明天：「\(title)」"
            }
        case .deskFull:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                tomorrowSwapIncoming = livePlan
            }
        default:
            break
        }
    }

    // MARK: - 小批次收工态（轻跳转卡直达「明天」）

    @ViewBuilder
    private var emptyDeclutterState: some View {
        let nextDueExists = !appState.declutterDuePlans(includeCreatedToday: includeCreatedToday).isEmpty
        let todayCreatedExists = !includeCreatedToday && !appState.declutterDuePlans(includeCreatedToday: true).isEmpty
        let coolingCount = appState.declutterCoolingPlans().count
        let tomorrowCount = appState.tomorrowScheduledDeskPlans.count
        let cap = tomorrowCapacity

        VStack(spacing: 10) {
            Image("CanopyEmptyArchive")
                .resizable()
                .scaledToFit()
                .frame(width: 78, height: 78)

            Text(mode == .cooling ? "暂无已整理的愿望" : "这一批理完啦")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)

            Text(
                mode == .cooling
                    ? "已整理过的会先放着，不用重复查看。"
                    : (todayCreatedExists ? "今天刚记下的先放一天。" : "其余都先安稳放着。")
            )
            .font(.system(size: 12.5))
            .foregroundColor(BotanicalTheme.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)

            emptyDeclutterActionButtons(
                nextDueExists: nextDueExists,
                todayCreatedExists: todayCreatedExists,
                coolingCount: coolingCount
            )
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 14)
        .background(BotanicalTheme.surface.opacity(0.86))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

        if mode == .due {
            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.smartMarkUserInteraction()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    activeTab = .tomorrow
                    feedbackBanner = nil
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "sunrise.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .frame(width: 38, height: 38)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text("去排明天（当前 \(tomorrowCount)/\(cap)）")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("支持一键推荐、单槽速换和挪入今日未完")
                            .font(.system(size: 12))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }
                .padding(14)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 0.9)
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
        }
    }

    private func emptyDeclutterActionButtons(
        nextDueExists: Bool,
        todayCreatedExists: Bool,
        coolingCount: Int
    ) -> some View {
        HStack(spacing: 10) {
            if mode == .due && todayCreatedExists {
                emptyDeclutterPill(title: "含今天刚加的", isPrimary: true) {
                    includeCreatedToday = true
                }
            }
            if nextDueExists {
                emptyDeclutterPill(title: "再来 5 条", isPrimary: true) {
                    loadFreshDueBatch()
                }
            }
            if mode == .due && coolingCount > 0 {
                emptyDeclutterPill(title: "查看已整理", isPrimary: false) {
                    mode = .cooling
                    handledIds.removeAll()
                    activePlanId = appState.declutterCoolingPlans().first?.id
                    resetCardTransientState()
                }
            }
        }
    }

    private func emptyDeclutterPill(title: String, isPrimary: Bool, action: @escaping () -> Void) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.smartMarkUserInteraction()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                action()
                feedbackBanner = nil
            }
        } label: {
            Text(title)
                .font(.system(size: 13, weight: isPrimary ? .bold : .semibold))
                .foregroundColor(isPrimary ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isPrimary ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
