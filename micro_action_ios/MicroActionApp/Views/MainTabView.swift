import SwiftUI

/// 原生 SwiftUI 主界面（Tiimo 梦幻薰衣草柔雾美学：居中获取 PRO 悬浮胶囊 + 右侧星籽罐落点 + 底部双段式悬浮 Dock + 左侧滑出抽屉 + 星籽入罐轨迹）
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
    }

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.scenePhase) private var scenePhase

    @Binding var showWelcomeLetter: Bool

    init(showWelcomeLetter: Binding<Bool> = .constant(false)) {
        self._showWelcomeLetter = showWelcomeLetter
    }

    @State private var currentTab: ActiveTab = .plans
    @State private var showSideDrawer: Bool = false
    @State private var activeMenuDestination: SideMenuDestination? = nil
    @State private var showShineJar: Bool = false
    @State private var activeAddSheetTab: ActiveTab? = nil

    // 发光庆祝与冷/热启动入场动效状态
    @Namespace private var morphNamespace
    @State private var chromeAppeared: Bool = false
    @State private var contentAppeared: Bool = false
    @State private var didEnterBackground: Bool = false
    @State private var headerReplayToken: Int = 0
    @State private var particleBurstId: Int = 0
    @State private var seedFlightId: Int = 0
    @State private var seedFlightStart: CGPoint = CGPoint(x: 195, y: 420)
    @State private var jarTargetPoint: CGPoint = CGPoint(x: 315, y: 62)
    @State private var jarPulse: Bool = false
    @State private var activeStressSignal: StressSignalReason? = nil
    @State private var pendingSettingsSection: SettingsSheet.SectionAnchor? = nil

    var body: some View {
        GeometryReader { rootGeo in
            ZStack {
                // 1. 顶部悬浮栏 + 主列表内容（透明背景透出全屏淡绿意莫兰迪渐变，忽略键盘挤压）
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
                    .environment(\.activeHeroTheme, {
                        switch currentTab {
                        case .plans: return .plan
                        case .habits: return .habit
                        case .anchors: return .anchor
                        case .insights: return nil
                        }
                    }())
                }
                .ignoresSafeArea(.keyboard, edges: .bottom)

                // 3. 底部 iOS 26 原生 .glassEffect 双段式并排悬浮 Dock（查看锚点详情时轻盈让位隐藏）
                let isViewingAnchorDetail = appState.pendingOpenedAnchorId != nil && appState.anchors.contains(where: { $0.id == appState.pendingOpenedAnchorId })
                VStack {
                    Spacer()
                    LiquidGlassTabBar(
                        currentTab: $currentTab,
                        replayToken: headerReplayToken,
                        onSelectTab: { tab in
                            guard tab != currentTab else { return }
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.80)) {
                                currentTab = tab
                            }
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

                // 5. 无阻断全屏星光粒子绽放层（置于顶层，蓄力满格瞬间零延迟绽放，不与海报淡出割裂）
                StarburstParticleLayer(burstId: particleBurstId, isGrand: true)
                    .ignoresSafeArea()
                    .zIndex(1100)

                // 6. 成长能量飞入顶部「微步成长树」胶囊动效层
                FlyingStarSeedOverlay(
                    flightId: seedFlightId,
                    startPoint: seedFlightStart,
                    targetPoint: jarTargetPoint
                ) {
                    triggerJarPulse()
                }
                .zIndex(1101)

                // 7. 左侧滑出液态玻璃圆角抽屉
                SideDrawerOverlay(
                    isPresented: $showSideDrawer,
                    topInset: rootGeo.safeAreaInsets.top,
                    bottomInset: rootGeo.safeAreaInsets.bottom
                ) { destination in
                    activeMenuDestination = destination
                }
                .zIndex(500)

                // 7.5 顶部 Apple Design 液态玻璃放松轻提示条（非阻断悬浮、上滑可收、8 秒自淡出）
                if let reason = activeStressSignal {
                    VStack(spacing: 0) {
                        GentleRelaxFloatingBanner(reason: reason) { outcome in
                            RelaxationGuardService.shared.recordFeedback(outcome)
                            withAnimation(BotanicalMotion.fluidSwitch) {
                                activeStressSignal = nil
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 8)

                        Spacer(minLength: 0)
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(850)
                }

                // 8. 顶层全局高光庆祝海报
                if let payload = appState.activeCelebration {
                    CelebrationPosterView(
                        payload: payload,
                        treeTargetPoint: jarTargetPoint,
                        onDismiss: {
                            // 点击右上角 × 或遮罩关闭：取消不完成任务，不飞星籽
                            appState.cancelPendingCelebration()
                        },
                        onChargedDismiss: {
                            appState.activeCelebration = nil
                            if appState.celebrationLayoutStyle == .classicSpotlight {
                                triggerJarPulse()
                            }
                        },
                        onFireworkBurst: {
                            // 唯一一次全屏经典烟花与星籽飞入，与震动音效 0ms 同频爆发
                            particleBurstId += 1
                            launchSeedFlight(in: rootGeo.size)
                        }
                    )
                    .zIndex(999)
                }

                // 9. 首次打开软件的一次性「致你的一封信」开局引导层
                if showWelcomeLetter {
                    WelcomeLetterOverlay { openHelp in
                        WelcomeLetterStore.shared.markAsSeen()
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
                withAnimation(.spring(response: 0.58, dampingFraction: 0.84).delay(0.72)) {
                    chromeAppeared = true
                }
                withAnimation(.spring(response: 0.54, dampingFraction: 0.84).delay(0.78)) {
                    contentAppeared = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.80) {
                    headerReplayToken += 1
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) {
                    evaluateStressSignalIfNeeded()
                }
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .background {
                    didEnterBackground = true
                } else if newPhase == .active && didEnterBackground {
                    didEnterBackground = false
                    // 热启动不闪烁不重载整页，仅轻柔唤醒顶部插画细节动效、成长树微光图标，并补齐预加载语录队列
                    appState.warmUpQuotesIfNeeded()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                        headerReplayToken += 1
                        jarPulse = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                            jarPulse = false
                        }
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        evaluateStressSignalIfNeeded()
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
        .background {
            ImmersiveBackgroundView()
        }
        .sheet(item: $activeAddSheetTab) { tab in
            switch tab {
            case .habits:
                AddHabitSheet()
            case .anchors:
                AddAnchorSheet()
            case .plans, .insights:
                AddPlanSheet()
            }
        }
        .sheet(item: $activeMenuDestination) { dest in
            Group {
                switch dest {
                case .search: GlobalSearchSheet()
                case .settings:
                    SettingsSheet(initialSection: pendingSettingsSection)
                        .onDisappear {
                            pendingSettingsSection = nil
                        }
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
            // 居中层：物理绝对居中，采用克制轻盈 Pro 徽章（不喧宾夺主）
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
                    .liquidGlassCapsule(
                        tint: BotanicalTheme.primaryLight,
                        interactive: true,
                        shadowRadius: 10
                    )
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                .accessibilityLabel("了解微步 Pro 会员")
                .liquidZoomSource(id: "proPill", in: morphNamespace)
            } else {
                // Things 3 / Tiimo 杂志极简风：正中轴纯文字日期，干净呼吸感十足
                VStack(spacing: 1) {
                    Text(headerDateText)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary.opacity(0.88))
                    Text("微步成林")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1.2)
                        .foregroundColor(BotanicalTheme.primaryDark.opacity(0.75))
                }
            }

            // 左右双翼层
            HStack(spacing: 8) {
                let isViewingAnchorDetail = appState.pendingOpenedAnchorId != nil && appState.anchors.contains(where: { $0.id == appState.pendingOpenedAnchorId })
                // 左侧：内联锚点详情时显示返回按钮，主列表时显示双横线菜单按钮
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
                                Capsule()
                                    .fill(BotanicalTheme.textPrimary)
                                    .frame(width: 17, height: 1.8)
                                Capsule()
                                    .fill(BotanicalTheme.textPrimary)
                                    .frame(width: 11, height: 1.8)
                            }
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .liquidGlassCircle(
                        tint: BotanicalTheme.primaryLight,
                        interactive: true,
                        shadowRadius: 12
                    )
                }
                .contentShape(Circle())
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
                .accessibilityLabel(isViewingAnchorDetail ? "返回锚点列表" : "打开侧边菜单")

                Spacer()

                // 右侧：液态玻璃微步成长树胶囊入口（保留落点追踪与浇灌脉冲动效）
                let hasToday = appState.todayShineCount > 0
            Button {
                SensoryFeedbackService.shared.selection()
                showShineJar = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(jarPulse ? BotanicalTheme.gold : BotanicalTheme.primary)

                    Text(
                        hasToday
                            ? "今日 +\(appState.todayShineCount)"
                            : "成长树 \(appState.shineRecords.count)"
                    )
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
                        .stroke(
                            jarPulse ? BotanicalTheme.gold.opacity(0.85) : Color.clear,
                            lineWidth: 1.4
                        )
                )
                .scaleEffect(jarPulse ? 1.12 : 1.0)
                .animation(.spring(response: 0.24, dampingFraction: 0.62), value: jarPulse)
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

    private func launchSeedFlight(in size: CGSize) {
        seedFlightStart = CGPoint(x: size.width * 0.5, y: size.height * 0.54)
        seedFlightId += 1
    }

    private func triggerJarPulse() {
        SensoryFeedbackService.shared.lightTap()
        jarPulse = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            jarPulse = false
        }
    }

    private func evaluateStressSignalIfNeeded() {
        guard !showWelcomeLetter,
              appState.activeCelebration == nil,
              !showShineJar,
              activeMenuDestination == nil,
              activeAddSheetTab == nil,
              activeStressSignal == nil,
              !appState.showProPaywall else { return }

        let hasHistory = !appState.shineRecords.isEmpty || !appState.plans.isEmpty || !appState.habits.isEmpty
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let ongoingTopPlans = appState.ongoingPlans.filter { $0.parentId == nil }
        let stalePlansCount = ongoingTopPlans.filter {
            !$0.skipStaleHint && (nowMs - $0.createTime) >= 3 * 86_400_000
        }.count
        let activeHabits = appState.activeHabits
        let completedHabitsToday = activeHabits.filter { $0.todayCheckCount() > 0 }.count

        let behaviorContext = RelaxationBehaviorContext(
            todayShineCount: appState.todayShineCount,
            hasHistory: hasHistory,
            ongoingTopPlanCount: ongoingTopPlans.count,
            stalePlanCount: stalePlansCount,
            totalActiveHabitCount: activeHabits.count,
            completedHabitCountToday: completedHabitsToday
        )
        if let signal = RelaxationGuardService.shared.evaluateOnForeground(context: behaviorContext) {
            withAnimation(BotanicalMotion.fluidSwitch) {
                activeStressSignal = signal
            }
        }
    }
}
