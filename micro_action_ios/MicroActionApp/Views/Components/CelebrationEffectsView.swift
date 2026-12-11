import SwiftUI
import UIKit

/// 0.72 秒视触三感合一蓄力共振按钮（兼容 Reduce Motion，无旧星芒/旧贴图）
struct ChargeToShineButton: View {
    let label: String
    var chargingLabel: String = "正在共振..."
    var completedLabel: String = "已记下此刻"
    var allowQuickTapClose: Bool = false
    var accentColor: Color = BotanicalTheme.primary
    var secondaryAccentColor: Color? = nil
    var borderColor: Color = Color.white.opacity(0.28)
    var textColor: Color = .white
    var chargingTextColor: Color = .white
    var onChargeTick: ((Double) -> Void)? = nil
    let onCharged: () -> Void
    var onQuickTap: (() -> Void)? = nil
    var onPressEnd: (() -> Void)? = nil
    var onShortPressHint: (() -> Void)? = nil
    var useOrbPulse: Bool = false

    private let chargeDuration: TimeInterval = SensoryFeedbackService.standardResonanceDuration

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fillProgress: CGFloat = 0
    @State private var isPressing: Bool = false
    @State private var completedOnce: Bool = false
    @State private var pressStartDate: Date? = nil
    @State private var chargeWorkItem: DispatchWorkItem? = nil
    @State private var burstRingScale: CGFloat = 1.0
    @State private var burstRingOpacity: Double = 0.0
    @State private var isIdleBreathing: Bool = false

    var body: some View {
        TimelineView(.animation(paused: !isPressing || reduceMotion)) { timeline in
            let elapsed = isPressing ? max(0, timeline.date.timeIntervalSince(pressStartDate ?? timeline.date)) : 0
            let progress = isPressing ? min(1.0, elapsed / chargeDuration) : (completedOnce ? 1.0 : 0.0)
            let sprintRatio = (isPressing && !reduceMotion) ? pow(max(0.0, (progress - 0.65) / 0.35), 1.2) : 0.0
            let dx = (isPressing && !reduceMotion) ? CGFloat(sin(elapsed * 110.0) * 1.8 * sprintRatio) : 0
            let dy = (isPressing && !reduceMotion) ? CGFloat(cos(elapsed * 126.0) * 1.4 * sprintRatio) : 0

            Group {
                if useOrbPulse {
                    orbPulseBody(elapsed: elapsed, progress: progress, dx: dx, dy: dy)
                } else {
                    capsuleBody(progress: progress, dx: dx, dy: dy)
                }
            }
            .onChange(of: progress) { newProgress in
                if isPressing {
                    onChargeTick?(newProgress)
                }
            }
        }
        .frame(height: useOrbPulse ? 94 : 48)
        .onAppear {
            SensoryFeedbackService.shared.warmUpHapticEngine()
            if useOrbPulse && !reduceMotion && !UISnapshotLaunchConfig.isEnabled {
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    isIdleBreathing = true
                }
            }
        }
        .onDisappear {
            cancelScheduledCharge()
            SensoryFeedbackService.shared.stopContinuousChargeHaptic()
            isPressing = false
        }
    }

    @ViewBuilder
    private func orbPulseBody(elapsed: TimeInterval, progress: Double, dx: CGFloat, dy: CGFloat) -> some View {
        let bloomOpacity = completedOnce ? 1.0 : (isPressing ? min(1.0, progress * 1.1) : 0.0)

        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(hex: 0xDFC28C).opacity(isIdleBreathing ? 0.28 : 0.10),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 24,
                        endRadius: 54
                    )
                )
                .frame(width: 108, height: 108)
                .scaleEffect(isIdleBreathing ? 1.06 : 0.94)
                .opacity(isPressing || completedOnce ? 0 : 1)
                .allowsHitTesting(false)

            if isPressing && !reduceMotion {
                ForEach(0..<2, id: \.self) { idx in
                    let wavePhase = (elapsed * 1.35 + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1.0)
                    let ringAlpha = sin(wavePhase * .pi) * (0.36 + 0.30 * progress)
                    Circle()
                        .stroke(Color(hex: 0xEBD9B0).opacity(ringAlpha), lineWidth: 3.2 * (1.0 - wavePhase * 0.5))
                        .frame(width: 86, height: 86)
                        .scaleEffect(1.0 + wavePhase * 0.52)
                        .allowsHitTesting(false)
                }
            }

            if burstRingOpacity > 0.001 {
                Circle()
                    .stroke(Color(hex: 0xEBD9B0), lineWidth: 3.6)
                    .frame(width: 88, height: 88)
                    .scaleEffect(burstRingScale * 1.2)
                    .opacity(burstRingOpacity)
                    .allowsHitTesting(false)
            }

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(hex: 0x2F6E4E).opacity(0.16),
                                Color(hex: 0xDFC28C).opacity(0.08)
                            ],
                            center: .center,
                            startRadius: 8,
                            endRadius: 43
                        )
                    )
                    .frame(width: 86, height: 86)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                Color(hex: 0x2D6A4F).opacity(0.45),
                                style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])
                            )
                    )

                Image("CanopyBirdStamp")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 64, height: 64)
                    .opacity(1.0 - bloomOpacity * 0.88)

                Image("CanopyBirdCheer")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 68, height: 68)
                    .opacity(bloomOpacity)
                    .scaleEffect(0.92 + 0.10 * bloomOpacity)
            }
            .shadow(color: Color.black.opacity(0.16), radius: isPressing ? 12 : 6, y: 3)
            .scaleEffect(completedOnce ? 1.05 : (isPressing ? 0.95 : 1.0))
            .offset(x: dx, y: dy)
            .overlay {
                TouchDownControlOverlay(
                    onTouchDown: {
                        guard !isPressing, !completedOnce else { return }
                        beginPress()
                    },
                    onTouchUp: {
                        guard isPressing else { return }
                        endPress()
                    }
                )
            }
            .contentShape(Circle())
        }
        .frame(width: 90, height: 86)
    }

    @ViewBuilder
    private func capsuleBody(progress: Double, dx: CGFloat, dy: CGFloat) -> some View {
        GeometryReader { geo in
            ZStack {
                if burstRingOpacity > 0.001 {
                    Capsule()
                        .stroke(Color(hex: 0xDFC28C), lineWidth: 2.0)
                        .scaleEffect(x: burstRingScale, y: 1.0 + (burstRingScale - 1.0) * 1.5)
                        .opacity(burstRingOpacity)
                }

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [accentColor, secondaryAccentColor ?? accentColor.opacity(0.86)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                HStack(spacing: 0) {
                    LinearGradient(
                        colors: [Color(hex: 0xF0D9B5).opacity(0.60), Color(hex: 0xDFC28C).opacity(0.75)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * fillProgress)
                    Spacer(minLength: 0)
                }
                .clipShape(Capsule())
                .opacity(fillProgress > 0.001 ? 1.0 : 0.0)

                HStack(spacing: 7) {
                    Image(systemName: completedOnce ? "checkmark.circle.fill" : (isPressing ? "leaf.fill" : "leaf"))
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(isPressing || completedOnce ? chargingTextColor : textColor)

                    Text(completedOnce ? completedLabel : (isPressing ? chargingLabel : label))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(isPressing || completedOnce ? chargingTextColor : textColor)
                        .lineLimit(1)
                }
                .padding(.horizontal, 18)
            }
            .overlay(
                Capsule()
                    .stroke(
                        isPressing || completedOnce ? Color(hex: 0xDFC28C).opacity(0.85) : borderColor,
                        lineWidth: 1.15
                    )
            )
            .shadow(color: accentColor.opacity(0.16), radius: isPressing ? 10 : 5, y: 2.5)
            .scaleEffect(completedOnce ? 1.03 : (isPressing ? 0.97 : 1.0))
            .offset(x: dx, y: dy)
            .animation(reduceMotion ? .none : .spring(response: 0.22, dampingFraction: 0.72), value: isPressing)
            .overlay {
                TouchDownControlOverlay(
                    onTouchDown: {
                        guard !isPressing, !completedOnce else { return }
                        beginPress()
                    },
                    onTouchUp: {
                        guard isPressing else { return }
                        endPress()
                    }
                )
            }
            .contentShape(Capsule())
        }
    }

    private func beginPress() {
        if reduceMotion {
            completedOnce = true
            fillProgress = 1.0
            onCharged()
            if !allowQuickTapClose {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    completedOnce = false
                    fillProgress = 0
                }
            }
            return
        }

        isPressing = true
        pressStartDate = Date()
        burstRingScale = 1.0
        burstRingOpacity = 0.0
        SensoryFeedbackService.shared.startContinuousChargeHaptic(duration: chargeDuration)
        onChargeTick?(0.02)

        withAnimation(.linear(duration: chargeDuration)) {
            fillProgress = 1.0
        }

        let item = DispatchWorkItem {
            guard isPressing, !completedOnce else { return }
            isPressing = false
            completedOnce = true
            SensoryFeedbackService.shared.stopContinuousChargeHaptic()

            burstRingScale = 1.0
            burstRingOpacity = 0.68
            withAnimation(.easeOut(duration: 0.42)) {
                burstRingScale = 1.22
                burstRingOpacity = 0.0
            }

            onCharged()
            if !allowQuickTapClose {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.60) {
                    withAnimation(.easeOut(duration: 0.20)) {
                        completedOnce = false
                        fillProgress = 0
                    }
                }
            }
        }
        chargeWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + chargeDuration, execute: item)
    }

    private func endPress() {
        cancelScheduledCharge()
        isPressing = false
        onPressEnd?()
        guard !completedOnce else {
            SensoryFeedbackService.shared.stopContinuousChargeHaptic()
            return
        }

        let heldMs = Date().timeIntervalSince(pressStartDate ?? Date()) * 1000.0
        if allowQuickTapClose && heldMs < 240 {
            SensoryFeedbackService.shared.stopContinuousChargeHaptic()
            withAnimation(.easeOut(duration: 0.12)) { fillProgress = 0 }
            onQuickTap?()
            return
        }

        SensoryFeedbackService.shared.cancelChargeHaptic()
        if !allowQuickTapClose && heldMs < 650 {
            onShortPressHint?()
        }
        withAnimation(.easeOut(duration: 0.18)) {
            fillProgress = 0
        }
    }

    private func cancelScheduledCharge() {
        chargeWorkItem?.cancel()
        chargeWorkItem = nil
    }
}

private struct TouchDownControlOverlay: UIViewRepresentable {
    let onTouchDown: () -> Void
    let onTouchUp: () -> Void

    func makeUIView(context: Context) -> TouchDetectorView {
        let v = TouchDetectorView()
        v.backgroundColor = .clear
        v.isMultipleTouchEnabled = false
        v.onTouchDown = onTouchDown
        v.onTouchUp = onTouchUp
        return v
    }

    func updateUIView(_ uiView: TouchDetectorView, context: Context) {
        uiView.onTouchDown = onTouchDown
        uiView.onTouchUp = onTouchUp
    }

    final class TouchDetectorView: UIView {
        var onTouchDown: (() -> Void)?
        var onTouchUp: (() -> Void)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesBegan(touches, with: event)
            onTouchDown?()
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesEnded(touches, with: event)
            onTouchUp?()
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesCancelled(touches, with: event)
            onTouchUp?()
        }
    }
}

/// 纯植物莫兰迪花瓣与暖金双波涟漪绽放层（零五角星、零星芒、Canvas 120Hz 原生渲染，兼容 Reduce Motion）
struct BotanicalPetalDewBurstLayer: View {
    let burstId: Int
    var isGrand: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burstStart: Date? = nil
    @State private var activeSeed: Int = 0
    @State private var petals: [MorandiPetalSpec] = []

    private static let palette: [Color] = [
        Color(hex: 0xE6B89C),
        Color(hex: 0x9BC1A5),
        Color(hex: 0xDFC28C),
        Color(hex: 0xE9C8B8),
        Color(hex: 0x7FA88C),
        Color(hex: 0xF0D9B5)
    ]

    private struct MorandiPetalSpec {
        let angle: Double
        let distance: Double
        let w: CGFloat
        let h: CGFloat
        let rot: Double
        let spinSpeed: Double
        let delay: Double
        let isDewHighlight: Bool
        let color: Color
    }

    var body: some View {
        Group {
            if let start = burstStart, !reduceMotion, !UISnapshotLaunchConfig.isEnabled {
                TimelineView(.animation) { timeline in
                    let elapsed = max(0, timeline.date.timeIntervalSince(start))
                    let totalDur: Double = isGrand ? 1.28 : 0.92
                    if elapsed < totalDur {
                        Canvas { ctx, size in
                            let cx = size.width * 0.5
                            let cy = size.height * (isGrand ? 0.48 : 0.34)

                            // 三圈柔波涟漪
                            for ringIdx in 0..<3 {
                                let localT = max(0, elapsed - Double(ringIdx) * 0.09)
                                let u = min(1.0, localT / 0.78)
                                if localT > 0 && u < 1.0 {
                                    let ease = 1.0 - pow(1.0 - u, 3.0)
                                    let maxR = ringIdx == 0 ? 152.0 : (ringIdx == 1 ? 120.0 : 88.0)
                                    let r = 18.0 + ease * maxR
                                    let alpha = (1.0 - u) * (ringIdx == 0 ? 0.48 : 0.30)
                                    let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                                    let strokeColor = ringIdx == 1 ? Color(hex: 0x8DBAA0) : Color(hex: 0xDFC28C)
                                    ctx.stroke(Path(ellipseIn: rect), with: .color(strokeColor.opacity(alpha)), lineWidth: 1.7)
                                }
                            }

                            // 40 / 26 粒双速立体莫兰迪花瓣与露珠自然飘散
                            for p in petals {
                                let localT = max(0, elapsed - p.delay)
                                let u = min(1.0, localT / (totalDur - p.delay))
                                guard localT > 0 && u < 1.0 else { continue }
                                let ease = p.isDewHighlight ? (1.0 - pow(1.0 - u, 2.2)) : (1.0 - pow(1.0 - u, 3.0))
                                let flutter = p.isDewHighlight ? 0.0 : sin(u * .pi * 2.5) * 6.5
                                let dx = cos(p.angle) * p.distance * ease + flutter
                                let dy = sin(p.angle) * p.distance * 0.86 * ease - (p.isDewHighlight ? 22.0 : 16.0) * (1.0 - u) + 38.0 * u * u
                                let alpha = u < 0.14 ? (u / 0.14) : max(0, 1.0 - (u - 0.14) / 0.86)
                                let flipScale = p.isDewHighlight ? 1.0 : max(0.28, abs(cos(u * .pi * p.spinSpeed)))

                                var copy = ctx
                                copy.translateBy(x: cx + dx, y: cy + dy)
                                copy.rotate(by: .degrees(p.rot * u))
                                copy.scaleBy(x: 1.0, y: flipScale)
                                let rect = CGRect(x: -p.w * 0.5, y: -p.h * 0.5, width: p.w, height: p.h)
                                copy.fill(Path(ellipseIn: rect), with: .color(p.color.opacity(alpha)))
                            }
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: burstId) { newId in
            guard newId > 0, !reduceMotion else { return }
            spawn(seed: newId)
        }
        .onAppear {
            if burstId > 0 && !reduceMotion {
                spawn(seed: burstId)
            }
        }
    }

    private func spawn(seed: Int) {
        let count = isGrand ? 40 : 26
        var list: [MorandiPetalSpec] = []
        list.reserveCapacity(count)
        for i in 0..<count {
            let isDew = (i % 4 == 3)
            let angle = (Double(i) / Double(count)) * .pi * 2.0 + Double((i % 5) - 2) * 0.11
            let dist = (isDew ? (isGrand ? 84.0 : 62.0) : (isGrand ? 54.0 : 40.0)) + Double((i * 19 + seed * 7) % 86)
            list.append(MorandiPetalSpec(
                angle: angle,
                distance: dist,
                w: isDew ? CGFloat(5 + (i % 3)) : CGFloat(8.5 + Double(i % 4) * 2.0),
                h: isDew ? CGFloat(5 + (i % 3)) : CGFloat(5.0 + Double(i % 3) * 1.4),
                rot: Double(((i * 53) % 340) - 170),
                spinSpeed: 1.2 + Double(i % 3) * 0.65,
                delay: isDew ? Double(i % 3) * 0.015 : Double(i % 7) * 0.024,
                isDewHighlight: isDew,
                color: Self.palette[i % Self.palette.count]
            ))
        }
        petals = list
        activeSeed = seed
        burstStart = Date()
        let clearDelay: Double = isGrand ? 1.34 : 0.96
        DispatchQueue.main.asyncAfter(deadline: .now() + clearDelay) {
            if activeSeed == seed {
                burstStart = nil
            }
        }
    }
}

/// 保持向后兼容的类型别名
typealias StarburstParticleLayer = BotanicalPetalDewBurstLayer

/// L1 高定手帐邮票微卡（2.8 秒自动收起，绝不打断心流；点「盖章留念」0ms 升格 L2/L3 精装手帐收藏卡，不重算步数）
struct MicroShineToastView: View {
    let payload: MicroShineToastPayload
    let onUpgradeToStamp: () -> Void
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dismissWorkItem: DispatchWorkItem? = nil

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        HStack(spacing: 11) {
            // 迷你邮票小圆雀共庆头像
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isDark ? Color(hex: 0x1D352B) : Color(hex: 0xF6EFE0))
                    .frame(width: 44, height: 44)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                (isDark ? Color(hex: 0xEBD29B) : Color(hex: 0xC69A4B)).opacity(0.65),
                                style: StrokeStyle(lineWidth: 1.1, dash: [3, 2.2])
                            )
                    )

                Image("CanopyBirdCheer")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 38, height: 38)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(payload.actionTitle)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)

                    Text("今日第 \(payload.stepNumberToday) 步")
                        .font(.system(size: 10, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(isDark ? Color(hex: 0xEBD29B) : BotanicalTheme.primaryDark)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(isDark ? Color(hex: 0xEBD29B).opacity(0.14) : BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }

                Text(payload.quote)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            Button {
                cancelAutoDismiss()
                SensoryFeedbackService.shared.lightTap()
                onUpgradeToStamp()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "seal.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text("盖章留念")
                        .font(.system(size: 11.5, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.onPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7.5)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
                .shadow(color: BotanicalTheme.primaryGlow, radius: 6, y: 2)
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(BotanicalTheme.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(
                            isDark ? Color(hex: 0xEBD29B).opacity(0.32) : Color(hex: 0xD9C7A7),
                            lineWidth: 1.1
                        )
                )
                .shadow(color: BotanicalTheme.shadowMedium, radius: 16, y: 6)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_l1_toast")
        .onAppear {
            #if DEBUG
            if UISnapshotLaunchConfig.isEnabled { return }
            #endif
            scheduleAutoDismiss()
        }
        .onChange(of: payload.id) { _ in
            #if DEBUG
            if UISnapshotLaunchConfig.isEnabled { return }
            #endif
            scheduleAutoDismiss()
        }
        .onDisappear {
            cancelAutoDismiss()
        }
    }

    private func scheduleAutoDismiss() {
        cancelAutoDismiss()
        let item = DispatchWorkItem {
            onDismiss()
        }
        dismissWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: item)
    }

    private func cancelAutoDismiss() {
        dismissWorkItem?.cancel()
        dismissWorkItem = nil
    }
}

/// 兼容旧版调用方的露珠飞入动画层
struct FlyingStarSeedOverlay: View {
    let flightId: Int
    let startPoint: CGPoint
    let targetPoint: CGPoint
    let onLanded: () -> Void

    var body: some View {
        DewdropSeedFlightOverlay(
            flightSignal: flightId,
            startPoint: startPoint,
            targetPoint: targetPoint,
            useWarmTone: true,
            onArrived: onLanded
        )
    }
}
