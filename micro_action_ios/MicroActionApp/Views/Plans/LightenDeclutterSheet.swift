import SwiftUI

enum DeclutterScope: String, CaseIterable, Identifiable {
    case plans = "愿望"
    case habits = "习惯"

    var id: String { rawValue }
}

enum PlanDeclutterMode: Equatable {
    case due
    case cooling
}

/// 极简两步渐进轻装整理台弹窗包装（完整逻辑由 `DeclutterWorkspaceView` 承接，同时供「此刻｜轻装」融合舞台复用）
struct LightenDeclutterSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var scope: DeclutterScope
    @State private var mode: PlanDeclutterMode = .due
    @State private var habitMode: HabitDeclutterMode = .due
    @State private var showTomorrowPreview: Bool = false
    @State private var includeCreatedToday: Bool = false
    @State private var dismissInputsSignal: Int = 0

    init(initialScope: DeclutterScope = .plans) {
        self._scope = State(initialValue: initialScope)
    }

    private var navigationTitleText: String {
        if scope == .habits {
            return habitMode == .cooling ? "已整理习惯（可改标）" : "轻装整理"
        }
        if showTomorrowPreview { return "选择明日小木盘" }
        return mode == .cooling ? "已整理（可改标）" : "轻装整理"
    }

    var body: some View {
        NavigationStack {
            DeclutterWorkspaceView(
                scope: $scope,
                mode: $mode,
                habitMode: $habitMode,
                showTomorrowPreview: $showTomorrowPreview,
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
                }
            }
        }
    }

    @ViewBuilder
    private var leadingToolbarContent: some View {
        if scope == .habits {
            if habitMode == .cooling {
                toolbarBackLabel("待整理") { habitMode = .due }
            } else if !appState.declutterCoolingHabits().isEmpty {
                toolbarIconLabel("已整理", icon: "leaf") { habitMode = .cooling }
            }
        } else if showTomorrowPreview {
            toolbarBackLabel("返回") { showTomorrowPreview = false }
        } else if mode == .cooling {
            toolbarBackLabel("待整理") { mode = .due }
        } else {
            toolbarIconLabel("明日盘", icon: "sunrise.fill") { showTomorrowPreview = true }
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
        }
    }
}

/// 可嵌入任意容器的「轻装整理」核心工作区（支持愿望/习惯双域、今日新增 24h 免打扰开关与明日小木盘）
struct DeclutterWorkspaceView: View {
    @EnvironmentObject private var appState: AppState

    @Binding var scope: DeclutterScope
    @Binding var mode: PlanDeclutterMode
    @Binding var habitMode: HabitDeclutterMode
    @Binding var showTomorrowPreview: Bool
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

    @State private var tomorrowSelectedIds: Set<String> = []
    @State private var hasInitializedTomorrowSelection: Bool = false
    @State private var tomorrowInlineHint: String? = nil
    @State private var tomorrowSearchText: String = ""
    @State private var cachedTomorrowRows: [TomorrowRankedRow] = []
    @State private var cachedTopDefaultIds: Set<String> = []
    @State private var cachedSmartTopIds: Set<String> = []
    @State private var cachedTomorrowDayKey: String = ""
    @State private var tomorrowGatePlan: PlanItem? = nil
    @State private var tomorrowSwapIncoming: PlanItem? = nil

    @FocusState private var isMiniTitleFocused: Bool
    @FocusState private var isStarterSubFocused: Bool
    @FocusState private var isTomorrowSearchFocused: Bool

    private let maxBatchSize = 5

    private var tomorrowCapacity: Int {
        appState.dailyEnergyLevel.deskCapacity
    }

    private var filteredTomorrowRows: [TomorrowRankedRow] {
        let q = tomorrowSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return cachedTomorrowRows }
        return cachedTomorrowRows.filter { row in
            row.plan.name.localizedCaseInsensitiveContains(q)
                || row.presentation.displayTitle.localizedCaseInsensitiveContains(q)
                || (row.plan.categoryTag?.localizedCaseInsensitiveContains(q) ?? false)
        }
    }

    private var validTomorrowSelectedIds: [String] {
        cachedTomorrowRows.map(\.plan.id).filter { tomorrowSelectedIds.contains($0) }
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

    /// 锁定当前正在整理的愿望 ID：用户原地标动机、改小标题、写起手小步或绑锚点时卡片保持不动，直到显式选择去向再切下一张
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
                refreshTomorrowCandidatesCache()
                if showTomorrowPreview || currentPlan == nil {
                    prepareTomorrowSelection(resetToDefault: !hasInitializedTomorrowSelection)
                }
            }
            .onChange(of: currentPlan?.id) { newId in
                if newId == nil {
                    refreshTomorrowCandidatesCache()
                    prepareTomorrowSelection(resetToDefault: true)
                }
            }
            .onChange(of: appState.plans) { _ in
                if showTomorrowPreview || currentPlan == nil {
                    refreshTomorrowCandidatesCache()
                }
            }
            .onChange(of: appState.dailyEnergyLevel) { _ in
                refreshTomorrowCandidatesCache()
                reconcileTomorrowSelectionForCurrentCapacity()
            }
            .onChange(of: includeCreatedToday) { _ in
                feedbackBanner = nil
                if mode == .due {
                    loadFreshDueBatch()
                }
            }
            .onChange(of: scope) { newScope in
                if newScope == .habits && showTomorrowPreview {
                    showTomorrowPreview = false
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
            .onChange(of: showTomorrowPreview) { isPreview in
                if isPreview {
                    dismissAllInputs()
                    tomorrowSearchText = ""
                    refreshTomorrowCandidatesCache()
                    prepareTomorrowSelection(resetToDefault: true)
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
                if !(scope == .plans && showTomorrowPreview) {
                    scopeSegmentedBar
                    if showCompactFilterStrip {
                        declutterFilterStrip
                    }
                }

                if let feedbackBanner {
                    declutterFeedbackBanner(text: feedbackBanner)
                }

                if scope == .habits {
                    HabitDeclutterPanel(
                        mode: $habitMode,
                        feedbackBanner: $feedbackBanner,
                        includeCreatedToday: $includeCreatedToday,
                        dismissInputsSignal: habitDismissSignal
                    )
                } else if showTomorrowPreview {
                    tomorrowDeskPreviewCard(isStandalone: true)
                } else if let plan = currentPlan {
                    declutterCard(for: plan)
                } else {
                    emptyDeclutterState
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
                withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                    includeCreatedToday.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: includeCreatedToday ? "checkmark.circle.fill" : "clock")
                        .font(.system(size: 11, weight: .bold))
                    Text("含今日新增")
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

            if !includeCreatedToday {
                Text("今日新增先歇 24h")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if scope == .plans {
                if mode == .cooling {
                    filterModeButton(title: "回待整理", isActive: true) {
                        switchToDueMode()
                    }
                } else if !appState.declutterCoolingPlans().isEmpty {
                    filterModeButton(title: "已整理", isActive: false) {
                        mode = .cooling
                    }
                }
            } else {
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
        TodayDeskStarterGateSheet(
            plan: gatePlan,
            targetDeskLabel: "明日小木盘",
            onSubmitStarterStep: { step in
                _ = appState.addSubPlan(parentId: gatePlan.id, name: step)
                refreshTomorrowCandidatesCache()
                afterTomorrowGatePassed(planId: gatePlan.id)
            },
            onMarkTinyDirect: {
                appState.updatePlanAbilityTiny(id: gatePlan.id, isTiny: true)
                refreshTomorrowCandidatesCache()
                afterTomorrowGatePassed(planId: gatePlan.id)
            },
            onCancel: {}
        )
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func tomorrowSwapSheet(incoming: PlanItem) -> some View {
        let incomingPres = appState.todayDeskPresentation(for: incoming)
        let selectedSlots = cachedTomorrowRows
            .filter { tomorrowSelectedIds.contains($0.plan.id) }
            .map(\.presentation)
        return DeskSlotSwapSheet(
            title: "明日盘 1 进 1 出",
            subtitle: "明日小木盘已选满 \(tomorrowCapacity) 件，点一下想换下的那件，把「\(incomingPres.displayTitle)」放进来。",
            currentSlots: selectedSlots,
            onPickOutgoing: { outgoingId in
                var next = Set(validTomorrowSelectedIds)
                next.remove(outgoingId)
                next.insert(incoming.id)
                tomorrowSelectedIds = next
                let outTitle = cachedTomorrowRows.first(where: { $0.plan.id == outgoingId })?.presentation.displayTitle ?? ""
                tomorrowInlineHint = "已用「\(incomingPres.displayTitle)」换下「\(outTitle)」"
                tomorrowSwapIncoming = nil
            },
            onCancel: {
                tomorrowSwapIncoming = nil
            }
        )
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private var scopeSegmentedBar: some View {
        HStack(spacing: 4) {
            ForEach(DeclutterScope.allCases) { item in
                let isSelected = scope == item
                Button {
                    guard scope != item else { return }
                    SensoryFeedbackService.shared.selection()
                    dismissAllInputs()
                    habitDismissSignal += 1
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                        scope = item
                        feedbackBanner = nil
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item == .plans ? "checkmark.square" : "leaf.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text(item.rawValue)
                            .font(.system(size: 13, weight: isSelected ? .bold : .semibold))
                    }
                    .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 32)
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
            Text("先轻声分流一下：是真的不需要，还是看着偏大有点发怵？")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)

            HStack(spacing: 8) {
                Button("真不感兴趣 · 14 天后看") {
                    SensoryFeedbackService.shared.selection()
                    appState.handleLowMotivationBranchForPlan(planId: plan.id, choice: .trueDisinterest)
                    lowMotivationBranchPlanId = nil
                    advanceAfterAction(planId: plan.id, banner: "「\(plan.name)」已标无感，14 天后再复检")
                }
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(BotanicalTheme.surface)
                .clipShape(Capsule())
                .buttonStyle(.plain)

                Button("其实是太大 · 一刀切小") {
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
            Text("缩减行动量")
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

            TextField("写 1 个起手小步，回车即存…", text: $starterSubDraft)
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
                            let isBound = anchor.planIds.contains(plan.id)
                            Button {
                                SensoryFeedbackService.shared.selection()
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
                        Text("确认不做了 · 归档并盖章")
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
            let cooldown = appState.declutterCooldownDays(for: plan)
            advanceAfterAction(planId: plan.id, banner: "已记好「\(plan.name)」，\(cooldown) 天后再复检")
        } label: {
            HStack(spacing: 8) {
                Text("记好了，下一张")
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

        HStack(spacing: 16) {
            Button("先放着") {
                SensoryFeedbackService.shared.selection()
                appState.markPlanDeclutterReviewed(id: plan.id)
                let cooldown = appState.declutterCooldownDays(for: plan)
                advanceAfterAction(planId: plan.id, banner: "「\(plan.name)」先放着，\(cooldown) 天后再看")
            }
            .foregroundColor(BotanicalTheme.textSecondary)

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
            SensoryFeedbackService.shared.lightTap()
            feedbackBanner = "已改小为「\(trimmed)」"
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

    // MARK: - 明日小木盘推荐预览微调（仅由导航栏「明日盘」或收工态进入；缓存评分 + 真 LazyVStack 扁平渲染）

    private func dismissAllInputs() {
        isMiniTitleFocused = false
        isStarterSubFocused = false
        isTomorrowSearchFocused = false
        UIApplication.shared.dismissKeyboard()
    }

    private func refreshTomorrowCandidatesCache() {
        let ranked = appState.tomorrowDeskSelectableCandidates()
        cachedTomorrowRows = ranked.enumerated().map { idx, item in
            TomorrowRankedRow(
                rank: idx + 1,
                plan: item.plan,
                presentation: appState.todayDeskPresentation(for: item.plan),
                score: item.score,
                needsGate: !appState.isEligibleForTodayDesk(item.plan)
            )
        }
        // 优先保留用户手动预约锁定的明日盘项，其余空槽位动态补齐最新高分推荐
        cachedTopDefaultIds = Set(appState.defaultTomorrowDeskRecommendedIds())
        cachedSmartTopIds = Set(appState.tomorrowDeskRecommendedCandidates().prefix(tomorrowCapacity).map(\.plan.id))
        cachedTomorrowDayKey = appState.tomorrowDayKey()
    }

    private func prepareTomorrowSelection(resetToDefault: Bool) {
        let rankedIds = Set(cachedTomorrowRows.map(\.plan.id))
        if resetToDefault || !hasInitializedTomorrowSelection {
            tomorrowSelectedIds = cachedTopDefaultIds
            hasInitializedTomorrowSelection = true
        } else {
            let trimmed = cachedTomorrowRows
                .map(\.plan.id)
                .filter { tomorrowSelectedIds.contains($0) && rankedIds.contains($0) }
                .prefix(tomorrowCapacity)
            tomorrowSelectedIds = Set(trimmed)
        }
        tomorrowInlineHint = nil
    }

    private func reconcileTomorrowSelectionForCurrentCapacity() {
        guard hasInitializedTomorrowSelection || showTomorrowPreview || currentPlan == nil else { return }
        let orderedValid = validTomorrowSelectedIds
        if orderedValid.count > tomorrowCapacity {
            tomorrowSelectedIds = Set(orderedValid.prefix(tomorrowCapacity))
        } else {
            tomorrowSelectedIds = Set(orderedValid)
        }
        tomorrowInlineHint = nil
    }

    private func toggleTomorrowCandidateSelection(_ planId: String) {
        SensoryFeedbackService.shared.selection()
        let currentValid = Set(validTomorrowSelectedIds)
        if currentValid.contains(planId) {
            var next = currentValid
            next.remove(planId)
            tomorrowSelectedIds = next
            tomorrowInlineHint = nil
            return
        }
        guard let row = cachedTomorrowRows.first(where: { $0.plan.id == planId }) else { return }
        if row.needsGate || !appState.isEligibleForTodayDesk(row.plan) {
            tomorrowGatePlan = row.plan
            return
        }
        if tomorrowCapacity <= 1 {
            tomorrowSelectedIds = [planId]
            tomorrowInlineHint = nil
        } else if currentValid.count < tomorrowCapacity {
            var next = currentValid
            next.insert(planId)
            tomorrowSelectedIds = next
            tomorrowInlineHint = nil
        } else {
            tomorrowSwapIncoming = row.plan
        }
    }

    private func afterTomorrowGatePassed(planId: String) {
        let currentValid = Set(validTomorrowSelectedIds)
        if tomorrowCapacity <= 1 {
            tomorrowSelectedIds = [planId]
            tomorrowInlineHint = nil
        } else if currentValid.count < tomorrowCapacity {
            var next = currentValid
            next.insert(planId)
            tomorrowSelectedIds = next
            tomorrowInlineHint = nil
        } else if let incoming = appState.plans.first(where: { $0.id == planId }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                tomorrowSwapIncoming = incoming
            }
        }
    }

    private func commitTomorrowDeskSelection() {
        dismissAllInputs()
        let orderedSelected = validTomorrowSelectedIds
        let written = appState.replaceTomorrowDeskPlans(
            selectedIds: orderedSelected,
            allowManualAnyGreenhouse: true
        )
        SensoryFeedbackService.shared.lightTap()
        refreshTomorrowCandidatesCache()
        tomorrowSelectedIds = Set(orderedSelected.prefix(tomorrowCapacity))
        tomorrowInlineHint = nil
        withAnimation(.easeOut(duration: 0.20)) {
            if written > 0 {
                feedbackBanner = "已将 \(written) 件愿望放进明天小木盘"
            } else {
                feedbackBanner = "已清空明天小木盘预约"
            }
        }
    }

    @ViewBuilder
    private func tomorrowDeskPreviewCard(isStandalone: Bool) -> some View {
        let allPool = cachedTomorrowRows
        let rows = filteredTomorrowRows
        let cap = tomorrowCapacity
        let validSelected = validTomorrowSelectedIds
        let smartTopSet = cachedSmartTopIds
        let existingTomorrowCount = allPool.filter { !cachedTomorrowDayKey.isEmpty && $0.plan.deskDateKey == cachedTomorrowDayKey }.count
        let trimmedQuery = tomorrowSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let smartRows = rows.filter { !$0.needsGate && $0.score.hasAnyFoggSignal && $0.plan.motivationLevel != .low }
        let manualRows = rows.filter { $0.needsGate || !($0.score.hasAnyFoggSignal && $0.plan.motivationLevel != .low) }

        // 1. 顶部控制卡（标题 + 计数 + 清空 + 搜索）
        tomorrowControlCard(
            allPoolCount: allPool.count,
            cap: cap,
            validSelected: validSelected,
            smartTopSet: smartTopSet
        )

        // 2. 候选列表（直接扁平直挂外层 LazyVStack，绝不包进 VStack，做到真正按需渲染与瞬间退场）
        tomorrowCandidateListSection(
            allPoolEmpty: allPool.isEmpty,
            rows: rows,
            cap: cap,
            trimmedQuery: trimmedQuery,
            smartRows: smartRows,
            manualRows: manualRows,
            validSelected: validSelected,
            existingTomorrowCount: existingTomorrowCount
        )

        if isStandalone, currentPlan != nil {
            Button {
                SensoryFeedbackService.shared.selection()
                dismissAllInputs()
                showTomorrowPreview = false
                tomorrowInlineHint = nil
            } label: {
                Text("返回继续整理")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
        }
    }

    private func tomorrowControlCard(
        allPoolCount: Int,
        cap: Int,
        validSelected: [String],
        smartTopSet: Set<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            tomorrowControlHeader(allPoolCount: allPoolCount, cap: cap, validSelected: validSelected)

            HStack(alignment: .top, spacing: 8) {
                Text("三要素准备就绪的愿望排在前面；满 \(cap) 件时直接点新项即可 1 进 1 出替换。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if !smartTopSet.isEmpty, Set(validSelected) != smartTopSet {
                    Spacer(minLength: 4)
                    Button("按三要素重勾") {
                        SensoryFeedbackService.shared.selection()
                        tomorrowSelectedIds = smartTopSet
                        tomorrowInlineHint = nil
                    }
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                    .fixedSize(horizontal: true, vertical: false)
                    .buttonStyle(.plain)
                }
            }

            if allPoolCount > 0 {
                tomorrowControlSearchBar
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

    private func tomorrowControlHeader(
        allPoolCount: Int,
        cap: Int,
        validSelected: [String]
    ) -> some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sunrise.fill")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Text("明日小木盘")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
            }

            Spacer()

            if !validSelected.isEmpty {
                Button("清空") {
                    SensoryFeedbackService.shared.selection()
                    tomorrowSelectedIds.removeAll()
                    tomorrowInlineHint = nil
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
                .buttonStyle(.plain)
            }

            if allPoolCount > 0 {
                Text("已选 \(validSelected.count)/\(cap)")
                    .font(.system(size: 11.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
            }
        }
    }

    private var tomorrowControlSearchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)

            TextField("搜索温室愿望，直接勾选进明天…", text: $tomorrowSearchText)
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

    @ViewBuilder
    private func tomorrowCandidateListSection(
        allPoolEmpty: Bool,
        rows: [TomorrowRankedRow],
        cap: Int,
        trimmedQuery: String,
        smartRows: [TomorrowRankedRow],
        manualRows: [TomorrowRankedRow],
        validSelected: [String],
        existingTomorrowCount: Int
    ) -> some View {
        if allPoolEmpty {
            Text("温室里目前还没有进行中的愿望。")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.surface.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else if rows.isEmpty {
            Text("没有找到匹配「\(trimmedQuery)」的愿望。")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.surface.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else {
            if trimmedQuery.isEmpty && !smartRows.isEmpty && !manualRows.isEmpty {
                Text("三要素顺手推荐")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 4)

                ForEach(smartRows) { row in
                    tomorrowCandidateCell(row: row, cap: cap)
                }

                Text("其他温室愿望（可按需任选）")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 4)
                    .padding(.top, 4)

                ForEach(manualRows) { row in
                    tomorrowCandidateCell(row: row, cap: cap)
                }
            } else {
                ForEach(rows) { row in
                    tomorrowCandidateCell(row: row, cap: cap)
                }
            }

            if let tomorrowInlineHint {
                Text(tomorrowInlineHint)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            tomorrowCommitActionButton(
                validSelectedCount: validSelected.count,
                cap: cap,
                existingTomorrowCount: existingTomorrowCount
            )
        }
    }

    private func tomorrowCandidateCell(row: TomorrowRankedRow, cap: Int) -> some View {
        TomorrowCandidateRowCell(
            row: row,
            cap: cap,
            isSelected: tomorrowSelectedIds.contains(row.plan.id),
            isAlreadyScheduled: !cachedTomorrowDayKey.isEmpty && row.plan.deskDateKey == cachedTomorrowDayKey,
            onToggle: { toggleTomorrowCandidateSelection(row.plan.id) }
        )
        .equatable()
        .id(row.id)
    }

    private func tomorrowCommitActionButton(
        validSelectedCount: Int,
        cap: Int,
        existingTomorrowCount: Int
    ) -> some View {
        let canClearExisting = validSelectedCount == 0 && existingTomorrowCount > 0
        let isButtonDisabled = validSelectedCount == 0 && !canClearExisting
        let buttonTitle = validSelectedCount == 0
            ? (canClearExisting ? "清空明天小木盘预约" : "请至少勾选 1 件愿望")
            : "放进明天小木盘（\(validSelectedCount)/\(cap)）"

        return Button {
            commitTomorrowDeskSelection()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: canClearExisting ? "arrow.uturn.backward" : "sunrise.fill")
                    .font(.system(size: 13, weight: .bold))
                Text(buttonTitle)
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundColor(isButtonDisabled ? BotanicalTheme.textHint : BotanicalTheme.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background {
                if isButtonDisabled {
                    BotanicalTheme.surfaceMuted
                } else {
                    BotanicalTheme.primaryGradient
                }
            }
            .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        .disabled(isButtonDisabled)
        .padding(.top, 4)
    }

    // MARK: - 小批次收工态（绝不展示“余 46 条”总分母；扁平挂入 LazyVStack 避免锁定明日盘懒加载）

    @ViewBuilder
    private var emptyDeclutterState: some View {
        let nextDueExists = !appState.declutterDuePlans(includeCreatedToday: includeCreatedToday).isEmpty
        let todayCreatedExists = !includeCreatedToday && !appState.declutterDuePlans(includeCreatedToday: true).isEmpty
        let coolingCount = appState.declutterCoolingPlans().count

        VStack(spacing: 10) {
            Image("CanopyEmptyArchive")
                .resizable()
                .scaledToFit()
                .frame(width: 78, height: 78)

            Text(mode == .cooling ? "暂时没有可改标的愿望" : "这一小批已经理清啦")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)

            Text(
                mode == .cooling
                    ? "点「再来 5 条」或回待整理队列即可继续。"
                    : (todayCreatedExists
                        ? "今日新增的愿望先静置 24 小时，其余已按「很想做 3 天 / 有点想 7 天 / 无感 14 天」进入冷却。"
                        : "标记过的愿望会按「很想做 3 天 / 有点想 7 天 / 无感 14 天」自动冷却，不再反复堆满屏幕。")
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
            tomorrowDeskPreviewCard(isStandalone: false)
        }
    }

    private func emptyDeclutterActionButtons(
        nextDueExists: Bool,
        todayCreatedExists: Bool,
        coolingCount: Int
    ) -> some View {
        HStack(spacing: 10) {
            if mode == .due && todayCreatedExists {
                emptyDeclutterPill(title: "含今日新增", isPrimary: true) {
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

private struct TomorrowRankedRow: Identifiable, Equatable {
    let rank: Int
    let plan: PlanItem
    let presentation: TodayDeskSlotPresentation
    let score: PlanFoggScoreBreakdown
    let needsGate: Bool
    var id: String { plan.id }
}

private struct TomorrowCandidateRowCell: View, Equatable {
    let row: TomorrowRankedRow
    let cap: Int
    let isSelected: Bool
    let isAlreadyScheduled: Bool
    let onToggle: () -> Void

    static func == (lhs: TomorrowCandidateRowCell, rhs: TomorrowCandidateRowCell) -> Bool {
        lhs.row == rhs.row &&
        lhs.cap == rhs.cap &&
        lhs.isSelected == rhs.isSelected &&
        lhs.isAlreadyScheduled == rhs.isAlreadyScheduled
    }

    var body: some View {
        let pres = row.presentation
        let isPositiveScored = !row.needsGate && row.score.hasAnyFoggSignal && row.plan.motivationLevel != .low

        Button(action: onToggle) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(isSelected ? BotanicalTheme.primary : BotanicalTheme.textHint)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 5) {
                    titleHeaderRow(isPositiveScored: isPositiveScored)

                    if let src = pres.sourceLabel {
                        Text(src)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .lineLimit(1)
                    }

                    statusBadgesRow(isPositiveScored: isPositiveScored)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? BotanicalTheme.primarySoft.opacity(0.62) : BotanicalTheme.surface.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? BotanicalTheme.primary.opacity(0.38) : BotanicalTheme.border, lineWidth: 0.85)
            )
        }
        .buttonStyle(.plain)
    }

    private func titleHeaderRow(isPositiveScored: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if isPositiveScored {
                Text("#\(row.rank)")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(row.rank <= cap ? BotanicalTheme.primaryDark : BotanicalTheme.textHint)
            }

            Text(row.presentation.displayTitle)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 4)

            if isAlreadyScheduled {
                Text("已预约")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private func statusBadgesRow(isPositiveScored: Bool) -> some View {
        let plan = row.plan
        let score = row.score

        return HStack(spacing: 6) {
            if row.needsGate {
                Text("需定起手步")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .lineLimit(1)
            } else if isPositiveScored {
                FoggTriadStatusPill(
                    breakdown: score,
                    compact: true,
                    showWhenAllOff: false
                )
            } else if plan.motivationLevel == .low {
                Text("暂时无感")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
                    .lineLimit(1)
            } else {
                Text("未标动机 · 可选")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
                    .lineLimit(1)
            }

            if let mot = plan.motivationLevel, mot != .low {
                Text(mot.label)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
            }

            if score.abilityScore > 0 {
                Text("已缩量")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
            }

            if score.promptScore > 0 {
                Text("已绑锚点")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .lineLimit(1)
            }
        }
    }
}
