import SwiftUI

/// 6 维智能反焦虑温柔陪伴悬浮横幅（顶部非打断液态玻璃，支持一键拆小步 / 温柔庆祝 / 自动降频闭环）
struct GentleCompanionFloatingBanner: View {
    let guidance: CompanionGuidance
    let onShrinkPlan: (String) -> Void
    let onCelebrateSmallWin: (String?) -> Void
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

    var body: some View {
        VStack(alignment: .leading, spacing: isExpanded ? 11 : 7) {
            HStack(spacing: 11) {
                ZStack {
                    Circle()
                        .fill(BotanicalTheme.primarySoft)
                        .frame(width: 36, height: 36)
                        .overlay(Circle().stroke(BotanicalTheme.primary.opacity(0.24), lineWidth: 0.9))
                    Image(systemName: guidance.kind.symbolName)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(guidance.headline)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(1)

                        Text(guidance.badge)
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }

                    if !isExpanded {
                        Text(guidance.subline)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineLimit(1)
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

    @ViewBuilder
    private var primaryActionButton: some View {
        switch guidance.primaryIntent {
        case .shrink:
            if let tp = guidance.targetPlan {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    finishDismiss(.actedShrink)
                    onShrinkPlan(tp.id)
                } label: {
                    Text("帮我再拆小一步")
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
                Text("好的，先松一口气")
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
        Button {
            SensoryFeedbackService.shared.lightTap()
            finishDismiss(.actedCelebrate)
            onCelebrateSmallWin(guidance.celebrateTitle)
        } label: {
            Text(guidance.celebrateTitle != nil ? "为这件小事庆祝" : "肯定此刻在路上的自己")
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
