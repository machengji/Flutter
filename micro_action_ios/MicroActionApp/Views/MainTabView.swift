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

        var quickAddMode: QuickAddFloatingBar.Mode {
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var showWelcomeLetter: Bool

    init(showWelcomeLetter: Binding<Bool> = .constant(false)) {
        self._showWelcomeLetter = showWelcomeLetter
    }

    @State private var currentTab: ActiveTab = .plans
    @State private var showSideDrawer: Bool = false
    @State private var activeMenuDestination: SideMenuDestination? = nil
    @State private var showShineJar: Bool = false
    @State private var activeAddSheetTab: ActiveTab? = nil

    @Namespace private var morphNamespace
    @State private var chromeAppeared: Bool = false
    @State private var contentAppeared: Bool = false
    @State private var didEnterBackground: Bool = false
    @State private var headerReplayToken: Int = 0
    @State private var particleBurstId: Int = 0
    @State private var jarTargetPoint: CGPoint = CGPoint(x: 315, y: 62)
    @State private var jarPulse: Bool = false
    @State private var pendingSettingsSection: SettingsSheet.SectionAnchor? = nil

    var body: some View {
        GeometryReader { rootGeo in
            ZStack {
                // 0. 1B+ 三时段动态光影无界画卷
                EditorialSceneBackdropView(
                    scene: currentTab.backdropScene,
                    absorbPulseKey: appState.dewdropPulseCounter
                )
                .ignoresSafeArea()

                // 1. 顶部悬浮栏 + 主列表内容
                VStack(spacing: 0) {
                    topHeaderBar
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                        .padding(.bottom, 8)
                        .offset(y: chromeAppeared ? 0 : -14)
                        .opacity(chromeAppeared ? 1.0 : 0.0)

                    ZStack {
                        if let detailAnchorId = appState.pendingOpenedAnchorId,
                           appState.anchors.contains(where: { $0.id == detailAnchorId }) {
                            AnchorDetailSheet(anchorId: detailAnchorId) {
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
                            PlanListView(
                                onQuickAdd: { openQuickAdd() },
                                onOpenShineJar: { showShineJar = true },
                                onSwitchTab: { tab in
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                        currentTab = tab
                                    }
                                }
                            )
                            .opacity(currentTab == .plans ? 1 : 0)
                            .allowsHitTesting(currentTab == .plans)
                            .zIndex(currentTab == .plans ? 1 : 0)

                            HabitListView(
                                onQuickAdd: { openQuickAdd() },
                                onOpenShineJar: { showShineJar = true }
                            )
                            .opacity(currentTab == .habits ? 1 : 0)
                            .allowsHitTesting(currentTab == .habits)
                            .zIndex(currentTab == .habits ? 1 : 0)

                            AnchorListView(
                                onQuickAdd: { openQuickAdd() },
                                onOpenShineJar: { showShineJar = true }
                            )
                            .opacity(currentTab == .anchors ? 1 : 0)
                            .allowsHitTesting(currentTab == .anchors)
                            .zIndex(currentTab == .anchors ? 1 : 0)

                            AnalyticsTabView(
                                onSwitchToPlans: {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                        currentTab = .plans
                                    }
                                },
                                onSwitchToHabits: {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                        currentTab = .habits
                                    }
                                }
                            )
                            .opacity(currentTab == .insights ? 1 : 0)
                            .allowsHitTesting(currentTab == .insights)
                            .zIndex(currentTab == .insights ? 1 : 0)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .opacity(contentAppeared ? 1.0 : 0.0)
                    .offset(y: contentAppeared ? 0 : 12)
                    .environment(\.headerReplayToken, headerReplayToken)
                }
                .ignoresSafeArea(.keyboard, edges: .bottom)

                // 2. 底部 L1 轻浮条 + 双段悬浮 Dock
                let isViewingAnchorDetail = appState.pendingOpenedAnchorId != nil && appState.anchors.contains(where: { $0.id == appState.pendingOpenedAnchorId })
                VStack(spacing: 10) {
                    Spacer()

                    if let toast = appState.activeMicroToast, appState.activeCelebration == nil {
                        MicroShineToastView(
                            payload: toast,
                            onUpgradeToStamp: {
                                Task { @MainActor in
                                    await appState.upgradeMicroToastToPoster(toast)
                                }
                            },
                            onDismiss: {
                                withAnimation(BotanicalMotion.gentleFade) {
                                    appState.dismissMicroToast()
                                }
                            }
                        )
                        .padding(.horizontal, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    LiquidGlassTabBar(
                        currentTab: $currentTab,
                        replayToken: headerReplayToken,
                        onSelectTab: { tab in
                            guard tab != currentTab else { return }
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.80)) {
                                currentTab = tab
                            }
                            appState.recordCompanionHesitation()
                        },
                        onTapAdd: {
                            openQuickAdd()
                        }
                    )
                    .offset(y: (chromeAppeared && !isViewingAnchorDetail) ? 0 : 32)
                    .opacity((chromeAppeared && !isViewingAnchorDetail) ? 1.0 : 0.0)
                    .allowsHitTesting(!isViewingAnchorDetail)
                    .animation(.spring(response: 0.32, dampingFraction: 0.84), value: isViewingAnchorDetail)
                }
                .ignoresSafeArea(.keyboard, edges: .bottom)

                // 3. 纯植物莫兰迪花瓣绽放层
                BotanicalPetalDewBurstLayer(burstId: particleBurstId, isGrand: true)
                    .ignoresSafeArea()
                    .zIndex(1100)

                // 4. 柔和露珠飞入顶部「微步成长树」胶囊动效层
                DewdropSeedFlightOverlay(
                    flightSignal: appState.dewdropFlightSignal,
                    startPoint: CGPoint(x: rootGeo.size.width * 0.5, y: rootGeo.size.height * 0.54),
                    targetPoint: jarTargetPoint,
                    useWarmTone: false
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
                if let guidance = appState.activeCompanionGuidance,
                   appState.activeCelebration == nil,
                   !showWelcomeLetter {
                    VStack(spacing: 0) {
                        GentleCompanionFloatingBanner(
                            guidance: guidance,
                            onShrinkPlan: { planId in
                                appState.pendingLocatePlanId = planId
                                withAnimation(BotanicalMotion.fluidSwitch) {
                                    currentTab = .plans
                                }
                            },
                            onCelebrateSmallWin: { winTitle in
                                Task { @MainActor in
                                    let title = winTitle ?? "此刻仍走在路上的自己"
                                    let payload = await appState.celebrateFreely(
                                        title: title,
                                        sourceKind: .companionStillOnPath,
                                        emitSensory: true
                                    )
                                    appState.activeCelebration = payload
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

                // 7. 顶层全局终极分层庆祝海报（L2 / L3 / Replay）
                if let payload = appState.activeCelebration {
                    CelebrationPosterView(
                        payload: payload,
                        treeTargetPoint: jarTargetPoint,
                        onDismiss: {
                            // 仅收起庆祝卡片，绝不撤销已 0ms 落库的完成任务
                            appState.dismissActiveCelebration()
                        },
                        onChargedDismiss: {
                            appState.dismissActiveCelebration()
                            triggerJarPulse()
                        },
                        onFireworkBurst: {
                            particleBurstId += 1
                        }
                    )
                    .zIndex(999)
                }

                // 8. 首次打开软件的一次性「给正在路上的你」棉纸信开局引导层
                if showWelcomeLetter {
                    WelcomeLetterOverlay { openHelp, completedMicroAction in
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
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .zIndex(998)
                }
            }
            .coordinateSpace(name: "MainRootSpace")
            .onAppear {
                if appState.pendingOpenedAnchorId != nil {
                    currentTab = .anchors
                }
                withAnimation(reduceMotion ? .none : .spring(response: 0.52, dampingFraction: 0.86).delay(0.28)) {
                    chromeAppeared = true
                }
                withAnimation(reduceMotion ? .none : .spring(response: 0.48, dampingFraction: 0.86).delay(0.34)) {
                    contentAppeared = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                    evaluateCompanionIfSafe()
                }
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .background {
                    didEnterBackground = true
                } else if newPhase == .active && didEnterBackground {
                    didEnterBackground = false
                    appState.warmUpQuotesIfNeeded()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        evaluateCompanionIfSafe()
                    }
                }
            }
            .onChange(of: appState.pendingOpenedAnchorId) { newId in
                if newId != nil {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        currentTab = .anchors
                    }
                }
            }
            .onChange(of: appState.pendingLocatePlanId) { newId in
                if newId != nil {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        currentTab = .plans
                    }
                }
            }
            .onChange(of: appState.pendingLocateHabitId) { newId in
                if newId != nil {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        currentTab = .habits
                    }
                }
            }
        }
        .ignoresSafeArea(.keyboard)
        .sheet(item: $activeAddSheetTab) { tab in
            switch tab {
            case .habits: AddHabitSheet()
            case .anchors: AddAnchorSheet()
            case .plans, .insights: AddPlanSheet()
            }
        }
        .sheet(item: $activeMenuDestination) { dest in
            Group {
                switch dest {
                case .search: GlobalSearchSheet()
                case .settings:
                    SettingsSheet(initialSection: pendingSettingsSection)
                        .onDisappear { pendingSettingsSection = nil }
                case .archive: ArchiveSheet()
                case .help:
                    HelpSheet { destination in
                        handleHelpJump(destination)
                    }
                case .legal: LegalSheet()
                }
            }
            .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
        .fullScreenCover(isPresented: $showShineJar) {
            GrowthTreeFullScreenView()
        }
        .sheet(isPresented: $appState.showProPaywall) {
            ProPaywallSheet(context: appState.proPaywallContext)
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
                .liquidZoomTransition(sourceID: "proPill", in: morphNamespace)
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

    private func openQuickAdd() {
        SensoryFeedbackService.shared.lightTap()
        activeAddSheetTab = currentTab
    }

    private func handleHelpJump(_ destination: HelpJumpDestination) {
        activeMenuDestination = nil
        switch destination {
        case .tab(let targetTab):
            appState.pendingOpenedAnchorId = nil
            withAnimation(BotanicalMotion.fluidSwitch) {
                currentTab = targetTab
            }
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
            if !proStore.isPro {
                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.presentProPaywall(context: .general)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primary)
                        Text("升级 Pro")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 13)
                    .frame(height: 34)
                    .liquidGlassCapsule(tint: BotanicalTheme.primaryLight, interactive: true, shadowRadius: 10)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                .accessibilityLabel("了解微步 Pro 会员")
                .liquidZoomSource(id: "proPill", in: morphNamespace)
            } else {
                VStack(spacing: 1) {
                    Text(headerDateText)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary.opacity(0.90))
                    Text("微步成林")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1.2)
                        .foregroundColor(BotanicalTheme.primary.opacity(0.82))
                }
            }

            HStack(spacing: 8) {
                let isViewingAnchorDetail = appState.pendingOpenedAnchorId != nil && appState.anchors.contains(where: { $0.id == appState.pendingOpenedAnchorId })
                Button {
                    SensoryFeedbackService.shared.lightTap()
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
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                        } else {
                            VStack(alignment: .leading, spacing: 5) {
                                Capsule().fill(BotanicalTheme.textPrimary).frame(width: 17, height: 1.8)
                                Capsule().fill(BotanicalTheme.textPrimary).frame(width: 11, height: 1.8)
                            }
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .liquidGlassCircle(tint: BotanicalTheme.primaryLight, interactive: true, shadowRadius: 12)
                }
                .contentShape(Circle())
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
                .accessibilityLabel(isViewingAnchorDetail ? "返回锚点列表" : "打开侧边菜单")

                Spacer()

                let hasToday = appState.todayShineCount > 0
                Button {
                    SensoryFeedbackService.shared.selection()
                    showShineJar = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(jarPulse ? BotanicalTheme.gold : BotanicalTheme.primary)

                        Text(hasToday ? "今日 +\(appState.todayShineCount)" : "成长树 \(appState.shineRecords.count)")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .liquidGlassCapsule(
                        tint: jarPulse ? BotanicalTheme.gold : BotanicalTheme.primaryLight,
                        interactive: true,
                        shadowRadius: jarPulse ? 16 : 12
                    )
                    .overlay(
                        Capsule()
                            .stroke(jarPulse ? BotanicalTheme.gold.opacity(0.85) : Color.clear, lineWidth: 1.4)
                    )
                    .scaleEffect(jarPulse ? 1.10 : 1.0)
                    .animation(reduceMotion ? .none : .spring(response: 0.24, dampingFraction: 0.62), value: jarPulse)
                }
                .contentShape(Capsule())
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                .accessibilityLabel("打开微步成长树")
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

    private func triggerJarPulse() {
        SensoryFeedbackService.shared.lightTap()
        jarPulse = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            jarPulse = false
        }
    }

    private func evaluateCompanionIfSafe() {
        guard !showWelcomeLetter,
              appState.activeCelebration == nil,
              !showShineJar,
              activeMenuDestination == nil,
              activeAddSheetTab == nil,
              !appState.showProPaywall else { return }
        appState.evaluateCompanionAutoIfNeeded()
    }
}
