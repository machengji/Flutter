import SwiftUI
import UniformTypeIdentifiers

/// 愿望双池中心视图（今日小木盘 3/1 槽位 vs 灵感温室 / 轻装整理评分排盘 / 极简低电量专注 / 120fps 列表）
struct PlanListView: View {
    var onQuickAdd: () -> Void = {}
    var onOpenShineJar: () -> Void = {}
    var onSwitchTab: (MainTabView.ActiveTab) -> Void = { _ in }
    var onOpenSearch: () -> Void = {}

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var selectedPool: PlanPoolTab = .todayDesk
    @State private var expandedPlanId: String? = nil
    @State private var showCompleted: Bool = false
    @State private var showSleepingCapsules: Bool = false
    @State private var isReorderingMode: Bool = false

    @State private var editingPlan: PlanItem? = nil
    @State private var reminderTargetPlan: PlanItem? = nil
    @State private var toastText: String? = nil
    @State private var selectedSmartView: PlanSmartView = .all
    @State private var selectedTagFilter: String? = nil
    @State private var subCaptureParentId: String? = nil
    @State private var subCaptureDraft: String = ""
    @FocusState private var isFloatingSubCaptureFocused: Bool
    @State private var showBirdVenting: Bool = false
    @State private var showVentingAiSettings: Bool = false
    @State private var showLightenDeclutter: Bool = false
    @State private var showDualPoolPicker: Bool = false
    @State private var showDeskRepickSheet: Bool = false
    @State private var swapRequest: DeskSwapContext? = nil
    @State private var showEveningCloseCelebrationBanner: Bool = false

    @State private var deletedSubSnapshot: DeletedSubPlanSnapshot? = nil
    @State private var undoDismissToken: Int = 0
    @State private var lowEnergyDeckIndex: Int = 0
    @State private var deckDragOffsetY: CGFloat = 0
    @State private var draggingTopPlanId: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct DeskSwapContext: Identifiable {
        let id = UUID().uuidString
        let incoming: PlanItem
        let currentDesk: [PlanItem]
        let capacity: Int
    }

    private var availableCategoryTags: [String] {
        var seen = Set<String>()
        var tags: [String] = []
        let source = selectedPool == .todayDesk ? appState.todayDeskPlans : appState.greenhousePlans
        for p in source {
            if let tag = p.categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines), !tag.isEmpty, seen.insert(tag).inserted {
                tags.append(tag)
            }
        }
        return tags
    }

    private func filterBySmartView(_ items: [PlanItem], view: PlanSmartView) -> [PlanItem] {
        let todayStart = BotanicalTheme.currentDayStartSeconds()
        let endOfTodaySec = todayStart + 86_400
        let upcomingEndSec = todayStart + 7 * 86_400

        switch view {
        case .all:
            return items
        case .today:
            return items.filter { p in
                guard let ms = p.dueDateMs else { return false }
                return Double(ms) / 1000.0 < endOfTodaySec
            }
        case .upcoming:
            return items.filter { p in
                guard let ms = p.dueDateMs else { return false }
                let sec = Double(ms) / 1000.0
                return sec >= endOfTodaySec && sec < upcomingEndSec
            }
        case .easy:
            return items.filter { $0.isEasyToHandle }
        }
    }

    private func sortTopPlans(_ items: [PlanItem]) -> [PlanItem] {
        switch appState.planSortMode {
        case .newest:
            return items.sorted { a, b in
                if a.createTime != b.createTime { return a.createTime > b.createTime }
                return a.id > b.id
            }
        case .foggScore:
            return items.sorted { a, b in
                let sa = appState.foggScoreBreakdown(for: a)
                let sb = appState.foggScoreBreakdown(for: b)
                let aHas = sa.hasAnyFoggSignal
                let bHas = sb.hasAnyFoggSignal
                if aHas != bHas { return aHas }
                if aHas {
                    if sa.totalScore != sb.totalScore { return sa.totalScore > sb.totalScore }
                    if sa.motivationScore != sb.motivationScore { return sa.motivationScore > sb.motivationScore }
                    if a.createTime != b.createTime { return a.createTime < b.createTime }
                } else {
                    if a.createTime != b.createTime { return a.createTime > b.createTime }
                }
                return a.id < b.id
            }
        case .manual:
            return items.sorted { a, b in
                switch (a.sortOrder, b.sortOrder) {
                case let (.some(oa), .some(ob)):
                    if oa != ob { return oa < ob }
                case (.some, .none): return true
                case (.none, .some): return false
                case (.none, .none): break
                }
                if a.createTime != b.createTime { return a.createTime > b.createTime }
                return a.id > b.id
            }
        }
    }

    private var displayedTodayDeskPlans: [PlanItem] {
        sortTopPlans(appState.todayDeskPlans)
    }

    private var displayedGreenhousePlans: [PlanItem] {
        var list = filterBySmartView(appState.greenhousePlans, view: selectedSmartView)
        if let tag = selectedTagFilter {
            list = list.filter { $0.categoryTag == tag }
        }
        return sortTopPlans(list)
    }

    private var isEveningWindDownWindow: Bool {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let mins = (comps.hour ?? 12) * 60 + (comps.minute ?? 0)
        return mins >= 20 * 60 + 30 || mins < 4 * 60
    }

    private var isLowEnergyShieldActive: Bool {
        appState.dailyEnergyLevel == .low && !appState.isLowEnergyShieldBypassed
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
                    appState.activateLowEnergyFocusShield()
                }
            )
            .environmentObject(appState)
            .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
        .sheet(isPresented: $showVentingAiSettings) {
            SettingsSheet(initialSection: .customAi)
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
        .sheet(isPresented: $showLightenDeclutter) {
            LightenDeclutterSheet()
                .environmentObject(appState)
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
        .sheet(isPresented: $showDualPoolPicker) {
            DualPoolMigrationPickerSheet()
                .environmentObject(appState)
                .liquidGlassSheet(detents: [.medium, .large], cornerRadius: 34)
        }
        .sheet(isPresented: $showDeskRepickSheet) {
            TodayDeskRepickSheet { message in
                showToast(message)
            }
            .environmentObject(appState)
            .liquidGlassSheet(detents: [.medium, .large], cornerRadius: 34)
        }
        .sheet(item: $swapRequest) { ctx in
            DeskSwapSheet(
                incoming: ctx.incoming,
                currentDeskPlans: ctx.currentDesk,
                capacity: ctx.capacity
            ) { outgoingId in
                appState.swapPlanOntoTodayDesk(incomingId: ctx.incoming.id, outgoingId: outgoingId)
                swapRequest = nil
                showToast("已将「\(ctx.incoming.name)」摆上今日小木盘")
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - 极简低电量模式容器（只专注完成今日小木盘任务，无杂乱文案；空态简洁表扬）

    private var lowEnergyShieldFullScreenContainer: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 18) {
                ScrollMotionPauseProbe()
                    .frame(width: 0, height: 0)

                dailyEnergyCalibrationBar
                    .padding(.top, 8)

                lowEnergySingleFocusShieldCard
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))

                Color.clear.frame(height: 88)
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollMotionPauseSupport()
    }

    // MARK: - 标准双池滚动列表（ScrollMotionPauseProbe 置入 LazyVStack 首项 + .scrollMotionPauseSupport）

    private var standardPlanListScrollView: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 6) {
                    // 探针置入 UIScrollView 内部子视图树第一项，确保 100% 附着 UIScrollView
                    ScrollMotionPauseProbe()
                        .frame(width: 0, height: 0)

                    HeaderHeroBannerCard(
                        todayShineCount: appState.todayShineSteps,
                        mainContradictionCount: appState.mainContradictionPlans.count,
                        ongoingCount: appState.todayDeskPlans.count,
                        onTapScene: onOpenShineJar
                    )

                    compactTodoControlBar
                        .padding(.bottom, 2)

                    poolSegmentedBar
                        .padding(.bottom, 2)

                    if isReorderingMode {
                        reorderingBanner
                    }

                    if selectedPool == .todayDesk {
                        todayDeskContent
                    } else {
                        greenhouseContent
                    }

                    if !appState.completedPlans.isEmpty {
                        completedSection
                    }

                    presenceWorthCelebratingCard
                        .padding(.top, 6)

                    Color.clear
                        .frame(height: subCaptureParentId != nil ? 96 : 112)
                }
                .padding(.horizontal, 16)
                .padding(.top, 2)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollMotionPauseSupport()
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

    // MARK: - 今日小木盘区块

    @ViewBuilder
    private var todayDeskContent: some View {
        // 首次双池迁移柔和引导条
        if appState.needsDualPoolMigrationGuide {
            dualPoolMigrationBanner
        }

        // 切低电量造成超槽位的温和提示条
        let cap = appState.dailyEnergyLevel.deskCapacity
        if appState.todayDeskPlans.count > cap {
            HStack(spacing: 8) {
                Image(systemName: "leaf.circle")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.warmInk)
                Text("当前桌上比\(appState.dailyEnergyLevel.shortLabel)节奏多出 \(appState.todayDeskPlans.count - cap) 件，可随时放回温室")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(BotanicalTheme.warmBg)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.8))
        }

        // 晨间「昨日余温」15 秒选牌台
        if !appState.yesterdayCarryoverPlans.isEmpty {
            yesterdayCarryoverCard
        }

        // 到期的时光胶囊回访信件
        if !appState.dueResurfacePlans.isEmpty {
            dueResurfaceBanner
        }

        // 晚安收桌庆祝确认提示
        if showEveningCloseCelebrationBanner {
            HStack(spacing: 10) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 14))
                    .foregroundColor(BotanicalTheme.warmInk)
                Text("小木盘已清空收好，今天走过的每一步都算数")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Button("盖晚安章") {
                    showEveningCloseCelebrationBanner = false
                    triggerPresenceCelebration(title: "今晚安稳收好小木盘")
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(BotanicalTheme.warmBg)
                .clipShape(Capsule())
            }
            .padding(12)
            .background(BotanicalTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
        }

        if displayedTodayDeskPlans.isEmpty {
            todayDeskEmptyView
        } else {
            HStack(spacing: 8) {
                Text("今日小木盘 · \(displayedTodayDeskPlans.count)/\(cap) 槽位")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    showDeskRepickSheet = true
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("重挑 / 换一批")
                            .font(.system(size: 11.5, weight: .bold))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("不满意？重新挑选或换一批今日小木盘")
                if isEveningWindDownWindow {
                    Button {
                        performEveningDeskClose()
                    } label: {
                        Label("今晚收桌", systemImage: "moon.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundColor(BotanicalTheme.warmInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(BotanicalTheme.warmBg)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)

            ForEach(displayedTodayDeskPlans) { plan in
                let row = planRowCard(plan, allowSwipeContradiction: true, isOnDesk: true)
                    .id(plan.id)
                if isReorderingMode {
                    row
                        .onDrag {
                            draggingTopPlanId = plan.id
                            return NSItemProvider(object: plan.id as NSString)
                        }
                        .onDrop(
                            of: [UTType.text],
                            delegate: TopPlanReorderDropDelegate(
                                targetId: plan.id,
                                plans: displayedTodayDeskPlans,
                                draggingPlanId: $draggingTopPlanId,
                                onReorder: { orderedIds in
                                    withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                        appState.reorderTopLevelPlans(orderedIds: orderedIds)
                                    }
                                }
                            )
                        )
                } else {
                    row
                }
            }
        }
    }

    // MARK: - 灵感温室区块（自然沉降 3 层 + 轻装整理台 + 沉睡时光胶囊）

    @ViewBuilder
    private var greenhouseContent: some View {
        if !appState.greenhousePlans.isEmpty {
            smartViewAndTagFilterBar
                .padding(.bottom, 2)
        }

        if appState.topLevelOngoingPlans.isEmpty && appState.sleepingCapsulePlans.isEmpty {
            emptyStateView
        } else if displayedGreenhousePlans.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "leaf")
                        .font(.system(size: 15))
                        .foregroundColor(BotanicalTheme.primary)
                    Text(appState.greenhousePlans.isEmpty ? "温室的愿望都在今日小木盘上啦" : "当前筛选下暂无愿望")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.surface.opacity(0.9))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        } else {
            HStack(spacing: 8) {
                Text("全部愿望（\(displayedGreenhousePlans.count)）· \(appState.planSortMode.rawValue)")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Spacer()
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    showLightenDeclutter = true
                } label: {
                    Text("轻装整理 →")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 2)
            .padding(.top, 2)

            ForEach(displayedGreenhousePlans) { plan in
                greenhouseRow(plan, siblingList: displayedGreenhousePlans)
            }
        }

        // 底部折叠条：时光胶囊 · 沉睡中
        if !appState.sleepingCapsulePlans.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.easeInOut(duration: 0.22)) {
                        showSleepingCapsules.toggle()
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.system(size: 12))
                            .foregroundColor(BotanicalTheme.primaryDark)
                        Text("时光胶囊 · 沉睡中 (\(appState.sleepingCapsulePlans.count))")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        Image(systemName: showSleepingCapsules ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textHint)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(BotanicalTheme.surface.opacity(0.75))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)

                if showSleepingCapsules {
                    ForEach(appState.sleepingCapsulePlans) { capsulePlan in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(capsulePlan.name)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(2)
                                if let rMs = capsulePlan.resurfaceAtMs {
                                    Text("约定回访：\(BotanicalTheme.formatDueDateLabel(epochMs: rMs).text)")
                                        .font(.system(size: 11))
                                        .foregroundColor(BotanicalTheme.textHint)
                                }
                            }
                            Spacer()
                            Button("提前唤醒") {
                                let res = appState.wakeResurfacePlan(planId: capsulePlan.id, putOnTodayDesk: false)
                                _ = res
                                showToast("已唤醒回灵感温室")
                            }
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                        }
                        .padding(12)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func greenhouseRow(_ plan: PlanItem, siblingList: [PlanItem]) -> some View {
        let row = planRowCard(plan, allowSwipeContradiction: true, isOnDesk: false)
            .id(plan.id)
        if isReorderingMode {
            row
                .onDrag {
                    draggingTopPlanId = plan.id
                    return NSItemProvider(object: plan.id as NSString)
                }
                .onDrop(
                    of: [UTType.text],
                    delegate: TopPlanReorderDropDelegate(
                        targetId: plan.id,
                        plans: siblingList,
                        draggingPlanId: $draggingTopPlanId,
                        onReorder: { orderedIds in
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                appState.reorderTopLevelPlans(orderedIds: orderedIds)
                            }
                        }
                    )
                )
        } else {
            row
        }
    }

    // MARK: - 分段与双池交互组件

    private var poolSegmentedBar: some View {
        HStack(spacing: 6) {
            ForEach(PlanPoolTab.allCases) { pool in
                let isSelected = selectedPool == pool
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        selectedPool = pool
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: pool == .todayDesk ? "tray.fill" : "leaf.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(pool == .todayDesk
                             ? "今日小木盘 \(appState.todayDeskPlans.count)/\(appState.dailyEnergyLevel.deskCapacity)"
                             : "灵感温室")
                            .font(.system(size: 12.5, weight: isSelected ? .bold : .semibold))
                            .lineLimit(1)
                    }
                    .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surface.opacity(0.86))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var reorderingBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.up.arrow.down.circle.fill")
                .foregroundColor(BotanicalTheme.primary)
            Text("排序模式已开启 · 长按愿望卡即可拖动排序")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)
            Spacer()
            Button("完成") {
                withAnimation(.easeOut(duration: 0.2)) {
                    isReorderingMode = false
                }
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(BotanicalTheme.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(BotanicalTheme.primarySoft)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var dualPoolMigrationBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "leaf.circle.fill")
                    .font(.system(size: 16))
                    .foregroundColor(BotanicalTheme.primary)
                Text("为愿望分个家")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
            }
            Text("挑 1–\(appState.dailyEnergyLevel.deskCapacity) 件摆上今日小木盘，其余安心养在灵感温室，每天不再被一长串清单压得喘不过气。")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)

            HStack(spacing: 8) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    showDualPoolPicker = true
                } label: {
                    Text("挑选今日小木盘")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    appState.dismissDualPoolMigrationGuide()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        selectedPool = .greenhouse
                    }
                } label: {
                    Text("先逛温室")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 1))
    }

    private var yesterdayCarryoverCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("昨日余温 · 15 秒选牌", systemImage: "sunrise.fill")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer()
                Button("其余全部回温室") {
                    let moved = appState.returnAllCarryoverToGreenhouse()
                    if moved > 0 {
                        showToast("已将 \(moved) 件昨日愿望安放回温室")
                    }
                }
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
            }

            ForEach(appState.yesterdayCarryoverPlans) { item in
                HStack(spacing: 8) {
                    Text(item.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Button("今日继续") {
                        tryPlaceOnTodayDesk(item)
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.primary)
                    .clipShape(Capsule())

                    Button("回温室") {
                        appState.returnPlanToGreenhouse(id: item.id)
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())

                    Button("放下") {
                        Task { @MainActor in
                            await appState.releasePlanMindfully(id: item.id, celebrate: true)
                        }
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                }
            }
        }
        .padding(13)
        .background(BotanicalTheme.surface.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
    }

    private var dueResurfaceBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("时光信件 · 约定回访", systemImage: "envelope.open.fill")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Spacer()
            }

            ForEach(appState.dueResurfacePlans) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)

                    if let spark = item.originSpark?.trimmingCharacters(in: .whitespacesAndNewlines), !spark.isEmpty {
                        Text("当初的火种：\(spark)")
                            .font(.system(size: 12))
                            .foregroundColor(BotanicalTheme.warmInk)
                    }

                    HStack(spacing: 8) {
                        Button("唤醒摆今日桌") {
                            let res = appState.wakeResurfacePlan(planId: item.id, putOnTodayDesk: true)
                            if case .deskFull(let desk, let cap) = res {
                                swapRequest = DeskSwapContext(incoming: item, currentDesk: desk, capacity: cap)
                            } else {
                                showToast("已唤醒并摆上今日小木盘")
                            }
                        }
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primary)
                        .clipShape(Capsule())

                        Button("再睡两周") {
                            let target = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
                            let ms = Int64(Calendar.current.startOfDay(for: target).timeIntervalSince1970 * 1000) + 9 * 3_600_000
                            appState.snoozePlanResurface(planId: item.id, resurfaceAtMs: ms)
                            showToast("已再睡两周")
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())

                        Button("安心放下") {
                            Task { @MainActor in
                                await appState.releasePlanMindfully(id: item.id, celebrate: true)
                            }
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                    }
                }
                .padding(10)
                .background(BotanicalTheme.surfaceMuted.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(13)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 0.9))
    }

    private var todayDeskEmptyView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("今日小木盘很轻盈")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
            Text(appState.greenhousePlans.isEmpty
                 ? "先写下一件想做的小事，或者点击下方直接盖一枚存在印章。"
                 : "灵感温室里正安睡着你的心愿，挑 1–\(appState.dailyEnergyLevel.deskCapacity) 件今天想照顾的摆上来就好。")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
            HStack(spacing: 10) {
                if !appState.greenhousePlans.isEmpty {
                    Button("挑选今日小木盘") {
                        SensoryFeedbackService.shared.lightTap()
                        showDeskRepickSheet = true
                    }
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
                }
                Button("随手写一条") {
                    onQuickAdd()
                }
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.9))
    }

    private var completedSection: some View {
        VStack(alignment: .leading, spacing: 6) {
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
                    planRowCard(plan, allowSwipeContradiction: false, isOnDesk: false)
                        .id(plan.id)
                }
            }
        }
    }

    private func tryPlaceOnTodayDesk(_ plan: PlanItem) {
        let res = appState.placePlanOnTodayDesk(id: plan.id)
        switch res {
        case .placed:
            showToast("已摆上今日小木盘")
        case .alreadyOnDesk:
            break
        case .deskFull(let currentDesk, let capacity):
            swapRequest = DeskSwapContext(incoming: plan, currentDesk: currentDesk, capacity: capacity)
        }
    }

    private func performEveningDeskClose() {
        SensoryFeedbackService.shared.lightTap()
        let moved = appState.clearTodayDeskToGreenhouse()
        if moved > 0 {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                showEveningCloseCelebrationBanner = true
            }
        } else {
            showToast("今日小木盘已经清清爽爽啦")
        }
    }

    private func consumePendingLocatePlan(proxy: ScrollViewProxy) {
        guard let targetId = appState.pendingLocatePlanId else { return }
        let resolvedTopId = appState.topLevelPlanId(for: targetId)
        if appState.todayDeskPlans.contains(where: { $0.id == resolvedTopId }) {
            selectedPool = .todayDesk
        } else if let capsule = appState.sleepingCapsulePlans.first(where: { $0.id == resolvedTopId }) {
            _ = capsule
            selectedPool = .greenhouse
            showSleepingCapsules = true
        } else if appState.greenhousePlans.contains(where: { $0.id == resolvedTopId }) {
            selectedPool = .greenhouse
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                expandedPlanId = resolvedTopId
                proxy.scrollTo(resolvedTopId, anchor: .center)
            }
            appState.pendingLocatePlanId = nil
        }
    }

    @ViewBuilder
    private func planRowCard(_ plan: PlanItem, allowSwipeContradiction: Bool, isOnDesk: Bool) -> some View {
        SwipeActionCardWrapper(
            enabled: allowSwipeContradiction,
            actionTitle: isOnDesk ? "回温室" : "摆今日桌",
            actionIcon: isOnDesk ? "leaf" : "tray.and.arrow.down",
            actionTint: isOnDesk ? BotanicalTheme.textSecondary : BotanicalTheme.primary,
            onTriggerAction: {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                    if isOnDesk {
                        appState.returnPlanToGreenhouse(id: plan.id)
                        showToast("已放回灵感温室")
                    } else {
                        tryPlaceOnTodayDesk(plan)
                    }
                }
            }
        ) {
            PlanCardView(
                plan: plan,
                isExpanded: expandedPlanId == plan.id,
                isSubCapturing: subCaptureParentId == plan.id,
                isOnTodayDesk: isOnDesk,
                isReorderingMode: isReorderingMode,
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
                },
                onToggleDeskPool: {
                    if isOnDesk {
                        appState.returnPlanToGreenhouse(id: plan.id)
                        showToast("已放回灵感温室")
                    } else {
                        tryPlaceOnTodayDesk(plan)
                    }
                },
                onMindfulRelease: {
                    Task { @MainActor in
                        await appState.releasePlanMindfully(id: plan.id, celebrate: true)
                    }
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

                TextField("手写一步小动作…", text: $subCaptureDraft)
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

            Spacer(minLength: 4)

            Button {
                SensoryFeedbackService.shared.lightTap()
                showLightenDeclutter = true
            } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: "wind")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("轻装整理")
                        .font(.system(size: 11, weight: .bold))
                        .fixedSize(horizontal: true, vertical: false)
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 9)
                .frame(height: 30)
                .background(BotanicalTheme.surface.opacity(0.88))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 0.8))
            }
            .buttonStyle(.plain)

            Button {
                SensoryFeedbackService.shared.lightTap()
                showBirdVenting = true
            } label: {
                Image(systemName: "ellipsis.bubble")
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
                        if mode != .manual {
                            isReorderingMode = false
                        }
                    } label: {
                        Label(mode.rawValue, systemImage: appState.planSortMode == mode ? "checkmark" : "arrow.up.arrow.down")
                    }
                }

                Divider()

                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        isReorderingMode.toggle()
                        if isReorderingMode {
                            appState.setPlanSortMode(.manual)
                        }
                    }
                } label: {
                    Label(isReorderingMode ? "完成拖动排序" : "拖动调整顺序", systemImage: "line.3.horizontal")
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor((appState.planSortMode == .newest && !isReorderingMode) ? BotanicalTheme.textSecondary : BotanicalTheme.primaryDark)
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
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            selectedSmartView = view
                            selectedTagFilter = nil
                        }
                    } label: {
                        Text(view.rawValue)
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

    // MARK: - 「今日电量」两档切换（轻盈 / 低电量）与极简低电量卡片

    private var dailyEnergyCalibrationBar: some View {
        HStack(spacing: 5) {
            ForEach(DailyEnergyLevel.allCases) { level in
                let isSelected = appState.dailyEnergyLevel == level
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                        appState.setDailyEnergyLevel(level)
                    }
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: level.iconName)
                            .font(.system(size: 10, weight: .bold))
                        Text(level.shortLabel)
                            .font(.system(size: 11, weight: isSelected ? .bold : .semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(
                        isSelected
                            ? BotanicalTheme.onPrimary
                            : (level == .low ? BotanicalTheme.warmInk : BotanicalTheme.textSecondary)
                    )
                    .padding(.horizontal, 10)
                    .frame(height: 30)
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
        }
        .padding(.horizontal, 1)
    }

    private var lowEnergySingleFocusShieldCard: some View {
        let candidates = appState.lowEnergyLeafCandidates
        let safeIndex = candidates.isEmpty ? 0 : (lowEnergyDeckIndex % candidates.count)
        let currentLeaf: PlanItem? = candidates.isEmpty ? nil : candidates[safeIndex]
        let parentTitle: String? = currentLeaf.flatMap { appState.parentPlan(of: $0)?.name }

        return VStack(spacing: 22) {
            if let leaf = currentLeaf {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text("今日小木盘")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        if candidates.count > 1 {
                            Text("\(safeIndex + 1) / \(candidates.count)")
                                .font(.system(size: 12, weight: .semibold))
                                .monospacedDigit()
                                .foregroundColor(BotanicalTheme.textHint)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        if let parentTitle {
                            Text(parentTitle)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(BotanicalTheme.textHint)
                                .lineLimit(1)
                        }

                        Text(leaf.name)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                    }

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        Task {
                            await appState.togglePlanStatus(id: leaf.id, isPro: proStore.isPro)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .bold))
                            Text("完成")
                                .font(.system(size: 15, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                    if candidates.count > 1 {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                lowEnergyDeckIndex = (safeIndex + 1) % candidates.count
                            }
                        } label: {
                            Text("换一件")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .id(leaf.id)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 14)),
                    removal: .opacity.combined(with: .offset(y: -14))
                ))
                .offset(y: deckDragOffsetY)
                .gesture(
                    DragGesture(minimumDistance: 14)
                        .onChanged { value in
                            guard candidates.count > 1 else { return }
                            deckDragOffsetY = value.translation.height * 0.38
                        }
                        .onEnded { value in
                            guard candidates.count > 1 else {
                                withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                                    deckDragOffsetY = 0
                                }
                                return
                            }
                            let dy = value.translation.height
                            if dy < -36 {
                                SensoryFeedbackService.shared.lightTap()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                    lowEnergyDeckIndex = (safeIndex + 1) % candidates.count
                                    deckDragOffsetY = 0
                                }
                            } else if dy > 36 {
                                SensoryFeedbackService.shared.lightTap()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                    lowEnergyDeckIndex = (safeIndex - 1 + candidates.count) % candidates.count
                                    deckDragOffsetY = 0
                                }
                            } else {
                                withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                                    deckDragOffsetY = 0
                                }
                            }
                        }
                )
            } else {
                VStack(spacing: 14) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)

                    Text("今天的任务已经完成啦")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)

                    Text(
                        appState.todayShineSteps > 0
                            ? "今天已经完成了 \(appState.todayShineSteps) 步，辛苦啦，好好休息吧。"
                            : "今日小木盘已经清空，放轻松好好歇会儿吧。"
                    )
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(BotanicalTheme.surface.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
        )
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
                    let todayKey = GentleCompanionEngine.formatLocalDayKey(Int64(Date().timeIntervalSince1970 * 1000))
                    _ = appState.addPlan(name: chip, deskDateKey: selectedPool == .todayDesk ? todayKey : nil)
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

// MARK: - 今日小木盘重新挑选 Sheet（不满意时一键换一批推荐，或按评分/顺序自由重挑）

private struct TodayDeskRepickSheet: View {
    let onFeedback: (String) -> Void

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedIds: Set<String> = []
    @State private var initialized: Bool = false
    @State private var inlineHint: String? = nil

    private var capacity: Int { appState.dailyEnergyLevel.deskCapacity }

    private var orderedCandidates: [(plan: PlanItem, score: PlanFoggScoreBreakdown)] {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let pool = appState.topLevelOngoingPlans.filter { plan in
            plan.resurfaceAtMs == nil || (plan.resurfaceAtMs ?? 0) <= nowMs
        }
        return pool
            .map { ($0, appState.foggScoreBreakdown(for: $0)) }
            .sorted { a, b in
                let aLow = a.0.motivationLevel == .low
                let bLow = b.0.motivationLevel == .low
                if aLow != bLow { return !aLow }
                if a.1.hasAnyFoggSignal != b.1.hasAnyFoggSignal { return a.1.hasAnyFoggSignal }
                if a.1.hasAnyFoggSignal {
                    if a.1.totalScore != b.1.totalScore { return a.1.totalScore > b.1.totalScore }
                    if a.1.motivationScore != b.1.motivationScore { return a.1.motivationScore > b.1.motivationScore }
                    if a.0.createTime != b.0.createTime { return a.0.createTime < b.0.createTime }
                } else {
                    if a.0.createTime != b.0.createTime { return a.0.createTime > b.0.createTime }
                }
                return a.0.id < b.0.id
            }
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    let picked = appState.repickTodayDeskWithRecommendedBatch()
                    if picked.isEmpty {
                        withAnimation(.easeOut(duration: 0.2)) {
                            inlineHint = "当前没有更多其他愿望可换了，可在下方手动勾选调整。"
                        }
                    } else {
                        onFeedback("已为你换上 \(picked.count) 件新的今日小木盘愿望")
                        dismiss()
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 13.5, weight: .bold))
                        Text("不满意？一键换一批推荐")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 0.9))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                if let inlineHint {
                    Text(inlineHint)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .transition(.opacity)
                }

                Text("或手动挑最多 \(capacity) 件放到今日小木盘（已选 \(selectedIds.count)/\(capacity)）：")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)

                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(orderedCandidates, id: \.plan.id) { entry in
                            let plan = entry.plan
                            let score = entry.score
                            let isPicked = selectedIds.contains(plan.id)
                            let anchorCount = appState.boundAnchors(forPlanId: plan.id).count
                            let isScheduledTomorrow = appState.isPlanScheduledForTomorrowDesk(plan)
                            Button {
                                SensoryFeedbackService.shared.selection()
                                if isPicked {
                                    selectedIds.remove(plan.id)
                                    inlineHint = nil
                                } else if capacity <= 1 {
                                    selectedIds = [plan.id]
                                    inlineHint = nil
                                } else if selectedIds.count < capacity {
                                    selectedIds.insert(plan.id)
                                    inlineHint = nil
                                } else {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        inlineHint = "当前节奏最多放 \(capacity) 件进今日小木盘，可先取消 1 条再换选。"
                                    }
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18))
                                        .foregroundColor(isPicked ? BotanicalTheme.primary : BotanicalTheme.textHint)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(plan.name)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.textPrimary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        HStack(spacing: 6) {
                                            if score.hasAnyFoggSignal {
                                                Text("\(score.totalScore)分")
                                                    .font(.system(size: 10.5, weight: .bold))
                                                    .foregroundColor(BotanicalTheme.primaryDark)
                                            }
                                            if let mot = plan.motivationLevel {
                                                Text(mot.label)
                                                    .font(.system(size: 10.5, weight: .medium))
                                                    .foregroundColor(BotanicalTheme.textSecondary)
                                            }
                                            if anchorCount > 0 {
                                                Text("已绑锚点")
                                                    .font(.system(size: 10.5, weight: .medium))
                                                    .foregroundColor(BotanicalTheme.primaryDark)
                                            }
                                            if isScheduledTomorrow {
                                                Text("已约明日")
                                                    .font(.system(size: 10.5, weight: .bold))
                                                    .foregroundColor(BotanicalTheme.warmInk)
                                            }
                                        }
                                    }

                                    Spacer()
                                }
                                .padding(12)
                                .background(isPicked ? BotanicalTheme.primarySoft.opacity(0.85) : BotanicalTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(isPicked ? BotanicalTheme.primary.opacity(0.35) : BotanicalTheme.border, lineWidth: 0.85)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.replaceTodayDeskPlans(selectedIds: Array(selectedIds))
                    onFeedback(selectedIds.isEmpty ? "已清空今日小木盘" : "已更新今日小木盘（\(selectedIds.count) 件）")
                    dismiss()
                } label: {
                    Text(selectedIds.isEmpty ? "清空今日小木盘" : "确认放入今日小木盘（\(selectedIds.count)/\(capacity)）")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            }
            .padding(18)
            .liquidSheetCanvasBackground()
            .navigationTitle("重新挑选今日小木盘")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear {
                if !initialized {
                    initialized = true
                    selectedIds = Set(appState.todayDeskPlans.prefix(capacity).map(\.id))
                }
            }
            .onChange(of: appState.dailyEnergyLevel) { _ in
                if selectedIds.count > capacity {
                    let trimmed = orderedCandidates.map(\.plan.id).filter { selectedIds.contains($0) }.prefix(capacity)
                    selectedIds = Set(trimmed)
                }
                inlineHint = nil
            }
        }
    }
}

// MARK: - 满槽「1 进 1 出」温柔置换 Sheet

private struct DeskSwapSheet: View {
    let incoming: PlanItem
    let currentDeskPlans: [PlanItem]
    let capacity: Int
    let onSwapWithOutgoing: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("今日小木盘已满 \(capacity) 件，选 1 件先放回灵感温室，让「\(incoming.name)」舒展呼吸。")
                    .font(.system(size: 13.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(currentDeskPlans) { deskItem in
                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                onSwapWithOutgoing(deskItem.id)
                            } label: {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(deskItem.name)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.textPrimary)
                                            .lineLimit(2)
                                        Text("点击放回温室")
                                            .font(.system(size: 11.5))
                                            .foregroundColor(BotanicalTheme.textHint)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.uturn.backward.circle.fill")
                                        .font(.system(size: 18))
                                        .foregroundColor(BotanicalTheme.primary)
                                }
                                .padding(13)
                                .background(BotanicalTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.9))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(18)
            .liquidSheetCanvasBackground()
            .navigationTitle("1 进 1 出轻柔置换")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("暂不替换") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 首次升级温柔多选 Sheet

private struct DualPoolMigrationPickerSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedIds: Set<String> = []

    private var capacity: Int { appState.dailyEnergyLevel.deskCapacity }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("为今天挑最多 \(capacity) 件摆上今日小木盘，其余都会安稳留在灵感温室里。")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textSecondary)

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(appState.topLevelOngoingPlans) { plan in
                            let isPicked = selectedIds.contains(plan.id)
                            Button {
                                SensoryFeedbackService.shared.selection()
                                if isPicked {
                                    selectedIds.remove(plan.id)
                                } else if selectedIds.count < capacity {
                                    selectedIds.insert(plan.id)
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18))
                                        .foregroundColor(isPicked ? BotanicalTheme.primary : BotanicalTheme.textHint)
                                    Text(plan.name)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundColor(BotanicalTheme.textPrimary)
                                        .lineLimit(2)
                                    Spacer()
                                }
                                .padding(12)
                                .background(isPicked ? BotanicalTheme.primarySoft : BotanicalTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Button {
                    appState.completeDualPoolMigration(selectedTodayIds: Array(selectedIds))
                    dismiss()
                } label: {
                    Text(selectedIds.isEmpty ? "全放温室，先轻装开场" : "摆上今日小木盘（\(selectedIds.count)/\(capacity)）")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }
            }
            .padding(18)
            .liquidSheetCanvasBackground()
            .navigationTitle("挑选今日小木盘")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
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
        .liquidSheetCanvasBackground()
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

/// 愿望页 1B+ 莫兰迪无界 Hero
private struct HeaderHeroBannerCard: View {
    let todayShineCount: Int
    let mainContradictionCount: Int
    let ongoingCount: Int
    var onTapScene: () -> Void = {}

    @State private var quoteIndex: Int = 0

    private static let gentleQuotes: [String] = [
        "只摆今天最轻的 1–3 件上小木盘",
        "把自己当小孩，迈出一步就夸夸自己",
        "允许很小，只要走在路上就行",
        "其余心愿安睡在温室，不催不赶"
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
