import SwiftUI

/// 类抖音全屏沉浸融合舞台「此刻｜轻装」：
/// - 顶部极简双频道切换：`此刻`（做一件）｜ `轻装`（理一件），仅响应顶栏点击
/// - 「此刻」频道：1 行轻状态语 + 中央单焦点卡（支持上下竖滑无负罪感切换 + 底部下张弧边微露）+ 右下 3 枚极简无框图标弹半屏抽屉
/// - 「轻装」频道：内嵌复用愿望/习惯两步渐进整理台，含「含今日新增」轻切换与右上角「明日盘」
struct FusedNowSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var channel: FusedNowChannel
    @State private var declutterScope: DeclutterScope
    @State private var planDeclutterMode: PlanDeclutterMode = .due
    @State private var habitDeclutterMode: HabitDeclutterMode = .due
    @State private var showTomorrowPreview: Bool = false
    @State private var includeCreatedToday: Bool = false
    @State private var declutterDismissSignal: Int = 0

    @State private var currentIndex: Int = 0
    @State private var cardDragOffsetY: CGFloat = 0
    @State private var openedAt: Date = Date()
    @State private var didTakeAction: Bool = false
    @State private var stageFeedback: String? = nil

    @State private var activeDrawer: FusedNowDrawerKind? = nil
    @State private var activeSubSheet: FusedNowSubSheet? = nil

    init(
        initialChannel: FusedNowChannel = .now,
        initialDeclutterScope: DeclutterScope = .plans
    ) {
        self._channel = State(initialValue: initialChannel)
        self._declutterScope = State(initialValue: initialDeclutterScope)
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

    var body: some View {
        VStack(spacing: 0) {
            topChannelHeader
            channelBodyContent
        }
        .liquidSheetCanvasBackground()
        .onAppear {
            openedAt = Date()
        }
        .onDisappear {
            if !didTakeAction, Date().timeIntervalSince(openedAt) >= 4.0 {
                appState.smartRecord(.browsingWithoutAction)
                appState.smartRebuildAndReschedule(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
            }
        }
        .sheet(item: $activeDrawer) { drawer in
            drawerContent(drawer)
        }
        .sheet(item: $activeSubSheet) { sub in
            subSheetContent(sub)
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
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private var leadingTopButton: some View {
        if channel == .declutter && declutterScope == .plans && showTomorrowPreview {
            Button {
                SensoryFeedbackService.shared.selection()
                declutterDismissSignal += 1
                showTomorrowPreview = false
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                    Text("返回")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
            }
        } else {
            Button("关闭") {
                SensoryFeedbackService.shared.lightTap()
                declutterDismissSignal += 1
                dismiss()
            }
            .font(.system(size: 14.5, weight: .semibold))
            .foregroundColor(BotanicalTheme.textSecondary)
        }
    }

    private var dualChannelSwitcher: some View {
        HStack(spacing: 4) {
            ForEach(FusedNowChannel.allCases) { item in
                let isSelected = (channel == item)
                Button {
                    guard channel != item else { return }
                    SensoryFeedbackService.shared.selection()
                    declutterDismissSignal += 1
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        channel = item
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(item.rawValue)
                            .font(.system(size: 13.5, weight: isSelected ? .bold : .semibold))
                        Text(item == .now ? "做一件" : "理一件")
                            .font(.system(size: 10.5, weight: .medium))
                            .opacity(isSelected ? 0.9 : 0.7)
                    }
                    .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                    .padding(.horizontal, 11)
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
        if channel == .declutter && declutterScope == .plans && !showTomorrowPreview && planDeclutterMode == .due {
            Button {
                SensoryFeedbackService.shared.lightTap()
                declutterDismissSignal += 1
                showTomorrowPreview = true
            } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: "sunrise.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("明日盘")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
            }
        } else {
            Color.clear.frame(width: 44, height: 24)
        }
    }

    // MARK: - 双频道主体

    @ViewBuilder
    private var channelBodyContent: some View {
        if channel == .now {
            nowStageView
        } else {
            DeclutterWorkspaceView(
                scope: $declutterScope,
                mode: $planDeclutterMode,
                habitMode: $habitDeclutterMode,
                showTomorrowPreview: $showTomorrowPreview,
                includeCreatedToday: $includeCreatedToday,
                dismissInputsSignal: declutterDismissSignal,
                showCompactFilterStrip: true,
                onDismissStage: { dismiss() }
            )
        }
    }

    // MARK: - 「此刻」极简单卡舞台

    private var nowStageView: some View {
        let now = appState.smartNowAssessment
        let queue = appState.smartNextActionQueue()
        let safeIndex = min(currentIndex, max(0, queue.count - 1))
        let currentAction = queue[safeIndex]

        return ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 14) {
                nowLowStimStatusBar(now)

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

                Spacer(minLength: 8)

                nowSingleFocusCard(
                    action: currentAction,
                    index: safeIndex,
                    total: queue.count,
                    accent: moodAccent(now.mood)
                )
                .id(currentAction.id)
                .offset(y: cardDragOffsetY)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 16)),
                    removal: .opacity.combined(with: .offset(y: -16))
                ))
                .gesture(nowVerticalSwipeGesture(queueCount: queue.count))

                if queue.count > 1 {
                    nextCardPeekArc(accent: moodAccent(now.mood))
                }

                Spacer(minLength: 48)
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)

            bottomRightIconCluster
                .padding(.trailing, 18)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func nowLowStimStatusBar(_ now: SmartNowAssessment) -> some View {
        let accent = moodAccent(now.mood)
        return HStack(spacing: 7) {
            Image(systemName: now.mood.symbolName)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(accent)
            Text(now.headline)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(BotanicalTheme.surface.opacity(0.68))
        .clipShape(Capsule())
    }

    private func nowSingleFocusCard(
        action: SmartNextAction,
        index: Int,
        total: Int,
        accent: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            nowCardHeader(action: action, index: index, total: total)
            nowCardContent(action: action)
            nowCardPrimaryButton(action: action)
            if total > 1 {
                Button {
                    cycleCard(delta: 1, total: total)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("上/下滑切换 · 跳过不记错")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundColor(BotanicalTheme.textHint)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 28, tint: accent, interactive: false, shadowRadius: 12)
    }

    private func nowCardHeader(action: SmartNextAction, index: Int, total: Int) -> some View {
        HStack(spacing: 8) {
            Text(action.kind.actionLabel)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())

            Text("现在只做这一件")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)

            Spacer()

            if total > 1 {
                Text("\(index + 1)/\(total)")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textHint)
            }
        }
    }

    private func nowCardContent(action: SmartNextAction) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(action.title)
                .font(.system(size: 25, weight: .heavy, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if let step = action.tinyStep, !step.isEmpty, step != action.title {
                Text(step)
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(action.contextLine)
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
    }

    private func nowCardPrimaryButton(action: SmartNextAction) -> some View {
        Button {
            performAction(action)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: action.kind == .breathe ? "heart.circle.fill" : "seal.fill")
                    .font(.system(size: 14, weight: .bold))
                Text(action.kind == .breathe ? "缓一缓" : "就做这一下")
                    .font(.system(size: 15.5, weight: .bold))
            }
            .foregroundColor(BotanicalTheme.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(BotanicalTheme.primaryGradient)
            .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        .accessibilityIdentifier("smart_now_do_next_button")
    }

    private func nextCardPeekArc(accent: Color) -> some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(BotanicalTheme.surface.opacity(0.62))
            .frame(height: 16)
            .padding(.horizontal, 18)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(accent.opacity(0.18), lineWidth: 0.8)
                    .padding(.horizontal, 18)
            )
            .allowsHitTesting(false)
    }

    private func nowVerticalSwipeGesture(queueCount: Int) -> some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                guard queueCount > 1 else { return }
                cardDragOffsetY = value.translation.height * 0.36
            }
            .onEnded { value in
                guard queueCount > 1 else {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                        cardDragOffsetY = 0
                    }
                    return
                }
                let dy = value.translation.height
                if dy < -36 {
                    cycleCard(delta: 1, total: queueCount)
                } else if dy > 36 {
                    cycleCard(delta: -1, total: queueCount)
                } else {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
                        cardDragOffsetY = 0
                    }
                }
            }
    }

    private func cycleCard(delta: Int, total: Int) {
        guard total > 1 else { return }
        SensoryFeedbackService.shared.lightTap()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
            currentIndex = (currentIndex + delta + total) % total
            cardDragOffsetY = 0
        }
    }

    // MARK: - 右下 3 枚极简无框图标

    private var bottomRightIconCluster: some View {
        let now = appState.smartNowAssessment
        return HStack(spacing: 14) {
            framelessStageIcon(
                systemName: now.mood.symbolName,
                tint: moodAccent(now.mood),
                label: "调整此刻状态与护盾"
            ) {
                activeDrawer = .mood
            }

            framelessStageIcon(
                systemName: "scissors",
                tint: BotanicalTheme.primaryDark,
                label: "微调当前这一件"
            ) {
                activeDrawer = .tweak
            }

            framelessStageIcon(
                systemName: "ellipsis",
                tint: BotanicalTheme.textPrimary,
                label: "展开更多工具"
            ) {
                activeDrawer = .toolbox
            }
        }
    }

    private func framelessStageIcon(
        systemName: String,
        tint: Color,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 42, height: 42)
                .contentShape(Circle())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
        .accessibilityLabel(label)
    }

    // MARK: - 半屏抽屉与子弹窗路由

    @ViewBuilder
    private func drawerContent(_ kind: FusedNowDrawerKind) -> some View {
        let queue = appState.smartNextActionQueue()
        let safeIndex = min(currentIndex, max(0, queue.count - 1))
        let currentAction = queue[safeIndex]

        switch kind {
        case .mood:
            FusedNowMoodDrawer(
                onSelectFeeling: { feeling in
                    didTakeAction = true
                    appState.smartCheckIn(feeling)
                },
                onOpenRulesAndRecords: {
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        activeSubSheet = .settingsSmartNow
                    }
                },
                onOpenSelfCompassion: {
                    activeDrawer = nil
                    openSelfCompassion()
                },
                onOpenBirdVenting: {
                    activeDrawer = nil
                    openBirdVenting()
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
                    didTakeAction = true
                    let newCount = appState.smartNextActionQueue().count
                    if currentIndex >= newCount {
                        currentIndex = max(0, newCount - 1)
                    }
                    showStageFeedback(msg)
                }
            )
            .environmentObject(appState)

        case .toolbox:
            FusedNowToolboxDrawer(
                readyHabit: readyHabit,
                onOpenRootTool: { route in
                    activeDrawer = nil
                    openRootTool(route)
                },
                onOpenGrowth: { habit in
                    activeDrawer = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        activeSubSheet = .growth(habit)
                    }
                },
                onOpenTomorrowDesk: {
                    activeDrawer = nil
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        channel = .declutter
                        declutterScope = .plans
                        planDeclutterMode = .due
                        showTomorrowPreview = true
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
        case .tired: return BotanicalTheme.info
        }
    }

    private func performAction(_ action: SmartNextAction) {
        didTakeAction = true
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            Task { @MainActor in
                await appState.smartPerformNextAction(action)
            }
        }
    }

    private func openSelfCompassion() {
        didTakeAction = true
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.presentSelfCompassionBreak(step: 0)
        }
    }

    private func openBirdVenting() {
        didTakeAction = true
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.pendingBirdVentingDraft = nil
            appState.shouldPresentBirdVenting = true
        }
    }

    private func openRootTool(_ route: FoggToolSheetRoute) {
        didTakeAction = true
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
