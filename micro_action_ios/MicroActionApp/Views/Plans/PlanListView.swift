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
    @State private var showBirdVenting: Bool = false
    @State private var showVentingAiSettings: Bool = false
    @State private var showJoyCelebrationSheet: Bool = false
    @State private var showDualPoolPicker: Bool = false
    @State private var showDeskRepickSheet: Bool = false
    @State private var starterGateContext: StarterGateContext? = nil
    @State private var swapRequest: DeskSwapContext? = nil
    @State private var showEveningCloseCelebrationBanner: Bool = false
    @State private var tomorrowPickSearch: String = ""
    @State private var tomorrowSlotDrafts: [String] = ["", "", ""]
    @FocusState private var focusedTomorrowSlot: Int?

    private struct StarterGateContext: Identifiable {
        let plan: PlanItem
        let targetDay: DeskTargetDay
        var id: String { "\(plan.id)_\(targetDay == .tomorrow ? "tomorrow" : "today")" }
    }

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
        let source: [PlanItem] = {
            switch selectedPool {
            case .todayDesk: return appState.todayDeskPlans
            case .tomorrowDesk: return appState.tomorrowScheduledDeskPlans
            case .greenhouse: return appState.greenhousePlans
            }
        }()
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
            .padding(.bottom, 88)
        }
        .overlay {
            NativeKeyboardSubStepHost(
                isPresented: subCaptureParentId != nil,
                parentTitle: subCaptureParentId.flatMap { id in appState.plans.first(where: { $0.id == id })?.name } ?? "",
                onSubmit: { trimmed in
                    guard let parentId = subCaptureParentId else { return }
                    SensoryFeedbackService.shared.selection()
                    appState.addSubPlan(parentId: parentId, name: trimmed)
                },
                onDismiss: {
                    subCaptureParentId = nil
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onDisappear {
            subCaptureParentId = nil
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
        .sheet(isPresented: $showJoyCelebrationSheet) {
            JoyCelebrationSheet()
                .environmentObject(appState)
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
        .sheet(item: $starterGateContext) { ctx in
            TodayDeskStarterGateSheet(
                plan: ctx.plan,
                targetDeskLabel: ctx.targetDay == .tomorrow ? "明日三件事" : "今日小木盘",
                targetDay: ctx.targetDay,
                onSubmitStarterStep: { step in
                    if ctx.targetDay == .tomorrow {
                        let res = appState.prepareAndPlacePlanOnTomorrowDesk(parentId: ctx.plan.id, starterStepName: step)
                        handleTomorrowPlacementResult(res, plan: ctx.plan, wasToday: appState.todayDeskPlans.contains(where: { $0.id == ctx.plan.id }))
                    } else {
                        let res = appState.prepareAndPlacePlanOnTodayDesk(parentId: ctx.plan.id, starterStepName: step)
                        handleTodayPlacementResult(res, incomingPlanId: ctx.plan.id, deferSwapIfFull: true)
                    }
                },
                onMarkTinyDirect: {
                    if ctx.targetDay == .tomorrow {
                        let res = appState.markTinyAndPlacePlanOnTomorrowDesk(id: ctx.plan.id)
                        handleTomorrowPlacementResult(res, plan: ctx.plan, wasToday: appState.todayDeskPlans.contains(where: { $0.id == ctx.plan.id }))
                    } else {
                        let res = appState.markTinyAndPlacePlanOnTodayDesk(id: ctx.plan.id)
                        handleTodayPlacementResult(res, incomingPlanId: ctx.plan.id, deferSwapIfFull: true)
                    }
                },
                onCancel: {}
            )
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $swapRequest) { ctx in
            let slots = ctx.currentDesk.map { appState.todayDeskPresentation(for: $0) }
            let incomingTitle = appState.todayDeskPresentation(for: ctx.incoming).displayTitle
            DeskSlotSwapSheet(
                title: "换掉哪一件？",
                subtitle: "今天已满 \(ctx.capacity) 件，选 1 件放回温室，换「\(incomingTitle)」上来。",
                currentSlots: slots,
                onPickOutgoing: { outgoingId in
                    appState.swapPlanOntoTodayDesk(incomingId: ctx.incoming.id, outgoingId: outgoingId)
                    swapRequest = nil
                    showToast("已将「\(incomingTitle)」摆上今日小木盘")
                },
                onCancel: {
                    swapRequest = nil
                }
            )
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
                LazyVStack(alignment: .leading, spacing: 10) {
                    // 探针置入 UIScrollView 内部子视图树第一项，确保 100% 附着 UIScrollView
                    ScrollMotionPauseProbe()
                        .frame(width: 0, height: 0)

                    HeaderHeroBannerCard(
                        todayShineCount: appState.todayShineSteps,
                        mainContradictionCount: appState.mainContradictionPlans.count,
                        ongoingCount: appState.todayDeskPlans.count,
                        onTapScene: onOpenShineJar
                    )

                    BirdCompanionWhisperBar(
                        onOpenVenting: {
                            showBirdVenting = true
                        },
                        onCelebrateSelf: {
                            showJoyCelebrationSheet = true
                        }
                    )

                    if selectedPool != .tomorrowDesk {
                        NowDeclutterBreathBar(declutterScope: .plans)
                    }

                    poolSegmentedBar

                    if selectedPool != .tomorrowDesk {
                        compactTodoControlBar
                            .padding(.bottom, 2)
                    }

                    if isReorderingMode && selectedPool == .greenhouse {
                        reorderingBanner
                    }

                    switch selectedPool {
                    case .todayDesk:
                        todayDeskContent
                        if !appState.completedPlans.isEmpty {
                            completedSection
                        }
                    case .tomorrowDesk:
                        tomorrowDeskContent
                    case .greenhouse:
                        greenhouseContent
                        if !appState.completedPlans.isEmpty {
                            completedSection
                        }
                    }

                    Color.clear
                        .frame(height: 112)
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

        let pendingPlans = displayedTodayDeskPlans
        let deskDonePlans = appState.todayDeskCompletedItems
        let greenhouseDonePlans = appState.todayGreenhouseCompletedItems
        let deskDoneCount = deskDonePlans.count
        let bonusCount = appState.todayDeskBonusCount
        let filledDoneSlots = min(cap, deskDoneCount)
        let pendingCount = pendingPlans.count
        let occupiedSlots = min(cap, filledDoneSlots + pendingCount)
        let remainingSlots = max(0, cap - occupiedSlots)

        if pendingPlans.isEmpty && deskDoneCount >= cap {
            // 满容量且待办清空：呈现「今日圆满封盘卡」
            todayDeskFullCompletedCard(
                cap: cap,
                deskDonePlans: deskDonePlans
            )
        } else if pendingPlans.isEmpty && deskDoneCount == 0 {
            todayDeskEmptyView
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    // 三态圆点：已完成（暖金实心勾）/ 待完成（主题绿实心）/ 留白（空描边）
                    HStack(spacing: 5) {
                        ForEach(0..<max(1, cap), id: \.self) { idx in
                            if idx < filledDoneSlots {
                                ZStack {
                                    Circle()
                                        .fill(BotanicalTheme.gold)
                                        .frame(width: 9, height: 9)
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 5.5, weight: .black))
                                        .foregroundColor(.white)
                                }
                            } else if idx < occupiedSlots {
                                Circle()
                                    .fill(BotanicalTheme.primary)
                                    .frame(width: 8, height: 8)
                            } else {
                                Circle()
                                    .fill(Color.clear)
                                    .frame(width: 8, height: 8)
                                    .overlay(
                                        Circle()
                                            .stroke(BotanicalTheme.primary.opacity(0.32), lineWidth: 1.1)
                                    )
                            }
                        }
                    }

                    Text(
                        deskDoneCount > 0
                            ? "已落印 \(deskDoneCount) 件 · 待办 \(pendingCount) 件"
                            : (remainingSlots > 0 ? "今日 \(pendingCount) 件 · 留白 \(remainingSlots) 格" : "今日 \(pendingCount) 件小事")
                    )
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                    Spacer(minLength: 4)

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        showDeskRepickSheet = true
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 10.5, weight: .bold))
                            Text(pendingPlans.isEmpty ? "再挑一件" : "换一批")
                                .font(.system(size: 11.5, weight: .bold))
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.surface.opacity(0.92))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("不满意？重新挑选或换一批今日小木盘")

                    if isEveningWindDownWindow && !pendingPlans.isEmpty {
                        Button {
                            performEveningDeskClose()
                        } label: {
                            Label("收桌", systemImage: "moon.fill")
                                .font(.system(size: 11.5, weight: .bold))
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundColor(BotanicalTheme.warmInk)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(BotanicalTheme.warmBg)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)

                if !deskDonePlans.isEmpty {
                    todayDeskImprintedStrip(donePlans: deskDonePlans)
                }

                VStack(spacing: 10) {
                    ForEach(pendingPlans) { plan in
                        let presentation = appState.todayDeskPresentation(for: plan)
                        let row = planRowCard(
                            presentation.actionPlan,
                            allowSwipeContradiction: true,
                            isOnDesk: true,
                            deskPresentation: presentation,
                            isHeroDeskCard: true
                        )
                        .id(presentation.rootPlan.id)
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
                                        plans: pendingPlans,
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

                    if remainingSlots > 0 {
                        todayDeskEmptySlotCard(remainingSlots: remainingSlots)
                    }
                }
            }
            .padding(14)
            .background(BotanicalTheme.surfaceMuted.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.9)
            )
        }

        // 独立「彩蛋加餐 +N」卡片（超额完成与温室未上盘直接勾完愿望均算入）
        if bonusCount > 0 {
            todayDeskBonusCard(
                bonusCount: bonusCount,
                deskDoneCount: deskDoneCount,
                cap: cap,
                deskDonePlans: deskDonePlans,
                greenhouseDonePlans: greenhouseDonePlans
            )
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
            }
            .padding(.horizontal, 2)
            .padding(.top, 2)

            ForEach(displayedGreenhousePlans) { plan in
                greenhouseRow(plan, siblingList: displayedGreenhousePlans)
            }
        }

        // 底部折叠条：时光胶囊 · 沉睡中（直接扁平进入外层 LazyVStack，禁止包 VStack）
        if !appState.sleepingCapsulePlans.isEmpty {
            Button {
                SensoryFeedbackService.shared.selection()
                showSleepingCapsules.toggle()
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
                        .animation(.easeOut(duration: 0.16), value: showSleepingCapsules)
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
        HStack(spacing: 4) {
            ForEach(PlanPoolTab.allCases) { pool in
                let isSelected = selectedPool == pool
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        selectedPool = pool
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: poolTabIcon(pool))
                            .font(.system(size: 11, weight: .semibold))
                        Text(poolTabTitle(pool))
                            .font(.system(size: 12.5, weight: isSelected ? .bold : .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(isSelected ? BotanicalTheme.primary : Color.clear)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .frame(height: 40)
        .background(BotanicalTheme.surface.opacity(0.72))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.9), lineWidth: 0.8))
    }

    private func poolTabIcon(_ pool: PlanPoolTab) -> String {
        switch pool {
        case .todayDesk: return "tray.fill"
        case .tomorrowDesk: return "sunrise.fill"
        case .greenhouse: return "leaf.fill"
        }
    }

    private func poolTabTitle(_ pool: PlanPoolTab) -> String {
        switch pool {
        case .todayDesk:
            return "今天 \(appState.todayDeskPlans.count)/\(appState.dailyEnergyLevel.deskCapacity)"
        case .tomorrowDesk:
            return "明天 \(appState.tomorrowScheduledDeskPlans.count)/\(appState.tomorrowDeskCapacity())"
        case .greenhouse:
            return "愿望池"
        }
    }

    // MARK: - 「明天三件事」极简槽位直写 + 顺手挑

    private var tomorrowDeskContent: some View {
        let cap = appState.tomorrowDeskCapacity()
        let scheduled = appState.tomorrowScheduledDeskPlans
        return VStack(alignment: .leading, spacing: 12) {
            tomorrowDeskHeaderCard(cap: cap, scheduledCount: scheduled.count)
            tomorrowDeskSlotsCard(cap: cap, scheduled: scheduled)
            tomorrowQuickPickCard
        }
        .onChange(of: focusedTomorrowSlot) { focused in
            appState.isInlineKeyboardEditing = (focused != nil)
        }
        .onDisappear {
            if focusedTomorrowSlot != nil {
                focusedTomorrowSlot = nil
            }
            appState.isInlineKeyboardEditing = false
        }
    }

    private func tomorrowDeskHeaderCard(cap: Int, scheduledCount: Int) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("明天三件事（\(scheduledCount)/\(cap)）")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Text("只先安放明天的几件小事，和今天的状态互不打架。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            Spacer(minLength: 4)
            Button {
                SensoryFeedbackService.shared.selection()
                let nextCap = (cap == 1) ? 3 : 1
                appState.setTomorrowDeskCapacity(nextCap)
                showToast(nextCap == 1 ? "明天先只留 1 件事" : "明天恢复 3 个空位")
            } label: {
                Text(cap == 1 ? "恢复 3 件" : "明天留 1 件")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primarySoft.opacity(0.9))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.9), lineWidth: 0.85)
        )
    }

    private func tomorrowDeskSlotsCard(cap: Int, scheduled: [PlanItem]) -> some View {
        let slotCount = max(cap, scheduled.count)
        return VStack(spacing: 10) {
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
            HStack(spacing: 10) {
                Text("\(index + 1)")
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .frame(width: 24, height: 24)
                    .background(BotanicalTheme.primary)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(presentation.displayTitle)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(2)
                    if let source = presentation.sourceLabel {
                        Text("属于「\(source)」")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 6)

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                        appState.unschedulePlanFromTomorrowDesk(id: plan.id)
                    }
                    showToast("已退回愿望池")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("移出明天第\(index + 1)件事")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(BotanicalTheme.surface.opacity(0.95))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 1)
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

            TextField("写第 \(index + 1) 件明天要做的微步…", text: draftBinding)
                .font(.system(size: 14))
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
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(BotanicalTheme.surface.opacity(0.58))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    focusedTomorrowSlot == index ? BotanicalTheme.primary.opacity(0.6) : BotanicalTheme.primary.opacity(0.24),
                    style: StrokeStyle(lineWidth: 1, dash: focusedTomorrowSlot == index ? [] : [5, 4])
                )
        )
    }

    private func commitTomorrowInlineSlot(index: Int) {
        guard index < tomorrowSlotDrafts.count else { return }
        let raw = tomorrowSlotDrafts[index].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        if let created = appState.createAndScheduleTinyPlanForTomorrow(name: raw) {
            tomorrowSlotDrafts[index] = ""
            focusedTomorrowSlot = nil
            showToast("已记入明天：「\(created.name)」")
        } else {
            showToast("明天槽位已满")
        }
    }

    private var tomorrowQuickPickCard: some View {
        let candidates = tomorrowPickCandidates()
        return VStack(alignment: .leading, spacing: 10) {
            Text("从愿望池或今日未完中顺手挑")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textHint)
                TextField("搜一搜愿望或今日未完…", text: $tomorrowPickSearch)
                    .font(.system(size: 13.5))
                    .foregroundColor(BotanicalTheme.textPrimary)
                if !tomorrowPickSearch.isEmpty {
                    Button {
                        tomorrowPickSearch = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(BotanicalTheme.textHint)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(BotanicalTheme.surfaceMuted.opacity(0.75))
            .clipShape(Capsule())

            if candidates.isEmpty {
                Text(tomorrowPickSearch.isEmpty ? "愿望池与今日未完暂无可挑项，直接在上方输入即可。" : "没有匹配「\(tomorrowPickSearch)」的条目")
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.vertical, 8)
            } else {
                ForEach(candidates, id: \.plan.id) { entry in
                    tomorrowQuickPickRow(plan: entry.plan, isFromToday: entry.isFromToday)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.85)
        )
    }

    private func tomorrowQuickPickRow(plan: PlanItem, isFromToday: Bool) -> some View {
        let isEligible = appState.isEligibleForTodayDesk(plan)
        let title = appState.todayDeskPresentation(for: plan).displayTitle
        return Button {
            SensoryFeedbackService.shared.lightTap()
            let res = appState.movePlanToTomorrowDesk(id: plan.id)
            handleTomorrowPlacementResult(res, plan: plan, wasToday: isFromToday)
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text(isFromToday ? "今日未完 · 将直接挪到明天" : (isEligible ? "已够小/已有小步" : "需写第 1 小步"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(isFromToday ? BotanicalTheme.warmInk : BotanicalTheme.textSecondary)
                    }
                }
                Spacer(minLength: 6)
                Text(isFromToday ? "挪到明天" : "放明天")
                    .font(.system(size: 11.5, weight: .bold))
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(BotanicalTheme.surfaceMuted.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func tomorrowPickCandidates() -> [(plan: PlanItem, isFromToday: Bool)] {
        let keyword = tomorrowPickSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let todayEntries = appState.todayDeskPlans.map { (plan: $0, isFromToday: true) }
        let poolEntries = appState.tomorrowDeskSelectableCandidates().map { (plan: $0.plan, isFromToday: false) }
        let tomorrowIds = Set(appState.tomorrowScheduledDeskPlans.map(\.id))
        let combined = (todayEntries + poolEntries).filter { !tomorrowIds.contains($0.plan.id) }
        guard !keyword.isEmpty else { return combined }
        return combined.filter { $0.plan.name.lowercased().contains(keyword) }
    }

    private var reorderingBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.up.arrow.down.circle.fill")
                .foregroundColor(BotanicalTheme.primary)
            Text("长按卡片拖动排序")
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
            Text("挑 1–\(appState.dailyEnergyLevel.deskCapacity) 件放进今天做，其余先存温室。")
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
                Label("昨天留下的", systemImage: "sunrise.fill")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer()
                Button("全放回温室") {
                    let moved = appState.returnAllCarryoverToGreenhouse()
                    if moved > 0 {
                        showToast("已将 \(moved) 件放回温室")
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
                    Button("今天做") {
                        tryPlaceOnTodayDesk(item)
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.primary)
                    .clipShape(Capsule())

                    Button("放回去") {
                        appState.returnPlanToGreenhouse(id: item.id)
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())

                    Button("不做了") {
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
                Label("到期再看", systemImage: "envelope.open.fill")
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
                        Button("今天做") {
                            let res = appState.wakeResurfacePlan(planId: item.id, putOnTodayDesk: true)
                            let liveItem = appState.plans.first(where: { $0.id == item.id }) ?? item
                            handleTodayPlacementResult(res, incomingPlan: liveItem)
                        }
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primary)
                        .clipShape(Capsule())

                        Button("两周后再看") {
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

                        Button("不做了") {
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

    private func todayDeskEmptySlotCard(remainingSlots: Int) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            showDeskRepickSheet = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(BotanicalTheme.primary.opacity(0.75))
                Text("再挑 \(remainingSlots) 件放进来")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background(BotanicalTheme.surface.opacity(0.35))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(
                        BotanicalTheme.primary.opacity(0.24),
                        style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var todayDeskEmptyView: some View {
        VStack(alignment: .center, spacing: 12) {
            Text("今天还没安排")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
            Text(appState.greenhousePlans.isEmpty
                 ? "写一件想做的小事吧"
                 : "从温室挑 1–\(appState.dailyEnergyLevel.deskCapacity) 件放进今天")
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textSecondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 10) {
                if !appState.greenhousePlans.isEmpty {
                    Button("去挑几件") {
                        SensoryFeedbackService.shared.lightTap()
                        showDeskRepickSheet = true
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
                }
                Button("写一条") {
                    onQuickAdd()
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
            }
            .padding(.top, 2)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.9))
    }

    @ViewBuilder
    private var completedSection: some View {
        Button {
            SensoryFeedbackService.shared.selection()
            showCompleted.toggle()
        } label: {
            HStack(spacing: 8) {
                Text("已完成")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)

                Text("\(appState.completedPlans.count)")
                    .font(.system(size: 11, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2.5)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())

                Spacer()

                Image(systemName: showCompleted ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .animation(.easeOut(duration: 0.16), value: showCompleted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(BotanicalTheme.surface.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(BotanicalTheme.border.opacity(0.75), lineWidth: 0.75)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 2)

        if showCompleted {
            ForEach(appState.completedPlans) { plan in
                completedPlanRowCard(plan)
                    .id(plan.id)
            }
        }
    }

    @ViewBuilder
    private func completedPlanRowCard(_ plan: PlanItem) -> some View {
        PlanCardView(
            plan: plan,
            isExpanded: expandedPlanId == plan.id,
            isSubCapturing: false,
            isOnTodayDesk: false,
            isReorderingMode: false,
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
                UIApplication.shared.dismissKeyboard()
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    appState.pendingOpenedPlanId = plan.id
                }
            },
            onRequestReminder: {},
            onFeedback: { msg in showToast(msg) },
            onStartSubCapture: nil,
            onDeleteSubPlan: { subId in
                triggerSubPlanDeleteWithUndo(subId: subId)
            },
            onToggleDeskPool: nil,
            onMindfulRelease: nil
        )
    }

    private func tryPlaceOnTodayDesk(_ plan: PlanItem) {
        let res = appState.placePlanOnTodayDesk(id: plan.id)
        handleTodayPlacementResult(res, incomingPlan: plan)
    }

    private func handleTodayPlacementResult(
        _ res: AppState.DeskPlacementResult,
        incomingPlan: PlanItem? = nil,
        incomingPlanId: String? = nil,
        deferSwapIfFull: Bool = false
    ) {
        let resolvedPlan = incomingPlan
            ?? incomingPlanId.flatMap { pid in appState.plans.first(where: { $0.id == pid }) }
        switch res {
        case .placed:
            showToast("已摆上今日小木盘")
        case .alreadyOnDesk:
            break
        case .needsStarterStep(let target):
            starterGateContext = StarterGateContext(plan: target, targetDay: .today)
        case .deskFull(let currentDesk, let capacity):
            guard let target = resolvedPlan else { return }
            let ctx = DeskSwapContext(incoming: target, currentDesk: currentDesk, capacity: capacity)
            if deferSwapIfFull {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    swapRequest = ctx
                }
            } else {
                swapRequest = ctx
            }
        }
    }

    private func handleTomorrowPlacementResult(
        _ res: AppState.TomorrowDeskScheduleResult,
        plan: PlanItem,
        wasToday: Bool
    ) {
        switch res {
        case .scheduled:
            showToast(wasToday ? "已将「\(plan.name)」从今天挪到明天" : "已放入明天：「\(plan.name)」")
        case .alreadyScheduled:
            showToast("「\(plan.name)」已经在明天安排里了")
        case .needsStarterStep:
            starterGateContext = StarterGateContext(plan: plan, targetDay: .tomorrow)
        case .deskFull(let capacity):
            showToast("明天 \(capacity) 个位置已满，先点 × 腾出 1 个位置")
        case .ineligible:
            showToast("暂时无法放入明天")
        }
    }

    private func triggerMovePlanToTomorrow(_ plan: PlanItem) {
        let wasToday = appState.todayDeskPlans.contains(where: { $0.id == plan.id })
        let res = appState.movePlanToTomorrowDesk(id: plan.id)
        handleTomorrowPlacementResult(res, plan: plan, wasToday: wasToday)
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
        guard let rootPlan = appState.plans.first(where: { $0.id == resolvedTopId }) else {
            appState.pendingLocatePlanId = nil
            return
        }
        guard rootPlan.status == .ongoing else {
            appState.pendingLocatePlanId = nil
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                appState.pendingOpenedPlanId = resolvedTopId
            }
            return
        }
        if appState.todayDeskPlans.contains(where: { $0.id == resolvedTopId })
            || appState.yesterdayCarryoverPlans.contains(where: { $0.id == resolvedTopId })
            || appState.dueResurfacePlans.contains(where: { $0.id == resolvedTopId }) {
            selectedPool = .todayDesk
        } else if appState.tomorrowScheduledDeskPlans.contains(where: { $0.id == resolvedTopId }) {
            selectedPool = .tomorrowDesk
        } else if appState.sleepingCapsulePlans.contains(where: { $0.id == resolvedTopId }) {
            selectedPool = .greenhouse
            showSleepingCapsules = true
            selectedSmartView = .all
            selectedTagFilter = nil
        } else if appState.greenhousePlans.contains(where: { $0.id == resolvedTopId }) {
            selectedPool = .greenhouse
            selectedSmartView = .all
            selectedTagFilter = nil
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                expandedPlanId = resolvedTopId
                proxy.scrollTo(resolvedTopId, anchor: .center)
            }
            appState.pendingLocatePlanId = nil
        }
    }

    @ViewBuilder
    private func planRowCard(
        _ plan: PlanItem,
        allowSwipeContradiction: Bool,
        isOnDesk: Bool,
        deskPresentation: TodayDeskSlotPresentation? = nil,
        isHeroDeskCard: Bool = false
    ) -> some View {
        let rootPlan = deskPresentation?.rootPlan ?? plan
        let isShowingSubOnDesk = (deskPresentation != nil && plan.id != rootPlan.id)
        SwipeActionCardWrapper(
            enabled: allowSwipeContradiction,
            actionTitle: isOnDesk ? "回温室" : "摆今日桌",
            actionIcon: isOnDesk ? "leaf" : "tray.and.arrow.down",
            actionTint: isOnDesk ? BotanicalTheme.textSecondary : BotanicalTheme.primary,
            onTriggerAction: {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                    if isOnDesk {
                        appState.returnPlanToGreenhouse(id: rootPlan.id)
                        showToast("已放回灵感温室")
                    } else {
                        tryPlaceOnTodayDesk(rootPlan)
                    }
                }
            }
        ) {
            PlanCardView(
                plan: plan,
                isExpanded: expandedPlanId == rootPlan.id,
                isSubCapturing: subCaptureParentId == plan.id,
                isOnTodayDesk: isOnDesk,
                isReorderingMode: isReorderingMode,
                onTap: {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                        expandedPlanId = expandedPlanId == rootPlan.id ? nil : rootPlan.id
                    }
                },
                onTapSubPlan: { _ in },
                onEdit: { editingPlan = plan },
                onDetail: {
                    subCaptureParentId = nil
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
                        expandedPlanId = rootPlan.id
                    }
                    subCaptureParentId = plan.id
                },
                onDeleteSubPlan: { subId in
                    triggerSubPlanDeleteWithUndo(subId: subId)
                },
                onToggleDeskPool: {
                    if isOnDesk {
                        appState.returnPlanToGreenhouse(id: rootPlan.id)
                        showToast("已放回灵感温室")
                    } else {
                        tryPlaceOnTodayDesk(rootPlan)
                    }
                },
                onMoveToTomorrow: !appState.isPlanScheduledForTomorrowDesk(rootPlan) ? {
                    triggerMovePlanToTomorrow(rootPlan)
                } : nil,
                onMindfulRelease: {
                    Task { @MainActor in
                        await appState.releasePlanMindfully(id: rootPlan.id, celebrate: true)
                    }
                },
                deskSourceLabel: deskPresentation?.sourceLabel,
                onOpenParentPlan: isShowingSubOnDesk ? {
                    subCaptureParentId = nil
                    UIApplication.shared.dismissKeyboard()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        appState.pendingOpenedPlanId = rootPlan.id
                    }
                } : nil,
                isHeroDeskCard: isHeroDeskCard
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

            if selectedPool == .greenhouse {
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
        let candidates = appState.smartNextActionQueue().filter { $0.kind != .breathe }
        let safeIndex = candidates.isEmpty ? 0 : (lowEnergyDeckIndex % candidates.count)
        let currentAction: SmartNextAction? = candidates.isEmpty ? nil : candidates[safeIndex]

        return VStack(spacing: 22) {
            if let action = currentAction {
                lowEnergyActionCardContent(action: action, safeIndex: safeIndex, totalCount: candidates.count)
                    .id(action.id)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .offset(y: 14)),
                        removal: .opacity.combined(with: .offset(y: -14))
                    ))
                    .offset(y: deckDragOffsetY)
                    .gesture(lowEnergyDeckDragGesture(safeIndex: safeIndex, count: candidates.count))
            } else {
                lowEnergyCompletedEmptyContent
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

    private func lowEnergyActionCardContent(action: SmartNextAction, safeIndex: Int, totalCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(action.kind.actionLabel)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Spacer()
                if totalCount > 1 {
                    Text("\(safeIndex + 1) / \(totalCount)")
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.textHint)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                if !action.contextLine.isEmpty {
                    Text(action.contextLine)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .lineLimit(1)
                }

                Text(action.title)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)

                if let step = action.tinyStep, !step.isEmpty, step != action.title {
                    Text(step)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                Task {
                    await appState.smartPerformNextAction(action)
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

            if totalCount > 1 {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        lowEnergyDeckIndex = (safeIndex + 1) % totalCount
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
    }

    private func lowEnergyDeckDragGesture(safeIndex: Int, count: Int) -> some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard count > 1 else { return }
                deckDragOffsetY = value.translation.height * 0.38
            }
            .onEnded { value in
                guard count > 1 else {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                        deckDragOffsetY = 0
                    }
                    return
                }
                let dy = value.translation.height
                if dy < -36 {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        lowEnergyDeckIndex = (safeIndex + 1) % count
                        deckDragOffsetY = 0
                    }
                } else if dy > 36 {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        lowEnergyDeckIndex = (safeIndex - 1 + count) % count
                        deckDragOffsetY = 0
                    }
                } else {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                        deckDragOffsetY = 0
                    }
                }
            }
    }

    private var lowEnergyCompletedEmptyContent: some View {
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

    private func triggerPresenceCelebration(title: String) {
        Task { @MainActor in
            await appState.presentPendingFreeCelebration(
                title: title,
                sourceKind: .companionStillOnPath,
                emitSensory: true
            )
        }
    }

    private func triggerJoyCelebration(title: String) {
        Task { @MainActor in
            await appState.presentPendingFreeCelebration(
                title: title,
                sourceKind: .joyCelebration,
                emitSensory: true
            )
        }
    }

    @ViewBuilder
    private func todayDeskImprintedStrip(donePlans: [PlanItem]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "seal.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.gold)
                Text("今日已落印（\(donePlans.count) 件）")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer()
                Text("每一步都算数")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            ForEach(donePlans.prefix(5)) { done in
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.gold)
                    Text(done.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                }
            }
            if donePlans.count > 5 {
                Text("还有另外 \(donePlans.count - 5) 件已落印在下方「已完成」里")
                    .font(.system(size: 10.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(BotanicalTheme.warmBg.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(BotanicalTheme.warmBorder, lineWidth: 0.8)
        )
    }

    private func todayDeskFullCompletedCard(cap: Int, deskDonePlans: [PlanItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    ForEach(0..<max(1, cap), id: \.self) { _ in
                        ZStack {
                            Circle()
                                .fill(BotanicalTheme.gold)
                                .frame(width: 10, height: 10)
                            Image(systemName: "checkmark")
                                .font(.system(size: 6, weight: .black))
                                .foregroundColor(.white)
                        }
                    }
                }
                Text("今日圆满封盘（\(min(cap, deskDonePlans.count))/\(cap)）")
                    .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer()
                Button {
                    triggerJoyCelebration(title: "今日小木盘 \(deskDonePlans.count) 件小事圆满封盘")
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("封盘庆祝")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
            }

            Text("今天这 \(min(cap, deskDonePlans.count)) 件都做完啦。")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)

            todayDeskImprintedStrip(donePlans: deskDonePlans)

            HStack(spacing: 8) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    showDeskRepickSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("再加一件")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }
        .padding(16)
        .background(BotanicalTheme.surface.opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BotanicalTheme.gold.opacity(0.45), lineWidth: 1.0)
        )
    }

    private func todayDeskBonusCard(
        bonusCount: Int,
        deskDoneCount: Int,
        cap: Int,
        deskDonePlans: [PlanItem],
        greenhouseDonePlans: [PlanItem]
    ) -> some View {
        let deskOverflow = Array(deskDonePlans.dropFirst(cap))
        let bonusNames = (deskOverflow + greenhouseDonePlans).prefix(4).map(\.name)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(BotanicalTheme.primarySoft)
                        .frame(width: 28, height: 28)
                    Image(systemName: "party.popper.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)
                }

                VStack(alignment: .leading, spacing: 1.5) {
                    Text("额外多做 +\(bonusCount)")
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }

                Spacer(minLength: 4)

                Button("夸夸自己") {
                    triggerJoyCelebration(title: "今日彩蛋加餐 +\(bonusCount) 的开心时刻")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(BotanicalTheme.warmBg)
                .clipShape(Capsule())
                .buttonStyle(.plain)
            }

            if !bonusNames.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(bonusNames, id: \.self) { name in
                            HStack(spacing: 4) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 8.5))
                                    .foregroundColor(BotanicalTheme.gold)
                                Text(name)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 8.5)
                            .padding(.vertical, 4)
                            .background(BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                        }
                    }
                }
            }
        }
        .padding(13)
        .background(BotanicalTheme.surface.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 0.9)
        )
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
                    if let created = appState.addPlan(name: chip, deskDateKey: nil) {
                        if selectedPool == .todayDesk {
                            _ = appState.markTinyAndPlacePlanOnTodayDesk(id: created.id)
                        } else {
                            appState.updatePlanAbilityTiny(id: created.id, isTiny: true)
                        }
                    }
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
    @State private var gateTargetPlan: PlanItem? = nil
    @State private var pendingSwapIncoming: PlanItem? = nil

    private var capacity: Int { appState.dailyEnergyLevel.deskCapacity }

    private var orderedCandidates: [(plan: PlanItem, presentation: TodayDeskSlotPresentation, score: PlanFoggScoreBreakdown, needsGate: Bool)] {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let pool = appState.topLevelOngoingPlans.filter { plan in
            plan.resurfaceAtMs == nil || (plan.resurfaceAtMs ?? 0) <= nowMs
        }
        return pool
            .map { plan -> (plan: PlanItem, presentation: TodayDeskSlotPresentation, score: PlanFoggScoreBreakdown, needsGate: Bool) in
                let score = appState.foggScoreBreakdown(for: plan)
                let pres = appState.todayDeskPresentation(for: plan)
                let needsGate = !appState.isEligibleForTodayDesk(plan)
                return (plan, pres, score, needsGate)
            }
            .sorted { a, b in
                if a.needsGate != b.needsGate { return !a.needsGate }
                let aLow = a.plan.motivationLevel == .low
                let bLow = b.plan.motivationLevel == .low
                if aLow != bLow { return !aLow }
                if a.score.hasAnyFoggSignal != b.score.hasAnyFoggSignal { return a.score.hasAnyFoggSignal }
                if a.score.hasAnyFoggSignal {
                    if a.score.totalScore != b.score.totalScore { return a.score.totalScore > b.score.totalScore }
                    if a.score.motivationScore != b.score.motivationScore { return a.score.motivationScore > b.score.motivationScore }
                    if a.plan.createTime != b.plan.createTime { return a.plan.createTime < b.plan.createTime }
                } else {
                    if a.plan.createTime != b.plan.createTime { return a.plan.createTime > b.plan.createTime }
                }
                return a.plan.id < b.plan.id
            }
    }

    private func currentSelectedPresentations() -> [TodayDeskSlotPresentation] {
        orderedCandidates
            .filter { selectedIds.contains($0.plan.id) }
            .map(\.presentation)
    }

    private func handlePickCandidate(_ plan: PlanItem) {
        if selectedIds.contains(plan.id) {
            selectedIds.remove(plan.id)
            inlineHint = nil
            return
        }
        guard appState.isEligibleForTodayDesk(plan) else {
            gateTargetPlan = plan
            return
        }
        if capacity <= 1 {
            selectedIds = [plan.id]
            inlineHint = nil
        } else if selectedIds.count < capacity {
            selectedIds.insert(plan.id)
            inlineHint = nil
        } else {
            pendingSwapIncoming = plan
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
                            inlineHint = "当前没有更多已完成拆解或确认够小的其他愿望可换了，可在下方手动挑选并定起手步。"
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

                HStack {
                    Text("或手动挑最多 \(capacity) 件放到今日小木盘（已选 \(selectedIds.count)/\(capacity)）：")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                    Spacer()
                    if !selectedIds.isEmpty {
                        Button("清空") {
                            SensoryFeedbackService.shared.selection()
                            selectedIds.removeAll()
                            inlineHint = nil
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .buttonStyle(.plain)
                    }
                }

                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(orderedCandidates, id: \.plan.id) { entry in
                            let plan = entry.plan
                            let pres = entry.presentation
                            let score = entry.score
                            let isPicked = selectedIds.contains(plan.id)
                            let anchorCount = appState.boundAnchors(forPlanId: plan.id).count
                            let isScheduledTomorrow = appState.isPlanScheduledForTomorrowDesk(plan)
                            Button {
                                SensoryFeedbackService.shared.selection()
                                handlePickCandidate(plan)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18))
                                        .foregroundColor(isPicked ? BotanicalTheme.primary : BotanicalTheme.textHint)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(pres.displayTitle)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.textPrimary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        if let src = pres.sourceLabel {
                                            Text(src)
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(BotanicalTheme.primaryDark)
                                                .lineLimit(1)
                                        }

                                        HStack(spacing: 6) {
                                            if entry.needsGate {
                                                Text("需定起手步")
                                                    .font(.system(size: 10.5, weight: .bold))
                                                    .foregroundColor(BotanicalTheme.warmInk)
                                            }
                                            if score.hasAnyFoggSignal {
                                                FoggTriadStatusPill(
                                                    breakdown: score,
                                                    compact: true,
                                                    showWhenAllOff: false
                                                )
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
            .sheet(item: $gateTargetPlan) { gatePlan in
                TodayDeskStarterGateSheet(
                    plan: gatePlan,
                    targetDeskLabel: "今日小木盘",
                    onSubmitStarterStep: { step in
                        _ = appState.addSubPlan(parentId: gatePlan.id, name: step)
                        afterGatePassed(planId: gatePlan.id)
                    },
                    onMarkTinyDirect: {
                        appState.updatePlanAbilityTiny(id: gatePlan.id, isTiny: true)
                        afterGatePassed(planId: gatePlan.id)
                    },
                    onCancel: {}
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
            .sheet(item: $pendingSwapIncoming) { incoming in
                let incomingTitle = appState.todayDeskPresentation(for: incoming).displayTitle
                DeskSlotSwapSheet(
                    title: "1 进 1 出轻柔置换",
                    subtitle: "已选满 \(capacity) 件，点一下要换下的那件，让「\(incomingTitle)」摆进来。",
                    currentSlots: currentSelectedPresentations(),
                    onPickOutgoing: { outgoingId in
                        selectedIds.remove(outgoingId)
                        selectedIds.insert(incoming.id)
                        let outName = orderedCandidates.first(where: { $0.plan.id == outgoingId })?.presentation.displayTitle ?? ""
                        inlineHint = "已用「\(incomingTitle)」换下「\(outName)」"
                        pendingSwapIncoming = nil
                    },
                    onCancel: {
                        pendingSwapIncoming = nil
                    }
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private func afterGatePassed(planId: String) {
        if capacity <= 1 {
            selectedIds = [planId]
            inlineHint = nil
        } else if selectedIds.count < capacity {
            selectedIds.insert(planId)
            inlineHint = nil
        } else if let incoming = appState.plans.first(where: { $0.id == planId }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                pendingSwapIncoming = incoming
            }
        }
    }
}

// MARK: - 首次升级温柔多选 Sheet

private struct DualPoolMigrationPickerSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedIds: Set<String> = []
    @State private var gateTargetPlan: PlanItem? = nil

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
                            let pres = appState.todayDeskPresentation(for: plan)
                            Button {
                                SensoryFeedbackService.shared.selection()
                                if isPicked {
                                    selectedIds.remove(plan.id)
                                } else if !appState.isEligibleForTodayDesk(plan) {
                                    gateTargetPlan = plan
                                } else if selectedIds.count < capacity {
                                    selectedIds.insert(plan.id)
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18))
                                        .foregroundColor(isPicked ? BotanicalTheme.primary : BotanicalTheme.textHint)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pres.displayTitle)
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundColor(BotanicalTheme.textPrimary)
                                            .lineLimit(2)
                                        if let src = pres.sourceLabel {
                                            Text(src)
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundColor(BotanicalTheme.primaryDark)
                                        }
                                    }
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
            .sheet(item: $gateTargetPlan) { gatePlan in
                TodayDeskStarterGateSheet(
                    plan: gatePlan,
                    targetDeskLabel: "今日小木盘",
                    onSubmitStarterStep: { step in
                        _ = appState.addSubPlan(parentId: gatePlan.id, name: step)
                        if selectedIds.count < capacity {
                            selectedIds.insert(gatePlan.id)
                        }
                    },
                    onMarkTinyDirect: {
                        appState.updatePlanAbilityTiny(id: gatePlan.id, isTiny: true)
                        if selectedIds.count < capacity {
                            selectedIds.insert(gatePlan.id)
                        }
                    },
                    onCancel: {}
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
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

    private var timeGreeting: String {
        "\(DayPeriodEngine.greetingPrefix())，先迈一小步"
    }

    var body: some View {
        EditorialTabHeroView(
            title: timeGreeting,
            subtitle: "",
            accessibilityHintLabel: "莫兰迪林隙风景，轻点打开微步成长树",
            onSubtitleCycle: nil,
            onTapScene: onTapScene
        )
    }
}
