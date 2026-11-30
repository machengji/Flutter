import SwiftUI

/// 1. 底部温和半屏压力觉察卡片（约占 40% 高度，每天最多静默浮现 1 次）
struct StressCheckBottomSheet: View {
    let reason: StressSignalReason
    let onStartRelax: () -> Void
    let onDismissRelaxed: () -> Void

    @State private var haloBreathing: Bool = false

    var body: some View {
        VStack(spacing: 18) {
            // 顶部极轻呼吸光点与徽章
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(BotanicalTheme.primary.opacity(haloBreathing ? 0.18 : 0.08))
                        .frame(width: 56, height: 56)
                        .scaleEffect(haloBreathing ? 1.12 : 0.92)

                    Circle()
                        .fill(BotanicalTheme.primarySoft.opacity(0.92))
                        .frame(width: 42, height: 42)
                        .overlay(
                            Image(systemName: "wind")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                        )
                }
                .animation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true), value: haloBreathing)

                Text(reason.badgeText)
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.2)
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.primary.opacity(0.10))
                    .clipShape(Capsule())
            }
            .padding(.top, 10)

            // 贴心标题与零说教安抚话语
            VStack(spacing: 8) {
                Text(reason.headline)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Text(reason.gentleMessage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4.5)
                    .padding(.horizontal, 12)
            }

            Spacer(minLength: 4)

            // 双零压选择按钮
            VStack(spacing: 10) {
                Button {
                    SensoryFeedbackService.shared.glassSwitchSnap()
                    onStartRelax()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 14, weight: .semibold))
                        Text("先松一口气")
                            .font(.system(size: 15.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: BotanicalTheme.primary.opacity(0.22), radius: 10, y: 4)
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    onDismissRelaxed()
                } label: {
                    Text("我现在挺轻松，直接看看")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xF7FAF7), Color(hex: 0xEEF5F0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .onAppear {
            haloBreathing = true
        }
    }
}

/// 2. 全屏 3 轮生理叹息呼吸松弛引导（吸气 4s → 轻补吸 1s → 缓慢长呼 6s + 同步 CoreHaptics 呼吸柔波）
struct RelaxBreathingOverlay: View {
    let onFinishNormal: () -> Void
    let onEnterSingleTaskMode: () -> Void

    private enum BreathPhase {
        case inhale
        case topUpInhale
        case exhale

        var title: String {
            switch self {
            case .inhale: return "慢慢吸气"
            case .topUpInhale: return "再轻吸一小口"
            case .exhale: return "缓缓吐出长气"
            }
        }

        var duration: TimeInterval {
            switch self {
            case .inhale: return 4.0
            case .topUpInhale: return 1.0
            case .exhale: return 6.0
            }
        }
    }

    private static let bodyCues: [String] = [
        "把肩膀慢慢沉下去",
        "松开紧咬的牙关",
        "此刻，什么都可以不做"
    ]

    private let totalRounds: Int = 3

    @State private var currentRound: Int = 1
    @State private var phase: BreathPhase = .inhale
    @State private var orbScale: CGFloat = 0.72
    @State private var isCompleted: Bool = false
    @State private var breathTask: Task<Void, Never>? = nil

    var body: some View {
        ZStack {
            // 全屏森系晨雾暖白渐变底
            LinearGradient(
                colors: [
                    Color(hex: 0xEAF3EC),
                    Color(hex: 0xF5F7F2),
                    Color(hex: 0xF9F5EB)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // 顶部轻退出按钮与轮次指示
                HStack {
                    if !isCompleted {
                        Text("第 \(currentRound) / \(totalRounds) 轮呼吸")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundColor(BotanicalTheme.primaryDark.opacity(0.75))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.65))
                            .clipShape(Capsule())
                    }
                    Spacer()
                    Button {
                        stopBreathingLoop()
                        SensoryFeedbackService.shared.lightTap()
                        onFinishNormal()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.72))
                            .clipShape(Circle())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)

                Spacer()

                if isCompleted {
                    completedChoiceView
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else {
                    breathingStageView
                        .transition(.opacity)
                }

                Spacer()

                if !isCompleted {
                    Button {
                        stopBreathingLoop()
                        SensoryFeedbackService.shared.lightTap()
                        withAnimation(.easeInOut(duration: 0.35)) {
                            isCompleted = true
                        }
                    } label: {
                        Text("我已经放松下来了")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary.opacity(0.85))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                    }
                    .padding(.bottom, 28)
                }
            }
        }
        .onAppear {
            startBreathingLoop()
        }
        .onDisappear {
            stopBreathingLoop()
        }
    }

    private var breathingStageView: some View {
        VStack(spacing: 34) {
            // 多层森系呼吸柔光环
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(hex: 0xA8D5B5).opacity(0.32),
                                Color(hex: 0xA8D5B5).opacity(0.0)
                            ],
                            center: .center,
                            startRadius: 24,
                            endRadius: 136
                        )
                    )
                    .frame(width: 272, height: 272)
                    .scaleEffect(orbScale * 1.12)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(hex: 0xD8EFE0).opacity(0.88),
                                Color(hex: 0x8BC49E).opacity(0.45)
                            ],
                            center: .center,
                            startRadius: 12,
                            endRadius: 96
                        )
                    )
                    .frame(width: 186, height: 186)
                    .scaleEffect(orbScale)
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.75), lineWidth: 1.2)
                            .scaleEffect(orbScale)
                    )

                VStack(spacing: 6) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundColor(BotanicalTheme.primaryDark.opacity(0.85))
                    Text(phase.title)
                        .font(.system(size: 17, weight: .bold, design: .serif))
                        .foregroundColor(Color(hex: 0x1D3B2C))
                }
            }

            // 极简躯体松弛微提示
            VStack(spacing: 8) {
                Text(Self.bodyCues[(currentRound - 1) % Self.bodyCues.count])
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundColor(Color(hex: 0x1E3328))
                    .multilineTextAlignment(.center)
                    .id("cue-\(currentRound)")
                    .transition(.opacity)

                Text("闭上眼跟着掌心的轻震，顺着呼吸慢慢来")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            .padding(.horizontal, 32)
        }
    }

    private var completedChoiceView: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle()
                    .fill(BotanicalTheme.primary.opacity(0.12))
                    .frame(width: 82, height: 82)
                Image(systemName: "leaf.circle.fill")
                    .font(.system(size: 42))
                    .foregroundColor(BotanicalTheme.primary)
            }

            VStack(spacing: 10) {
                Text("此刻轻盈多了")
                    .font(.system(size: 23, weight: .bold, design: .serif))
                    .foregroundColor(Color(hex: 0x1E3328))

                Text("如果面对长长的待办列表仍有压力，\n可以开启「减压单任务模式」，今天只看一件最小的事。")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(5)
                    .padding(.horizontal, 28)
            }

            VStack(spacing: 12) {
                Button {
                    SensoryFeedbackService.shared.glassSwitchSnap()
                    onEnterSingleTaskMode()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "scope")
                            .font(.system(size: 15, weight: .semibold))
                        Text("开启减压单任务模式")
                            .font(.system(size: 15.5, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: BotanicalTheme.primary.opacity(0.24), radius: 12, y: 5)
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    onFinishNormal()
                } label: {
                    Text("舒服多了，回到完整列表")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(Color.white.opacity(0.78))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(BotanicalTheme.border.opacity(0.8), lineWidth: 0.9)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            }
            .padding(.horizontal, 28)
            .padding(.top, 6)
        }
    }

    private func startBreathingLoop() {
        stopBreathingLoop()
        SensoryFeedbackService.shared.warmUpHapticEngine()
        breathTask = Task { @MainActor in
            for round in 1...totalRounds {
                if Task.isCancelled { return }
                withAnimation(.easeInOut(duration: 0.35)) {
                    currentRound = round
                }

                // 1. 慢慢吸气 (4s)
                phase = .inhale
                SensoryFeedbackService.shared.playBreathPhaseHaptic(isInhale: true)
                withAnimation(.easeInOut(duration: BreathPhase.inhale.duration)) {
                    orbScale = 1.04
                }
                try? await Task.sleep(nanoseconds: UInt64(BreathPhase.inhale.duration * 1_000_000_000))
                if Task.isCancelled { return }

                // 2. 生理叹息轻补吸一小口 (1s)
                phase = .topUpInhale
                SensoryFeedbackService.shared.playBreathPhaseHaptic(isInhale: true)
                withAnimation(.easeOut(duration: BreathPhase.topUpInhale.duration)) {
                    orbScale = 1.15
                }
                try? await Task.sleep(nanoseconds: UInt64(BreathPhase.topUpInhale.duration * 1_000_000_000))
                if Task.isCancelled { return }

                // 3. 缓缓长呼 (6s)
                phase = .exhale
                SensoryFeedbackService.shared.playBreathPhaseHaptic(isInhale: false)
                withAnimation(.easeInOut(duration: BreathPhase.exhale.duration)) {
                    orbScale = 0.72
                }
                try? await Task.sleep(nanoseconds: UInt64(BreathPhase.exhale.duration * 1_000_000_000))
                if Task.isCancelled { return }
            }

            SensoryFeedbackService.shared.glassSwitchSnap()
            withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                isCompleted = true
            }
        }
    }

    private func stopBreathingLoop() {
        breathTask?.cancel()
        breathTask = nil
    }
}

/// 3. 减压单任务聚焦视图：暂时隐藏长列表，只留 1 件最小最轻松的微行动
struct DecompressionSingleTaskView: View {
    let onExitDecompression: () -> Void
    let onOpenBreathingAgain: () -> Void

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var candidateOffset: Int = 0

    private enum GentleCandidate: Identifiable {
        case habit(HabitItem)
        case plan(PlanItem)

        var id: String {
            switch self {
            case .habit(let h): return "habit-\(h.id)"
            case .plan(let p): return "plan-\(p.id)"
            }
        }

        var kindBadge: String {
            switch self {
            case .habit: return "轻微习惯"
            case .plan: return "最小微步"
            }
        }

        var title: String {
            switch self {
            case .habit(let h): return h.name
            case .plan(let p): return p.name
            }
        }

        var subtitle: String {
            switch self {
            case .habit(let h):
                let c = h.todayCheckCount()
                return c == 0 ? "今天做 1 分钟就足够了，做完再盖章" : "今天已完成 \(c) 次，想再轻推一下也可以"
            case .plan:
                return "不需要一次做完所有事，只把眼前这一小步点亮就好"
            }
        }
    }

    private var candidates: [GentleCandidate] {
        var list: [GentleCandidate] = []
        // 优先挑选今日尚未打卡的活跃微习惯（门槛最低）
        let uncheckedHabits = appState.activeHabits.filter { $0.todayCheckCount() == 0 }
        list.append(contentsOf: uncheckedHabits.map { .habit($0) })
        // 其次挑选进行中的最轻愿望/子任务
        list.append(contentsOf: appState.ongoingPlans.map { .plan($0) })
        // 若都已打卡，也允许再轻点已有活跃习惯
        if list.isEmpty {
            list.append(contentsOf: appState.activeHabits.map { .habit($0) })
        }
        return list
    }

    private var currentCandidate: GentleCandidate? {
        let all = candidates
        guard !all.isEmpty else { return nil }
        return all[abs(candidateOffset) % all.count]
    }

    var body: some View {
        VStack(spacing: 18) {
            // 顶部减压状态栏与一键恢复按钮
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)
                    Text("减压单任务模式")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft.opacity(0.85))
                .clipShape(Capsule())

                Spacer()

                Button {
                    SensoryFeedbackService.shared.glassSwitchSnap()
                    onExitDecompression()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("恢复完整列表")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.75))
                    .overlay(
                        Capsule()
                            .stroke(BotanicalTheme.border.opacity(0.75), lineWidth: 0.8)
                    )
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)

            Spacer(minLength: 10)

            if let item = currentCandidate {
                VStack(spacing: 18) {
                    Text(item.kindBadge)
                        .font(.system(size: 11.5, weight: .bold))
                        .tracking(1.2)
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.primary.opacity(0.10))
                        .clipShape(Capsule())

                    Text(item.title)
                        .font(.system(size: 24, weight: .bold, design: .serif))
                        .foregroundColor(Color(hex: 0x1E3328))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .padding(.horizontal, 12)

                    Text(item.subtitle)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .padding(.horizontal, 16)

                    Button {
                        SensoryFeedbackService.shared.glassSwitchSnap()
                        Task {
                            switch item {
                            case .habit(let h):
                                await appState.checkHabit(id: h.id, isPro: proStore.isPro)
                            case .plan(let p):
                                await appState.togglePlanStatus(id: p.id, isPro: proStore.isPro)
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("完成这一小步")
                                .font(.system(size: 16, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: BotanicalTheme.primary.opacity(0.24), radius: 10, y: 4)
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                    .padding(.top, 6)

                    if candidates.count > 1 {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                                candidateOffset += 1
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 12, weight: .semibold))
                                Text("换一件更轻的")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 28)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Color(hex: 0xFAF6EE).opacity(0.95))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.92), lineWidth: 1.2)
                )
                .shadow(color: BotanicalTheme.primary.opacity(0.10), radius: 22, y: 10)
                .padding(.horizontal, 22)
            } else {
                VStack(spacing: 14) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 36))
                        .foregroundColor(BotanicalTheme.primary)
                    Text("此刻没有必须完成的事")
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundColor(Color(hex: 0x1E3328))
                    Text("去喝口温水、看看窗外，安心休息就是最好的微行动。")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
                .padding(.vertical, 36)
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                onOpenBreathingAgain()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "wind")
                        .font(.system(size: 12.5, weight: .semibold))
                    Text("再做 3 轮慢呼吸")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(BotanicalTheme.primaryDark.opacity(0.82))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.62))
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

            Spacer(minLength: 96)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
