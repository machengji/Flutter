import SwiftUI

/// 类抖音全屏沉浸融合舞台「行动｜整理」：
/// - 顶部极简双频道切换：`行动`（做一件）｜ `整理`（理一件），仅响应顶栏点击
/// - 「行动」频道：顶部轻筛选胶囊 + 3 层景深立体叠卡（抖音式上下滑切卡/撤回 + 三键控制 + 舞台内盖章庆祝闭环）
/// - 「整理」频道：内嵌平级三段「愿望｜习惯｜明天」整理工作台，含「含今日新增」轻切换与明天一键推荐/单槽速换
struct FusedNowSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var channel: FusedNowChannel
    @State private var declutterTab: DeclutterWorkspaceTab
    @State private var planDeclutterMode: PlanDeclutterMode = .due
    @State private var habitDeclutterMode: HabitDeclutterMode = .due
    @State private var includeCreatedToday: Bool = false
    @State private var declutterDismissSignal: Int = 0

    @State private var deckFilter: FusedNowDeckFilter = .recommended
    @State private var deckCards: [SmartNextAction] = []
    @State private var undoStack: [SmartNextAction] = []
    @State private var cachedPlanCount: Int = 0
    @State private var cachedHabitCount: Int = 0
    @State private var showAllQueue: Bool = false
    @State private var dragOffset: CGSize = .zero
    @State private var isVerticalDragLocked: Bool? = nil
    @State private var isAnimatingCardOut: Bool = false
    @State private var swipeGeneration: Int = 0
    @State private var headerDismissOffsetY: CGFloat = 0
    @State private var pendingPinnedActionOnFilterChange: SmartNextAction? = nil
    @State private var celebratingActionId: String? = nil
    @State private var particleBurstId: Int = 0
    @State private var stageFeedback: String? = nil
    @State private var hasPendingAiRerank: Bool = false

    @State private var activeDrawer: FusedNowDrawerKind? = nil
    @State private var activeSubSheet: FusedNowSubSheet? = nil

    init(
        initialChannel: FusedNowChannel = .now,
        initialDeclutterScope: DeclutterScope = .plans,
        initialDeclutterTab: DeclutterWorkspaceTab? = nil
    ) {
        self._channel = State(initialValue: initialChannel)
        self._declutterTab = State(initialValue: initialDeclutterTab ?? DeclutterWorkspaceTab(scope: initialDeclutterScope))
    }

    private enum FusedNowSubSheet: Identifiable {
        case pam(PAMTroubleshootTarget)
        case growth(HabitItem)
        case settingsSmartNow

        var id: String {
            switch self {
            case .pam: return "pam"
            case .growth(let habit): return "growth_\(habit.id)"
            case .settingsSmartNow: return "settings_smart_now"
            }
        }
    }

    private var readyHabit: HabitItem? {
        appState.habits.first(where: { $0.isReadyForGentleGrowth })
    }

    private var stageSafeTopCard: SmartNextAction? {
        deckCards.first
    }

    private var allStageRealCount: Int {
        cachedPlanCount + cachedHabitCount
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                topChannelHeader
                channelBodyContent
            }
            .liquidSheetCanvasBackground()
            .offset(y: max(0, headerDismissOffsetY))

            if let emotion = appState.activeEmotionWeatherCare, appState.activeCelebration == nil {
                ZStack {
                    Color(hex: 0x09130F).opacity(0.38)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            SensoryFeedbackService.shared.lightTap()
                            withAnimation(BotanicalMotion.gentleFade) {
                                appState.dismissEmotionWeatherCare()
                            }
                        }

                    EmotionWeatherCareCard(emotion: emotion)
                        .padding(.horizontal, 20)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .zIndex(940)
            }

            if let payload = appState.activeCelebration {
                CelebrationPosterView(
                    payload: payload,
                    treeTargetPoint: nil,
                    onDismiss: {
                        celebratingActionId = nil
                        appState.cancelPendingCelebration()
                    },
                    onChargedDismiss: {
                        let completedCardId = celebratingActionId ?? deckCards.first?.id
                        let isReplayTier = (payload.tier == .replay)
                        appState.dismissActiveCelebration()
                        appState.launchWarmStampDewdropFlight(isReplay: isReplayTier)
                        handleCardCompletedInStage(cardId: completedCardId)
                    },
                    onFireworkBurst: {
                        particleBurstId += 1
                    }
                )
                .id("fused-celebration-\(payload.id)-\(payload.contentKind.rawValue)-\(payload.initialStamped)")
                .zIndex(999)
            }

            let isGentleCare = (appState.activeCelebration?.isGentleWeatherCare == true)
            BotanicalPetalDewBurstLayer(
                burstId: particleBurstId,
                isGrand: isGentleCare ? false : true,
                isGentleWeather: isGentleCare
            )
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .zIndex(1300)
        }
        .onAppear {
            if let pendingTab = appState.fusedNowInitialDeclutterTab {
                declutterTab = pendingTab
                appState.fusedNowInitialDeclutterTab = nil
            }
            reloadDeckCards()
        }
        .onChange(of: channel) { newChannel in
            if newChannel == .now {
                swipeGeneration += 1
                isAnimatingCardOut = false
                dragOffset = .zero
                isVerticalDragLocked = nil
                reloadDeckCards()
            }
        }
        .onChange(of: deckFilter) { _ in
            swipeGeneration += 1
            isAnimatingCardOut = false
            dragOffset = .zero
            isVerticalDragLocked = nil
            reloadDeckCards()
        }
        .onChange(of: appState.dailyEnergyLevel) { _ in
            guard channel == .now else { return }
            swipeGeneration += 1
            isAnimatingCardOut = false
            dragOffset = .zero
            isVerticalDragLocked = nil
            reloadDeckCards()
        }
        .onChange(of: appState.aiNowRerankMap) { _ in
            guard channel == .now else { return }
            guard !isAnimatingCardOut,
                  celebratingActionId == nil,
                  abs(dragOffset.height) < 1 else {
                hasPendingAiRerank = true
                return
            }
            applyPendingAiRerankIfNeeded(force: true)
        }
        .onChange(of: appState.showSelfCompassionBreak) { showBreak in
            if showBreak {
                activeDrawer = nil
                dismiss()
            }
        }
        .interactiveDismissDisabled(channel == .now || appState.activeCelebration != nil)
        .sheet(item: $activeDrawer) { drawer in
            drawerContent(drawer)
        }
        .sheet(item: $activeSubSheet, onDismiss: {
            reloadDeckCards()
        }) { sub in
            subSheetContent(sub)
        }
        .sheet(isPresented: $showAllQueue) {
            allQueueDrawerSheet
        }
    }

    // MARK: - 顶部居中双频道栏

    private var topChannelHeader: some View {
        VStack(spacing: 6) {
            Capsule()
                .fill(BotanicalTheme.borderStrong.opacity(0.65))
                .frame(width: 36, height: 4)

            ZStack {
                dualChannelSwitcher

                HStack {
                    leadingTopButton
                    Spacer()
                    trailingTopButton
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 16)
                .onChanged { value in
                    guard appState.activeCelebration == nil, appState.activeEmotionWeatherCare == nil else { return }
                    let dy = value.translation.height
                    let dx = abs(value.translation.width)
                    if dy > 0 && dy > dx {
                        headerDismissOffsetY = dy * 0.72
                    } else if headerDismissOffsetY != 0 {
                        headerDismissOffsetY = 0
                    }
                }
                .onEnded { value in
                    guard appState.activeCelebration == nil, appState.activeEmotionWeatherCare == nil else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            headerDismissOffsetY = 0
                        }
                        return
                    }
                    let dy = value.translation.height
                    let predictedDy = value.predictedEndTranslation.height
                    if dy >= 64 || predictedDy >= 120 {
                        SensoryFeedbackService.shared.lightTap()
                        declutterDismissSignal += 1
                        dismiss()
                    } else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            headerDismissOffsetY = 0
                        }
                    }
                }
        )
    }

    @ViewBuilder
    private var leadingTopButton: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            declutterDismissSignal += 1
            dismiss()
        } label: {
            Text("关闭")
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var dualChannelSwitcher: some View {
        HStack(spacing: 4) {
            ForEach(FusedNowChannel.allCases) { item in
                let isSelected = (channel == item)
                Button {
                    guard channel != item else { return }
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    declutterDismissSignal += 1
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        channel = item
                    }
                } label: {
                    Text(item.rawValue)
                        .font(.system(size: 13.5, weight: isSelected ? .bold : .semibold))
                        .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                        .padding(.horizontal, 18)
                        .frame(height: 30)
                        .background(isSelected ? BotanicalTheme.primary : Color.clear)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(BotanicalTheme.surface.opacity(0.82))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.9), lineWidth: 0.85))
    }

    @ViewBuilder
    private var trailingTopButton: some View {
        Color.clear.frame(width: 44, height: 44)
    }

    // MARK: - 双频道主体

    @ViewBuilder
    private var channelBodyContent: some View {
        if channel == .now {
            nowStageView
        } else {
            DeclutterWorkspaceView(
                activeTab: $declutterTab,
                mode: $planDeclutterMode,
                habitMode: $habitDeclutterMode,
                includeCreatedToday: $includeCreatedToday,
                dismissInputsSignal: declutterDismissSignal,
                showCompactFilterStrip: true,
                onDismissStage: { dismiss() }
            )
        }
    }

    // MARK: - 「行动」3 层立体叠卡舞台

    private func applyAiRerankOrdering(to cards: [SmartNextAction], pinnedId: String?) -> [SmartNextAction] {
        guard appState.isAiSmartEnhancementActive, !appState.aiNowRerankMap.isEmpty else {
            return cards
        }
        let deferredSet = Set(appState.smartDeferredActionIdsToday())
        var aiPrioritized: [SmartNextAction] = []
        var localRest: [SmartNextAction] = []
        for card in cards {
            if card.kind != .breathe,
               !deferredSet.contains(card.id),
               appState.aiNowRerankMap[card.id] != nil {
                aiPrioritized.append(card)
            } else {
                localRest.append(card)
            }
        }
        var merged = aiPrioritized + localRest
        if let pinnedId,
           let idx = merged.firstIndex(where: { $0.id == pinnedId }),
           idx != 0 {
            let item = merged.remove(at: idx)
            merged.insert(item, at: 0)
        }
        return merged
    }

    private func capDeckForLowEnergyIfNeeded(_ cards: [SmartNextAction], pinnedId: String?) -> [SmartNextAction] {
        guard appState.dailyEnergyLevel == .low else { return cards }
        let maxCount = 3
        guard cards.count > maxCount else { return cards }
        var capped = Array(cards.prefix(maxCount))
        if let pinnedId,
           !capped.contains(where: { $0.id == pinnedId }),
           let pinned = cards.first(where: { $0.id == pinnedId }) {
            capped.removeLast()
            capped.insert(pinned, at: 0)
        }
        return capped
    }

    private func reloadDeckCards() {
        let isLowEnergy = (appState.dailyEnergyLevel == .low)
        let fullQueue = appState.smartNextActionQueue()
        appState.refreshAiNowRerankIfNeeded(candidates: fullQueue)

        let realItems = fullQueue.filter { $0.kind != .breathe }
        let realById = Dictionary(uniqueKeysWithValues: realItems.map { ($0.id, $0) })
        cachedPlanCount = realItems.filter { $0.kind == .plan }.count
        cachedHabitCount = realItems.filter { $0.kind == .habit }.count

        // 同步刷新并清洗 undoStack，剔除已完成/已放回温室/已今日留白的过期快照
        undoStack = undoStack.compactMap { realById[$0.id] }

        var nextCards: [SmartNextAction]
        switch deckFilter {
        case .recommended:
            nextCards = isLowEnergy ? appState.smartCuratedNowRound().items : fullQueue
        case .plans:
            nextCards = realItems.filter { $0.kind == .plan }
        case .habits:
            nextCards = realItems.filter { $0.kind == .habit }
        }

        var explicitPinnedId: String? = nil

        if let initialPinnedId = appState.fusedNowInitialPinnedActionId {
            appState.fusedNowInitialPinnedActionId = nil
            if let resolvedInitial = realById[initialPinnedId] {
                let matchesCurrentFilter: Bool = {
                    switch deckFilter {
                    case .recommended: return true
                    case .plans: return resolvedInitial.kind == .plan
                    case .habits: return resolvedInitial.kind == .habit
                    }
                }()
                if matchesCurrentFilter {
                    nextCards.removeAll { $0.id == resolvedInitial.id }
                    nextCards.insert(resolvedInitial, at: 0)
                    explicitPinnedId = resolvedInitial.id
                }
            }
        }

        if let pendingPin = pendingPinnedActionOnFilterChange {
            pendingPinnedActionOnFilterChange = nil
            let resolvedPin = realById[pendingPin.id] ?? pendingPin
            let matchesCurrentFilter: Bool = {
                switch deckFilter {
                case .recommended: return true
                case .plans: return resolvedPin.kind == .plan
                case .habits: return resolvedPin.kind == .habit
                }
            }()
            if matchesCurrentFilter && realById[resolvedPin.id] != nil {
                nextCards.removeAll { $0.id == resolvedPin.id }
                nextCards.insert(resolvedPin, at: 0)
                explicitPinnedId = resolvedPin.id
            }
        }

        hasPendingAiRerank = false
        let ordered = applyAiRerankOrdering(to: nextCards, pinnedId: explicitPinnedId)
        deckCards = capDeckForLowEnergyIfNeeded(ordered, pinnedId: explicitPinnedId)
    }

    private func applyPendingAiRerankIfNeeded(force: Bool = false) {
        guard force || hasPendingAiRerank else { return }
        guard channel == .now,
              !isAnimatingCardOut,
              celebratingActionId == nil,
              abs(dragOffset.height) < 1 else {
            return
        }
        hasPendingAiRerank = false
        let currentTopId = deckCards.first?.id
        let reordered = applyAiRerankOrdering(to: deckCards, pinnedId: currentTopId)
        if reordered.map(\.id) != deckCards.map(\.id) {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                deckCards = reordered
            }
        }
    }

    private func handleCardCompletedInStage(cardId: String?) {
        celebratingActionId = nil
        let fullQueue = appState.smartNextActionQueue()
        let realItems = fullQueue.filter { $0.kind != .breathe }
        let realById = Dictionary(uniqueKeysWithValues: realItems.map { ($0.id, $0) })
        cachedPlanCount = realItems.filter { $0.kind == .plan }.count
        cachedHabitCount = realItems.filter { $0.kind == .habit }.count
        undoStack = undoStack.compactMap { realById[$0.id] }

        let filteredLatest: [SmartNextAction]
        switch deckFilter {
        case .recommended:
            filteredLatest = appState.dailyEnergyLevel == .low ? appState.smartCuratedNowRound().items : fullQueue
        case .plans:
            filteredLatest = realItems.filter { $0.kind == .plan }
        case .habits:
            filteredLatest = realItems.filter { $0.kind == .habit }
        }

        let existingIds = Set(deckCards.map(\.id))
        let newlyPromoted = filteredLatest.filter { !existingIds.contains($0.id) && $0.id != cardId }
        var updatedDeck = deckCards.compactMap { oldCard -> SmartNextAction? in
            if oldCard.id == cardId { return nil }
            return realById[oldCard.id]
        }
        if !newlyPromoted.isEmpty {
            updatedDeck.append(contentsOf: newlyPromoted)
        }
        if updatedDeck.isEmpty {
            updatedDeck = filteredLatest
        }
        updatedDeck = capDeckForLowEnergyIfNeeded(updatedDeck, pinnedId: nil)

        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            deckCards = updatedDeck
        }
        showStageFeedback("已点亮，顺势看下一件")
    }

    private var nowStageView: some View {
        let nowAssessment = appState.smartNowAssessment
        let isDraggingOrAnimating = abs(dragOffset.height) > 4 || isAnimatingCardOut
        let activeFallbackAction = stageSafeTopCard ?? SmartNextAction(
            id: "stage_empty_fallback",
            kind: .breathe,
            targetId: nil,
            title: "先歇一会儿",
            tinyStep: nil,
            contextLine: "",
            buttonTitle: "缓一缓"
        )

        return VStack(spacing: 14) {
            deckFilterStrip
                .padding(.top, 2)
                .allowsHitTesting(!isDraggingOrAnimating)

            if let stageFeedback {
                Text(stageFeedback)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                    .transition(.opacity)
            }

            Spacer(minLength: 6)

            stackedCardDeckStage(accent: moodAccent(nowAssessment.mood))

            if !deckCards.isEmpty && stageSafeTopCard?.kind != .breathe {
                deckTriControlBar
                    .padding(.top, 14)
                    .allowsHitTesting(!isDraggingOrAnimating)
            }

            Spacer(minLength: 10)

            bottomStageBar(now: nowAssessment, currentAction: activeFallbackAction)
                .padding(.bottom, 14)
                .allowsHitTesting(!isDraggingOrAnimating)
        }
        .padding(.horizontal, 20)
        .padding(.top, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var deckFilterStrip: some View {
        HStack(spacing: 8) {
            ForEach(FusedNowDeckFilter.allCases) { filter in
                let isSelected = (deckFilter == filter)
                let label: String = {
                    if appState.dailyEnergyLevel == .low {
                        return filter.rawValue
                    }
                    switch filter {
                    case .recommended: return filter.rawValue
                    case .plans: return "\(filter.rawValue) (\(cachedPlanCount))"
                    case .habits: return "\(filter.rawValue) (\(cachedHabitCount))"
                    }
                }()
                Button {
                    guard deckFilter != filter else { return }
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        deckFilter = filter
                    }
                } label: {
                    Text(label)
                        .font(.system(size: 12, weight: isSelected ? .bold : .semibold))
                        .foregroundColor(isSelected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(
                            isSelected
                                ? BotanicalTheme.primarySoft
                                : BotanicalTheme.surface.opacity(0.75)
                        )
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().stroke(
                                isSelected ? BotanicalTheme.primary.opacity(0.45) : BotanicalTheme.border.opacity(0.75),
                                lineWidth: 0.85
                            )
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func stackedCardDeckStage(accent: Color) -> some View {
        if deckCards.isEmpty {
            safeEmptyPoolCard(accent: accent)
        } else {
            let isLowEnergy = (appState.dailyEnergyLevel == .low)
            let visibleCards = isLowEnergy ? Array(deckCards.prefix(1)) : Array(deckCards.prefix(3))
            let totalCount = deckCards.count
            let swipeProgress = min(1.0, abs(dragOffset.height) / 110.0)

            ZStack(alignment: .bottom) {
                ForEach(Array(visibleCards.enumerated()).reversed(), id: \.element.id) { depth, item in
                    if depth == 0 {
                        nowSingleFocusCard(
                            action: item,
                            index: 0,
                            total: totalCount,
                            accent: accent,
                            isTopCard: true
                        )
                        .overlay(alignment: .topTrailing) {
                            if dragOffset.height < -24 && totalCount > 1 && item.kind != .breathe {
                                deferSwipeHintBadge
                                    .padding(16)
                                    .opacity(min(1.0, Double((-dragOffset.height - 24) / 56.0)))
                            }
                        }
                        .scaleEffect(1.0 - min(0.04, swipeProgress * 0.04))
                        .offset(x: dragOffset.width * 0.10, y: dragOffset.height)
                        .zIndex(30)
                        .gesture(nowVerticalSwipeGesture(topCard: item, totalCount: totalCount))
                    } else if depth == 1 {
                        let scale = 0.94 + 0.06 * swipeProgress
                        let yOffset = 16.0 - 16.0 * swipeProgress
                        let opacity = 0.92 + 0.08 * swipeProgress
                        deckBackgroundShellCard(action: item, accent: accent)
                            .scaleEffect(scale, anchor: .bottom)
                            .offset(y: yOffset)
                            .opacity(opacity)
                            .allowsHitTesting(false)
                            .zIndex(20)
                    } else {
                        let scale = 0.88 + 0.06 * swipeProgress
                        let yOffset = 30.0 - 14.0 * swipeProgress
                        let opacity = 0.78 + 0.14 * swipeProgress
                        deckBackgroundShellCard(action: item, accent: accent)
                            .scaleEffect(scale, anchor: .bottom)
                            .offset(y: yOffset)
                            .opacity(opacity)
                            .allowsHitTesting(false)
                            .zIndex(10)
                    }
                }
            }
            .padding(.bottom, visibleCards.count > 1 ? 30 : 0)
        }
    }

    private var deferSwipeHintBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 11, weight: .bold))
            Text("稍后再看")
                .font(.system(size: 11.5, weight: .bold))
        }
        .foregroundColor(BotanicalTheme.warmInk)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(BotanicalTheme.warmBg.opacity(0.95))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.85))
    }

    private func safeEmptyPoolCard(accent: Color) -> some View {
        let title: String
        let subtitle: String
        switch deckFilter {
        case .plans:
            title = "今日愿望都照顾完了"
            subtitle = "小木盘上暂无未完成愿望，去看看习惯或歇一会儿吧。"
        case .habits:
            title = "待做习惯已清空"
            subtitle = "今天到期的活跃习惯已经打卡或安排留白。"
        case .recommended:
            title = "行动暂无待办小事"
            subtitle = "先缓口气，或者去愿望池挑一件摆上今天。"
        }

        return VStack(alignment: .leading, spacing: 16) {
            Text(deckFilter.rawValue)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())

            Text(title)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)

            Text(subtitle)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)

            HStack(spacing: 10) {
                if deckFilter != .recommended {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            deckFilter = .recommended
                        }
                    } label: {
                        Text("回到行动推荐")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(BotanicalTheme.primaryGradient)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                } else {
                    Button {
                        openSelfCompassion()
                    } label: {
                        Text("歇一会")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(BotanicalTheme.primaryGradient)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 28, tint: accent, interactive: false, shadowRadius: 10)
    }

    private func deckBackgroundShellCard(action: SmartNextAction, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(action.kind.actionLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())

                if let badge = action.reasonBadge, !badge.isEmpty {
                    Text(badge)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                }
                Spacer()
            }

            Text(action.title)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary.opacity(0.72))
                .lineLimit(2)

            Spacer(minLength: 48)
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 196, maxHeight: 214, alignment: .leading)
        .liquidGlassCard(cornerRadius: 28, tint: accent, interactive: false, shadowRadius: 8)
    }

    private func nowSingleFocusCard(
        action: SmartNextAction,
        index: Int,
        total: Int,
        accent: Color,
        isTopCard: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            nowCardHeader(action: action, index: index, total: total)
            nowCardContent(action: action)
            nowCardPrimaryButton(action: action)
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 232, alignment: .leading)
        .liquidGlassCard(cornerRadius: 28, tint: accent, interactive: false, shadowRadius: 12)
        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: isTopCard ? .contain : .ignore)
    }

    private func aiRerankItem(for action: SmartNextAction) -> AiNowRerankItem? {
        guard appState.isAiSmartEnhancementActive else { return nil }
        return appState.aiNowRerankMap[action.id]
    }

    private func nowCardHeader(action: SmartNextAction, index: Int, total: Int) -> some View {
        let aiItem = aiRerankItem(for: action)
        return HStack(spacing: 6) {
            Text(action.kind.actionLabel)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())

            if aiItem != nil {
                HStack(spacing: 3.5) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 9.5, weight: .bold))
                    Text("AI 建议")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 8.5)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primary.opacity(0.14))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.primary.opacity(0.28), lineWidth: 0.6))
                .lineLimit(1)
            } else if let badge = action.reasonBadge, !badge.isEmpty {
                Text(badge)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.warmBorder.opacity(0.7), lineWidth: 0.6))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if total > 1 && appState.dailyEnergyLevel != .low {
                Text("\(index + 1) / \(total)")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textHint)
            }
        }
    }

    private func nowCardContent(action: SmartNextAction) -> some View {
        let aiItem = aiRerankItem(for: action)
        return VStack(alignment: .leading, spacing: 10) {
            Text(action.title)
                .font(.system(size: 25, weight: .heavy, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if let step = action.tinyStep, !step.isEmpty, step != action.title {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.turn.down.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)
                    Text(step)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let aiReason = aiItem?.reason.trimmingCharacters(in: .whitespacesAndNewlines), !aiReason.isEmpty {
                HStack(spacing: 5) {
                    Image(systemName: "lightbulb")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)
                    Text(aiReason)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !action.contextLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(action.contextLine)
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 6)
    }

    private func nowCardPrimaryButton(action: SmartNextAction) -> some View {
        Button {
            performAction(action)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: action.kind == .breathe ? "heart.circle.fill" : "checkmark")
                    .font(.system(size: 14, weight: .bold))
                Text(action.kind == .breathe ? "缓一缓" : "做好了")
                    .font(.system(size: 15.5, weight: .bold))
            }
            .foregroundColor(BotanicalTheme.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(BotanicalTheme.primaryGradient)
            .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        .disabled(isAnimatingCardOut || appState.activeCelebration != nil)
        .accessibilityIdentifier("smart_now_do_next_button")
    }

    private func nowVerticalSwipeGesture(topCard: SmartNextAction, totalCount: Int) -> some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard (totalCount > 1 || !undoStack.isEmpty), topCard.kind != .breathe, !isAnimatingCardOut else { return }
                if isVerticalDragLocked == nil {
                    let absW = abs(value.translation.width)
                    let absH = abs(value.translation.height)
                    guard absW > 6 || absH > 6 else { return }
                    isVerticalDragLocked = (absH > absW * 1.15)
                }
                guard isVerticalDragLocked == true else { return }
                let rawH = value.translation.height
                let dampedH: CGFloat = {
                    if rawH > 0 && undoStack.isEmpty {
                        return rawH * 0.42
                    }
                    if rawH < 0 && totalCount <= 1 {
                        return rawH * 0.35
                    }
                    return rawH
                }()
                dragOffset = CGSize(
                    width: value.translation.width,
                    height: dampedH
                )
            }
            .onEnded { value in
                let wasVertical = (isVerticalDragLocked == true)
                isVerticalDragLocked = nil
                guard wasVertical, topCard.kind != .breathe, !isAnimatingCardOut else {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        dragOffset = .zero
                    }
                    applyPendingAiRerankIfNeeded()
                    return
                }
                let dy = value.translation.height
                let predictedDy = value.predictedEndTranslation.height
                if (dy <= -72 || predictedDy <= -140), totalCount > 1 {
                    performSwipeOut(card: topCard)
                } else if dy >= 72 || predictedDy >= 140 {
                    if !undoStack.isEmpty {
                        performUndoDefer()
                    } else if totalCount > 1 {
                        SensoryFeedbackService.shared.lightTap()
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                            dragOffset = .zero
                        }
                        showStageFeedback("已是第一张")
                        applyPendingAiRerankIfNeeded()
                    } else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            dragOffset = .zero
                        }
                        applyPendingAiRerankIfNeeded()
                    }
                } else {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        dragOffset = .zero
                    }
                    applyPendingAiRerankIfNeeded()
                }
            }
    }

    private func performSwipeOut(card: SmartNextAction) {
        guard !isAnimatingCardOut, deckCards.count > 1, card.kind != .breathe else { return }
        isAnimatingCardOut = true
        let expectedGen = swipeGeneration
        SensoryFeedbackService.shared.lightTap()
        let exitY: CGFloat = -520
        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
            dragOffset = CGSize(width: 0, height: exitY)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            guard swipeGeneration == expectedGen else { return }
            appState.smartDeferAction(id: card.id)
            appState.smartRecordDeckSkip()
            appState.smartMarkUserInteraction()
            undoStack.append(card)
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) {
                dragOffset = .zero
                if let idx = deckCards.firstIndex(where: { $0.id == card.id }) {
                    let removed = deckCards.remove(at: idx)
                    deckCards.append(removed)
                }
            }
            isAnimatingCardOut = false
            applyPendingAiRerankIfNeeded()
        }
    }

    private func performUndoDefer() {
        guard !isAnimatingCardOut else { return }
        let liveItems = appState.smartNextActionQueue().filter { $0.kind != .breathe }
        let liveById = Dictionary(uniqueKeysWithValues: liveItems.map { ($0.id, $0) })

        var resolvedCard: SmartNextAction? = nil
        while let popped = undoStack.popLast() {
            if let fresh = liveById[popped.id] {
                resolvedCard = fresh
                break
            }
        }
        guard let lastCard = resolvedCard else {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                dragOffset = .zero
            }
            applyPendingAiRerankIfNeeded()
            return
        }

        SensoryFeedbackService.shared.selection()
        appState.smartMarkUserInteraction()
        appState.smartUndoDeferAction(id: lastCard.id)

        let needsFilterSwitch = (deckFilter == .plans && lastCard.kind != .plan)
            || (deckFilter == .habits && lastCard.kind != .habit)
        if needsFilterSwitch {
            pendingPinnedActionOnFilterChange = lastCard
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                deckFilter = .recommended
            }
            return
        }

        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            var next = deckCards
            next.removeAll { $0.id == lastCard.id }
            next.insert(lastCard, at: 0)
            deckCards = capDeckForLowEnergyIfNeeded(next, pinnedId: lastCard.id)
            dragOffset = .zero
        }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            dragOffset = .zero
        }
    }

    private var deckTriControlBar: some View {
        let canUndo = !undoStack.isEmpty && !isAnimatingCardOut
        let canSkip = deckCards.count > 1 && !isAnimatingCardOut
        let totalInPool = max(deckCards.filter { $0.kind != .breathe }.count, allStageRealCount)

        return HStack(spacing: 10) {
            Button {
                performUndoDefer()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("撤回")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundColor(canUndo ? BotanicalTheme.primaryDark : BotanicalTheme.textHint)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(BotanicalTheme.surface.opacity(canUndo ? 0.86 : 0.45))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.75), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .disabled(!canUndo)

            Button {
                if let topCard = deckCards.first {
                    performSwipeOut(card: topCard)
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("换一张")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundColor(canSkip ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(BotanicalTheme.surface.opacity(canSkip ? 0.86 : 0.45))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.75), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .disabled(!canSkip)

            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.smartMarkUserInteraction()
                showAllQueue = true
            } label: {
                Text(appState.dailyEnergyLevel == .low ? "全部清单" : "全部清单 (\(totalInPool))")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(BotanicalTheme.primarySoft.opacity(0.78))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 全部清单半屏直选抽屉

    private var allQueueDrawerSheet: some View {
        let allItems = appState.smartNextActionQueue().filter { $0.kind != .breathe }
        let planItems = allItems.filter { $0.kind == .plan }
        let habitItems = allItems.filter { $0.kind == .habit }
        let deferredSet = Set(appState.smartDeferredActionIdsToday())

        return NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    if allItems.isEmpty {
                        Text("今天现在暂无未完成的愿望或待做习惯，先歇一会儿就好。")
                            .font(.system(size: 13.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .padding(.top, 12)
                    } else {
                        if !planItems.isEmpty {
                            allQueueSection(
                                title: appState.dailyEnergyLevel == .low ? "今日愿望" : "今日愿望 (\(planItems.count))",
                                items: planItems,
                                deferredSet: deferredSet
                            )
                        }
                        if !habitItems.isEmpty {
                            allQueueSection(
                                title: appState.dailyEnergyLevel == .low ? "待做习惯" : "待做习惯 (\(habitItems.count))",
                                items: habitItems,
                                deferredSet: deferredSet
                            )
                        }
                    }
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle(appState.dailyEnergyLevel == .low ? "全部清单" : "全部清单 (\(allItems.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { showAllQueue = false }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func allQueueSection(
        title: String,
        items: [SmartNextAction],
        deferredSet: Set<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textSecondary)

            ForEach(items) { item in
                let isDeferred = deferredSet.contains(item.id)
                Button {
                    selectCardToTop(item)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(item.title)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)

                                if let badge = item.reasonBadge, !badge.isEmpty {
                                    Text(badge)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(BotanicalTheme.warmInk)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(BotanicalTheme.warmBg)
                                        .clipShape(Capsule())
                                }

                                if isDeferred {
                                    Text("稍后")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(BotanicalTheme.textHint)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(BotanicalTheme.surfaceMuted)
                                        .clipShape(Capsule())
                                }
                            }

                            if let step = item.tinyStep, !step.isEmpty, step != item.title {
                                Text(step)
                                    .font(.system(size: 12.5))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .lineLimit(1)
                            } else if !item.contextLine.isEmpty {
                                Text(item.contextLine)
                                    .font(.system(size: 12))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .lineLimit(1)
                            }
                        }

                        Spacer(minLength: 4)

                        Text("置顶")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .padding(13)
                    .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 5)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func selectCardToTop(_ item: SmartNextAction) {
        SensoryFeedbackService.shared.selection()
        appState.smartMarkUserInteraction()
        swipeGeneration += 1
        isAnimatingCardOut = false
        if appState.smartDeferredActionIdsToday().contains(item.id) {
            appState.smartUndoDeferAction(id: item.id)
        }
        undoStack.removeAll { $0.id == item.id }
        let needsFilterSwitch = (deckFilter == .plans && item.kind != .plan)
            || (deckFilter == .habits && item.kind != .habit)
        if needsFilterSwitch {
            pendingPinnedActionOnFilterChange = item
            deckFilter = .recommended
            showAllQueue = false
            return
        }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            var next = deckCards
            next.removeAll { $0.id == item.id }
            next.insert(item, at: 0)
            deckCards = capDeckForLowEnergyIfNeeded(next, pinnedId: item.id)
            dragOffset = .zero
        }
        showAllQueue = false
    }

    // MARK: - 底部清晰工具条（带中文短标签，不盲猜图标）

    private func bottomStageBar(now: SmartNowAssessment, currentAction: SmartNextAction) -> some View {
        HStack(spacing: 10) {
            stageBottomPill(
                systemName: now.mood.symbolName,
                title: now.mood == .calm ? "心情" : now.mood.shortLabel,
                tint: moodAccent(now.mood)
            ) {
                activeDrawer = .mood
            }

            if currentAction.kind == .breathe {
                stageBottomPill(
                    systemName: "cup.and.saucer",
                    title: "歇 1 分钟",
                    tint: BotanicalTheme.primaryDark
                ) {
                    openSelfCompassion()
                }
            } else {
                stageBottomPill(
                    systemName: "slider.horizontal.3",
                    title: "调小",
                    tint: BotanicalTheme.primaryDark
                ) {
                    activeDrawer = .tweak
                }
            }

            stageBottomPill(
                systemName: "square.grid.2x2",
                title: "工具",
                tint: BotanicalTheme.textPrimary
            ) {
                activeDrawer = .toolbox
            }
        }
    }

    private func stageBottomPill(
        systemName: String,
        title: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            appState.smartMarkUserInteraction()
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: systemName)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(tint)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(BotanicalTheme.surface.opacity(0.84))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.9), lineWidth: 0.8))
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
    }

    // MARK: - 半屏抽屉与子弹窗路由

    @ViewBuilder
    private func drawerContent(_ kind: FusedNowDrawerKind) -> some View {
        let currentAction = stageSafeTopCard ?? SmartNextAction(
            id: "drawer_fallback",
            kind: .breathe,
            targetId: nil,
            title: "歇一会",
            tinyStep: nil,
            contextLine: "",
            buttonTitle: "缓一缓"
        )

        switch kind {
        case .mood:
            FusedNowMoodDrawer(
                onSelectFeeling: { feeling in
                    appState.smartCheckIn(feeling)
                    reloadDeckCards()
                },
                onOpenRulesAndRecords: {
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        activeSubSheet = .settingsSmartNow
                    }
                },
                onOpenSelfCompassion: {
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        openSelfCompassion()
                    }
                },
                onOpenBirdVenting: {
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        openBirdVenting()
                    }
                }
            )
            .environmentObject(appState)

        case .tweak:
            FusedNowTweakDrawer(
                action: currentAction,
                onOpenPAM: { target in
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        activeSubSheet = .pam(target)
                    }
                },
                onActionApplied: { msg in
                    reloadDeckCards()
                    showStageFeedback(msg)
                }
            )
            .environmentObject(appState)

        case .toolbox:
            FusedNowToolboxDrawer(
                readyHabit: readyHabit,
                onOpenRootTool: { route in
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        openRootTool(route)
                    }
                },
                onOpenGrowth: { habit in
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        activeSubSheet = .growth(habit)
                    }
                },
                onOpenTomorrowDesk: {
                    activeDrawer = nil
                    appState.smartMarkUserInteraction()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        channel = .declutter
                        declutterTab = .tomorrow
                    }
                }
            )
        }
    }

    @ViewBuilder
    private func subSheetContent(_ sub: FusedNowSubSheet) -> some View {
        switch sub {
        case .pam(let target):
            PAMTroubleshootSheet(target: target)
                .environmentObject(appState)
        case .growth(let habit):
            HabitGentleGrowthSheet(habit: habit)
                .environmentObject(appState)
        case .settingsSmartNow:
            SettingsSheet(initialSection: .smartNow)
                .environmentObject(appState)
        }
    }

    // MARK: - 动作响应

    private func moodAccent(_ mood: SmartNowMood) -> Color {
        switch mood {
        case .calm: return BotanicalTheme.primary
        case .tense, .overloaded: return BotanicalTheme.warmInk
        case .sad: return Color(hex: 0x5C849B)
        case .tired: return BotanicalTheme.info
        }
    }

    private func performAction(_ action: SmartNextAction) {
        guard !isAnimatingCardOut,
              isVerticalDragLocked != true,
              abs(dragOffset.height) < 4,
              appState.activeCelebration == nil else { return }
        appState.activeSmartNudge = nil
        if action.kind == .breathe {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                Task { @MainActor in
                    await appState.smartPerformNextAction(action)
                }
            }
            return
        }
        celebratingActionId = action.id
        Task { @MainActor in
            await appState.smartPerformNextAction(action)
            if appState.activeCelebration == nil {
                celebratingActionId = nil
                reloadDeckCards()
            }
        }
    }

    private func openSelfCompassion() {
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.presentSelfCompassionBreak(step: 0)
        }
    }

    private func openBirdVenting() {
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.pendingBirdVentingDraft = nil
            appState.shouldPresentBirdVenting = true
        }
    }

    private func openRootTool(_ route: FoggToolSheetRoute) {
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.activeFoggToolSheet = route
        }
    }

    private func showStageFeedback(_ msg: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            stageFeedback = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if stageFeedback == msg {
                withAnimation(.easeOut(duration: 0.2)) {
                    stageFeedback = nil
                }
            }
        }
    }
}

/// 主界面顶部轻量温柔提醒横幅（只在状态明显紧绷/低电量时短暂出现，一次可点按钮直接照做）
struct SmartNowNudgeBanner: View {
    let nudge: SmartNowNudge
    let onOpenNow: () -> Void
    let onAction: () -> Void
    let onDismiss: () -> Void

    private var accent: Color {
        switch nudge.mood {
        case .tired: return BotanicalTheme.info
        case .sad: return Color(hex: 0x5C849B)
        case .tense, .overloaded: return BotanicalTheme.warmInk
        case .calm: return BotanicalTheme.primary
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: nudge.mood.symbolName)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(accent)
                .frame(width: 32, height: 32)
                .background(accent.opacity(0.12))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(nudge.title)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(1)
                Text(nudge.message)
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(2)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                SensoryFeedbackService.shared.lightTap()
                onOpenNow()
            }

            Spacer(minLength: 2)

            Button {
                SensoryFeedbackService.shared.lightTap()
                onAction()
            } label: {
                Text(nudge.actionTitle)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))

            Button {
                SensoryFeedbackService.shared.lightTap()
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("收起提醒")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .liquidGlassCard(cornerRadius: 18, tint: accent, interactive: false, shadowRadius: 8)
        .accessibilityIdentifier("smart_now_nudge_banner")
    }
}
