import SwiftUI
import UniformTypeIdentifiers

/// 愿望待办中心视图（智能排期视图 / 标签筛选 / 拖拽排序 / 无遮挡吸底连录 / 防打断可撤回完成）
struct PlanListView: View {
    var onQuickAdd: () -> Void = {}
    var onOpenShineJar: () -> Void = {}
    var onSwitchTab: (MainTabView.ActiveTab) -> Void = { _ in }
    var onOpenSearch: () -> Void = {}

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var expandedPlanId: String? = nil
    @State private var showCompleted: Bool = true
    @State private var editingPlan: PlanItem? = nil
    @State private var reminderTargetPlan: PlanItem? = nil
    @State private var toastText: String? = nil
    @State private var selectedSmartView: PlanSmartView = .all
    @State private var selectedTagFilter: String? = nil
    @State private var bypassLowEnergyShield: Bool = false
    @State private var subCaptureParentId: String? = nil
    @State private var subCaptureDraft: String = ""
    @FocusState private var isFloatingSubCaptureFocused: Bool
    @State private var showBirdVenting: Bool = false
    @State private var showVentingAiSettings: Bool = false
    @State private var deletedSubSnapshot: DeletedSubPlanSnapshot? = nil
    @State private var undoDismissToken: Int = 0
    @State private var lowEnergyDeckIndex: Int = 0
    @State private var deckDragOffsetY: CGFloat = 0
    @State private var draggingTopPlanId: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var availableCategoryTags: [String] {
        var seen = Set<String>()
        var tags: [String] = []
        for p in appState.topLevelOngoingPlans {
            if let tag = p.categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines), !tag.isEmpty, seen.insert(tag).inserted {
                tags.append(tag)
            }
        }
        return tags
    }

    private func smartViewCount(_ view: PlanSmartView) -> Int {
        filterBySmartView(appState.topLevelOngoingPlans, view: view).count
    }

    private func filterBySmartView(_ items: [PlanItem], view: PlanSmartView) -> [PlanItem] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let endOfToday = cal.date(byAdding: .day, value: 1, to: todayStart) ?? Date()
        let upcomingEnd = cal.date(byAdding: .day, value: 7, to: todayStart) ?? Date()

        switch view {
        case .all:
            return items
        case .today:
            return items.filter { p in
                guard let ms = p.dueDateMs else { return false }
                let d = Date(timeIntervalSince1970: TimeInterval(ms) / 1000.0)
                return d < endOfToday
            }
        case .upcoming:
            return items.filter { p in
                guard let ms = p.dueDateMs else { return false }
                let d = Date(timeIntervalSince1970: TimeInterval(ms) / 1000.0)
                return d >= endOfToday && d < upcomingEnd
            }
        case .easy:
            return items.filter { $0.isEasyToHandle }
        }
    }

    private func sortTopPlans(_ items: [PlanItem]) -> [PlanItem] {
        switch appState.planSortMode {
        case .manual:
            return items.sorted { a, b in
                if a.isMainContradiction != b.isMainContradiction { return a.isMainContradiction }
                switch (a.sortOrder, b.sortOrder) {
                case let (.some(oa), .some(ob)):
                    if oa != ob { return oa < ob }
                case (.some, .none): return true
                case (.none, .some): return false
                case (.none, .none): break
                }
                if a.isPinned != b.isPinned { return a.isPinned }
                if a.createTime != b.createTime { return a.createTime > b.createTime }
                return a.id > b.id
            }
        case .dueDate:
            return items.sorted { a, b in
                switch (a.dueDateMs, b.dueDateMs) {
                case let (.some(da), .some(db)): if da != db { return da < db }
                case (.some, .none): return true
                case (.none, .some): return false
                case (.none, .none): break
                }
                return a.priorityLevel > b.priorityLevel
            }
        case .priority:
            return items.sorted { a, b in
                if a.priorityLevel != b.priorityLevel { return a.priorityLevel > b.priorityLevel }
                if a.isMainContradiction != b.isMainContradiction { return a.isMainContradiction }
                return a.createTime > b.createTime
            }
        case .newest:
            return items.sorted { $0.createTime > $1.createTime }
        }
    }

    private var displayedOngoingPlans: [PlanItem] {
        var list = filterBySmartView(appState.topLevelOngoingPlans, view: selectedSmartView)
        if let tag = selectedTagFilter {
            list = list.filter { $0.categoryTag == tag }
        }
        return sortTopPlans(list)
    }

    private var isLowEnergyShieldActive: Bool {
        appState.dailyEnergyLevel == .low && !bypassLowEnergyShield
    }

    var body: some View {
        Group {
            if isLowEnergyShieldActive {
                lowEnergyShieldFullScreenContainer
            } else {
                standardPlanListScrollView
            }
        }
        .overlay(alignment: .top) {
            if let toast = toastText {
                Text(toast)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(BotanicalTheme.primaryDark.opacity(0.95))
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.14), radius: 10, y: 4)
                    .padding(.top, 6)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: 8) {
                if let snapshot = deletedSubSnapshot {
                    subPlanUndoBanner(snapshot: snapshot)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else if let undoToast = appState.activePlanUndoToast {
                    planActionUndoBanner(toast: undoToast)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, (subCaptureParentId != nil || appState.isInlineKeyboardEditing) ? 12 : 88)
        }
        .safeAreaInset(edge: .bottom) {
            if let parentId = subCaptureParentId,
               let parentPlan = appState.plans.first(where: { $0.id == parentId }) {
                floatingSubPlanCaptureBar(for: parentPlan)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if subCaptureParentId != nil || isFloatingSubCaptureFocused {
                    Spacer()
                    Button("关闭") {
                        closeSubCaptureBar()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)

                    Button("完成") {
                        if !subCaptureDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                           let pid = subCaptureParentId {
                            submitFloatingSubDraft(parentId: pid, dismissAfter: true)
                        } else {
                            closeSubCaptureBar()
                        }
                    }
                    .fontWeight(.bold)
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
        .onChange(of: isFloatingSubCaptureFocused) { focused in
            syncInlineKeyboardState(focused: focused, hasCaptureBar: subCaptureParentId != nil)
        }
        .onChange(of: subCaptureParentId) { newId in
            syncInlineKeyboardState(focused: isFloatingSubCaptureFocused, hasCaptureBar: newId != nil)
        }
        .sheet(item: $editingPlan) { plan in
            AddPlanSheet(editingPlan: plan)
        }
        .sheet(item: $reminderTargetPlan) { plan in
            PlanReminderOptionSheet(plan: plan) { message in
                expandedPlanId = nil
                showToast(message)
            }
        }
        .sheet(isPresented: $showBirdVenting) {
            BirdVentingSheet(
                onOpenSettingsAi: {
                    showVentingAiSettings = true
                },
                onFocusSingleStep: {
                    bypassLowEnergyShield = false
                }
            )
            .environmentObject(appState)
            .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
        .sheet(isPresented: $showVentingAiSettings) {
            SettingsSheet(initialSection: .customAi)
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
    }

    private var lowEnergyShieldFullScreenContainer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HeaderHeroBannerCard(
                todayShineCount: appState.todayShineCount,
                mainContradictionCount: appState.mainContradictionPlans.count,
                ongoingCount: appState.topLevelOngoingPlans.count,
                onTapScene: onOpenShineJar
            )

            dailyEnergyCalibrationBar

            Spacer(minLength: 4)

            lowEnergySingleFocusShieldCard
                .transition(.opacity.combined(with: .scale(scale: 0.97)))

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .padding(.bottom, 88)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var standardPlanListScrollView: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 5) {
                    HeaderHeroBannerCard(
                        todayShineCount: appState.todayShineCount,
                        mainContradictionCount: appState.mainContradictionPlans.count,
                        ongoingCount: appState.topLevelOngoingPlans.count,
                        onTapScene: onOpenShineJar
                    )

                    // 收拢顶部紧凑控制条：3 档今日电量 + 一键倾诉 + 全局搜索 + 排序
                    compactTodoControlBar
                        .padding(.bottom, 2)

                    if !appState.topLevelOngoingPlans.isEmpty {
                        smartViewAndTagFilterBar
                            .padding(.bottom, 2)
                    }

                    if appState.topLevelOngoingPlans.isEmpty {
                        emptyStateView
                    } else if selectedSmartView != .all || selectedTagFilter != nil || appState.planSortMode != .manual {
                        if displayedOngoingPlans.isEmpty {
                            HStack(spacing: 8) {
                                Image(systemName: "tray")
                                    .font(.system(size: 15))
                                    .foregroundColor(BotanicalTheme.primary)
                                Text("当前筛选下暂无愿望")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(BotanicalTheme.surface.opacity(0.9))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else {
                            ForEach(displayedOngoingPlans) { plan in
                                planRowCard(plan, allowSwipeContradiction: true)
                                    .id(plan.id)
                            }
                        }
                    } else {
                        let mainList = displayedOngoingPlans.filter { $0.isMainContradiction }
                        let normalList = displayedOngoingPlans.filter { !$0.isMainContradiction }
                        if !mainList.isEmpty {
                            mainContradictionHeader(count: mainList.count)
                                .padding(.horizontal, 2)

                            ForEach(mainList) { plan in
                                planRowCard(plan, allowSwipeContradiction: true)
                                    .id(plan.id)
                                    .onDrag {
                                        draggingTopPlanId = plan.id
                                        return NSItemProvider(object: plan.id as NSString)
                                    }
                                    .onDrop(
                                        of: [UTType.text],
                                        delegate: TopPlanReorderDropDelegate(
                                            targetId: plan.id,
                                            plans: mainList,
                                            draggingPlanId: $draggingTopPlanId,
                                            onReorder: { orderedIds in
                                                withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                                    appState.reorderTopLevelPlans(orderedIds: orderedIds + normalList.map(\.id))
                                                }
                                            }
                                        )
                                    )
                            }
                        }

                        if !normalList.isEmpty {
                            if !mainList.isEmpty {
                                EditorialSectionHeaderView(
                                    title: "其他愿望",
                                    count: normalList.count,
                                    accent: BotanicalTheme.primary
                                )
                            }

                            ForEach(normalList) { plan in
                                planRowCard(plan, allowSwipeContradiction: true)
                                    .id(plan.id)
                                    .onDrag {
                                        draggingTopPlanId = plan.id
                                        return NSItemProvider(object: plan.id as NSString)
                                    }
                                    .onDrop(
                                        of: [UTType.text],
                                        delegate: TopPlanReorderDropDelegate(
                                            targetId: plan.id,
                                            plans: normalList,
                                            draggingPlanId: $draggingTopPlanId,
                                            onReorder: { orderedIds in
                                                withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                                    appState.reorderTopLevelPlans(orderedIds: mainList.map(\.id) + orderedIds)
                                                }
                                            }
                                        )
                                    )
                            }
                        }
                    }

                    if !appState.completedPlans.isEmpty {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.easeInOut(duration: 0.24)) {
                                showCompleted.toggle()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text("已完成")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)

                                Text("\(appState.completedPlans.count)")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3)
                                    .background(BotanicalTheme.primarySoft)
                                    .clipShape(Capsule())

                                Spacer()

                                Image(systemName: showCompleted ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textHint)
                            }
                            .padding(.top, 10)
                            .padding(.bottom, 2)
                        }
                        .buttonStyle(.plain)

                        if showCompleted {
                            ForEach(appState.completedPlans) { plan in
                                planRowCard(plan, allowSwipeContradiction: false)
                                    .id(plan.id)
                            }
                        }
                    }

                    // 无任务「存在即值得」常驻温柔留白入口
                    presenceWorthCelebratingCard
                        .padding(.top, 6)

                    Color.clear
                        .frame(height: subCaptureParentId != nil ? 96 : 112)
                }
                .padding(.horizontal, 16)
                .padding(.top, 2)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(ScrollMotionPauseProbe().frame(width: 0, height: 0))
            .onAppear {
                consumePendingLocatePlan(proxy: scrollProxy)
            }
            .onChange(of: appState.pendingLocatePlanId) { _ in
                consumePendingLocatePlan(proxy: scrollProxy)
            }
            .onChange(of: expandedPlanId) { newExpanded in
                if let activeCapture = subCaptureParentId, activeCapture != newExpanded {
                    subCaptureParentId = nil
                    isFloatingSubCaptureFocused = false
                }
            }
        }
    }

    private func consumePendingLocatePlan(proxy: ScrollViewProxy) {
        guard let targetId = appState.pendingLocatePlanId else { return }
        let resolvedTopId = appState.topLevelPlanId(for: targetId)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                expandedPlanId = resolvedTopId
                proxy.scrollTo(resolvedTopId, anchor: .center)
            }
            appState.pendingLocatePlanId = nil
        }
    }

    private func mainContradictionHeader(count: Int) -> some View {
        EditorialSectionHeaderView(
            title: "主要矛盾 · 优先解决",
            count: count,
            accent: BotanicalTheme.signal,
            isWarmBadge: true
        )
    }

    @ViewBuilder
    private func planRowCard(_ plan: PlanItem, allowSwipeContradiction: Bool) -> some View {
        SwipeActionCardWrapper(
            enabled: allowSwipeContradiction,
            actionTitle: plan.isMainContradiction ? "取消主要" : "主要矛盾",
            actionIcon: plan.isMainContradiction ? "sun.max" : "sun.max.fill",
            actionTint: plan.isMainContradiction ? BotanicalTheme.textSecondary : BotanicalTheme.signal,
            onTriggerAction: {
                let nextState = !plan.isMainContradiction
                withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                    appState.toggleMainContradiction(id: plan.id)
                }
                showToast(nextState ? "已设为主要矛盾，优先解决" : "已移出主要矛盾")
            }
        ) {
            PlanCardView(
                plan: plan,
                isExpanded: expandedPlanId == plan.id,
                isSubCapturing: subCaptureParentId == plan.id,
                onTap: {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                        expandedPlanId = expandedPlanId == plan.id ? nil : plan.id
                    }
                },
                onTapSubPlan: { _ in },
                onEdit: { editingPlan = plan },
                onDetail: {
                    subCaptureParentId = nil
                    isFloatingSubCaptureFocused = false
                    UIApplication.shared.dismissKeyboard()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        appState.pendingOpenedPlanId = plan.id
                    }
                },
                onRequestReminder: {
                    if !allowSwipeContradiction { return }
                    if !proStore.isPro {
                        appState.presentProPaywall(context: .appleReminders)
                    } else {
                        reminderTargetPlan = plan
                    }
                },
                onFeedback: { msg in showToast(msg) },
                onStartSubCapture: {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        expandedPlanId = plan.id
                        subCaptureParentId = plan.id
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                        isFloatingSubCaptureFocused = true
                    }
                },
                onDeleteSubPlan: { subId in
                    triggerSubPlanDeleteWithUndo(subId: subId)
                }
            )
        }
    }

    private func triggerSubPlanDeleteWithUndo(subId: String) {
        guard let snapshot = appState.deleteSubPlanWithUndo(id: subId) else { return }
        undoDismissToken += 1
        let currentToken = undoDismissToken
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            deletedSubSnapshot = snapshot
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
            if undoDismissToken == currentToken {
                withAnimation(.easeOut(duration: 0.22)) {
                    deletedSubSnapshot = nil
                }
            }
        }
    }

    private func floatingSubPlanCaptureBar(for parent: PlanItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.turn.down.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                Text("为「\(parent.name)」添加子步")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Button("30秒拆") {
                    let steps = GentleCompanionEngine.generateMicroBreakdownSteps(
                        planName: parent.name,
                        level: .thirtySecond
                    )
                    if let first = steps.first {
                        SensoryFeedbackService.shared.lightTap()
                        appState.addSubPlan(parentId: parent.id, name: first)
                        showToast("已拆入 1 步")
                    }
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())

                Button("完成") {
                    if !subCaptureDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        submitFloatingSubDraft(parentId: parent.id, dismissAfter: true)
                    } else {
                        closeSubCaptureBar()
                    }
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }

            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)

                TextField("写一个小到 30 秒能开始的微步…", text: $subCaptureDraft)
                    .font(.system(size: 14))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .focused($isFloatingSubCaptureFocused)
                    .submitLabel(.done)
                    .onSubmit {
                        let trimmed = subCaptureDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        if trimmed.isEmpty {
                            closeSubCaptureBar()
                        } else {
                            submitFloatingSubDraft(parentId: parent.id, dismissAfter: false)
                        }
                    }

                let trimmed = subCaptureDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                Button {
                    if trimmed.isEmpty {
                        closeSubCaptureBar()
                    } else {
                        submitFloatingSubDraft(parentId: parent.id, dismissAfter: false)
                    }
                } label: {
                    Image(systemName: trimmed.isEmpty ? "xmark.circle.fill" : "arrow.up.circle.fill")
                        .font(.system(size: 22))
                        .foregroundColor(trimmed.isEmpty ? BotanicalTheme.textHint : BotanicalTheme.primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(trimmed.isEmpty ? "关闭输入栏" : "添入子步骤")
            }
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 1)
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(BotanicalTheme.surface)
                .shadow(color: Color.black.opacity(0.14), radius: 16, y: -3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
        )
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func syncInlineKeyboardState(focused: Bool, hasCaptureBar: Bool) {
        let active = focused || hasCaptureBar
        if appState.isInlineKeyboardEditing != active {
            appState.isInlineKeyboardEditing = active
        }
    }

    private func closeSubCaptureBar() {
        SensoryFeedbackService.shared.selection()
        isFloatingSubCaptureFocused = false
        UIApplication.shared.dismissKeyboard()
        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
            subCaptureParentId = nil
        }
    }

    private func submitFloatingSubDraft(parentId: String, dismissAfter: Bool) {
        let trimmed = subCaptureDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            closeSubCaptureBar()
            return
        }
        SensoryFeedbackService.shared.selection()
        appState.addSubPlan(parentId: parentId, name: trimmed)
        subCaptureDraft = ""
        if dismissAfter {
            closeSubCaptureBar()
        } else {
            isFloatingSubCaptureFocused = true
        }
    }

    private func planActionUndoBanner(toast: PlanUndoToast) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryLight)

            Text(toast.message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(.white)
                .lineLimit(1)

            Spacer(minLength: 4)

            if toast.canCelebrate {
                Button {
                    Task {
                        await appState.openCelebrationFromToast(toast)
                    }
                } label: {
                    Text("盖章留念")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.gold)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.14))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            Button {
                appState.triggerPlanUndo()
            } label: {
                Text("撤销")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.92))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.10))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(hex: 0x1E2924).opacity(0.95))
        .clipShape(Capsule())
        .shadow(color: Color.black.opacity(0.22), radius: 12, y: 5)
    }

    private var compactTodoControlBar: some View {
        HStack(spacing: 6) {
            dailyEnergyCalibrationBar

            Button {
                SensoryFeedbackService.shared.lightTap()
                showBirdVenting = true
            } label: {
                Image(systemName: "bubble.left.and.heart")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(width: 30, height: 30)
                    .background(BotanicalTheme.surface.opacity(0.88))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(BotanicalTheme.border, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("向小圆雀倾诉")

            Button {
                SensoryFeedbackService.shared.lightTap()
                onOpenSearch()
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .frame(width: 30, height: 30)
                    .background(BotanicalTheme.surface.opacity(0.88))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(BotanicalTheme.border, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("搜索愿望与记录")

            Menu {
                ForEach(PlanSortMode.allCases) { mode in
                    Button {
                        appState.setPlanSortMode(mode)
                    } label: {
                        Label(mode.rawValue, systemImage: appState.planSortMode == mode ? "checkmark" : "arrow.up.arrow.down")
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(appState.planSortMode == .manual ? BotanicalTheme.textSecondary : BotanicalTheme.primaryDark)
                    .frame(width: 30, height: 30)
                    .background(BotanicalTheme.surface.opacity(0.88))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(BotanicalTheme.border, lineWidth: 0.8))
            }
            .accessibilityLabel("切换愿望排序")
        }
    }

    private var smartViewAndTagFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(PlanSmartView.allCases) { view in
                    let isSelected = selectedSmartView == view && selectedTagFilter == nil
                    let count = smartViewCount(view)
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            selectedSmartView = view
                            selectedTagFilter = nil
                        }
                    } label: {
                        Text("\(view.rawValue) \(count)")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surface)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.9)
                            )
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                }

                ForEach(availableCategoryTags, id: \.self) { tag in
                    let isSelected = selectedTagFilter == tag
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            selectedTagFilter = isSelected ? nil : tag
                        }
                    } label: {
                        Text("#\(tag)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.primaryDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.primarySoft.opacity(0.75))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func subPlanUndoBanner(snapshot: DeletedSubPlanSnapshot) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "trash.slash")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryLight)

            Text("已删除子步骤「\(snapshot.rootSubPlan.name)」")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(.white)
                .lineLimit(1)

            Spacer(minLength: 6)

            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.restoreDeletedPlans(snapshot)
                withAnimation(.easeOut(duration: 0.2)) {
                    deletedSubSnapshot = nil
                }
            } label: {
                Text("撤销")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.gold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.14))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(hex: 0x1E2924).opacity(0.95))
        .clipShape(Capsule())
        .shadow(color: Color.black.opacity(0.22), radius: 12, y: 5)
    }

    private func sectionHeader(title: String, count: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(title)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            Text("\(count)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())

            Spacer()
        }
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    // MARK: - 非强制「今日电量」3 档柔光自校准 + 低电量单事温柔护盾 + 存在即值得入口

    private var dailyEnergyCalibrationBar: some View {
        HStack(spacing: 5) {
            ForEach(DailyEnergyLevel.allCases) { level in
                let isSelected = appState.dailyEnergyLevel == level
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                        appState.setDailyEnergyLevel(level)
                        bypassLowEnergyShield = false
                    }
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: level.iconName)
                            .font(.system(size: 10, weight: .bold))
                        Text(level.shortLabel)
                            .font(.system(size: 11, weight: isSelected ? .bold : .semibold))
                            .lineLimit(1)
                    }
                    .foregroundColor(
                        isSelected
                            ? BotanicalTheme.onPrimary
                            : (level == .low ? BotanicalTheme.warmInk : BotanicalTheme.textSecondary)
                    )
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        isSelected
                            ? (level == .low ? BotanicalTheme.signal : BotanicalTheme.primary)
                            : BotanicalTheme.surface.opacity(0.86)
                    )
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.9)
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 1)
    }

    private var lowEnergySingleFocusShieldCard: some View {
        let candidates = appState.lowEnergyLeafCandidates
        let safeIndex = candidates.isEmpty ? 0 : (lowEnergyDeckIndex % candidates.count)
        let currentLeaf: PlanItem? = candidates.isEmpty ? nil : candidates[safeIndex]
        let parentTitle: String? = currentLeaf.flatMap { appState.parentPlan(of: $0)?.name }

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(BotanicalTheme.signalSoft)
                        .frame(width: 38, height: 38)
                    Image(systemName: "moon.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(BotanicalTheme.signal)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("单事温柔护盾已开启")
                        .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(candidates.count > 1 ? "上下轻滑或点「换一件」，只温柔照顾眼前这一步" : "已帮你收起列表压迫感，低电量日只照顾眼前这一件")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }

            if let leaf = currentLeaf {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 6) {
                        Text(leaf.isEasyToHandle ? "顺手小微步" : "此刻眼前这一件")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())

                        if let parentTitle {
                            Text("来自「\(parentTitle)」")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        if candidates.count > 1 {
                            Text("\(safeIndex + 1) / \(candidates.count)")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(BotanicalTheme.textHint)
                                .monospacedDigit()
                        }
                    }

                    Text(leaf.name)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)

                    HStack(spacing: 8) {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            Task {
                                await appState.togglePlanStatus(id: leaf.id, isPro: proStore.isPro)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 13.5, weight: .bold))
                                Text("完成了，去盖章")
                                    .font(.system(size: 13.5, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(BotanicalTheme.primaryGradient)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            let created = appState.applyLocalMicroBreakdown(planId: leaf.id, level: .thirtySecond)
                            if let firstSubId = created.first?.id {
                                let updatedCandidates = appState.lowEnergyLeafCandidates
                                if let targetIdx = updatedCandidates.firstIndex(where: { $0.id == firstSubId }) {
                                    lowEnergyDeckIndex = targetIdx
                                } else {
                                    lowEnergyDeckIndex = 0
                                }
                                showToast("已拆出 \(created.count) 条 30 秒顺手微步，已切换为第一小步")
                            }
                        } label: {
                            Text("缩成 30 秒")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 14)
                                .frame(height: 42)
                                .background(BotanicalTheme.primarySoft)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }

                    if candidates.count > 1 {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                                lowEnergyDeckIndex = (safeIndex + 1) % candidates.count
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.up.arrow.down")
                                    .font(.system(size: 11.5, weight: .semibold))
                                Text("换一件（上下滑也可切卡）")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                            .background(BotanicalTheme.surfaceMuted.opacity(0.85))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.surface.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
                )
                .id(leaf.id)
                .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 18)), removal: .opacity.combined(with: .offset(y: -18))))
                .offset(y: deckDragOffsetY)
                .scaleEffect(1.0 - min(0.04, abs(deckDragOffsetY) / 900.0))
                .gesture(
                    DragGesture(minimumDistance: 14)
                        .onChanged { value in
                            guard candidates.count > 1 else { return }
                            deckDragOffsetY = value.translation.height * 0.42
                        }
                        .onEnded { value in
                            guard candidates.count > 1 else {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    deckDragOffsetY = 0
                                }
                                return
                            }
                            let dy = value.translation.height
                            if dy < -38 {
                                SensoryFeedbackService.shared.lightTap()
                                withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                                    lowEnergyDeckIndex = (safeIndex + 1) % candidates.count
                                    deckDragOffsetY = 0
                                }
                            } else if dy > 38 {
                                SensoryFeedbackService.shared.lightTap()
                                withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                                    lowEnergyDeckIndex = (safeIndex - 1 + candidates.count) % candidates.count
                                    deckDragOffsetY = 0
                                }
                            } else {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    deckDragOffsetY = 0
                                }
                            }
                        }
                )
            } else {
                Text("此刻没有待办压着你，安心给自己倒杯温水、慢慢呼吸就已经很好。")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.surface.opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            // 「今天只撑过来了，先盖一枚印章」+ 60 秒自我关怀入口
            VStack(spacing: 8) {
                Button {
                    triggerPresenceCelebration(title: "今天低电量也稳稳撑过来了")
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("今天只撑过来了，先盖一枚印章")
                            .font(.system(size: 13.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(BotanicalTheme.warmBg)
                    .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 1))
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                HStack(spacing: 10) {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        appState.selfCompassionInitialStep = 0
                        appState.showSelfCompassionBreak = true
                    } label: {
                        Label("60 秒自我关怀小憩", systemImage: "heart.circle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    if !appState.topLevelOngoingPlans.isEmpty {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(BotanicalMotion.fluidSwitch) {
                                bypassLowEnergyShield = true
                            }
                        } label: {
                            Text("展开全部愿望 (\(appState.topLevelOngoingPlans.count))")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.signal, interactive: false, shadowRadius: 12)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_low_energy_shield")
    }

    private var presenceWorthCelebratingCard: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(BotanicalTheme.warmBg)
                    .frame(width: 38, height: 38)
                    .overlay(Circle().stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
                Image(systemName: "seal.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(BotanicalTheme.gold)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("此刻仍在路上，值得盖一枚印章")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.90)
                Text("今天照顾好自己，也算数")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                triggerPresenceCelebration(title: "此刻仍在路上的自己")
            } label: {
                Text("盖一枚章")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .lightweightListCard(cornerRadius: 20, tint: BotanicalTheme.gold)
    }

    private func triggerPresenceCelebration(title: String) {
        Task { @MainActor in
            await appState.presentPendingFreeCelebration(
                title: title,
                sourceKind: .companionStillOnPath,
                emitSensory: true
            )
        }
    }

    private var emptyStateView: some View {
        BotanicalEmptyPostcardView(
            badgeIcon: "pencil.line",
            badgeText: "轻启愿望",
            accentColor: BotanicalTheme.primary,
            title: "先写下一件想做的小事",
            subtitle: "不必很大，完成即刻记下暖意",
            primaryButtonIcon: "plus",
            primaryButtonTitle: "写下愿望",
            onPrimaryTap: { onQuickAdd() },
            inspirationChips: ["喝杯温水", "理下桌面", "回条消息"],
            illustrationAsset: "CanopyBirdCheer",
            onTapInspiration: { chip in
                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                    _ = appState.addPlan(name: chip)
                }
                showToast("已种下愿望「\(chip)」")
            }
        )
    }

    private func showToast(_ msg: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            toastText = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if toastText == msg {
                withAnimation(.easeIn(duration: 0.2)) {
                    toastText = nil
                }
            }
        }
    }
}

private struct TopPlanReorderDropDelegate: DropDelegate {
    let targetId: String
    let plans: [PlanItem]
    @Binding var draggingPlanId: String?
    let onReorder: ([String]) -> Void

    func performDrop(info: DropInfo) -> Bool {
        draggingPlanId = nil
        return true
    }

    func dropEntered(info: DropInfo) {
        guard let draggingId = draggingPlanId,
              draggingId != targetId,
              let fromIndex = plans.firstIndex(where: { $0.id == draggingId }),
              let toIndex = plans.firstIndex(where: { $0.id == targetId }) else {
            return
        }
        var updated = plans.map(\.id)
        let moved = updated.remove(at: fromIndex)
        updated.insert(moved, at: toIndex)
        onReorder(updated)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }
}

/// 原版风格：加入 iOS 系统提醒事项底部选项面板（直接加入 / 设置提醒时间后加入）
private struct PlanReminderOptionSheet: View {
    let plan: PlanItem
    let onComplete: (String) -> Void

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var showTimePicker: Bool = false
    @State private var chosenTime: Date = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
    @State private var isSubmitting: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(BotanicalTheme.info)
                    .frame(width: 42, height: 42)
                    .background(BotanicalTheme.info.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("加入 iOS 提醒事项")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("自动归入专属「微行动」提醒列表")
                        .font(.system(size: 12.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer()
            }

            Button {
                submitReminder(dueDate: nil)
            } label: {
                optionCard(
                    icon: "checkmark.circle.fill",
                    iconColor: BotanicalTheme.primaryDark,
                    borderColor: BotanicalTheme.primary.opacity(0.18),
                    title: "直接加入「微行动」提醒列表",
                    subtitle: "不设特定闹钟，随时在系统提醒事项中查看勾选"
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
            .disabled(isSubmitting)

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    showTimePicker.toggle()
                }
            } label: {
                optionCard(
                    icon: "clock.badge.checkmark",
                    iconColor: BotanicalTheme.info,
                    borderColor: BotanicalTheme.info.opacity(0.20),
                    title: "设置提醒时间后加入",
                    subtitle: "到点触发 iOS 系统级提醒事项推送"
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
            .disabled(isSubmitting)

            if showTimePicker {
                VStack(spacing: 12) {
                    DatePicker("选择提醒时间", selection: $chosenTime, displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.compact)
                        .tint(BotanicalTheme.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    Button {
                        submitReminder(dueDate: chosenTime)
                    } label: {
                        Text(isSubmitting ? "正在写入..." : "确认时间并加入提醒事项")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(BotanicalTheme.primaryGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(isSubmitting)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 20)
        .background(Color.white.ignoresSafeArea())
        .presentationDetents([showTimePicker ? .medium : .height(300)])
        .presentationDragIndicator(.visible)
    }

    private func optionCard(
        icon: String,
        iconColor: Color,
        borderColor: Color,
        title: String,
        subtitle: String
    ) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(iconColor)
                .frame(width: 40, height: 40)
                .background(iconColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(BotanicalTheme.surfaceMuted)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        )
    }

    private func submitReminder(dueDate: Date?) {
        isSubmitting = true
        SensoryFeedbackService.shared.lightTap()
        Task {
            let ok = await appState.pushPlanToAppleReminders(planId: plan.id, dueDate: dueDate)
            await MainActor.run {
                isSubmitting = false
                dismiss()
                onComplete(ok ? "已将「\(plan.name)」加入 iOS 提醒事项『微行动』列表" : "写入提醒事项失败，请检查系统权限")
            }
        }
    }
}

/// 愿望页 1B+ 莫兰迪无界 Hero（1:1 复刻 Web `PlansTabView.tsx` EditorialTabHero）
private struct HeaderHeroBannerCard: View {
    let todayShineCount: Int
    let mainContradictionCount: Int
    let ongoingCount: Int
    var onTapScene: () -> Void = {}

    @State private var quoteIndex: Int = 0

    private static let gentleQuotes: [String] = [
        "2 分钟起手，小事也算数",
        "把自己当小孩，迈出一步就夸夸自己",
        "允许很小，只要走在路上就行",
        "觉得难，就再拆小一步"
    ]

    private var timeGreeting: String {
        "\(DayPeriodEngine.greetingPrefix())，先迈一小步"
    }

    var body: some View {
        EditorialTabHeroView(
            title: timeGreeting,
            subtitle: Self.gentleQuotes[quoteIndex % Self.gentleQuotes.count],
            accessibilityHintLabel: "莫兰迪林隙风景，轻点打开微步成长树",
            onSubtitleCycle: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    quoteIndex += 1
                }
            },
            onTapScene: onTapScene
        )
    }
}

