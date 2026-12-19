import SwiftUI
import UniformTypeIdentifiers

/// 愿望双池中心视图（今天 3/1 槽位 vs 愿望池 / 轻装整理评分排盘 / 极简低电量专注 / 120fps 列表）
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

    private struct StarterGateContext: Identifiable {
        let plan: PlanItem
        let targetDay: DeskTargetDay
        var id: String { "\(plan.id)_\(targetDay == .tomorrow ? "tomorrow" : "today")" }
    }

    @State private var deletedSubSnapshot: DeletedSubPlanSnapshot? = nil
    @State private var undoDismissToken: Int = 0
    @State private var showLowEnergyPlanPickerSheet: Bool = false
    @State private var lowEnergyTroubleshootContext: LowEnergyTroubleshootContext? = nil
    @State private var draggingTopPlanId: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private struct LowEnergyTroubleshootContext: Identifiable {
        let id = UUID()
        let target: PAMTroubleshootTarget
    }

    private struct DeskSwapContext: Identifiable {
        let id = UUID().uuidString
        let incoming: PlanItem
        let currentDesk: [PlanItem]
        let capacity: Int
        var targetDay: DeskTargetDay = .today
    }

    private var availableCategoryTags: [String] {
        var seen = Set<String>()
        var tags: [String] = []
        let source: [PlanItem] = {
            switch selectedPool {
            case .todayDesk: return appState.todayDeskPlans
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
        .onChange(of: subCaptureParentId) { newParentId in
            appState.isInlineKeyboardEditing = (newParentId != nil)
        }
        .onDisappear {
            subCaptureParentId = nil
            appState.isInlineKeyboardEditing = false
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
        .sheet(isPresented: $showLowEnergyPlanPickerSheet) {
            LowEnergyPlanPickerSheet(
                candidates: appState.lowEnergyFocusCandidates(),
                selectedActionId: appState.primaryLowEnergyFocusAction()?.id
            ) { pickedAction in
                let targetId = pickedAction.targetId ?? pickedAction.id
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                    appState.selectLowEnergyPlan(id: targetId)
                }
                showLowEnergyPlanPickerSheet = false
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $lowEnergyTroubleshootContext) { ctx in
            PAMTroubleshootSheet(target: ctx.target)
                .environmentObject(appState)
        }
        .sheet(item: $starterGateContext) { ctx in
            TodayDeskStarterGateSheet(
                plan: ctx.plan,
                targetDeskLabel: ctx.targetDay == .tomorrow ? "明天" : "今天",
                targetDay: ctx.targetDay,
                onSubmitStarterStep: { step in
                    if ctx.targetDay == .tomorrow {
                        let res = appState.prepareAndPlacePlanOnTomorrowDesk(parentId: ctx.plan.id, starterStepName: step)
                        handleTomorrowPlacementResult(
                            res,
                            plan: ctx.plan,
                            wasToday: appState.todayDeskPlans.contains(where: { $0.id == ctx.plan.id }),
                            deferSwapIfFull: true
                        )
                    } else {
                        let res = appState.prepareAndPlacePlanOnTodayDesk(parentId: ctx.plan.id, starterStepName: step)
                        handleTodayPlacementResult(res, incomingPlanId: ctx.plan.id, deferSwapIfFull: true)
                    }
                },
                onMarkTinyDirect: {
                    if ctx.targetDay == .tomorrow {
                        let res = appState.markTinyAndPlacePlanOnTomorrowDesk(id: ctx.plan.id)
                        handleTomorrowPlacementResult(
                            res,
                            plan: ctx.plan,
                            wasToday: appState.todayDeskPlans.contains(where: { $0.id == ctx.plan.id }),
                            deferSwapIfFull: true
                        )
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
                subtitle: ctx.targetDay == .tomorrow
                    ? "明天已满 \(ctx.capacity) 件，选 1 件放回愿望池，换「\(incomingTitle)」进明天。"
                    : "今天已满 \(ctx.capacity) 件，选 1 件放回愿望池，换「\(incomingTitle)」上来。",
                currentSlots: slots,
                onPickOutgoing: { outgoingId in
                    if ctx.targetDay == .tomorrow {
                        let ok = appState.swapPlanOntoTomorrowDesk(incomingId: ctx.incoming.id, outgoingId: outgoingId)
                        swapRequest = nil
                        if ok {
                            showToast("已将「\(incomingTitle)」换入明天")
                        }
                    } else {
                        appState.swapPlanOntoTodayDesk(incomingId: ctx.incoming.id, outgoingId: outgoingId)
                        swapRequest = nil
                        showToast("已将「\(incomingTitle)」加入今天")
                    }
                },
                onCancel: {
                    swapRequest = nil
                }
            )
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - 森林庇护所：低电量双态一屏容器（同源森雾降饱和庇护所 + 垂直居中单核舞台）

    private var isDarkTheme: Bool { colorScheme == .dark }

    private var shelterTopColor: Color {
        Color(hex: isDarkTheme ? 0x0D1411 : 0xECF1EE)
    }

    private var shelterBottomColor: Color {
        Color(hex: isDarkTheme ? 0x111B16 : 0xE4ECE7)
    }

    private var shelterAccentColor: Color {
        Color(hex: isDarkTheme ? 0x9AC4B0 : 0x3F5E50)
    }

    private var shelterCardSurfaceColor: Color {
        Color(hex: isDarkTheme ? 0x15211B : 0xF8FBF9).opacity(isDarkTheme ? 0.94 : 0.92)
    }

    private var shelterBadgeBgColor: Color {
        Color(hex: isDarkTheme ? 0x1F3027 : 0xE0EBE4)
    }

    private var shelterMistTintColor: Color {
        Color(hex: isDarkTheme ? 0x6E9E87 : 0xFFFFFF)
    }

    private var shelterBorderColor: Color {
        Color(hex: isDarkTheme ? 0x7DB89B : 0x27503E).opacity(isDarkTheme ? 0.16 : 0.12)
    }

    private var shelterCalmPillColor: Color {
        Color(hex: isDarkTheme ? 0x2E5746 : 0x466658)
    }

    private var shelterActionForegroundColor: Color {
        Color(hex: isDarkTheme ? 0xEEF5F1 : 0xFFFFFF)
    }

    private var shelterSecondaryButtonBgColor: Color {
        Color(hex: isDarkTheme ? 0x1D2C24 : 0xEFF5F1).opacity(isDarkTheme ? 0.88 : 0.85)
    }

    private var shelterSecondaryButtonBorderColor: Color {
        Color(hex: isDarkTheme ? 0x7DB89B : 0x27503E).opacity(isDarkTheme ? 0.18 : 0.14)
    }

    private var shelterSecondaryButtonTextColor: Color {
        Color(hex: isDarkTheme ? 0xA8CEBC : 0x3F5E50)
    }

    private var sageMossPrimaryGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(hex: isDarkTheme ? 0x366852 : 0x3F705B),
                Color(hex: isDarkTheme ? 0x2A5442 : 0x315D4A)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var lowEnergyShieldFullScreenContainer: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            let currentDayKey = appState.todayDayKey(now: now)
            ZStack {
                lowEnergyShelterAmbientBackdrop
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                GeometryReader { geo in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            ScrollMotionPauseProbe()
                                .frame(width: 0, height: 0)

                            lowEnergyTopHeaderBar
                                .padding(.top, 10)

                            Spacer(minLength: 16)

                            lowEnergyShelterStage(now: now)
                                .transition(.opacity)

                            Spacer(minLength: 20)

                            Color.clear.frame(height: 102)
                        }
                        .padding(.horizontal, 18)
                        .frame(minHeight: geo.size.height)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .scrollMotionPauseSupport()
                }
            }
            .onAppear {
                appState.syncLowEnergyRestingDayBoundary(now: now)
            }
            .onChange(of: context.date) { updatedDate in
                appState.syncLowEnergyRestingDayBoundary(now: updatedDate)
            }
            .onChange(of: currentDayKey) { _ in
                appState.refreshTodayShineCountIfNewDay()
            }
        }
    }

    private var lowEnergyShelterAmbientBackdrop: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.0),
                    .init(color: .clear, location: 0.14),
                    .init(color: shelterTopColor, location: 0.28),
                    .init(color: shelterBottomColor, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            if reduceMotion || UISnapshotLaunchConfig.isEnabled {
                shelterMistCanvas(phaseTime: 0)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { animContext in
                    shelterMistCanvas(phaseTime: animContext.date.timeIntervalSinceReferenceDate)
                }
            }
        }
    }

    private func shelterMistCanvas(phaseTime: TimeInterval) -> some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            let driftA = sin(phaseTime * 0.28) * 16.0
            let driftB = cos(phaseTime * 0.22) * 14.0
            let centerA = CGPoint(x: size.width * 0.34 + driftA, y: size.height * 0.30)
            let radiusA = max(size.width * 0.56, 180)
            let centerB = CGPoint(x: size.width * 0.68 - driftB, y: size.height * 0.68)
            let radiusB = max(size.width * 0.60, 190)

            let peakAlphaA = isDarkTheme ? 0.08 : 0.28
            let peakAlphaB = isDarkTheme ? 0.06 : 0.22

            let gradientA = Gradient(stops: [
                .init(color: shelterMistTintColor.opacity(peakAlphaA), location: 0.0),
                .init(color: shelterMistTintColor.opacity(peakAlphaA * 0.42), location: 0.45),
                .init(color: shelterMistTintColor.opacity(0.0), location: 1.0)
            ])
            let gradientB = Gradient(stops: [
                .init(color: shelterMistTintColor.opacity(peakAlphaB), location: 0.0),
                .init(color: shelterMistTintColor.opacity(peakAlphaB * 0.38), location: 0.48),
                .init(color: shelterMistTintColor.opacity(0.0), location: 1.0)
            ])

            let rectA = CGRect(
                x: centerA.x - radiusA,
                y: centerA.y - radiusA,
                width: radiusA * 2,
                height: radiusA * 2
            )
            let rectB = CGRect(
                x: centerB.x - radiusB,
                y: centerB.y - radiusB,
                width: radiusB * 2,
                height: radiusB * 2
            )

            ctx.fill(
                Path(ellipseIn: rectA),
                with: .radialGradient(gradientA, center: centerA, startRadius: 0, endRadius: radiusA)
            )
            ctx.fill(
                Path(ellipseIn: rectB),
                with: .radialGradient(gradientB, center: centerB, startRadius: 0, endRadius: radiusB)
            )
        }
    }

    private var lowEnergyTopHeaderBar: some View {
        HStack(spacing: 8) {
            dailyEnergyCalibrationBar

            Spacer(minLength: 4)

            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.presentFusedNow(channel: .declutter, declutterScope: .plans)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11, weight: .medium))
                    Text("整理")
                        .font(.system(size: 11.5, weight: .medium))
                        .fixedSize(horizontal: true, vertical: false)
                }
                .foregroundColor(shelterAccentColor.opacity(0.68))
                .padding(.horizontal, 10)
                .frame(height: 30)
                .contentShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            .accessibilityLabel("打开整理")
        }
    }

    // MARK: - 标准双池滚动列表（ScrollMotionPauseProbe 置入 LazyVStack 首项 + .scrollMotionPauseSupport）

    private var standardPlanListScrollView: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 10) {
                    // 探针置入 UIScrollView 内部子视图树第一项，确保 100% 附着 UIScrollView
                    ScrollMotionPauseProbe()
                        .frame(width: 0, height: 0)

                    BirdCompanionWhisperBar(
                        onOpenVenting: {
                            showBirdVenting = true
                        },
                        onCelebrateSelf: {
                            showJoyCelebrationSheet = true
                        },
                        headerGreeting: "\(DayPeriodEngine.greetingPrefix())，先迈一小步",
                        onTapScene: onOpenShineJar
                    )

                    NowDeclutterBreathBar(declutterScope: .plans, style: .heroDeck)

                    unifiedPoolAndEnergyBar
                        .padding(.bottom, 2)

                    if isReorderingMode && selectedPool == .greenhouse {
                        reorderingBanner
                    }

                    switch selectedPool {
                    case .todayDesk:
                        todayDeskContent
                        if !appState.completedPlans.isEmpty {
                            completedSection
                        }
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
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { _ in
                        appState.smartMarkUserInteraction()
                    }
            )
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

    // MARK: - 今天区块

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
                Text("今天比\(appState.dailyEnergyLevel.shortLabel)节奏多出 \(appState.todayDeskPlans.count - cap) 件，可随时放回愿望池")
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

        // 晨间「昨天留下的」15 秒选牌台
        if !appState.yesterdayCarryoverPlans.isEmpty {
            yesterdayCarryoverCard
        }

        // 到期的时光胶囊回访信件
        if !appState.dueResurfacePlans.isEmpty {
            dueResurfaceBanner
        }

        // 晚安收尾确认提示（绝不写入系统虚构高光记录）
        if showEveningCloseCelebrationBanner {
            HStack(spacing: 10) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 14))
                    .foregroundColor(BotanicalTheme.warmInk)
                Text("今天的事已收好放回愿望池，走过的每一步都算数")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Button("结束今天") {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.easeOut(duration: 0.2)) {
                        showEveningCloseCelebrationBanner = false
                    }
                    showToast("今晚已安稳收尾，好好休息吧")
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
            // 满容量且待办清空：呈现「今天全部完成」卡
            todayDeskFullCompletedCard(
                cap: cap,
                deskDonePlans: deskDonePlans
            )
        } else if pendingPlans.isEmpty && deskDoneCount == 0 {
            todayDeskEmptyView
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    // 三态圆点：已完成（暖金实心勾）/ 待完成（主题绿实心）/ 空位（空描边）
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
                            ? "已完成 \(deskDoneCount) 件 · 待办 \(pendingCount) 件"
                            : (remainingSlots > 0 ? "今天 \(pendingCount) 件 · 还空 \(remainingSlots) 格" : "今天 \(pendingCount) 件小事")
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
                    .accessibilityLabel("不满意？重新挑选或换一批今天要做的事")

                    if isEveningWindDownWindow && !pendingPlans.isEmpty {
                        Button {
                            performEveningDeskClose()
                        } label: {
                            Label("收尾", systemImage: "moon.fill")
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
                            presentation.rootPlan,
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

        // 独立「额外完成 +N」卡片（超额完成与愿望池直接勾完愿望均算入）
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

    // MARK: - 愿望池区块（自然沉降 3 层 + 轻装整理台 + 沉睡时光胶囊）

    @ViewBuilder
    private var greenhouseContent: some View {
        HStack(spacing: 6) {
            if !appState.greenhousePlans.isEmpty {
                smartViewAndTagFilterBar
            } else {
                Spacer(minLength: 0)
            }
            greenhouseUtilityButtons
        }
        .padding(.bottom, 2)

        if appState.topLevelOngoingPlans.isEmpty && appState.sleepingCapsulePlans.isEmpty {
            emptyStateView
        } else if displayedGreenhousePlans.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "leaf")
                        .font(.system(size: 15))
                        .foregroundColor(BotanicalTheme.primary)
                    Text(appState.greenhousePlans.isEmpty ? "愿望池的事都已经放进今天啦" : "当前筛选下暂无愿望")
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
                appState.smartMarkUserInteraction()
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
                            showToast("已唤醒回愿望池")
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

    // MARK: - 分段与双池交互组件（合行双池分段 + 电量轻切换）

    private var unifiedPoolAndEnergyBar: some View {
        HStack(spacing: 8) {
            poolSegmentedBar
            Spacer(minLength: 2)
            dailyEnergyCalibrationBar
        }
    }

    private var poolSegmentedBar: some View {
        HStack(spacing: 3) {
            ForEach(PlanPoolTab.allCases) { pool in
                let isSelected = selectedPool == pool
                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        selectedPool = pool
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: poolTabIcon(pool))
                            .font(.system(size: 11, weight: .semibold))
                        Text(poolTabTitle(pool))
                            .font(.system(size: 12, weight: isSelected ? .bold : .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                    .padding(.horizontal, 11)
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

    private func poolTabIcon(_ pool: PlanPoolTab) -> String {
        switch pool {
        case .todayDesk: return "tray.fill"
        case .greenhouse: return "leaf.fill"
        }
    }

    private func poolTabTitle(_ pool: PlanPoolTab) -> String {
        switch pool {
        case .todayDesk:
            return "今天 \(appState.todayDeskPlans.count)/\(appState.dailyEnergyLevel.deskCapacity)"
        case .greenhouse:
            return "愿望池"
        }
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
            Text("挑 1–\(appState.dailyEnergyLevel.deskCapacity) 件放进今天做，其余先暂存愿望池。")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)

            HStack(spacing: 8) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    showDualPoolPicker = true
                } label: {
                    Text("挑选今天要做的事")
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
                    Text("看看愿望池")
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
                Button("全放回愿望池") {
                    let moved = appState.returnAllCarryoverToGreenhouse()
                    if moved > 0 {
                        showToast("已将 \(moved) 件放回愿望池")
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
                 : "从愿望池挑 1–\(appState.dailyEnergyLevel.deskCapacity) 件放进今天")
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
            appState.smartMarkUserInteraction()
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
            showToast("已加入今天")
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
        wasToday: Bool,
        deferSwapIfFull: Bool = false
    ) {
        switch res {
        case .scheduled:
            showToast(wasToday ? "已将「\(plan.name)」从今天挪到明天" : "已放入明天：「\(plan.name)」")
        case .alreadyScheduled:
            showToast("「\(plan.name)」已经在明天安排里了")
        case .needsStarterStep:
            starterGateContext = StarterGateContext(plan: plan, targetDay: .tomorrow)
        case .deskFull(let capacity):
            let currentTomorrow = appState.tomorrowScheduledDeskPlans
            let ctx = DeskSwapContext(
                incoming: plan,
                currentDesk: currentTomorrow,
                capacity: capacity,
                targetDay: .tomorrow
            )
            if deferSwapIfFull {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    swapRequest = ctx
                }
            } else {
                swapRequest = ctx
            }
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
            showToast("今天已经清清爽爽啦")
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
            selectedPool = .greenhouse
            selectedSmartView = .all
            selectedTagFilter = nil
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
        let activeDeskSubPlan: PlanItem? = {
            guard let presentation = deskPresentation,
                  case .activeSubStep = presentation.kind else {
                return nil
            }
            return presentation.actionPlan
        }()
        let resolvedDeskSourceLabel: String? = isHeroDeskCard ? nil : deskPresentation?.sourceLabel
        SwipeActionCardWrapper(
            enabled: allowSwipeContradiction,
            actionTitle: isOnDesk ? "放回愿望池" : "加入今天",
            actionIcon: isOnDesk ? "leaf" : "tray.and.arrow.down",
            actionTint: isOnDesk ? BotanicalTheme.textSecondary : BotanicalTheme.primary,
            onTriggerAction: {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                    if isOnDesk {
                        appState.returnPlanToGreenhouse(id: rootPlan.id)
                        showToast("已放回愿望池")
                    } else {
                        tryPlaceOnTodayDesk(rootPlan)
                    }
                }
            },
            managesContextMenu: false
        ) {
            PlanCardView(
                plan: plan,
                isExpanded: expandedPlanId == rootPlan.id,
                isSubCapturing: subCaptureParentId == plan.id,
                isOnTodayDesk: isOnDesk,
                isReorderingMode: isReorderingMode,
                onTap: {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                        expandedPlanId = expandedPlanId == rootPlan.id ? nil : rootPlan.id
                    }
                },
                onTapSubPlan: { _ in },
                onEdit: {
                    appState.smartMarkUserInteraction()
                    editingPlan = plan
                },
                onDetail: {
                    appState.smartMarkUserInteraction()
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
                        showToast("已放回愿望池")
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
                deskSourceLabel: resolvedDeskSourceLabel,
                onOpenParentPlan: isShowingSubOnDesk ? {
                    subCaptureParentId = nil
                    UIApplication.shared.dismissKeyboard()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        appState.pendingOpenedPlanId = rootPlan.id
                    }
                } : nil,
                isHeroDeskCard: isHeroDeskCard,
                activeDeskSubPlan: activeDeskSubPlan,
                onFocusSubPlan: { subId in
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        appState.setFocusedSubPlan(parentId: rootPlan.id, subPlanId: subId)
                    }
                    showToast("已切为当前这一步")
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

    private var greenhouseUtilityButtons: some View {
        HStack(spacing: 4) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.smartMarkUserInteraction()
                onOpenSearch()
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(BotanicalTheme.surface.opacity(0.88))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(BotanicalTheme.border, lineWidth: 0.8))
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("全局搜索")

            Menu {
                ForEach(PlanSortMode.allCases) { mode in
                    Button {
                        appState.smartMarkUserInteraction()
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
                    .frame(width: 32, height: 32)
                    .background(BotanicalTheme.surface.opacity(0.88))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(BotanicalTheme.border, lineWidth: 0.8))
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("切换愿望排序")
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private var smartViewAndTagFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(PlanSmartView.allCases) { view in
                    let isSelected = selectedSmartView == view && selectedTagFilter == nil
                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.smartMarkUserInteraction()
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
                        appState.smartMarkUserInteraction()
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
        HStack(spacing: 4) {
            ForEach(DailyEnergyLevel.allCases) { level in
                let isSelected = appState.dailyEnergyLevel == level
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                        appState.setDailyEnergyLevel(level)
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: level.iconName)
                            .font(.system(size: 11, weight: .bold))
                        Text(level.shortLabel)
                            .font(.system(size: 11, weight: isSelected ? .bold : .semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(
                        isSelected
                            ? (level == .low ? shelterActionForegroundColor : BotanicalTheme.onPrimary)
                            : (level == .low ? shelterAccentColor : BotanicalTheme.textSecondary)
                    )
                    .padding(.horizontal, 9)
                    .frame(height: 32)
                    .background(
                        isSelected
                            ? (level == .low ? shelterCalmPillColor : BotanicalTheme.primary)
                            : BotanicalTheme.surface.opacity(0.84)
                    )
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.85)
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func lowEnergyShelterStage(now: Date) -> some View {
        let candidates = appState.lowEnergyFocusCandidates(now: now)
        let primaryAction = appState.primaryLowEnergyFocusAction(now: now)

        return VStack(spacing: 16) {
            Group {
                if let action = primaryAction, !appState.isLowEnergyResting {
                    lowEnergyFocusStateView(action: action, candidates: candidates, now: now)
                } else {
                    lowEnergyShelterRestStateView(now: now, candidates: candidates)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.26), value: appState.isLowEnergyResting)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.26), value: primaryAction?.id)

            lowEnergyQuickToolboxGrid(primaryAction: primaryAction)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_low_energy_shield")
    }

    private func lowEnergyQuickToolboxGrid(primaryAction: SmartNextAction?) -> some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]
        return VStack(alignment: .leading, spacing: 8) {
            Text("需要帮手时")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(shelterAccentColor.opacity(0.72))
                .padding(.horizontal, 4)

            LazyVGrid(columns: columns, spacing: 10) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    let target: PAMTroubleshootTarget = {
                        guard let act = primaryAction, let tid = act.targetId else {
                            return .general
                        }
                        switch act.kind {
                        case .plan: return .plan(planId: tid)
                        case .habit: return .habit(habitId: tid)
                        case .breathe: return .general
                        }
                    }()
                    lowEnergyTroubleshootContext = LowEnergyTroubleshootContext(target: target)
                } label: {
                    lowEnergyQuickToolTileLabel(
                        icon: "wrench.and.screwdriver",
                        title: "卡住了？找原因",
                        subtitle: "15 秒找卡点"
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.activeFoggToolSheet = .flashBlitz
                } label: {
                    lowEnergyQuickToolTileLabel(
                        icon: "bolt.fill",
                        title: "3 分钟扫几件",
                        subtitle: "顺手做完小事"
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.presentFusedNow(channel: .declutter)
                } label: {
                    lowEnergyQuickToolTileLabel(
                        icon: "slider.horizontal.3",
                        title: "整理 / 排明天",
                        subtitle: "清理与明天安排"
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                Menu {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        appState.presentSelfCompassionBreak(step: 1)
                    } label: {
                        Label("先喘口气（60 秒）", systemImage: "wind")
                    }

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        appState.shouldPresentBirdVenting = true
                    } label: {
                        Label("找小圆雀聊聊", systemImage: "bird.fill")
                    }
                } label: {
                    lowEnergyQuickToolTileLabel(
                        icon: "bird.fill",
                        title: "喘口气 / 聊两句",
                        subtitle: "60 秒呼吸或倾诉"
                    )
                }
            }
        }
    }

    private func lowEnergyQuickToolTileLabel(
        icon: String,
        title: String,
        subtitle: String
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(shelterAccentColor)
                .frame(width: 32, height: 32)
                .background(shelterBadgeBgColor.opacity(isDarkTheme ? 0.72 : 0.85))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(subtitle)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .background(shelterCardSurfaceColor)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(shelterBorderColor, lineWidth: 0.85)
        )
    }

    // MARK: - 状态 A：桌面有未完成愿望且未进入主动休息态

    private func lowEnergyFocusStateView(action: SmartNextAction, candidates: [SmartNextAction], now: Date) -> some View {
        VStack(spacing: 14) {
            VStack(spacing: 18) {
                HStack(spacing: 10) {
                    LivingCanopyBirdView(
                        performance: .leafNap,
                        size: 34,
                        isStaticExport: false,
                        enableTickleEgg: true,
                        showGroundShadow: false
                    )
                    Text("低电量时，只照顾眼前这一小步，不做也没关系")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(shelterAccentColor)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(action.title)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let step = action.tinyStep, !step.isEmpty, step != action.title {
                        Text(step)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 6)

                VStack(spacing: 10) {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        Task {
                            await appState.smartPerformNextAction(action, now: now)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13.5, weight: .bold))
                            Text("做完这一小步")
                                .font(.system(size: 15, weight: .bold))
                        }
                        .foregroundColor(shelterActionForegroundColor)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(sageMossPrimaryGradient)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.26)) {
                            appState.enterLowEnergyRest(now: now)
                        }
                    } label: {
                        Text("现在不想做，先歇会儿")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(shelterSecondaryButtonTextColor)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(shelterSecondaryButtonBgColor)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(shelterSecondaryButtonBorderColor, lineWidth: 0.9)
                            )
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(shelterCardSurfaceColor)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(shelterBorderColor, lineWidth: 0.95)
            )
            .shadow(color: BotanicalTheme.shadowLight, radius: 10, y: 4)

            if candidates.count > 1 {
                Button {
                    SensoryFeedbackService.shared.selection()
                    showLowEnergyPlanPickerSheet = true
                } label: {
                    Text("换看另一件 ›")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(shelterAccentColor.opacity(0.68))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 状态 B：桌面为空或进入主动休息庇护态

    private func lowEnergyShelterRestStateView(now: Date, candidates: [SmartNextAction]) -> some View {
        let hour = Calendar.current.component(.hour, from: now)
        let isEvening = (hour >= 19 || hour < 5)
        let todayKey = appState.todayDayKey(now: now)
        let realTodayDoneCount = appState.shineRecords.filter {
            GentleCompanionEngine.formatLocalDayKey($0.timestamp) == todayKey && appState.isRealActionShineRecord($0)
        }.count

        return VStack(spacing: 14) {
            VStack(spacing: 18) {
                LowEnergyBirdBreathingHalo(
                    performance: isEvening ? .leafNap : .teaSip,
                    haloColor: shelterBadgeBgColor,
                    mistColor: shelterMistTintColor,
                    reduceMotion: reduceMotion
                )

                VStack(spacing: 7) {
                    Text(isEvening ? "今晚安心收尾" : "现在先歇会儿")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)

                    Text(
                        realTodayDoneCount > 0
                            ? "今天真实完成了 \(realTodayDoneCount) 步，现在停下来歇一会儿同样算数。"
                            : "什么都不做也没关系，停下来照顾自己同样算数。"
                    )
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3.5)
                    .fixedSize(horizontal: false, vertical: true)
                }

                if appState.isAiSmartEnhancementActive, let goodnight = appState.aiGoodnightCare {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 5) {
                            Image(systemName: isEvening ? "moon" : "leaf")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(shelterAccentColor)
                            Text(isEvening ? "AI 晚安肯定" : "AI 轻声陪伴")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundColor(shelterAccentColor)
                            Spacer()
                        }
                        Text(goodnight.headline)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text(goodnight.careLine)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(shelterSecondaryButtonBgColor)
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .stroke(shelterBorderColor, lineWidth: 0.85)
                    )
                }

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    let customStampTitle: String? = {
                        guard appState.isAiSmartEnhancementActive,
                              let raw = appState.aiGoodnightCare?.stampTitle.trimmingCharacters(in: .whitespacesAndNewlines),
                              !raw.isEmpty else {
                            return nil
                        }
                        return raw
                    }()
                    appState.presentEmotionWeatherCelebration(
                        for: .tired,
                        customTitle: customStampTitle ?? "允许自己安心歇会儿"
                    )
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("盖枚休息章")
                            .font(.system(size: 14.5, weight: .bold))
                    }
                    .foregroundColor(shelterActionForegroundColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(shelterCalmPillColor)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(shelterCardSurfaceColor)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(shelterBorderColor, lineWidth: 0.95)
            )
            .shadow(color: BotanicalTheme.shadowLight, radius: 10, y: 4)

            if appState.isLowEnergyResting && !candidates.isEmpty {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.26)) {
                        appState.exitLowEnergyRest()
                    }
                } label: {
                    Text("还是想回去看那 1 件小事")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(shelterAccentColor.opacity(0.62))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .onAppear {
            if appState.isAiSmartEnhancementActive {
                appState.refreshAiGoodnightCareIfNeeded(now: now)
            }
        }
        .onChange(of: realTodayDoneCount) { _ in
            if appState.isAiSmartEnhancementActive {
                appState.refreshAiGoodnightCareIfNeeded(now: now)
            }
        }
        .onChange(of: appState.isAiSmartEnhancementActive) { active in
            if active {
                appState.refreshAiGoodnightCareIfNeeded(now: now)
            }
        }
        .onChange(of: appState.isLowEnergyResting) { resting in
            if resting && appState.isAiSmartEnhancementActive {
                appState.refreshAiGoodnightCareIfNeeded(now: now)
            }
        }
        .onChange(of: isEvening) { _ in
            if appState.isAiSmartEnhancementActive {
                appState.refreshAiGoodnightCareIfNeeded(now: now)
            }
        }
        .onChange(of: todayKey) { _ in
            if appState.isAiSmartEnhancementActive {
                appState.refreshAiGoodnightCareIfNeeded(now: now)
            }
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
                    .foregroundColor(BotanicalTheme.goldInk)
                Text("今天已完成（\(donePlans.count) 件）")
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
                        .foregroundColor(BotanicalTheme.goldInk)
                    Text(done.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                }
            }
            if donePlans.count > 5 {
                Text("还有另外 \(donePlans.count - 5) 件在下方「已完成」里")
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
                Text("今天全部完成（\(min(cap, deskDonePlans.count))/\(cap)）")
                    .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .monospacedDigit()
                Spacer()
                Button {
                    triggerJoyCelebration(title: "今天 \(deskDonePlans.count) 件小事全部完成")
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("完成庆祝")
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
                    Image(systemName: "seal.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)
                }

                VStack(alignment: .leading, spacing: 1.5) {
                    Text("额外完成 +\(bonusCount)")
                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }

                Spacer(minLength: 4)

                Button("夸夸自己") {
                    triggerJoyCelebration(title: "今天额外完成 +\(bonusCount) 件的开心时刻")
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
                                    .foregroundColor(BotanicalTheme.goldInk)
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

// MARK: - 今天要做的事重新挑选 Sheet（不满意时一键换一批推荐，或按评分/顺序自由重挑）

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
                        onFeedback("已为你换上 \(picked.count) 件新的今天待办")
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
                    Text("或手动挑最多 \(capacity) 件放到今天（已选 \(selectedIds.count)/\(capacity)）：")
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
                                                Text("已排明天")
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
                    onFeedback(selectedIds.isEmpty ? "已清空今天安排" : "已更新今天安排（\(selectedIds.count) 件）")
                    dismiss()
                } label: {
                    Text(selectedIds.isEmpty ? "清空今天安排" : "确认放入今天（\(selectedIds.count)/\(capacity)）")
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
            .navigationTitle("重新挑选今天要做的事")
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
                    targetDeskLabel: "今天",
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
                Text("为今天挑最多 \(capacity) 件放进今天做，其余都会安稳留在愿望池里。")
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
                    Text(selectedIds.isEmpty ? "全放愿望池，先轻装开场" : "加入今天（\(selectedIds.count)/\(capacity)）")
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
            .navigationTitle("挑选今天要做的事")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .sheet(item: $gateTargetPlan) { gatePlan in
                TodayDeskStarterGateSheet(
                    plan: gatePlan,
                    targetDeskLabel: "今天",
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

// MARK: - 森林庇护所小圆雀呼吸光环与点选 Sheet

private struct LowEnergyBirdBreathingHalo: View {
    let performance: CanopyBirdPerformance
    let haloColor: Color
    let mistColor: Color
    let reduceMotion: Bool

    @State private var breatheExpanded: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(mistColor.opacity(0.32))
                .frame(width: 102, height: 102)
                .scaleEffect((reduceMotion || UISnapshotLaunchConfig.isEnabled) ? 1.0 : (breatheExpanded ? 1.08 : 0.94))
                .opacity((reduceMotion || UISnapshotLaunchConfig.isEnabled) ? 0.55 : (breatheExpanded ? 0.72 : 0.40))

            Circle()
                .fill(haloColor.opacity(0.92))
                .frame(width: 82, height: 82)

            LivingCanopyBirdView(
                performance: performance,
                size: 70,
                isStaticExport: false,
                enableTickleEgg: true,
                showGroundShadow: false
            )
        }
        .onAppear {
            guard !reduceMotion && !UISnapshotLaunchConfig.isEnabled else { return }
            withAnimation(.easeInOut(duration: 3.0).repeatForever(autoreverses: true)) {
                breatheExpanded = true
            }
        }
    }
}

private struct LowEnergyPlanPickerSheet: View {
    let candidates: [SmartNextAction]
    let selectedActionId: String?
    let onSelect: (SmartNextAction) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("今天桌面上还有这几件小事，点哪件就只陪你看那一件。")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 9) {
                        ForEach(candidates) { item in
                            let isPicked = (item.id == selectedActionId)
                            Button {
                                SensoryFeedbackService.shared.selection()
                                onSelect(item)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 18, weight: .medium))
                                        .foregroundColor(
                                            isPicked
                                                ? Color(hex: isDark ? 0x7DB89C : 0x3F705B)
                                                : BotanicalTheme.textHint
                                        )

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.title)
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.textPrimary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        if let step = item.tinyStep, !step.isEmpty, step != item.title {
                                            Text(step)
                                                .font(.system(size: 12.5, weight: .medium))
                                                .foregroundColor(BotanicalTheme.textSecondary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                        }
                                    }

                                    Spacer(minLength: 4)
                                }
                                .padding(14)
                                .background(
                                    isPicked
                                        ? Color(hex: isDark ? 0x1F3027 : 0xE0EBE4)
                                        : BotanicalTheme.surface
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(
                                            isPicked
                                                ? Color(hex: isDark ? 0x7DB89B : 0x27503E).opacity(isDark ? 0.36 : 0.28)
                                                : BotanicalTheme.border,
                                            lineWidth: 0.9
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(
                LinearGradient(
                    colors: [
                        Color(hex: isDark ? 0x0D1411 : 0xECF1EE),
                        Color(hex: isDark ? 0x111B16 : 0xE4ECE7)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .navigationTitle("换看另一件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
        }
    }
}
