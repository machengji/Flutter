import SwiftUI
import UIKit

/// 全屏沉浸融合舞台「顺手做｜整理」：
/// - 顶部极简双频道切换：`顺手做`（翻一张）｜ `整理`（理一件），全屏任意位置支持 iOS 原生下拉关闭（仅庆祝/情绪关怀遮罩期间短暂保护）
/// - 「顺手做」频道：顶部轻筛选胶囊 + 原生水平露边卡片轮播（左右自由轻浏览 + 稍后再看可撤回 + 舞台内盖章庆祝闭环）
/// - 「整理」频道：内嵌平级三段「愿望｜习惯｜明天」整理工作台，含「含今日新增」轻切换与明天一键推荐/单槽速换
struct FusedNowSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var channel: FusedNowChannel
    @State private var declutterTab: DeclutterWorkspaceTab
    @State private var planDeclutterMode: PlanDeclutterMode = .due
    @State private var habitDeclutterMode: HabitDeclutterMode = .due
    @State private var includeCreatedToday: Bool = false
    @State private var declutterDismissSignal: Int = 0

    @State private var deckFilter: FusedNowDeckFilter = .recommended
    @State private var deckCards: [SmartNextAction] = []
    @State private var focusedCardId: String? = nil
    @State private var suppressFocusHapticOnce: Bool = false
    @State private var undoStack: [SmartNextAction] = []
    @State private var cachedPlanCount: Int = 0
    @State private var cachedHabitCount: Int = 0
    @State private var showAllQueue: Bool = false
    @State private var pendingPinnedActionOnFilterChange: SmartNextAction? = nil
    @State private var celebratingActionId: String? = nil
    @State private var particleBurstId: Int = 0
    @State private var stageFeedback: String? = nil
    @State private var stageFeedbackShowsUndo: Bool = false
    @State private var stageFeedbackToken: Int = 0
    @State private var hasPendingAiRerank: Bool = false

    @State private var activeDrawer: FusedNowDrawerKind? = nil
    @State private var activeSubSheet: FusedNowSubSheet? = nil
    @State private var emotionCareDragOffset: CGFloat = 0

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

    private var focusedIndex: Int {
        guard let id = focusedCardId,
              let idx = deckCards.firstIndex(where: { $0.id == id }) else {
            return 0
        }
        return idx
    }

    private var currentFocusedCard: SmartNextAction? {
        guard !deckCards.isEmpty else { return nil }
        if let id = focusedCardId,
           let matched = deckCards.first(where: { $0.id == id }) {
            return matched
        }
        return deckCards.first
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

            if let emotion = appState.activeEmotionWeatherCare, appState.activeCelebration == nil {
                ZStack(alignment: .bottom) {
                    Color(hex: 0x08110D)
                        .opacity(max(0.18, 0.46 - Double(emotionCareDragOffset / 360.0) * 0.25))
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            SensoryFeedbackService.shared.lightTap()
                            withAnimation(BotanicalMotion.gentleFade) {
                                emotionCareDragOffset = 0
                                appState.dismissEmotionWeatherCare()
                            }
                        }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel("收起情绪关怀提示")

                    let careCard = EmotionWeatherCareCard(emotion: emotion, isBottomFloating: true)
                    ViewThatFits(in: .vertical) {
                        careCard
                            .fixedSize(horizontal: false, vertical: true)
                        ScrollView(.vertical, showsIndicators: false) {
                            careCard
                        }
                        .frame(maxHeight: UIScreen.main.bounds.height * 0.80)
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 16)
                    .offset(y: max(0, emotionCareDragOffset))
                        .gesture(
                            DragGesture(minimumDistance: 12)
                                .onChanged { value in
                                    if value.translation.height > 0 {
                                        emotionCareDragOffset = value.translation.height
                                    }
                                }
                                .onEnded { value in
                                    if value.translation.height > 72 || value.predictedEndTranslation.height > 140 {
                                        SensoryFeedbackService.shared.lightTap()
                                        withAnimation(.easeOut(duration: 0.20)) {
                                            emotionCareDragOffset = 0
                                            appState.dismissEmotionWeatherCare()
                                        }
                                    } else {
                                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                            emotionCareDragOffset = 0
                                        }
                                    }
                                }
                        )
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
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
                        let completedCardId = celebratingActionId ?? currentFocusedCard?.id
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
            reloadDeckCards(resetFocusToFirst: true)
        }
        .onChange(of: channel) { newChannel in
            if newChannel == .now {
                reloadDeckCards(resetFocusToFirst: false)
            }
        }
        .onChange(of: deckFilter) { _ in
            reloadDeckCards(resetFocusToFirst: true)
        }
        .onChange(of: appState.dailyEnergyLevel) { _ in
            guard channel == .now else { return }
            reloadDeckCards(resetFocusToFirst: true)
        }
        .onChange(of: focusedCardId) { newId in
            guard newId != nil else { return }
            if suppressFocusHapticOnce {
                suppressFocusHapticOnce = false
                return
            }
            SensoryFeedbackService.shared.selection()
            appState.smartMarkUserInteraction()
        }
        .onChange(of: appState.aiNowRerankMap) { _ in
            guard channel == .now else { return }
            guard celebratingActionId == nil else {
                hasPendingAiRerank = true
                return
            }
            applyPendingAiRerankIfNeeded(force: true)
        }
        .onChange(of: appState.showSelfCompassionBreak) { showBreak in
            if showBreak {
                activeDrawer = nil
                activeSubSheet = nil
                showAllQueue = false
                dismiss()
            }
        }
        .onChange(of: appState.shouldPresentMoodReliefSheet) { shouldPresent in
            if shouldPresent {
                activeDrawer = nil
                activeSubSheet = nil
                showAllQueue = false
            }
        }
        .onChange(of: appState.shouldPresentMoodJournalHistory) { shouldPresent in
            if shouldPresent {
                activeDrawer = nil
                activeSubSheet = nil
                showAllQueue = false
            }
        }
        .onChange(of: appState.showFusedNowSheet) { isShown in
            if !isShown {
                activeDrawer = nil
                activeSubSheet = nil
                showAllQueue = false
            }
        }
        .interactiveDismissDisabled(appState.activeCelebration != nil || appState.activeEmotionWeatherCare != nil)
        .sheet(item: $activeDrawer) { drawer in
            drawerContent(drawer)
        }
        .sheet(item: $activeSubSheet, onDismiss: {
            reloadDeckCards(resetFocusToFirst: false)
        }) { sub in
            subSheetContent(sub)
        }
        .sheet(isPresented: $showAllQueue) {
            allQueueDrawerSheet
        }
    }

    // MARK: - 顶部居中双频道栏

    private var topChannelHeader: some View {
        ZStack {
            dualChannelSwitcher

            HStack {
                leadingTopButton
                Spacer()
                trailingTopButton
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 10)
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
                .buttonStyle(CardPressButtonStyle())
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

    // MARK: - 「行动」原生水平露边卡片轮播舞台

    private func applyAiRerankOrdering(
        to cards: [SmartNextAction],
        pinnedId: String?,
        anchorIndex: Int = 0
    ) -> [SmartNextAction] {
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
           let idx = merged.firstIndex(where: { $0.id == pinnedId }) {
            let clampedTarget = min(max(0, anchorIndex), max(0, merged.count - 1))
            if idx != clampedTarget {
                let item = merged.remove(at: idx)
                merged.insert(item, at: clampedTarget)
            }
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

    private func reloadDeckCards(resetFocusToFirst: Bool = false) {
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
        let ordered = applyAiRerankOrdering(to: nextCards, pinnedId: explicitPinnedId, anchorIndex: 0)
        let finalDeck = capDeckForLowEnergyIfNeeded(ordered, pinnedId: explicitPinnedId)

        let targetFocusId: String? = {
            if let explicitPinnedId, finalDeck.contains(where: { $0.id == explicitPinnedId }) {
                return explicitPinnedId
            }
            if !resetFocusToFirst,
               let currentId = focusedCardId,
               finalDeck.contains(where: { $0.id == currentId }) {
                return currentId
            }
            return finalDeck.first?.id
        }()

        suppressFocusHapticOnce = true
        deckCards = finalDeck
        focusedCardId = targetFocusId
    }

    private func applyPendingAiRerankIfNeeded(force: Bool = false) {
        guard force || hasPendingAiRerank else { return }
        guard channel == .now, celebratingActionId == nil else {
            return
        }
        hasPendingAiRerank = false
        let anchorId = currentFocusedCard?.id
        let anchorIdx = focusedIndex
        let reordered = applyAiRerankOrdering(to: deckCards, pinnedId: anchorId, anchorIndex: anchorIdx)
        if reordered.map(\.id) != deckCards.map(\.id) {
            suppressFocusHapticOnce = true
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                deckCards = reordered
                focusedCardId = anchorId ?? reordered.first?.id
            }
        }
    }

    private func handleCardCompletedInStage(cardId: String?) {
        celebratingActionId = nil
        let completedIndex = deckCards.firstIndex(where: { $0.id == cardId }) ?? focusedIndex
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

        let nextFocusId: String? = {
            guard !updatedDeck.isEmpty else { return nil }
            let clampedIdx = min(completedIndex, updatedDeck.count - 1)
            return updatedDeck[clampedIdx].id
        }()

        suppressFocusHapticOnce = true
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            deckCards = updatedDeck
            focusedCardId = nextFocusId
        }
        showStageFeedback("已点亮，顺势看下一件")
        applyPendingAiRerankIfNeeded()
    }

    private var nowStageView: some View {
        let nowAssessment = appState.smartNowAssessment
        let activeCard = currentFocusedCard

        return VStack(spacing: 14) {
            deckFilterStrip
                .padding(.horizontal, 20)
                .padding(.top, 2)

            stageFeedbackBanner
                .padding(.horizontal, 20)

            Spacer(minLength: 6)

            horizontalCardDeckStage(accent: moodAccent(nowAssessment.mood))

            if deckCards.count > 1 && activeCard?.kind != .breathe {
                deckPaginationDots
                    .padding(.top, 2)
            }

            if !deckCards.isEmpty && activeCard?.kind != .breathe {
                deckTriControlBar
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
            }

            Spacer(minLength: 10)

            bottomStageBar(now: nowAssessment, currentAction: activeCard)
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
        }
        .padding(.top, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var stageFeedbackBanner: some View {
        if let stageFeedback {
            HStack(spacing: 8) {
                Text(stageFeedback)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)

                if stageFeedbackShowsUndo && !undoStack.isEmpty {
                    Button {
                        performUndoDefer()
                    } label: {
                        Text("撤回")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(BotanicalTheme.primary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(CardPressButtonStyle())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(BotanicalTheme.primarySoft)
            .clipShape(Capsule())
            .transition(.opacity)
        }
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
                        .monospacedDigit()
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
                .buttonStyle(CardPressButtonStyle())
            }
        }
    }

    @ViewBuilder
    private func horizontalCardDeckStage(accent: Color) -> some View {
        if deckCards.isEmpty {
            safeEmptyPoolCard(accent: accent)
                .padding(.horizontal, 20)
        } else if deckCards.count == 1, let singleCard = deckCards.first {
            nowSingleFocusCard(
                action: singleCard,
                index: 0,
                total: 1,
                accent: accent,
                isFocusedCard: true
            )
            .padding(.horizontal, 20)
        } else {
            let totalCount = deckCards.count
            let sideOpacity: Double = (appState.dailyEnergyLevel == .low) ? 0.55 : 0.78

            if #available(iOS 17.0, *) {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(Array(deckCards.enumerated()), id: \.element.id) { idx, item in
                            let isCurrent = (item.id == currentFocusedCard?.id)
                            nowSingleFocusCard(
                                action: item,
                                index: idx,
                                total: totalCount,
                                accent: accent,
                                isFocusedCard: isCurrent
                            )
                            .containerRelativeFrame(.horizontal) { length, _ in
                                max(240, length - 48)
                            }
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .scaleEffect(reduceMotion ? 1.0 : (phase.isIdentity ? 1.0 : 0.94))
                                    .opacity(phase.isIdentity ? 1.0 : sideOpacity)
                            }
                            .id(item.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $focusedCardId)
                .contentMargins(.horizontal, 24, for: .scrollContent)
                .fixedSize(horizontal: false, vertical: true)
            } else {
                TabView(selection: $focusedCardId) {
                    ForEach(Array(deckCards.enumerated()), id: \.element.id) { idx, item in
                        let isCurrent = (item.id == currentFocusedCard?.id)
                        nowSingleFocusCard(
                            action: item,
                            index: idx,
                            total: totalCount,
                            accent: accent,
                            isFocusedCard: isCurrent
                        )
                        .padding(.horizontal, 20)
                        .tag(Optional(item.id))
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(minHeight: 284, maxHeight: 344)
            }
        }
    }

    @ViewBuilder
    private var deckPaginationDots: some View {
        let count = deckCards.count
        if count > 1 && count <= 8 {
            HStack(spacing: 6) {
                ForEach(0..<count, id: \.self) { idx in
                    let isActive = (idx == focusedIndex)
                    Capsule()
                        .fill(isActive ? BotanicalTheme.primary : BotanicalTheme.borderStrong.opacity(0.45))
                        .frame(width: isActive ? 16 : 6, height: 5)
                        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: focusedIndex)
                }
            }
            .accessibilityHidden(true)
        }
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
            title = "此刻暂无待翻小事"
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
                        Text("回到顺手推荐")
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

    private func nowSingleFocusCard(
        action: SmartNextAction,
        index: Int,
        total: Int,
        accent: Color,
        isFocusedCard: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            nowCardHeader(action: action, index: index, total: total)
            nowCardContent(action: action)
            nowCardPrimaryButton(action: action)
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 240, alignment: .leading)
        .liquidGlassCard(cornerRadius: 28, tint: accent, interactive: false, shadowRadius: 12)
        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: isFocusedCard ? .contain : .ignore)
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
        .disabled(celebratingActionId != nil || appState.activeCelebration != nil)
        .accessibilityIdentifier("smart_now_do_next_button")
    }

    private func advanceToNextCard() {
        guard deckCards.count > 1 else { return }
        let nextIdx = (focusedIndex + 1) % deckCards.count
        let nextId = deckCards[nextIdx].id
        SensoryFeedbackService.shared.lightTap()
        appState.smartMarkUserInteraction()
        suppressFocusHapticOnce = true
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            focusedCardId = nextId
        }
    }

    private func deferCurrentCard() {
        guard deckCards.count > 1,
              let card = currentFocusedCard,
              card.kind != .breathe else { return }
        let currentIdx = focusedIndex
        SensoryFeedbackService.shared.lightTap()
        appState.smartDeferAction(id: card.id)
        appState.smartRecordDeckSkip()
        appState.smartMarkUserInteraction()
        undoStack.append(card)

        var updated = deckCards
        if let idx = updated.firstIndex(where: { $0.id == card.id }) {
            let removed = updated.remove(at: idx)
            updated.append(removed)
        }
        let nextFocusId: String? = {
            if currentIdx < updated.count - 1 {
                return updated[currentIdx].id
            }
            return updated.first?.id
        }()

        suppressFocusHapticOnce = true
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            deckCards = updated
            focusedCardId = nextFocusId
        }
        showStageFeedback("已放稍后，可随时撤回", allowUndo: true, duration: 3.5)
    }

    private func performUndoDefer() {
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
            showStageFeedback("没有可撤回的卡片")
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
            showStageFeedback("已撤回并聚焦")
            return
        }

        let insertIndex = min(focusedIndex, deckCards.count)
        var next = deckCards
        next.removeAll { $0.id == lastCard.id }
        let safeIndex = min(insertIndex, next.count)
        next.insert(lastCard, at: safeIndex)
        let finalDeck = capDeckForLowEnergyIfNeeded(next, pinnedId: lastCard.id)

        suppressFocusHapticOnce = true
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            deckCards = finalDeck
            focusedCardId = lastCard.id
        }
        showStageFeedback("已撤回")
    }

    private var deckTriControlBar: some View {
        let canBrowse = deckCards.count > 1
        let canDefer = deckCards.count > 1 && currentFocusedCard?.kind != .breathe
        let totalInPool = max(deckCards.filter { $0.kind != .breathe }.count, allStageRealCount)

        return HStack(spacing: 10) {
            Button {
                deferCurrentCard()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 12, weight: .semibold))
                    Text("稍后再看")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundColor(canDefer ? BotanicalTheme.warmInk : BotanicalTheme.textHint)
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(BotanicalTheme.surface.opacity(canDefer ? 0.88 : 0.45))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.75), lineWidth: 0.8))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            .disabled(!canDefer)

            Button {
                advanceToNextCard()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12, weight: .semibold))
                    Text("下一张")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundColor(canBrowse ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(BotanicalTheme.surface.opacity(canBrowse ? 0.88 : 0.45))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.75), lineWidth: 0.8))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            .disabled(!canBrowse)

            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.smartMarkUserInteraction()
                showAllQueue = true
            } label: {
                Text(appState.dailyEnergyLevel == .low ? "全部清单" : "全部清单 (\(totalInPool))")
                    .font(.system(size: 12.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 12)
                    .frame(height: 38)
                    .background(BotanicalTheme.primarySoft.opacity(0.82))
                    .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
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
                .buttonStyle(CardPressButtonStyle())
            }
        }
    }

    private func selectCardToTop(_ item: SmartNextAction) {
        SensoryFeedbackService.shared.selection()
        appState.smartMarkUserInteraction()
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
        suppressFocusHapticOnce = true
        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            var next = deckCards
            next.removeAll { $0.id == item.id }
            next.insert(item, at: 0)
            deckCards = capDeckForLowEnergyIfNeeded(next, pinnedId: item.id)
            focusedCardId = item.id
        }
        showAllQueue = false
    }

    // MARK: - 底部清晰工具条（带中文短标签，不盲猜图标）

    private func bottomStageBar(now: SmartNowAssessment, currentAction: SmartNextAction?) -> some View {
        let manualCheckIn = appState.activeManualSmartCheckIn
        let moodTitle = manualCheckIn?.shortTitle ?? (now.mood == .calm ? "心情" : now.mood.shortLabel)

        return HStack(spacing: 10) {
            Button {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                activeDrawer = .mood
            } label: {
                HStack(spacing: 6) {
                    if let manualCheckIn {
                        BotanicalMoodIconView(emotion: manualCheckIn, size: 17, showBackdrop: false)
                    } else {
                        BotanicalMoodIconView(mood: now.mood, size: 17, showBackdrop: false)
                    }
                    Text(moodTitle)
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

            if currentAction == nil || currentAction?.kind == .breathe {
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
        switch kind {
        case .mood:
            FusedNowMoodDrawer(
                onSelectFeeling: { feeling in
                    appState.smartCheckIn(feeling)
                    reloadDeckCards(resetFocusToFirst: false)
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
                },
                onOpenMoodRelief: { feeling in
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        openMoodRelief(for: feeling)
                    }
                },
                onOpenMoodJournalHistory: {
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        openMoodJournalHistory()
                    }
                }
            )
            .environmentObject(appState)

        case .tweak:
            if let currentAction = currentFocusedCard {
                FusedNowTweakDrawer(
                    action: currentAction,
                    onOpenPAM: { target in
                        activeDrawer = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                            activeSubSheet = .pam(target)
                        }
                    },
                    onActionApplied: { msg in
                        reloadDeckCards(resetFocusToFirst: false)
                        showStageFeedback(msg)
                    }
                )
                .environmentObject(appState)
            } else {
                Color.clear
                    .onAppear {
                        activeDrawer = nil
                    }
            }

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
        guard celebratingActionId == nil,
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
                reloadDeckCards(resetFocusToFirst: false)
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

    private func openMoodRelief(for emotion: SmartEmotionCheckIn?) {
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.openMoodReliefSheet(for: emotion)
        }
    }

    private func openMoodJournalHistory() {
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.openMoodJournalHistory()
        }
    }

    private func openRootTool(_ route: FoggToolSheetRoute) {
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.activeFoggToolSheet = route
        }
    }

    private func showStageFeedback(
        _ msg: String,
        allowUndo: Bool = false,
        duration: Double = 2.2
    ) {
        stageFeedbackToken += 1
        let currentToken = stageFeedbackToken
        withAnimation(.easeOut(duration: 0.2)) {
            stageFeedback = msg
            stageFeedbackShowsUndo = allowUndo
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            if stageFeedbackToken == currentToken {
                withAnimation(.easeOut(duration: 0.2)) {
                    stageFeedback = nil
                    stageFeedbackShowsUndo = false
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
            BotanicalMoodIconView(mood: nudge.mood, size: 32, showBackdrop: true)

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
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("\(nudge.title)，点击打开顺手做")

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
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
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
