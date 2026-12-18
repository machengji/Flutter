import SwiftUI

/// 原生 SwiftUI 主界面（1B+ 莫兰迪三时段无界画卷 + 分层庆祝 L1/L2/L3 + 6 维温柔陪伴 + 露珠飞行 + 液态玻璃双段 Dock）
struct MainTabView: View {
    enum ActiveTab: String, CaseIterable, Identifiable {
        case plans = "愿望"
        case habits = "习惯"
        case anchors = "锚点"
        case insights = "洞察"

        var id: String { rawValue }

        var iconName: String {
            switch self {
            case .plans: return "checkmark.square"
            case .habits: return "circle.dashed"
            case .anchors: return "calendar"
            case .insights: return "chart.bar"
            }
        }

        var activeIconName: String {
            switch self {
            case .plans: return "checkmark.square.fill"
            case .habits: return "circle.dashed.inset.filled"
            case .anchors: return "calendar.badge.clock"
            case .insights: return "chart.bar.fill"
            }
        }

        var captureKind: QuickCaptureSheet.CaptureKind {
            switch self {
            case .habits: return .habit
            case .anchors: return .anchor
            case .plans, .insights: return .plan
            }
        }

        var backdropScene: EditorialSceneBackdropView.SceneKind {
            switch self {
            case .plans: return .plans
            case .habits: return .habits
            case .anchors: return .anchors
            case .insights: return .insights
            }
        }
    }

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var showWelcomeLetter: Bool
    var isHomeStageRevealed: Bool = true

    @State private var currentTab: ActiveTab
    @State private var tabDirection: Int = 1
    @State private var showSideDrawer: Bool
    @State private var activeMenuDestination: SideMenuDestination? = nil
    @State private var showShineJar: Bool
    @State private var openGrowthGalleryOnShow: Bool = false
    @State private var showQuickCaptureSheet: Bool = false
    @State private var showBirdVentingSheet: Bool = false
    @State private var showMoodReliefSheet: Bool = false
    @State private var moodReliefInitialEmotion: SmartEmotionCheckIn = .sad
    @State private var showMoodJournalHistorySheet: Bool = false
    @State private var pendingRootModalRoute: PendingRootModalRoute? = nil
    @State private var dismissingRootModalTokens: Set<String> = []

    private enum PendingRootModalRoute: Equatable {
        case birdVenting
        case moodRelief(SmartEmotionCheckIn)
        case moodJournalHistory
        case settings(SettingsSheet.SectionAnchor)
    }

    @Namespace private var morphNamespace
    @State private var chromeAppeared: Bool
    @State private var contentAppeared: Bool
    @State private var didEnterBackground: Bool = false

    init(
        showWelcomeLetter: Binding<Bool> = .constant(false),
        isHomeStageRevealed: Bool = true
    ) {
        self._showWelcomeLetter = showWelcomeLetter
        self.isHomeStageRevealed = isHomeStageRevealed
        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled {
            let scene = UISnapshotLaunchConfig.scene
            self._currentTab = State(initialValue: scene?.mainTab ?? .plans)
            self._showSideDrawer = State(initialValue: scene == .drawer)
            self._showShineJar = State(initialValue: false)
            self._showQuickCaptureSheet = State(initialValue: scene == .quickCapture)
            self._chromeAppeared = State(initialValue: true)
            self._contentAppeared = State(initialValue: true)
        } else {
            self._currentTab = State(initialValue: .plans)
            self._showSideDrawer = State(initialValue: false)
            self._showShineJar = State(initialValue: false)
            self._chromeAppeared = State(initialValue: false)
            self._contentAppeared = State(initialValue: false)
        }
        #else
        self._currentTab = State(initialValue: .plans)
        self._showSideDrawer = State(initialValue: false)
        self._showShineJar = State(initialValue: false)
        self._chromeAppeared = State(initialValue: false)
        self._contentAppeared = State(initialValue: false)
        #endif
    }
    @State private var headerReplayToken: Int = 0
    @State private var particleBurstId: Int = 0
    @State private var jarTargetPoint: CGPoint = CGPoint(x: 315, y: 62)
    @State private var jarPulse: Bool = false
    @State private var pendingSettingsSection: SettingsSheet.SectionAnchor? = nil
    @State private var quickCaptureToast: String? = nil

    var body: some View {
        rootStageWithLifecycle
            .sheet(isPresented: $showQuickCaptureSheet, onDismiss: {
                finishRootModalDismiss("quickCapture")
            }) {
                QuickCaptureSheet(initialKind: currentTab.captureKind) { savedKind, shouldSwitchTab, toastMessage in
                    appState.smartMarkUserInteraction()
                    if shouldSwitchTab {
                        switch savedKind {
                        case .plan: switchTab(to: .plans)
                        case .habit: switchTab(to: .habits)
                        case .anchor: switchTab(to: .anchors)
                        }
                    }
                    if let toastMessage, !toastMessage.isEmpty {
                        showQuickCaptureToast(toastMessage)
                    }
                }
            }
            .sheet(isPresented: $showBirdVentingSheet, onDismiss: {
                finishRootModalDismiss("birdVenting")
            }) {
                BirdVentingSheet(
                    onOpenSettingsAi: {
                        scheduleRootModalRoute(.settings(.customAi))
                    },
                    onFocusSingleStep: {
                        switchTab(to: .plans)
                    }
                )
                .environmentObject(appState)
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
            }
            .sheet(isPresented: $showMoodReliefSheet, onDismiss: {
                dismissingRootModalTokens.remove("moodRelief")
                consumePendingMoodReliefCelebrationIfAny()
                flushPendingRootModalIfReady()
            }) {
                MoodFoggReliefSheet(
                    initialEmotion: moodReliefInitialEmotion,
                    onOpenSettingsAi: {
                        scheduleRootModalRoute(.settings(.customAi))
                    }
                )
                .environmentObject(appState)
            }
            .sheet(isPresented: $showMoodJournalHistorySheet, onDismiss: {
                finishRootModalDismiss("moodJournalHistory")
            }) {
                MoodJournalHistorySheet()
                    .environmentObject(appState)
            }
            .sheet(item: $activeMenuDestination, onDismiss: {
                finishRootModalDismiss("menu")
            }) { dest in
                destinationSheetContent(dest)
            }
            .fullScreenCover(isPresented: $showShineJar, onDismiss: {
                openGrowthGalleryOnShow = false
                finishRootModalDismiss("shineJar")
            }) {
                GrowthTreeFullScreenView(initialShowGallery: openGrowthGalleryOnShow)
            }
            .sheet(isPresented: $appState.showProPaywall, onDismiss: {
                finishRootModalDismiss("paywall")
            }) {
                ProPaywallSheet(context: appState.proPaywallContext)
                    .liquidGlassSheet(detents: [.large], cornerRadius: 34)
            }
            .sheet(item: $appState.activeFoggToolSheet, onDismiss: {
                finishRootModalDismiss("foggTool")
            }) { route in
                switch route {
                case .oldKnot:
                    OldKnotUntangleSheet()
                case .focusMap:
                    FocusMappingSheet()
                case .skillsIdentity:
                    FoggSkillsIdentitySheet()
                case .flashBlitz:
                    FlashBlitzSheet()
                }
            }
            .sheet(isPresented: $appState.showFusedNowSheet, onDismiss: {
                finishRootModalDismiss("fusedNow")
            }) {
                FusedNowSheet(
                    initialChannel: appState.fusedNowInitialChannel,
                    initialDeclutterScope: appState.fusedNowInitialDeclutterScope
                )
                .environmentObject(appState)
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
            }
            .alert("尚未配置 AI 接口", isPresented: $appState.showAiConfigPrompt) {
                Button("去配置 API") {
                    pendingSettingsSection = .customAi
                    activeMenuDestination = .settings
                }
                Button("稍后再说", role: .cancel) {}
            } message: {
                Text("该功能需要调用 AI 模型，请先前往「设置 → 自定义 AI 接口」填入个人 API Key（支持免费硅基流动 / 智谱 / DeepSeek）。")
            }
    }

    private var rootStageWithLifecycle: some View {
        GeometryReader { rootGeo in
            rootZStack(rootGeo: rootGeo)
                .coordinateSpace(name: "MainRootSpace")
                .onAppear {
                    handleRootOnAppear()
                }
                .onChange(of: isHomeStageRevealed) { revealed in
                    guard revealed else { return }
                    triggerHomeStageEntrance()
                }
                .onChange(of: scenePhase) { newPhase in
                    handleScenePhaseChange(newPhase)
                }
                .onChange(of: appState.pendingOpenedAnchorId) { newId in
                    if newId != nil {
                        switchTab(to: .anchors)
                    }
                }
                .onChange(of: appState.pendingLocatePlanId) { newId in
                    if newId != nil {
                        if appState.dailyEnergyLevel == .low && !appState.isLowEnergyShieldBypassed {
                            appState.isLowEnergyShieldBypassed = true
                        }
                        switchTab(to: .plans)
                    }
                }
                .onChange(of: appState.pendingLocateHabitId) { newId in
                    if newId != nil {
                        switchTab(to: .habits)
                    }
                }
                .onChange(of: appState.activeSmartNudge?.id) { _ in
                    // 提醒只在进入应用后短暂停留，不让横幅长期占屏
                    scheduleSmartNudgeAutoDismiss()
                }
                .onChange(of: appState.dailyEnergyLevel) { newLevel in
                    if newLevel == .low && appState.activeSmartNudge != nil {
                        appState.activeSmartNudge = nil
                    }
                }
                .onChange(of: showQuickCaptureSheet) { isShown in
                    trackRootModalTransition(token: "quickCapture", isShown: isShown)
                }
                .onChange(of: showBirdVentingSheet) { isShown in
                    trackRootModalTransition(token: "birdVenting", isShown: isShown)
                }
                .onChange(of: showMoodReliefSheet) { isShown in
                    trackRootModalTransition(token: "moodRelief", isShown: isShown)
                }
                .onChange(of: showMoodJournalHistorySheet) { isShown in
                    trackRootModalTransition(token: "moodJournalHistory", isShown: isShown)
                }
                .onChange(of: activeMenuDestination != nil) { isShown in
                    trackRootModalTransition(token: "menu", isShown: isShown)
                }
                .onChange(of: showShineJar) { isShown in
                    trackRootModalTransition(token: "shineJar", isShown: isShown)
                }
                .onChange(of: appState.showProPaywall) { isShown in
                    trackRootModalTransition(token: "paywall", isShown: isShown)
                }
                .onChange(of: appState.activeFoggToolSheet != nil) { isShown in
                    trackRootModalTransition(token: "foggTool", isShown: isShown)
                }
                .onChange(of: appState.showFusedNowSheet) { isShown in
                    trackRootModalTransition(token: "fusedNow", isShown: isShown)
                }
                .onChange(of: appState.shouldPresentBirdVenting) { present in
                    guard present else { return }
                    DispatchQueue.main.async {
                        appState.shouldPresentBirdVenting = false
                    }
                    scheduleRootModalRoute(.birdVenting)
                }
                .onChange(of: appState.shouldPresentMoodReliefSheet) { present in
                    guard present else { return }
                    let targetEmotion = appState.pendingMoodReliefEmotion ?? moodReliefInitialEmotion
                    appState.pendingMoodReliefEmotion = nil
                    DispatchQueue.main.async {
                        appState.shouldPresentMoodReliefSheet = false
                    }
                    scheduleRootModalRoute(.moodRelief(targetEmotion))
                }
                .onChange(of: appState.shouldPresentMoodJournalHistory) { present in
                    guard present else { return }
                    DispatchQueue.main.async {
                        appState.shouldPresentMoodJournalHistory = false
                    }
                    scheduleRootModalRoute(.moodJournalHistory)
                }
                .onReceive(NotificationCenter.default.publisher(for: AppleEcoService.didTapSmartNowNotification)) { _ in
                    appState.presentFusedNow(channel: .now)
                }
                #if DEBUG
                .onChange(of: appState.snapshotRenderEpoch) { _ in
                    guard UISnapshotLaunchConfig.isEnabled else { return }
                    syncSnapshotSceneOverlayState()
                }
                #endif
        }
    }

    private func rootZStack(rootGeo: GeometryProxy) -> some View {
        let isLowEnergyMode = (appState.dailyEnergyLevel == .low)
        return ZStack {
            // 0. 四大页面「一页一世界」三时段动态光影无界画卷（外层常驻不销毁陀螺仪订阅）
            EditorialSceneBackdropView(
                scene: currentTab.backdropScene,
                topSafeArea: rootGeo.safeAreaInsets.top,
                absorbPulseKey: appState.dewdropPulseCounter,
                subtleOnly: appState.pendingOpenedAnchorId != nil,
                transitionDirection: tabDirection,
                isStageRevealed: isHomeStageRevealed
            )
            .id(snapshotBackdropId)
            .saturation(isLowEnergyMode ? 0.55 : 1.0)
            .animation(.easeInOut(duration: 0.28), value: isLowEnergyMode)
            .ignoresSafeArea()
            .ignoresSafeArea(.keyboard)

            Color(hex: colorScheme == .dark ? 0x0B120F : 0xEDF2EE)
                .opacity(isLowEnergyMode ? (colorScheme == .dark ? 0.44 : 0.36) : 0.0)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: 0.28), value: isLowEnergyMode)

            // 1. 顶部悬浮栏 + 主列表内容
            mainContentColumn

            // 2. 底部双段悬浮 Dock（全面升级为点击每步均展精美手帐收藏卡，移除冗余 L1 浮条）
            floatingTabBarLayer(bottomInset: rootGeo.safeAreaInsets.bottom)

            // 3. 顶层 120Hz 全屏高定烟花层（置于庆祝海报之上，0ms 瞬发且不随卡片收起中断；柔光关怀切换低刺激微光涟漪）
            let isGentleCare = (appState.activeCelebration?.isGentleWeatherCare == true)
            BotanicalPetalDewBurstLayer(
                burstId: particleBurstId,
                isGrand: isGentleCare ? false : true,
                isGentleWeather: isGentleCare
            )
                .ignoresSafeArea()
                .zIndex(1300)

            // 4. 柔和露珠飞入顶部「微步成长树」胶囊动效层（L2/L3 仅在盖章确认瞬间发射暖金露珠，绝不抢跑遮脸）
            DewdropSeedFlightOverlay(
                flightSignal: appState.dewdropFlightSignal,
                startPoint: CGPoint(x: rootGeo.size.width * 0.5, y: rootGeo.size.height * 0.54),
                targetPoint: jarTargetPoint,
                useWarmTone: appState.dewdropFlightWarmTone
            ) {
                triggerJarPulse()
            }
            .zIndex(1101)

            // 5. 左侧滑出液态玻璃圆角抽屉
            SideDrawerOverlay(
                isPresented: $showSideDrawer,
                topInset: rootGeo.safeAreaInsets.top,
                bottomInset: rootGeo.safeAreaInsets.bottom
            ) { destination in
                activeMenuDestination = destination
            }
            .zIndex(500)

            // 6. 顶部 6 维智能反焦虑温柔陪伴悬浮横幅
            companionBannerOverlay

            // 6.5 第 7 维：欢迎回家 · 零欠账软重启卡
            softResetOverlay

            // 6.6 第 8 维：60 秒 Kristin Neff 三步自我关怀互动安抚卡
            selfCompassionOverlay

            // 6.7 Build 20：情绪天气柔光承接卡（全局顶层安全叠加，点外部柔光蒙层可收起）
            emotionWeatherCareOverlay

            // 7. 顶层全局终极分层庆祝海报（L2 / L3 / Replay）
            celebrationOverlay

            // 8. 首次打开软件的一次性「给正在路上的你」棉纸信开局引导层
            welcomeLetterOverlay

            // 9. 愿望专注详情全屏右推页（支持左边缘跟手右滑返回）
            planDetailOverlay

            // 10. 快录直投温室/满槽位轻提示 Toast
            if let toast = quickCaptureToast {
                VStack {
                    HStack(spacing: 7) {
                        Image(systemName: "leaf.circle.fill")
                            .font(.system(size: 13.5))
                            .foregroundColor(BotanicalTheme.primaryLight)
                        Text(toast)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color(hex: 0x1E2924).opacity(0.94))
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.18), radius: 10, y: 4)
                    .padding(.top, rootGeo.safeAreaInsets.top + 54)
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(1250)
            }
        }
    }

    private func showQuickCaptureToast(_ msg: String) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            quickCaptureToast = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if quickCaptureToast == msg {
                withAnimation(.easeOut(duration: 0.22)) {
                    quickCaptureToast = nil
                }
            }
        }
    }

    private var mainContentColumn: some View {
        VStack(spacing: 0) {
            topHeaderBar
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 4)
                .offset(y: chromeAppeared ? 0 : -14)
                .opacity(chromeAppeared ? 1.0 : 0.0)

            if let nudge = appState.activeSmartNudge,
               appState.dailyEnergyLevel != .low,
               appState.activeCelebration == nil,
               !showWelcomeLetter,
               !appState.isInlineKeyboardEditing {
                SmartNowNudgeBanner(
                    nudge: nudge,
                    onOpenNow: {
                        appState.dismissSmartNudge()
                        openFusedNow()
                    },
                    onAction: {
                        handleSmartNudgeAction(nudge)
                    },
                    onDismiss: {
                        appState.dismissSmartNudge()
                    }
                )
                .padding(.horizontal, 14)
                .padding(.bottom, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(860)
            }

            mainTabBodyZStack
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(contentAppeared ? 1.0 : 0.0)
                .offset(y: contentAppeared ? 0 : 12)
                .environment(\.headerReplayToken, headerReplayToken)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_main")
    }

    private var mainTabBodyZStack: some View {
        ZStack {
            if let detailAnchorId = appState.pendingOpenedAnchorId,
               appState.anchors.contains(where: { $0.id == detailAnchorId }) {
                AnchorDetailSheet(anchorId: detailAnchorId) {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        appState.pendingOpenedAnchorId = nil
                    }
                }
                .edgeSwipeToDismiss {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        appState.pendingOpenedAnchorId = nil
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .trailing).combined(with: .opacity)
                ))
                .zIndex(20)
            } else {
                tabSwitchView
            }
        }
    }

    @ViewBuilder
    private var tabSwitchView: some View {
        switch currentTab {
        case .plans:
            PlanListView(
                onQuickAdd: { openQuickAdd() },
                onOpenShineJar: { showShineJar = true },
                onSwitchTab: { tab in
                    switchTab(to: tab)
                },
                onOpenSearch: {
                    activeMenuDestination = .search
                }
            )
            .id(snapshotPlanListId)
        case .habits:
            HabitListView(
                onQuickAdd: { openQuickAdd() },
                onOpenShineJar: { showShineJar = true }
            )
        case .anchors:
            AnchorListView(
                onQuickAdd: { openQuickAdd() },
                onOpenShineJar: { showShineJar = true }
            )
        case .insights:
            AnalyticsTabView(
                onSwitchToPlans: {
                    switchTab(to: .plans)
                },
                onSwitchToHabits: {
                    switchTab(to: .habits)
                }
            )
        }
    }

    private func floatingTabBarLayer(bottomInset: CGFloat) -> some View {
        let isViewingAnchorDetail = appState.pendingOpenedAnchorId != nil && appState.anchors.contains(where: { $0.id == appState.pendingOpenedAnchorId })
        let hideBar = isViewingAnchorDetail || appState.isInlineKeyboardEditing
        let isLowEnergy = (appState.dailyEnergyLevel == .low)
        let isPlansShelter = isLowEnergy && currentTab == .plans && !appState.isLowEnergyShieldBypassed
        let shieldBaseColor: Color = isPlansShelter
            ? Color(hex: colorScheme == .dark ? 0x111B16 : 0xE4ECE7)
            : BotanicalTheme.backgroundBottom
        let midStopOpacity: Double = isLowEnergy ? (colorScheme == .dark ? 0.84 : 0.82) : 0.74
        let highStopOpacity: Double = isLowEnergy ? 0.98 : 0.96
        return VStack(spacing: 0) {
            Spacer()

            ZStack(alignment: .bottom) {
                LinearGradient(
                    stops: [
                        .init(color: shieldBaseColor.opacity(0.0), location: 0.0),
                        .init(color: shieldBaseColor.opacity(midStopOpacity), location: 0.36),
                        .init(color: shieldBaseColor.opacity(highStopOpacity), location: 0.70),
                        .init(color: shieldBaseColor, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: (isLowEnergy ? 104 : 98) + bottomInset)
                .frame(maxWidth: .infinity)
                .allowsHitTesting(false)
                .opacity((chromeAppeared && !hideBar) ? 1.0 : 0.0)

                LiquidGlassTabBar(
                    currentTab: $currentTab,
                    replayToken: headerReplayToken,
                    onSelectTab: { tab in
                        guard tab != currentTab else { return }
                        let previousTab = currentTab
                        switchTab(to: tab)
                        appState.smartRecordTabSwitch(from: previousTab.rawValue, to: tab.rawValue)
                    },
                    onTapAdd: {
                        openQuickAdd()
                    }
                )
                .padding(.bottom, bottomInset)
                .offset(y: (chromeAppeared && !hideBar) ? 0 : 32)
                .opacity((chromeAppeared && !hideBar) ? 1.0 : 0.0)
                .allowsHitTesting(!hideBar)
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.86), value: hideBar)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    @ViewBuilder
    private var companionBannerOverlay: some View {
        if let guidance = appState.activeCompanionGuidance,
           appState.activeCelebration == nil,
           !showWelcomeLetter {
            VStack(spacing: 0) {
                GentleCompanionFloatingBanner(
                    guidance: guidance,
                    birdRadar: appState.birdMoodRadar,
                    isRefreshingRadar: appState.isRefreshingBirdRadar,
                    radarErrorMessage: appState.birdRadarErrorMessage,
                    isAiConfigured: appState.isAiApiConfigured,
                    onRefreshRadar: {
                        Task { @MainActor in
                            await appState.refreshBirdMoodRadar(force: true)
                        }
                    },
                    onShrinkPlan: { planId in
                        appState.pendingLocatePlanId = planId
                        switchTab(to: .plans)
                    },
                    onCelebrateSmallWin: { winTitle in
                        Task { @MainActor in
                            let title = winTitle ?? "此刻仍走在路上的自己"
                            await appState.presentPendingFreeCelebration(
                                title: title,
                                sourceKind: .companionStillOnPath,
                                emitSensory: true
                            )
                        }
                    },
                    onOpenSoftReset: {
                        appState.softResetGapDays = max(2, appState.daysSinceLastShineAction)
                        withAnimation(BotanicalMotion.fluidSwitch) {
                            appState.showSoftResetCard = true
                        }
                    },
                    onOpenCompassionBreak: {
                        appState.selfCompassionInitialStep = 0
                        withAnimation(BotanicalMotion.fluidSwitch) {
                            appState.showSelfCompassionBreak = true
                        }
                    },
                    onDismiss: { outcome, dwellMs in
                        withAnimation(BotanicalMotion.fluidSwitch) {
                            appState.dismissCompanionGuidance(outcome: outcome, dwellMs: dwellMs)
                        }
                    }
                )
                .padding(.horizontal, 14)
                .padding(.top, 8)
                Spacer(minLength: 0)
            }
            .transition(.move(edge: .top).combined(with: .opacity))
            .zIndex(850)
        }
    }

    @ViewBuilder
    private var celebrationOverlay: some View {
        if let payload = appState.activeCelebration, !appState.showFusedNowSheet {
            CelebrationPosterView(
                payload: payload,
                treeTargetPoint: jarTargetPoint,
                onDismiss: {
                    appState.cancelPendingCelebration()
                },
                onChargedDismiss: {
                    let isReplayTier = (payload.tier == .replay)
                    appState.dismissActiveCelebration()
                    appState.launchWarmStampDewdropFlight(isReplay: isReplayTier)
                    triggerJarPulse()
                },
                onFireworkBurst: {
                    particleBurstId += 1
                }
            )
            .id("celebration-\(payload.id)-\(payload.contentKind.rawValue)-\(payload.initialStamped)")
            .zIndex(999)
        }
    }

    @ViewBuilder
    private var welcomeLetterOverlay: some View {
        if showWelcomeLetter {
            WelcomeLetterOverlay(initialOpenLetter: UISnapshotLaunchConfig.scene == .welcomeLetter) { openHelp, completedMicroAction in
                WelcomeLetterStore.shared.markAsSeen()
                if let action = completedMicroAction, !action.isEmpty {
                    appState.commitWelcomeMicroAction(action)
                }
                withAnimation(BotanicalMotion.fluidSwitch) {
                    showWelcomeLetter = false
                }
                if openHelp {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                        activeMenuDestination = .help
                    }
                }
            }
            .edgeSwipeToDismiss(enabled: WelcomeLetterStore.shared.hasSeenLetter) {
                withAnimation(BotanicalMotion.fluidSwitch) {
                    showWelcomeLetter = false
                }
            }
            .id(snapshotWelcomeId)
            .transition(.opacity)
            .zIndex(998)
        }
    }

    @ViewBuilder
    private var planDetailOverlay: some View {
        if let detailPlanId = appState.pendingOpenedPlanId,
           let detailPlan = appState.plans.first(where: { $0.id == detailPlanId }) {
            PlanDetailSheet(plan: detailPlan) {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    appState.pendingOpenedPlanId = nil
                }
            }
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .trailing).combined(with: .opacity)
            ))
            .zIndex(925)
        }
    }

    @ViewBuilder
    private func destinationSheetContent(_ dest: SideMenuDestination) -> some View {
        switch dest {
        case .search:
            GlobalSearchSheet()
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        case .settings:
            SettingsSheet(initialSection: pendingSettingsSection)
                .onDisappear { pendingSettingsSection = nil }
        case .archive:
            ArchiveSheet()
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        case .help:
            HelpSheet { destination in
                handleHelpJump(destination)
            }
            .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        case .legal:
            LegalSheet()
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
    }

    private func handleRootOnAppear() {
        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled {
            syncSnapshotSceneOverlayState()
            return
        }
        #endif
        if appState.pendingOpenedAnchorId != nil {
            currentTab = .anchors
        }
        if isHomeStageRevealed {
            triggerHomeStageEntrance()
        }
        appState.smartRecordAppForeground(now: Date())
        appState.smartRebuildAndReschedule(
            nowMs: Int64(Date().timeIntervalSince1970 * 1000),
            forceActiveNudge: appState.dailyEnergyLevel != .low
        )
        // 冷启动先以轻量开心氛围迎接用户，仅静默刷新本地雷达并按需触发早/午/晚 AI 静默刷新，不先弹焦虑诊断弹窗
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            appState.refreshBirdMoodRadarLocalOnly()
            appState.refreshBirdMoodRadarAutoIfNeeded()
        }
    }

    private func handleScenePhaseChange(_ newPhase: ScenePhase) {
        if newPhase == .background {
            didEnterBackground = true
            appState.smartRecordAppBackground(now: Date())
        } else if newPhase == .active {
            appState.refreshTodayShineCountIfNewDay()
            appState.smartRecordAppForeground(now: Date())
            appState.smartRebuildAndReschedule(
                nowMs: Int64(Date().timeIntervalSince1970 * 1000),
                forceActiveNudge: appState.dailyEnergyLevel != .low
            )
            if didEnterBackground {
                didEnterBackground = false
                appState.warmUpQuotesIfNeeded()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    evaluateCompanionIfSafe()
                }
            }
        }
    }

    private var snapshotBackdropId: String {
        #if DEBUG
        return UISnapshotLaunchConfig.isEnabled ? "backdrop-\(appState.snapshotRenderEpoch)" : "backdrop-prod"
        #else
        return "backdrop-prod"
        #endif
    }

    private var snapshotPlanListId: String {
        #if DEBUG
        return UISnapshotLaunchConfig.isEnabled ? "plans-\(appState.snapshotRenderEpoch)" : "plans-prod"
        #else
        return "plans-prod"
        #endif
    }

    private var snapshotWelcomeId: String {
        #if DEBUG
        return "welcome-\(UISnapshotLaunchConfig.scene?.rawValue ?? "default")-\(appState.snapshotRenderEpoch)"
        #else
        return "welcome-prod"
        #endif
    }

    #if DEBUG
    private func syncSnapshotSceneOverlayState() {
        let scene = UISnapshotLaunchConfig.scene
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            chromeAppeared = true
            contentAppeared = true
            if let tab = scene?.mainTab {
                currentTab = tab
            }
            showSideDrawer = (scene == .drawer)
            activeMenuDestination = (scene == .settings) ? .settings : nil
            if scene == .quickCapture {
                showQuickCaptureSheet = false
                DispatchQueue.main.async {
                    var innerTx = Transaction()
                    innerTx.disablesAnimations = true
                    withTransaction(innerTx) {
                        showQuickCaptureSheet = true
                    }
                }
            } else {
                showQuickCaptureSheet = false
            }
            if scene == .growthTree || scene == .forestGallery {
                openGrowthGalleryOnShow = (scene == .forestGallery)
                showShineJar = false
                DispatchQueue.main.async {
                    var innerTx = Transaction()
                    innerTx.disablesAnimations = true
                    withTransaction(innerTx) {
                        showShineJar = true
                    }
                }
            } else {
                openGrowthGalleryOnShow = false
                showShineJar = false
            }
            if scene == .birdCompanion {
                showBirdVentingSheet = false
                DispatchQueue.main.async {
                    var innerTx = Transaction()
                    innerTx.disablesAnimations = true
                    withTransaction(innerTx) {
                        showBirdVentingSheet = true
                    }
                }
            } else {
                showBirdVentingSheet = false
            }
        }
    }
    #endif

    private func switchTab(to target: ActiveTab) {
        guard target != currentTab else { return }
        let tabs = ActiveTab.allCases
        let oldIdx = tabs.firstIndex(of: currentTab) ?? 0
        let newIdx = tabs.firstIndex(of: target) ?? 0
        tabDirection = newIdx >= oldIdx ? 1 : -1
        withAnimation(reduceMotion ? BotanicalMotion.gentleFade : .spring(response: 0.38, dampingFraction: 0.84)) {
            currentTab = target
        }
    }

    private func triggerHomeStageEntrance() {
        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled {
            chromeAppeared = true
            contentAppeared = true
            return
        }
        #endif
        if reduceMotion {
            chromeAppeared = true
            contentAppeared = true
            return
        }
        withAnimation(.spring(response: 0.48, dampingFraction: 0.86).delay(0.14)) {
            chromeAppeared = true
        }
        withAnimation(.spring(response: 0.50, dampingFraction: 0.85).delay(0.22)) {
            contentAppeared = true
        }
    }

    private func openQuickAdd() {
        SensoryFeedbackService.shared.lightTap()
        appState.smartMarkUserInteraction()
        showQuickCaptureSheet = true
    }

    private func handleHelpJump(_ destination: HelpJumpDestination) {
        activeMenuDestination = nil
        switch destination {
        case .tab(let targetTab):
            appState.pendingOpenedAnchorId = nil
            switchTab(to: targetTab)
        case .growthTree:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                showShineJar = true
            }
        case .settings(let section):
            pendingSettingsSection = section
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                activeMenuDestination = .settings
            }
        }
    }

    private static let headerDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 · E"
        return f
    }()

    private var headerDateText: String {
        Self.headerDateFormatter.string(from: Date())
    }

    private var topHeaderBar: some View {
        ZStack {
            // 中央统一极简单行日期眉标（Pro 入口统一收归左侧抽屉高定卡，不再阻挡莫兰迪画卷）
            Text(headerDateText)
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineLimit(1)

            HStack(spacing: 8) {
                let isViewingAnchorDetail = appState.pendingOpenedAnchorId != nil && appState.anchors.contains(where: { $0.id == appState.pendingOpenedAnchorId })
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.smartMarkUserInteraction()
                    if isViewingAnchorDetail {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                            appState.pendingOpenedAnchorId = nil
                        }
                    } else {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                            showSideDrawer = true
                        }
                    }
                } label: {
                    Group {
                        if isViewingAnchorDetail {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                        } else {
                            VStack(alignment: .leading, spacing: 4.5) {
                                Capsule().fill(BotanicalTheme.textPrimary).frame(width: 15, height: 1.7)
                                Capsule().fill(BotanicalTheme.textPrimary).frame(width: 10, height: 1.7)
                            }
                        }
                    }
                    .frame(width: 38, height: 38)
                    .liquidGlassCircle(tint: BotanicalTheme.primaryLight, interactive: true, shadowRadius: 10)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                }
                .contentShape(Circle())
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
                .accessibilityLabel(isViewingAnchorDetail ? "返回锚点列表" : "打开侧边菜单")

                Spacer()

                // 右上角去厚重胶囊：改用极简无底框细线徽标+紧凑数字，释放右侧插画视野
                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    showShineJar = true
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: jarPulse ? "leaf.fill" : "leaf")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(jarPulse ? BotanicalTheme.gold : BotanicalTheme.primaryDark)

                        Text("\(appState.todayShineSteps)")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary.opacity(0.86))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                    .padding(.horizontal, 6)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
                    .scaleEffect(jarPulse ? 1.14 : 1.0)
                    .animation(reduceMotion ? .none : .spring(response: 0.24, dampingFraction: 0.82), value: jarPulse)
                }
                .contentShape(Rectangle())
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
                .accessibilityLabel("成长生态球，当前成长值 \(appState.todayShineSteps)")
                .liquidZoomSource(id: "treePill", in: morphNamespace)
                .background(
                    GeometryReader { jarGeo in
                        Color.clear
                            .onAppear {
                                let frame = jarGeo.frame(in: .named("MainRootSpace"))
                                jarTargetPoint = CGPoint(x: frame.midX, y: frame.midY)
                            }
                            .onChange(of: jarGeo.frame(in: .named("MainRootSpace"))) { newFrame in
                                jarTargetPoint = CGPoint(x: newFrame.midX, y: newFrame.midY)
                            }
                    }
                )
            }
        }
    }

    private func consumePendingMoodReliefCelebrationIfAny() {
        if let pending = appState.pendingMoodReliefCelebration {
            appState.pendingMoodReliefCelebration = nil
            appState.presentEmotionWeatherCelebration(for: pending.emotion, customTitle: pending.title)
        }
    }

    private var hasAnyPresentedOrDismissingRootModal: Bool {
        showQuickCaptureSheet
            || showBirdVentingSheet
            || showMoodReliefSheet
            || showMoodJournalHistorySheet
            || activeMenuDestination != nil
            || showShineJar
            || appState.showProPaywall
            || appState.activeFoggToolSheet != nil
            || appState.showFusedNowSheet
            || !dismissingRootModalTokens.isEmpty
    }

    private func trackRootModalTransition(token: String, isShown: Bool) {
        if isShown {
            dismissingRootModalTokens.remove(token)
        } else {
            dismissingRootModalTokens.insert(token)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                if dismissingRootModalTokens.contains(token) {
                    dismissingRootModalTokens.remove(token)
                    flushPendingRootModalIfReady()
                }
            }
        }
    }

    private func finishRootModalDismiss(_ token: String) {
        dismissingRootModalTokens.remove(token)
        flushPendingRootModalIfReady()
    }

    private func scheduleRootModalRoute(_ route: PendingRootModalRoute) {
        switch route {
        case .moodRelief(let emotion) where showMoodReliefSheet && dismissingRootModalTokens.isEmpty:
            moodReliefInitialEmotion = emotion
            return
        case .moodJournalHistory where showMoodJournalHistorySheet && dismissingRootModalTokens.isEmpty:
            return
        case .birdVenting where showBirdVentingSheet && dismissingRootModalTokens.isEmpty:
            return
        case .settings(let section) where activeMenuDestination == .settings && dismissingRootModalTokens.isEmpty:
            pendingSettingsSection = section
            return
        default:
            break
        }

        if !hasAnyPresentedOrDismissingRootModal {
            presentRootModalRoute(route)
            return
        }

        pendingRootModalRoute = route

        let hadActivePresentation = showQuickCaptureSheet
            || showBirdVentingSheet
            || showMoodReliefSheet
            || showMoodJournalHistorySheet
            || activeMenuDestination != nil
            || showShineJar
            || appState.showProPaywall
            || appState.activeFoggToolSheet != nil
            || appState.showFusedNowSheet

        showQuickCaptureSheet = false
        showBirdVentingSheet = false
        showMoodReliefSheet = false
        showMoodJournalHistorySheet = false
        activeMenuDestination = nil
        showShineJar = false
        appState.showProPaywall = false
        appState.activeFoggToolSheet = nil
        appState.showFusedNowSheet = false

        if !hadActivePresentation {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
                flushPendingRootModalIfReady()
            }
        }
    }

    private func flushPendingRootModalIfReady() {
        guard !hasAnyPresentedOrDismissingRootModal else { return }
        guard let route = pendingRootModalRoute else { return }
        pendingRootModalRoute = nil
        presentRootModalRoute(route)
    }

    private func presentRootModalRoute(_ route: PendingRootModalRoute) {
        switch route {
        case .birdVenting:
            showBirdVentingSheet = true
        case .moodRelief(let emotion):
            moodReliefInitialEmotion = emotion
            showMoodReliefSheet = true
        case .moodJournalHistory:
            showMoodJournalHistorySheet = true
        case .settings(let section):
            pendingSettingsSection = section
            activeMenuDestination = .settings
        }
    }

    private func triggerJarPulse() {
        SensoryFeedbackService.shared.lightTap()
        jarPulse = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            jarPulse = false
        }
    }

    // MARK: - Build 15 此刻 · 智能融合入口

    private func openFusedNow() {
        SensoryFeedbackService.shared.lightTap()
        appState.smartMarkUserInteraction()
        appState.presentFusedNow(channel: .now)
    }

    private func handleSmartNudgeAction(_ nudge: SmartNowNudge) {
        appState.dismissSmartNudge()
        switch nudge.mood {
        case .tense, .overloaded:
            openFusedNow()
        case .sad:
            appState.presentEmotionWeatherCare(for: .sad)
        case .tired:
            // 激活单卡低电量护盾，切到愿望页直接显示唯一专注卡
            appState.isLowEnergyShieldBypassed = false
            switchTab(to: .plans)
        case .calm:
            openFusedNow()
        }
    }

    private func scheduleSmartNudgeAutoDismiss() {
        guard let current = appState.activeSmartNudge else { return }
        let id = current.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
            if appState.activeSmartNudge?.id == id {
                withAnimation(.easeOut(duration: 0.22)) {
                    appState.activeSmartNudge = nil
                }
            }
        }
    }

    private func countStalePlans() -> Int {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        return appState.ongoingPlans.filter { plan in
            plan.parentId == nil && GentleCompanionEngine.isPlanStale(plan, nowMs: nowMs)
        }.count
    }

    private func findLightestOngoingPlan() -> PlanItem? {
        let easyPlans = appState.ongoingPlans.filter { $0.isEasyToHandle }
        if let bestEasy = easyPlans.min(by: { $0.name.count < $1.name.count }) {
            return bestEasy
        }
        return appState.ongoingPlans.min(by: { $0.name.count < $1.name.count })
    }

    @ViewBuilder
    private var softResetOverlay: some View {
        if appState.showSoftResetCard && appState.activeCelebration == nil {
            GentleReturnSoftResetCard(
                gapDays: max(2, appState.softResetGapDays),
                stalePlanCount: countStalePlans(),
                lightestPlan: findLightestOngoingPlan(),
                onArchiveStalePlans: {
                    appState.archiveStalePlansForSoftReset()
                },
                onStartLightestPlan: { plan in
                    appState.showSoftResetCard = false
                    appState.pendingLocatePlanId = plan.id
                    switchTab(to: .plans)
                },
                onCelebrateReturn: {
                    appState.showSoftResetCard = false
                    Task { @MainActor in
                        await appState.presentPendingFreeCelebration(
                            title: "零欠账回到自己身边",
                            sourceKind: .companionStillOnPath,
                            emitSensory: true
                        )
                    }
                },
                onDismiss: {
                    withAnimation(BotanicalMotion.gentleFade) {
                        appState.showSoftResetCard = false
                    }
                }
            )
            .transition(.opacity)
            .zIndex(920)
        }
    }

    @ViewBuilder
    private var selfCompassionOverlay: some View {
        if appState.showSelfCompassionBreak && appState.activeCelebration == nil {
            SelfCompassionBreakCard(
                initialStep: appState.selfCompassionInitialStep,
                onCelebratePresence: { feelingTitle in
                    appState.showSelfCompassionBreak = false
                    Task { @MainActor in
                        await appState.presentPendingFreeCelebration(
                            title: feelingTitle,
                            sourceKind: .companionStillOnPath,
                            emitSensory: true
                        )
                    }
                },
                onDismiss: {
                    withAnimation(BotanicalMotion.gentleFade) {
                        appState.showSelfCompassionBreak = false
                    }
                }
            )
            .transition(.opacity)
            .zIndex(925)
        }
    }

    @ViewBuilder
    private var emotionWeatherCareOverlay: some View {
        if let emotion = appState.activeEmotionWeatherCare,
           !appState.showFusedNowSheet,
           !appState.showSelfCompassionBreak,
           !appState.showSoftResetCard,
           !showMoodReliefSheet,
           !showMoodJournalHistorySheet,
           !showBirdVentingSheet,
           activeMenuDestination == nil,
           appState.activeCelebration == nil {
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
    }

    private func evaluateCompanionIfSafe() {
        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled { return }
        #endif
        guard !showWelcomeLetter,
              appState.activeCelebration == nil,
              !showShineJar,
              activeMenuDestination == nil,
              !showQuickCaptureSheet,
              !showMoodReliefSheet,
              !showMoodJournalHistorySheet,
              !appState.showProPaywall else { return }
        appState.evaluateCompanionAutoIfNeeded()
        appState.refreshBirdMoodRadarLocalOnly()
        appState.refreshBirdMoodRadarAutoIfNeeded()
    }
}
