import SwiftUI

/// 8 维智能反焦虑与自我关怀陪伴悬浮横幅（顶部非打断液态玻璃，支持拆小步 / 庆祝 / 软重启 / 三步自我关怀）
struct GentleCompanionFloatingBanner: View {
    let guidance: CompanionGuidance
    var birdRadar: BirdMoodRadarSnapshot? = nil
    var isRefreshingRadar: Bool = false
    var radarErrorMessage: String? = nil
    var isAiConfigured: Bool = false
    var onRefreshRadar: (() -> Void)? = nil
    let onShrinkPlan: (String) -> Void
    let onCelebrateSmallWin: (String?) -> Void
    var onOpenSoftReset: (() -> Void)? = nil
    var onOpenCompassionBreak: (() -> Void)? = nil
    let onDismiss: (CompanionDismissOutcome, Int64) -> Void

    private let autoExpireDuration: TimeInterval = 9.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isExpanded: Bool = false
    @State private var appearedAt: Date = Date()
    @State private var dragOffsetY: CGFloat = 0
    @State private var progressFraction: CGFloat = 1.0
    @State private var hasDismissed: Bool = false

    private var dwellMs: Int64 {
        Int64(max(0, Date().timeIntervalSince(appearedAt)) * 1000.0)
    }

    private var effectivePose: CanopyBirdPose {
        if let pose = birdRadar?.pose {
            return pose
        }
        switch guidance.kind {
        case .overloadAnxiety: return .tea
        case .needsShrinkStep: return .curious
        case .celebrateSmallWin: return .clap
        case .hesitationLoop, .selfCompassionBreak: return .breathe
        case .lateEveningUnload: return .nap
        case .highIntensityAffirm: return .blush
        case .gentleReturnSoftReset: return .sing
        }
    }

    private var effectiveStatusLabel: String {
        birdRadar?.statusLabel ?? guidance.badge
    }

    private var effectiveSourceBadge: String {
        birdRadar?.source.badgeText ?? "小圆雀观察 · 本地感知"
    }

    private var effectiveSubline: String {
        birdRadar?.whisper ?? guidance.subline
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isExpanded ? 11 : 7) {
            HStack(spacing: 11) {
                ZStack {
                    Circle()
                        .fill(BotanicalTheme.primarySoft)
                        .frame(width: 40, height: 40)
                        .overlay(Circle().stroke(BotanicalTheme.primary.opacity(0.24), lineWidth: 0.9))
                    Image(effectivePose.assetName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 32, height: 32)
                        .clipShape(Circle())
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 6) {
                        Text(guidance.headline)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(1)

                        Text(effectiveStatusLabel)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }

                    Text(effectiveSubline)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(isExpanded ? 2 : 1)

                    if isExpanded {
                        HStack(spacing: 6) {
                            Text(effectiveSourceBadge)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(
                                    birdRadar?.source == .aiPerception
                                        ? BotanicalTheme.primaryDark
                                        : BotanicalTheme.textHint
                                )

                            if isAiConfigured, let onRefreshRadar {
                                Button {
                                    SensoryFeedbackService.shared.lightTap()
                                    onRefreshRadar()
                                } label: {
                                    HStack(spacing: 3) {
                                        if isRefreshingRadar {
                                            ProgressView()
                                                .scaleEffect(0.6)
                                        } else {
                                            Image(systemName: "arrow.clockwise")
                                                .font(.system(size: 9.5, weight: .bold))
                                        }
                                        Text(isRefreshingRadar ? "感知中" : "AI 刷新")
                                            .font(.system(size: 10, weight: .bold))
                                    }
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(BotanicalTheme.primarySoft.opacity(0.9))
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                                .disabled(isRefreshingRadar)
                            }
                        }
                        .padding(.top, 1)
                    }
                }

                Spacer(minLength: 4)

                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .frame(width: 24, height: 24)
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    if let radarErrorMessage, !radarErrorMessage.isEmpty {
                        Text("AI 感知暂未成功：\(radarErrorMessage)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(BotanicalTheme.warning)
                    }

                    Text(guidance.message)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineSpacing(3.5)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 6) {
                        ForEach(guidance.suggestions, id: \.self) { tip in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(BotanicalTheme.primary.opacity(0.75))
                                    .frame(width: 5.5, height: 5.5)
                                Text(tip)
                                    .font(.system(size: 12.2, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(BotanicalTheme.surfaceMuted.opacity(0.92))
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                    }

                    HStack(spacing: 8) {
                        primaryActionButton

                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            finishDismiss(.dismissedAfterRead)
                        } label: {
                            Text("先收起")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9.5)
                                .background(BotanicalTheme.surfaceMuted.opacity(0.82))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            finishDismiss(.mutedByUser)
                        } label: {
                            Text("静音")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textHint)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 9.5)
                                .background(BotanicalTheme.surfaceMuted.opacity(0.65))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                GeometryReader { geo in
                    Capsule()
                        .fill(BotanicalTheme.primary.opacity(0.32))
                        .frame(width: max(0, geo.size.width * progressFraction), height: 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 2)
                .padding(.top, 1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, isExpanded ? 14 : 11)
        .modifier(
            LiquidGlassSurface(
                shape: RoundedRectangle(cornerRadius: 24, style: .continuous),
                tint: BotanicalTheme.primaryLight,
                interactive: true,
                shadowRadius: 14
            )
        )
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture {
            guard !isExpanded else { return }
            SensoryFeedbackService.shared.lightTap()
            withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch) {
                isExpanded = true
            }
        }
        .offset(y: dragOffsetY)
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { value in
                    let dy = value.translation.height
                    dragOffsetY = dy < 0 ? dy : dy * 0.16
                }
                .onEnded { value in
                    if value.translation.height <= -28 || value.predictedEndTranslation.height <= -60 {
                        SensoryFeedbackService.shared.lightTap()
                        let outcome: CompanionDismissOutcome = dwellMs >= GentleCompanionEngine.meaningfulDwellMs ? .dismissedAfterRead : .dismissedQuickly
                        finishDismiss(outcome)
                    } else {
                        withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.pressSpring) {
                            dragOffsetY = 0
                        }
                    }
                }
        )
        .onAppear {
            appearedAt = Date()
            if !reduceMotion {
                withAnimation(.linear(duration: autoExpireDuration)) {
                    progressFraction = 0
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + autoExpireDuration) {
                if !isExpanded && !hasDismissed {
                    finishDismiss(.autoExpired)
                }
            }
        }
    }

    private var effectivePrimaryIntent: CompanionPrimaryIntent {
        birdRadar?.primaryIntent ?? guidance.primaryIntent
    }

    private var effectiveTargetPlanId: String? {
        guidance.targetPlan?.id ?? birdRadar?.targetPlanId
    }

    private var effectiveActionTitle: String? {
        guard let title = birdRadar?.actionTitle.trimmingCharacters(in: .whitespacesAndNewlines),
              !title.isEmpty else {
            return nil
        }
        return title
    }

    @ViewBuilder
    private var primaryActionButton: some View {
        switch effectivePrimaryIntent {
        case .shrink:
            if let targetId = effectiveTargetPlanId {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    finishDismiss(.actedShrink)
                    onShrinkPlan(targetId)
                } label: {
                    Text(effectiveActionTitle ?? "帮我再拆小一步")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9.5)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            } else {
                celebratePrimaryButton
            }
        case .celebrate:
            celebratePrimaryButton
        case .breathe:
            Button {
                SensoryFeedbackService.shared.lightTap()
                finishDismiss(.acknowledged)
            } label: {
                Text(effectiveActionTitle ?? "好的，先松一口气")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9.5)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
        case .softReset:
            Button {
                SensoryFeedbackService.shared.lightTap()
                finishDismiss(.acknowledged)
                onOpenSoftReset?()
            } label: {
                Text(effectiveActionTitle ?? "打开零欠账软重启")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9.5)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
        case .compassionBreak:
            Button {
                SensoryFeedbackService.shared.lightTap()
                finishDismiss(.acknowledged)
                onOpenCompassionBreak?()
            } label: {
                Text(effectiveActionTitle ?? "开始 60 秒自我关怀")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9.5)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
        }
    }

    private var celebratePrimaryButton: some View {
        let label = (effectivePrimaryIntent == .celebrate ? effectiveActionTitle : nil)
            ?? (guidance.celebrateTitle != nil ? "为这件小事庆祝" : "肯定此刻在路上的自己")
        return Button {
            SensoryFeedbackService.shared.lightTap()
            finishDismiss(.actedCelebrate)
            onCelebrateSmallWin(guidance.celebrateTitle)
        } label: {
            Text(label)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(BotanicalTheme.onPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9.5)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
    }

    private func finishDismiss(_ outcome: CompanionDismissOutcome) {
        guard !hasDismissed else { return }
        hasDismissed = true
        onDismiss(outcome, dwellMs)
    }
}

/// 兼容旧版 StressSignalReason 悬浮轻提示条
struct GentleRelaxFloatingBanner: View {
    let reason: StressSignalReason
    let onDismiss: (RelaxationDismissOutcome) -> Void

    private static let simpleSuggestions: [String] = [
        "先喝一口温水，润润嗓子",
        "把肩膀沉下去，伸个大懒腰",
        "放下手机，看看窗外发呆 10 秒",
        "闭上眼睛，慢慢吐出一口长气",
        "站起来走两步，活动一下脖子",
        "松开紧咬的牙关，允许自己慢下来"
    ]

    private let autoExpireDuration: TimeInterval = 8.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isExpanded: Bool = false
    @State private var pickedSuggestions: [String] = []
    @State private var appearedAt: Date = Date()
    @State private var dragOffsetY: CGFloat = 0
    @State private var progressFraction: CGFloat = 1.0
    @State private var hasDismissed: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: isExpanded ? 12 : 8) {
            HStack(spacing: 11) {
                ZStack {
                    Circle()
                        .fill(BotanicalTheme.primarySoft)
                        .frame(width: 36, height: 36)
                        .overlay(Circle().stroke(BotanicalTheme.primary.opacity(0.24), lineWidth: 0.9))
                    Image(systemName: reason.symbolName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(reason.headline)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(1)
                        Text(reason.badgeText)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    if !isExpanded {
                        Text("轻点查看 10 秒舒缓小事 · 上滑即可收起")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    Text(reason.gentleMessage)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineSpacing(3.5)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: 6) {
                        ForEach(pickedSuggestions, id: \.self) { tip in
                            HStack(spacing: 8) {
                                Circle().fill(BotanicalTheme.primary.opacity(0.75)).frame(width: 5.5, height: 5.5)
                                Text(tip)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .background(BotanicalTheme.surfaceMuted.opacity(0.92))
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            finishDismiss(.acknowledged(dwellSeconds: max(0, Date().timeIntervalSince(appearedAt))))
                        } label: {
                            Text("好的，先松一口气")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(BotanicalTheme.onPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9.5)
                                .background(BotanicalTheme.primaryGradient)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            finishDismiss(.mutedByUser)
                        } label: {
                            Text("不再自动提醒")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9.5)
                                .background(BotanicalTheme.surfaceMuted.opacity(0.78))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                GeometryReader { geo in
                    Capsule()
                        .fill(BotanicalTheme.primary.opacity(0.32))
                        .frame(width: max(0, geo.size.width * progressFraction), height: 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 2)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, isExpanded ? 14 : 11)
        .modifier(
            LiquidGlassSurface(
                shape: RoundedRectangle(cornerRadius: 24, style: .continuous),
                tint: BotanicalTheme.primaryLight,
                interactive: true,
                shadowRadius: 14
            )
        )
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture {
            guard !isExpanded else { return }
            SensoryFeedbackService.shared.lightTap()
            withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch) {
                isExpanded = true
            }
        }
        .offset(y: dragOffsetY)
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { value in
                    dragOffsetY = value.translation.height < 0 ? value.translation.height : value.translation.height * 0.16
                }
                .onEnded { value in
                    if value.translation.height <= -28 || value.predictedEndTranslation.height <= -60 {
                        SensoryFeedbackService.shared.lightTap()
                        finishDismiss(.swipedAway(dwellSeconds: max(0, Date().timeIntervalSince(appearedAt))))
                    } else {
                        withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.pressSpring) {
                            dragOffsetY = 0
                        }
                    }
                }
        )
        .onAppear {
            appearedAt = Date()
            if pickedSuggestions.isEmpty {
                pickedSuggestions = Array(Self.simpleSuggestions.shuffled().prefix(2))
            }
            if !reduceMotion {
                withAnimation(.linear(duration: autoExpireDuration)) {
                    progressFraction = 0
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + autoExpireDuration) {
                if !isExpanded && !hasDismissed {
                    finishDismiss(.autoExpired)
                }
            }
        }
    }

    private func finishDismiss(_ outcome: RelaxationDismissOutcome) {
        guard !hasDismissed else { return }
        hasDismissed = true
        onDismiss(outcome)
    }
}

// MARK: - 第 7 维：欢迎回家 · 零欠账软重启卡

struct GentleReturnSoftResetCard: View {
    let gapDays: Int
    let stalePlanCount: Int
    let lightestPlan: PlanItem?
    let onArchiveStalePlans: () -> Int
    let onStartLightestPlan: (PlanItem) -> Void
    let onCelebrateReturn: () -> Void
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var archivedFeedback: String? = nil

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        ZStack {
            Color.black.opacity(isDark ? 0.68 : 0.42)
                .ignoresSafeArea()
                .onTapGesture {
                    SensoryFeedbackService.shared.lightTap()
                    onDismiss()
                }

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(BotanicalTheme.primarySoft)
                            .frame(width: 42, height: 42)
                        Image(systemName: "sunrise.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primary)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("欢迎回家 · 零欠账软重启")
                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text(gapDays >= 2 ? "隔了 \(gapDays) 天重新回来，成长树一片叶子都没少" : "随时都可以轻装重新出发")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }

                    Spacer()

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        onDismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(BotanicalTheme.surfaceMuted)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                Text("休息、忙碌或暂时停下，都从来不是失败。这里没有“断签惩罚”，也不需要补做任何旧账；所有习惯的累计次数与成长树都完好留着，断几天绝不归零——选一种今天最舒服的方式轻装上路就好。")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                if let msg = archivedFeedback {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(BotanicalTheme.primary)
                        Text(msg)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                VStack(spacing: 9) {
                    if stalePlanCount > 0 {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            let moved = onArchiveStalePlans()
                            withAnimation(BotanicalMotion.fluidSwitch) {
                                archivedFeedback = moved > 0 ? "已把 \(moved) 项停留较久的愿望轻柔收进归档，随时可还原" : "当前没有需要收纳的旧愿望"
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "archivebox.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.primary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("把 \(stalePlanCount) 项旧愿望先放进“以后再说”")
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundColor(BotanicalTheme.textPrimary)
                                    Text("给眼前腾出清爽留白，以后想做随时一键恢复")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textHint)
                            }
                            .padding(12)
                            .background(BotanicalTheme.surfaceMuted.opacity(0.92))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                    }

                    if let plan = lightestPlan {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            onStartLightestPlan(plan)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "leaf.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.primary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("只从这一件最轻的小事起步")
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundColor(BotanicalTheme.textPrimary)
                                    Text("「\(plan.name)」")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(BotanicalTheme.primaryDark)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textHint)
                            }
                            .padding(12)
                            .background(BotanicalTheme.primarySoft.opacity(0.65))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                    }

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        onCelebrateReturn()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "seal.fill")
                                .font(.system(size: 14, weight: .bold))
                            Text("先盖一枚「我回来了」温柔印章")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                        .shadow(color: BotanicalTheme.primaryGlow, radius: 10, y: 4)
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(BotanicalTheme.surfaceElevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(BotanicalTheme.borderStrong, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(isDark ? 0.52 : 0.22), radius: 24, y: 12)
            )
            .padding(.horizontal, 20)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_soft_reset")
        }
    }
}

// MARK: - 第 8 维：Kristin Neff 三步自我关怀互动安抚卡（60-90 秒，绝不虚构任何假在线人数）

struct SelfCompassionBreakCard: View {
    var initialStep: Int = 0
    let onCelebratePresence: (_ customFeelingTitle: String) -> Void
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stepIndex: Int
    @State private var selectedFeeling: String = "有点疲惫"
    @State private var selectedKindness: String = "慢一点也没关系，我已经很努力照顾今天的自己了"
    @State private var breathPhase: Bool = false

    private static let feelingChips: [String] = [
        "有点疲惫", "卡住不想动", "莫名紧绷", "担心做得不够", "电量见底", "只想安静歇会儿"
    ]

    private static let kindnessChoices: [String] = [
        "慢一点也没关系，我已经很努力照顾今天的自己了",
        "我不是考卷，不需要靠勾完清单来证明自己值得被爱",
        "像抱抱累坏的小孩那样抱抱自己：今天撑过来就很棒",
        "允许此刻只做零件事，先好好喘口气再说"
    ]

    init(
        initialStep: Int = 0,
        onCelebratePresence: @escaping (_ customFeelingTitle: String) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.initialStep = initialStep
        self.onCelebratePresence = onCelebratePresence
        self.onDismiss = onDismiss
        self._stepIndex = State(initialValue: max(0, min(2, initialStep)))
    }

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        ZStack {
            Color.black.opacity(isDark ? 0.70 : 0.44)
                .ignoresSafeArea()
                .onTapGesture {
                    SensoryFeedbackService.shared.lightTap()
                    onDismiss()
                }

            VStack(alignment: .leading, spacing: 15) {
                // 顶部标题与三步进度条
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(BotanicalTheme.signalSoft)
                            .frame(width: 40, height: 40)
                        Image(systemName: "heart.circle.fill")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(BotanicalTheme.signal)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("60 秒自我关怀小憩")
                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("第 \(stepIndex + 1) / 3 步 · \(stepSubtitle)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }

                    Spacer()

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        onDismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(BotanicalTheme.surfaceMuted)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                // 3 段式莫兰迪温柔步骤条
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { idx in
                        Capsule()
                            .fill(idx <= stepIndex ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                            .frame(height: 5)
                            .onTapGesture {
                                SensoryFeedbackService.shared.selection()
                                withAnimation(BotanicalMotion.fluidSwitch) {
                                    stepIndex = idx
                                }
                            }
                    }
                }

                // 三步内容体
                Group {
                    if stepIndex == 0 {
                        stepOneMindfulNaming
                    } else if stepIndex == 1 {
                        stepTwoCommonHumanity
                    } else {
                        stepThreeSelfKindness
                    }
                }
                .transition(.opacity)

                // 底部导航按钮
                HStack(spacing: 10) {
                    if stepIndex > 0 {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(BotanicalMotion.fluidSwitch) {
                                stepIndex -= 1
                            }
                        } label: {
                            Text("上一步")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .padding(.horizontal, 16)
                                .frame(height: 44)
                                .background(BotanicalTheme.surfaceMuted)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }

                    if stepIndex < 2 {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            withAnimation(BotanicalMotion.fluidSwitch) {
                                stepIndex += 1
                            }
                        } label: {
                            Text(stepIndex == 0 ? "看见了，继续下一步" : "跟着呼吸好了，去抱抱自己")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(BotanicalTheme.onPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(BotanicalTheme.primaryGradient)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                    } else {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            onCelebratePresence("在「\(selectedFeeling)」时温柔抱住了自己")
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "seal.fill")
                                    .font(.system(size: 13.5, weight: .bold))
                                Text("为这份温柔盖一枚印章")
                                    .font(.system(size: 14, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(BotanicalTheme.primaryGradient)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                    }
                }
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(BotanicalTheme.surfaceElevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(BotanicalTheme.borderStrong, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(isDark ? 0.56 : 0.24), radius: 26, y: 14)
            )
            .padding(.horizontal, 20)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_compassion")
        }
        .onAppear {
            if !reduceMotion && !UISnapshotLaunchConfig.isEnabled {
                withAnimation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true)) {
                    breathPhase = true
                }
            }
        }
    }

    private var stepSubtitle: String {
        switch stepIndex {
        case 0: return "正念命名 · 看见此刻"
        case 1: return "共通人性 · 卸下孤单"
        default: return "自我善待 · 抱抱内在小孩"
        }
    }

    private var stepOneMindfulNaming: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("第一步：先轻轻说出此刻的感受，不对它打分，也不急着赶走它。")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3.5)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 98), spacing: 8)], spacing: 8) {
                ForEach(Self.feelingChips, id: \.self) { chip in
                    let selected = selectedFeeling == chip
                    Button {
                        SensoryFeedbackService.shared.selection()
                        selectedFeeling = chip
                    } label: {
                        Text(chip)
                            .font(.system(size: 12.5, weight: selected ? .bold : .medium))
                            .foregroundColor(selected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(selected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
            }

            Text("在心里轻轻默念一句：「此刻我确实感到\(selectedFeeling)，这是真实发生的感受。」")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.primarySoft.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var stepTwoCommonHumanity: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(BotanicalTheme.primary.opacity(breathPhase ? 0.18 : 0.08))
                    .frame(width: 96, height: 96)
                    .scaleEffect(reduceMotion ? 1.0 : (breathPhase ? 1.14 : 0.88))

                Circle()
                    .stroke(BotanicalTheme.primary.opacity(0.42), lineWidth: 1.5)
                    .frame(width: 68, height: 68)
                    .scaleEffect(reduceMotion ? 1.0 : (breathPhase ? 1.08 : 0.92))

                Text(breathPhase ? "缓缓呼气" : "轻柔吸气")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }
            .padding(.top, 4)

            Text("起伏、卡顿与低电量，本来就是每个人作为真实人类都会经历的天气。")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .multilineTextAlignment(.center)
                .lineSpacing(3.5)

            Text("你并不是因为「不够自律」才感到\(selectedFeeling)。把双手交叠轻放在胸口，跟着上方光环做两次 4 秒慢呼吸，告诉自己：此刻停下来照顾情绪，完全合理。")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity)
    }

    private var stepThreeSelfKindness: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("第三步：如果最好的朋友或一个小朋友此刻感到\(selectedFeeling)，你会对他说哪一句？现在把这句话送给自己。")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3.5)

            VStack(spacing: 7) {
                ForEach(Self.kindnessChoices, id: \.self) { line in
                    let chosen = selectedKindness == line
                    Button {
                        SensoryFeedbackService.shared.selection()
                        selectedKindness = line
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(chosen ? BotanicalTheme.primary : BotanicalTheme.textHint)
                            Text(line)
                                .font(.system(size: 12.5, weight: chosen ? .bold : .medium))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .background(chosen ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted.opacity(0.85))
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
