import SwiftUI
import UIKit

/// 简洁高级蓄力确认胶囊按钮（已彻底清除外环/光圈/收缩波/小鸟，仅用于成长树送晨光等轻量交互）
struct ChargeToShineButton: View {
    let label: String
    var chargingLabel: String = "正在共振..."
    var completedLabel: String = "已记下此刻"
    var allowQuickTapClose: Bool = false
    var resetAfterCompletion: Bool = false
    var accentColor: Color = BotanicalTheme.primary
    var secondaryAccentColor: Color? = nil
    var borderColor: Color = Color.white.opacity(0.24)
    var textColor: Color = .white
    var chargingTextColor: Color = .white
    var onChargeTick: ((Double) -> Void)? = nil
    let onCharged: () -> Void
    var onQuickTap: (() -> Void)? = nil
    var onPressEnd: (() -> Void)? = nil
    var onShortPressHint: (() -> Void)? = nil
    var useOrbPulse: Bool = false
    var tilt: CGSize = .zero

    private let chargeDuration: TimeInterval = SensoryFeedbackService.standardResonanceDuration

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fillProgress: CGFloat = 0
    @State private var isPressing: Bool = false
    @State private var completedOnce: Bool = false
    @State private var pressStartDate: Date? = nil
    @State private var chargeWorkItem: DispatchWorkItem? = nil

    var body: some View {
        TimelineView(.animation(paused: !isPressing || reduceMotion)) { timeline in
            let elapsed = isPressing ? max(0, timeline.date.timeIntervalSince(pressStartDate ?? timeline.date)) : 0
            let progress = isPressing ? min(1.0, elapsed / chargeDuration) : (completedOnce ? 1.0 : 0.0)

            capsuleBody(progress: progress)
                .onChange(of: progress) { newProgress in
                    if isPressing {
                        onChargeTick?(newProgress)
                    }
                }
        }
        .frame(height: 50)
        .onAppear {
            SensoryFeedbackService.shared.warmUpHapticEngine()
        }
        .onDisappear {
            cancelScheduledCharge()
            SensoryFeedbackService.shared.stopContinuousChargeHaptic()
            isPressing = false
        }
    }

    @ViewBuilder
    private func capsuleBody(progress: Double) -> some View {
        GeometryReader { geo in
            ZStack {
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
                        colors: [Color(hex: 0xF0D9B5).opacity(0.45), Color(hex: 0xDFC28C).opacity(0.65)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * fillProgress)
                    Spacer(minLength: 0)
                }
                .clipShape(Capsule())
                .opacity(fillProgress > 0.001 ? 1.0 : 0.0)

                HStack(spacing: 7) {
                    Image(systemName: completedOnce ? "checkmark.circle.fill" : "checkmark")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(isPressing || completedOnce ? chargingTextColor : textColor)

                    Text(completedOnce ? completedLabel : (isPressing ? chargingLabel : label))
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(isPressing || completedOnce ? chargingTextColor : textColor)
                        .lineLimit(1)
                }
                .padding(.horizontal, 18)
            }
            .overlay(
                Capsule()
                    .stroke(borderColor, lineWidth: 1.0)
            )
            .shadow(color: accentColor.opacity(0.18), radius: 8, y: 3)
            .scaleEffect(completedOnce ? 1.02 : (isPressing ? 0.97 : 1.0))
            .animation(reduceMotion ? .none : .spring(response: 0.22, dampingFraction: 0.76), value: isPressing)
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
            if !allowQuickTapClose && resetAfterCompletion {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    completedOnce = false
                    fillProgress = 0
                }
            }
            return
        }

        isPressing = true
        pressStartDate = Date()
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

            onCharged()
            if !allowQuickTapClose && resetAfterCompletion {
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

/// 素雅极简实体小圆章：保留 0.72s 原汁原味按住渐强震动与圆内柔和水位填充，严格 0 外环、0 光圈、0 光线、0 小鸟
struct PureSealHoldButton: View {
    var idleLabel: String = "按住盖章"
    var chargingLabel: String = "共振中"
    var completedLabel: String = "已盖章"
    var isStamped: Bool = false
    var topColor: Color
    var bottomColor: Color
    var inkColor: Color
    var highlightColor: Color = .white
    var shadowColor: Color = Color.black.opacity(0.24)
    let onCharged: () -> Void
    var onShortPressHint: (() -> Void)? = nil

    private let diameter: CGFloat = 86
    private let chargeDuration: TimeInterval = SensoryFeedbackService.standardResonanceDuration

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fillProgress: CGFloat = 0
    @State private var isPressing: Bool = false
    @State private var completedOnce: Bool = false
    @State private var pressStartDate: Date? = nil
    @State private var chargeWorkItem: DispatchWorkItem? = nil

    private var effectiveDone: Bool {
        isStamped || completedOnce
    }

    var body: some View {
        ZStack {
            // 实体圆形印章底面
            Circle()
                .fill(
                    LinearGradient(
                        colors: [topColor, bottomColor],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // 仅限圆章内部的柔和充能水位（绝不溢出圆外画光环/光圈）
            GeometryReader { geo in
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Rectangle()
                        .fill(highlightColor.opacity(effectiveDone ? 0.18 : 0.28))
                        .frame(height: geo.size.height * (effectiveDone ? 1.0 : fillProgress))
                }
            }
            .clipShape(Circle())
            .opacity((fillProgress > 0.001 || effectiveDone) ? 1.0 : 0.0)

            // 印章中央极简符号 + 短文字
            VStack(spacing: 3.5) {
                Image(systemName: effectiveDone ? "checkmark" : "seal.fill")
                    .font(.system(size: effectiveDone ? 21 : 20, weight: .bold))
                    .foregroundColor(inkColor)

                Text(effectiveDone ? completedLabel : (isPressing ? chargingLabel : idleLabel))
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(inkColor)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
        }
        .frame(width: diameter, height: diameter)
        .overlay(
            Circle()
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.42),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.0
                )
        )
        .shadow(
            color: shadowColor,
            radius: isPressing ? 6 : 12,
            x: 0,
            y: isPressing ? 2 : 6
        )
        .scaleEffect(effectiveDone ? 1.02 : (isPressing ? 0.93 : 1.0))
        .animation(reduceMotion ? .none : .spring(response: 0.22, dampingFraction: 0.76), value: isPressing)
        .animation(reduceMotion ? .none : .spring(response: 0.26, dampingFraction: 0.74), value: effectiveDone)
        .overlay {
            if !effectiveDone {
                TouchDownControlOverlay(
                    onTouchDown: {
                        guard !isPressing, !effectiveDone else { return }
                        beginPress()
                    },
                    onTouchUp: {
                        guard isPressing else { return }
                        endPress()
                    }
                )
            }
        }
        .contentShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(effectiveDone ? completedLabel : idleLabel)
        .accessibilityHint("长按片刻完成盖章庆祝")
        .accessibilityAddTraits(.isButton)
        .onAppear {
            SensoryFeedbackService.shared.warmUpHapticEngine()
            if isStamped {
                completedOnce = true
                fillProgress = 1.0
            }
        }
        .onChange(of: isStamped) { stamped in
            if stamped {
                completedOnce = true
                fillProgress = 1.0
            }
        }
        .onDisappear {
            cancelScheduledCharge()
            SensoryFeedbackService.shared.stopContinuousChargeHaptic()
            isPressing = false
        }
    }

    private func beginPress() {
        if reduceMotion {
            completedOnce = true
            fillProgress = 1.0
            onCharged()
            return
        }

        isPressing = true
        pressStartDate = Date()
        SensoryFeedbackService.shared.startContinuousChargeHaptic(duration: chargeDuration)

        withAnimation(.linear(duration: chargeDuration)) {
            fillProgress = 1.0
        }

        let item = DispatchWorkItem {
            guard isPressing, !effectiveDone else { return }
            isPressing = false
            completedOnce = true
            SensoryFeedbackService.shared.stopContinuousChargeHaptic()
            onCharged()
        }
        chargeWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + chargeDuration, execute: item)
    }

    private func endPress() {
        cancelScheduledCharge()
        isPressing = false
        guard !effectiveDone else {
            SensoryFeedbackService.shared.stopContinuousChargeHaptic()
            return
        }

        SensoryFeedbackService.shared.cancelChargeHaptic()
        let heldMs = Date().timeIntervalSince(pressStartDate ?? Date()) * 1000.0
        if heldMs < 650 {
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

/// 0ms 瞬发 120Hz 高精水彩鲜花与虹彩泡泡全屏绽放层（单 Canvas GPU 批处理 + 预解析透明 PNG 水彩素材）
/// - Layer 0：柔和径向暖光呼吸 + 细碎暖金晨露光斑
/// - Layer 1：中景两波次水彩粉樱瓣 / 暖杏桃瓣 / 翠绿嫩叶 / 整朵白梨花与樱花（空气阻力 + 微风摇摆 + 仿射 3D 翻面透视）
/// - Layer 2：大中小错落通透虹彩肥皂泡泡（弹性绽出 + 慢升浮力 + 弹性呼吸微颤）
/// - Layer 3：前景近镜头大景深柔焦花瓣（整层单次高斯模糊，低开销营造立体空间感）
struct BotanicalPetalDewBurstLayer: View {
    let burstId: Int
    var isGrand: Bool = true
    var isGentleWeather: Bool = false
    var originPoint: CGPoint? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burstStart: Date? = nil
    @State private var activeSeed: Int = 0
    @State private var activeIsGrand: Bool = true
    @State private var activeIsGentleWeather: Bool = false
    @State private var warmGlows: [WarmGlowSpec] = []
    @State private var gentleRipples: [GentleCloudRippleSpec] = []
    @State private var backBokehs: [BlossomDriftParticle] = []
    @State private var midParticles: [BlossomDriftParticle] = []
    @State private var bubbles: [IridescentBubbleParticle] = []
    @State private var foregroundPetals: [BlossomDriftParticle] = []
    @State private var reduceMotionGlowOpacity: Double = 0

    private enum BotanicalSprite: Int, CaseIterable {
        case petalSakuraA = 0
        case petalSakuraB
        case petalApricot
        case blossomWhite
        case blossomSakura
        case leafTenderA
        case leafTenderB
        case bubbleIridescentA
        case dewGoldBokeh

        var assetName: String {
            switch self {
            case .petalSakuraA: return "CelebrationPetalSakuraA"
            case .petalSakuraB: return "CelebrationPetalSakuraB"
            case .petalApricot: return "CelebrationPetalApricot"
            case .blossomWhite: return "CelebrationBlossomWhite"
            case .blossomSakura: return "CelebrationBlossomSakura"
            case .leafTenderA: return "CelebrationLeafTenderA"
            case .leafTenderB: return "CelebrationLeafTenderB"
            case .bubbleIridescentA: return "CelebrationBubbleIridescentA"
            case .dewGoldBokeh: return "CelebrationDewGoldBokeh"
            }
        }

        var isWholeBlossom: Bool {
            self == .blossomWhite || self == .blossomSakura
        }
    }

    private struct WarmGlowSpec {
        let normX: Double
        let normY: Double
        let delay: Double
        let duration: Double
        let maxRadius: Double
        let innerColor: Color
        let outerColor: Color
        let peakAlpha: Double
    }

    private struct GentleCloudRippleSpec {
        let normX: Double
        let normY: Double
        let delay: Double
        let duration: Double
        let maxRadius: Double
        let ringColor: Color
        let glowColor: Color
    }

    private struct BlossomDriftParticle {
        let sprite: BotanicalSprite
        let normX: Double
        let normY: Double
        let useAnchorOrigin: Bool
        let vx: Double
        let vy: Double
        let drag: Double
        let terminalFallSpeed: Double
        let swayAmp: Double
        let swayFreq: Double
        let swayPhase: Double
        let baseSize: Double
        let initialRotDeg: Double
        let spinDegPerSec: Double
        let tumbleFreq: Double
        let tumblePhase: Double
        let skewAmp: Double
        let delay: Double
        let duration: Double
        let peakOpacity: Double
    }

    private struct IridescentBubbleParticle {
        let normX: Double
        let normY: Double
        let useAnchorOrigin: Bool
        let vx: Double
        let vy: Double
        let drag: Double
        let buoyancySpeed: Double
        let swayAmp: Double
        let swayFreq: Double
        let swayPhase: Double
        let diameter: Double
        let wobbleFreq: Double
        let wobblePhase: Double
        let initialRotDeg: Double
        let spinDegPerSec: Double
        let delay: Double
        let duration: Double
        let peakOpacity: Double
    }

    var body: some View {
        ZStack {
            if reduceMotion {
                if reduceMotionGlowOpacity > 0.001 {
                    RadialGradient(
                        colors: [
                            Color(hex: 0xFCE8B4).opacity(0.32 * reduceMotionGlowOpacity),
                            Color(hex: 0xF4B6C2).opacity(0.16 * reduceMotionGlowOpacity),
                            Color.clear
                        ],
                        center: UnitPoint(x: 0.5, y: 0.42),
                        startRadius: 12,
                        endRadius: 240
                    )
                }
            } else if let start = burstStart, !UISnapshotLaunchConfig.isEnabled {
                TimelineView(.animation) { timeline in
                    let elapsed = max(0, timeline.date.timeIntervalSince(start))
                    let totalDur = activeTotalDuration
                    if elapsed < totalDur {
                        Canvas { ctx, size in
                            let w = Double(size.width)
                            let h = Double(size.height)
                            let anchor = resolvedAnchor(width: w, height: h)
                            let resolvedSprites = BotanicalSprite.allCases.map {
                                ctx.resolve(Image($0.assetName))
                            }

                            // Layer 0：柔和径向暖光呼吸（柔光关怀切换低刺激云开涟漪）+ 远景微金露
                            if activeIsGentleWeather {
                                drawGentleCloudRipples(ctx: &ctx, width: w, height: h, anchor: anchor, elapsed: elapsed)
                            } else {
                                drawWarmGlows(ctx: &ctx, width: w, height: h, anchor: anchor, elapsed: elapsed)
                            }
                            drawDriftParticles(
                                ctx: &ctx,
                                particles: backBokehs,
                                sprites: resolvedSprites,
                                width: w,
                                height: h,
                                anchor: anchor,
                                elapsed: elapsed
                            )

                            // Layer 1：中景主力水彩花瓣、翠绿嫩叶、整朵白梨花与樱花
                            drawDriftParticles(
                                ctx: &ctx,
                                particles: midParticles,
                                sprites: resolvedSprites,
                                width: w,
                                height: h,
                                anchor: anchor,
                                elapsed: elapsed
                            )

                            // Layer 2：晶莹通透虹彩肥皂泡泡（与花瓣前后层次交错）
                            drawIridescentBubbles(
                                ctx: &ctx,
                                sprites: resolvedSprites,
                                width: w,
                                height: h,
                                anchor: anchor,
                                elapsed: elapsed
                            )

                            // Layer 3：前景近镜头大景深柔焦花瓣（整层单次模糊，120Hz 低开销）
                            if !foregroundPetals.isEmpty {
                                ctx.drawLayer { layerCtx in
                                    layerCtx.addFilter(.blur(radius: 2.2))
                                    drawDriftParticles(
                                        ctx: &layerCtx,
                                        particles: foregroundPetals,
                                        sprites: resolvedSprites,
                                        width: w,
                                        height: h,
                                        anchor: anchor,
                                        elapsed: elapsed
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: burstId) { newId in
            guard newId > 0 else { return }
            triggerBurst(seed: newId)
        }
        .onAppear {
            if burstId > 0 {
                triggerBurst(seed: burstId)
            }
        }
    }

    private var activeTotalDuration: Double {
        if activeIsGentleWeather { return 2.25 }
        return activeIsGrand ? 2.75 : 1.90
    }

    private func resolvedAnchor(width w: Double, height h: Double) -> CGPoint {
        if let p = originPoint, p.x > 1, p.y > 1 {
            return p
        }
        return CGPoint(x: w * 0.50, y: h * 0.40)
    }

    private func triggerBurst(seed: Int) {
        if reduceMotion {
            activeSeed = seed
            withAnimation(.easeOut(duration: 0.24)) {
                reduceMotionGlowOpacity = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
                guard activeSeed == seed else { return }
                withAnimation(.easeInOut(duration: 0.48)) {
                    reduceMotionGlowOpacity = 0
                }
            }
            return
        }
        spawn(seed: seed)
    }

    // MARK: - 渲染子层

    private func drawWarmGlows(
        ctx: inout GraphicsContext,
        width w: Double,
        height h: Double,
        anchor: CGPoint,
        elapsed: Double
    ) {
        for g in warmGlows {
            let localT = elapsed - g.delay
            guard localT >= 0 && localT < g.duration else { continue }
            let u = localT / g.duration
            let fadeIn = u < 0.14 ? (u / 0.14) : 1.0
            let fadeOut = pow(max(0.0, 1.0 - max(0.0, (u - 0.14) / 0.86)), 1.65)
            let alpha = fadeIn * fadeOut * g.peakAlpha
            guard alpha > 0.004 else { continue }

            let ease = 1.0 - pow(1.0 - u, 2.4)
            let radius = max(12.0, g.maxRadius * (0.28 + 0.72 * ease))
            let cx = g.delay < 0.05 ? Double(anchor.x) : w * g.normX
            let cy = g.delay < 0.05 ? Double(anchor.y) : h * g.normY
            let rect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2.0, height: radius * 2.0)

            ctx.fill(
                Path(ellipseIn: rect),
                with: .radialGradient(
                    Gradient(colors: [
                        g.innerColor.opacity(alpha),
                        g.outerColor.opacity(alpha * 0.52),
                        Color.clear
                    ]),
                    center: CGPoint(x: cx, y: cy),
                    startRadius: 4,
                    endRadius: CGFloat(radius)
                )
            )
        }
    }

    private func drawGentleCloudRipples(
        ctx: inout GraphicsContext,
        width w: Double,
        height h: Double,
        anchor: CGPoint,
        elapsed: Double
    ) {
        for ripple in gentleRipples {
            let localT = elapsed - ripple.delay
            guard localT >= 0 && localT < ripple.duration else { continue }
            let u = localT / ripple.duration
            let ease = 1.0 - pow(1.0 - u, 2.4)
            let cx = Double(anchor.x) + (ripple.normX - 0.50) * w * 0.3
            let cy = Double(anchor.y) + (ripple.normY - 0.40) * h * 0.3
            let r = max(8.0, ripple.maxRadius * (0.22 + 0.78 * ease))
            let fadeIn = u < 0.16 ? (u / 0.16) : 1.0
            let fadeOut = pow(max(0.0, 1.0 - u), 1.45)
            let alpha = fadeIn * fadeOut

            let glowRect = CGRect(x: cx - r, y: cy - r, width: r * 2.0, height: r * 2.0)
            ctx.fill(
                Path(ellipseIn: glowRect),
                with: .radialGradient(
                    Gradient(colors: [
                        ripple.glowColor.opacity(alpha * 0.22),
                        ripple.ringColor.opacity(alpha * 0.09),
                        Color.clear
                    ]),
                    center: CGPoint(x: cx, y: cy),
                    startRadius: 4,
                    endRadius: CGFloat(r)
                )
            )

            let ringRect = CGRect(x: cx - r * 0.88, y: cy - r * 0.88, width: r * 1.76, height: r * 1.76)
            ctx.stroke(
                Path(ellipseIn: ringRect),
                with: .color(ripple.ringColor.opacity(alpha * 0.30)),
                style: StrokeStyle(lineWidth: CGFloat(max(0.8, 1.8 * (1.0 - u * 0.65))), lineCap: .round)
            )
        }
    }

    private func drawDriftParticles(
        ctx: inout GraphicsContext,
        particles: [BlossomDriftParticle],
        sprites: [GraphicsContext.ResolvedImage],
        width w: Double,
        height h: Double,
        anchor: CGPoint,
        elapsed: Double
    ) {
        for p in particles {
            let localT = elapsed - p.delay
            guard localT >= 0 && localT < p.duration else { continue }
            let u = localT / p.duration

            let appear = u < 0.12 ? (u / 0.12) : 1.0
            let fadeTail = u > 0.68 ? pow(max(0.0, (1.0 - u) / 0.32), 1.35) : 1.0
            let alpha = appear * fadeTail * p.peakOpacity
            guard alpha > 0.008 else { continue }

            let originX = p.useAnchorOrigin ? Double(anchor.x) : w * p.normX
            let originY = p.useAnchorOrigin ? Double(anchor.y) : h * p.normY

            // 真实空气阻力模型：初段舒展绽开，0.3s 后转为轻盈悬浮 + 微风摇曳 + 温柔终端飘落
            let dragFactor = (1.0 - exp(-p.drag * localT)) / p.drag
            let swayBlend = min(1.0, localT / 0.45)
            let swayX = sin(localT * p.swayFreq + p.swayPhase) * p.swayAmp * swayBlend
            let gentleLift = cos(localT * p.swayFreq * 0.7 + p.swayPhase) * (p.swayAmp * 0.18) * swayBlend
            let fallOffset = p.terminalFallSpeed * (localT - (1.0 - exp(-2.2 * localT)) / 2.2)

            let px = originX + p.vx * dragFactor + swayX
            let py = originY + p.vy * dragFactor + fallOffset + gentleLift

            let popScale = u < 0.16 ? (0.48 + 0.52 * (1.0 - pow(1.0 - u / 0.16, 2.4))) : 1.0
            let sizePt = p.baseSize * popScale
            let half = sizePt * 0.5
            let rotDeg = p.initialRotDeg + p.spinDegPerSec * localT

            var copy = ctx
            copy.opacity = alpha
            copy.translateBy(x: px, y: py)
            copy.rotate(by: .degrees(rotDeg))

            if p.sprite != .dewGoldBokeh {
                let tumbleAngle = localT * p.tumbleFreq + p.tumblePhase
                let cosT = cos(tumbleAngle)
                let sinT = sin(tumbleAngle)
                let flipScaleX: CGFloat
                let skew: CGFloat
                if p.sprite.isWholeBlossom {
                    // 整朵白梨花/樱花保持优美花型，仅做柔和倾角透视缩放
                    flipScaleX = CGFloat(0.84 + 0.16 * abs(cosT))
                    skew = CGFloat(sinT * 0.08)
                } else {
                    // 单片花瓣与嫩叶执行真实空中正反 3D 翻面透视
                    let sign: Double = cosT >= 0 ? 1.0 : -1.0
                    flipScaleX = CGFloat(sign * max(0.20, abs(cosT)))
                    skew = CGFloat(sinT * p.skewAmp)
                }
                copy.concatenate(CGAffineTransform(a: flipScaleX, b: 0, c: skew, d: 1.0, tx: 0, ty: 0))
            }

            let rect = CGRect(x: -half, y: -half, width: sizePt, height: sizePt)
            copy.draw(sprites[p.sprite.rawValue], in: rect)
        }
    }

    private func drawIridescentBubbles(
        ctx: inout GraphicsContext,
        sprites: [GraphicsContext.ResolvedImage],
        width w: Double,
        height h: Double,
        anchor: CGPoint,
        elapsed: Double
    ) {
        let bubbleSprite = sprites[BotanicalSprite.bubbleIridescentA.rawValue]
        for b in bubbles {
            let localT = elapsed - b.delay
            guard localT >= 0 && localT < b.duration else { continue }
            let u = localT / b.duration

            let appear = u < 0.15 ? (u / 0.15) : 1.0
            let fadeOut = u > 0.72 ? pow(max(0.0, (1.0 - u) / 0.28), 1.4) : 1.0
            let alpha = appear * fadeOut * b.peakOpacity
            guard alpha > 0.008 else { continue }

            // 弹性绽出曲线（0.35 -> 1.04 -> 1.0）
            let popScale: Double
            if u < 0.22 {
                let p = u / 0.22
                popScale = 0.35 + 0.69 * (1.0 - pow(1.0 - p, 2.5))
            } else if u < 0.34 {
                let p = (u - 0.22) / 0.12
                popScale = 1.04 - 0.04 * p
            } else {
                popScale = 1.0
            }

            let originX = b.useAnchorOrigin ? Double(anchor.x) : w * b.normX
            let originY = b.useAnchorOrigin ? Double(anchor.y) : h * b.normY
            let dragFactor = (1.0 - exp(-b.drag * localT)) / b.drag
            let swayX = sin(localT * b.swayFreq + b.swayPhase) * b.swayAmp
            let bx = originX + b.vx * dragFactor + swayX
            let by = originY + b.vy * dragFactor - b.buoyancySpeed * localT

            // 模拟真实肥皂泡在空气中的弹性微颤呼吸形变
            let wobble = sin(localT * b.wobbleFreq + b.wobblePhase) * 0.035
            let scaleX = CGFloat(popScale * (1.0 + wobble))
            let scaleY = CGFloat(popScale * (1.0 - wobble))
            let half = b.diameter * 0.5

            var copy = ctx
            copy.opacity = alpha
            copy.translateBy(x: bx, y: by)
            copy.rotate(by: .degrees(b.initialRotDeg + b.spinDegPerSec * localT))
            copy.scaleBy(x: scaleX, y: scaleY)
            let rect = CGRect(x: -half, y: -half, width: b.diameter, height: b.diameter)
            copy.draw(bubbleSprite, in: rect)
        }
    }

    // MARK: - 确定性伪随机与多层粒子编排

    private func hash01(seed: Int, index: Int, salt: Int) -> Double {
        let mixed = abs((seed &* 7919) &+ (index &* 3571) &+ (salt &* 1307))
        return Double(mixed % 10_000) / 10_000.0
    }

    private func pickMidSprite(index: Int, seed: Int) -> BotanicalSprite {
        // 黄金配比对齐图 4：粉樱瓣 36% + 暖杏桃瓣 21% + 翠绿嫩叶 21% + 整朵白梨花/樱花 14% + 暖金晨露 8%
        let slot = (index + abs(seed)) % 28
        switch slot {
        case 0, 4, 8, 12, 16, 21: return .petalSakuraA
        case 2, 10, 18, 25: return .petalSakuraB
        case 1, 6, 13, 19, 24, 27: return .petalApricot
        case 3, 9, 15, 22: return .leafTenderA
        case 7, 20: return .leafTenderB
        case 5, 17, 26: return .blossomWhite
        case 14: return .blossomSakura
        default: return .dewGoldBokeh
        }
    }

    private func spawn(seed: Int) {
        let gentleMode = isGentleWeather
        let grandMode = isGrand && !gentleMode
        activeIsGentleWeather = gentleMode
        activeIsGrand = grandMode

        if gentleMode {
            warmGlows = []
            gentleRipples = [
                GentleCloudRippleSpec(
                    normX: 0.50, normY: 0.40, delay: 0.0, duration: 1.65,
                    maxRadius: 158.0, ringColor: Color(hex: 0xF3D48B), glowColor: Color(hex: 0xFCE8B4)
                ),
                GentleCloudRippleSpec(
                    normX: 0.50, normY: 0.40, delay: 0.26, duration: 1.70,
                    maxRadius: 222.0, ringColor: Color(hex: 0xA9C6D9), glowColor: Color(hex: 0xF7E3AF)
                ),
                GentleCloudRippleSpec(
                    normX: 0.50, normY: 0.40, delay: 0.52, duration: 1.55,
                    maxRadius: 270.0, ringColor: Color(hex: 0x9BE3BF), glowColor: Color(hex: 0xD8E8F0)
                )
            ]

            backBokehs = (0..<8).map { i in
                let h1 = hash01(seed: seed, index: i, salt: 11)
                let h2 = hash01(seed: seed, index: i, salt: 23)
                let angle = (Double(i) / 8.0) * .pi * 2.0 + (h1 - 0.5) * 0.4
                let speed = 64.0 + h2 * 76.0
                return BlossomDriftParticle(
                    sprite: .dewGoldBokeh,
                    normX: 0.50, normY: 0.40, useAnchorOrigin: true,
                    vx: cos(angle) * speed, vy: sin(angle) * speed - 22.0,
                    drag: 2.8, terminalFallSpeed: 14.0,
                    swayAmp: 9.0, swayFreq: 1.8 + h1, swayPhase: h2 * .pi * 2.0,
                    baseSize: 12.0 + h1 * 8.0,
                    initialRotDeg: 0, spinDegPerSec: 0,
                    tumbleFreq: 0, tumblePhase: 0, skewAmp: 0,
                    delay: h1 * 0.24, duration: 1.55 + h2 * 0.40, peakOpacity: 0.62
                )
            }

            let gentleSprites: [BotanicalSprite] = [.blossomWhite, .petalSakuraA, .leafTenderA, .petalApricot, .leafTenderB]
            midParticles = (0..<12).map { i in
                let h1 = hash01(seed: seed, index: i, salt: 31)
                let h2 = hash01(seed: seed, index: i, salt: 47)
                let h3 = hash01(seed: seed, index: i, salt: 59)
                let sprite = gentleSprites[i % gentleSprites.count]
                let angle = (Double(i) / 12.0) * .pi * 2.0 + (h1 - 0.5) * 0.36
                let speed = 115.0 + h2 * 110.0
                return BlossomDriftParticle(
                    sprite: sprite,
                    normX: 0.50, normY: 0.40, useAnchorOrigin: true,
                    vx: cos(angle) * speed, vy: sin(angle) * speed * 0.85 - 32.0,
                    drag: 2.6 + h3 * 0.6, terminalFallSpeed: 22.0 + h1 * 18.0,
                    swayAmp: 12.0 + h2 * 10.0, swayFreq: 1.6 + h3 * 1.1, swayPhase: h1 * .pi * 2.0,
                    baseSize: sprite.isWholeBlossom ? (32.0 + h2 * 10.0) : (26.0 + h2 * 12.0),
                    initialRotDeg: h1 * 360.0, spinDegPerSec: (h2 - 0.5) * 58.0,
                    tumbleFreq: 1.6 + h3 * 1.4, tumblePhase: h1 * .pi * 2.0, skewAmp: 0.16,
                    delay: 0.04 + Double(i % 4) * 0.07 + h3 * 0.08,
                    duration: 1.65 + h2 * 0.45, peakOpacity: 0.78
                )
            }

            bubbles = (0..<4).map { i in
                let h1 = hash01(seed: seed, index: i, salt: 71)
                let h2 = hash01(seed: seed, index: i, salt: 83)
                let angle = (Double(i) / 4.0) * .pi * 2.0 + 0.45
                return IridescentBubbleParticle(
                    normX: 0.50, normY: 0.44, useAnchorOrigin: true,
                    vx: cos(angle) * (76.0 + h1 * 64.0), vy: sin(angle) * (54.0 + h2 * 48.0) - 24.0,
                    drag: 2.3, buoyancySpeed: 26.0 + h1 * 16.0,
                    swayAmp: 10.0 + h2 * 8.0, swayFreq: 1.4 + h1 * 0.7, swayPhase: h2 * .pi * 2.0,
                    diameter: 54.0 + Double(i % 3) * 18.0 + h1 * 8.0,
                    wobbleFreq: 2.4 + h1, wobblePhase: h2 * .pi * 2.0,
                    initialRotDeg: h1 * 180.0, spinDegPerSec: (h2 - 0.5) * 14.0,
                    delay: 0.08 + Double(i) * 0.09, duration: 1.75 + h2 * 0.35, peakOpacity: 0.72
                )
            }

            foregroundPetals = []
            finishSpawn(seed: seed, clearDelay: 2.30)
            return
        }

        gentleRipples = []
        warmGlows = grandMode
            ? [
                WarmGlowSpec(
                    normX: 0.50, normY: 0.40, delay: 0.0, duration: 0.68, maxRadius: 210.0,
                    innerColor: Color(hex: 0xFFF4D4), outerColor: Color(hex: 0xF5B5B8), peakAlpha: 0.34
                ),
                WarmGlowSpec(
                    normX: 0.48, normY: 0.30, delay: 0.14, duration: 0.74, maxRadius: 175.0,
                    innerColor: Color(hex: 0xFFEBC2), outerColor: Color(hex: 0xB8E4CB), peakAlpha: 0.24
                )
            ]
            : [
                WarmGlowSpec(
                    normX: 0.50, normY: 0.40, delay: 0.0, duration: 0.56, maxRadius: 165.0,
                    innerColor: Color(hex: 0xFFF4D4), outerColor: Color(hex: 0xF4B6C2), peakAlpha: 0.28
                )
            ]

        // Layer 0：细碎暖金晨露光斑
        let bokehCount = grandMode ? 14 : 8
        backBokehs = (0..<bokehCount).map { i in
            let h1 = hash01(seed: seed, index: i, salt: 101)
            let h2 = hash01(seed: seed, index: i, salt: 107)
            let h3 = hash01(seed: seed, index: i, salt: 113)
            let angle = (Double(i) / Double(bokehCount)) * .pi * 2.0 + (h1 - 0.5) * 0.45
            let speed = (grandMode ? 150.0 : 105.0) + h2 * 175.0
            return BlossomDriftParticle(
                sprite: .dewGoldBokeh,
                normX: 0.50, normY: 0.40, useAnchorOrigin: true,
                vx: cos(angle) * speed, vy: sin(angle) * speed * 0.88 - 35.0,
                drag: 2.4 + h3 * 0.9, terminalFallSpeed: 16.0 + h1 * 18.0,
                swayAmp: 10.0 + h2 * 10.0, swayFreq: 2.0 + h3 * 1.6, swayPhase: h1 * .pi * 2.0,
                baseSize: 11.0 + h3 * 12.0,
                initialRotDeg: 0, spinDegPerSec: 0,
                tumbleFreq: 0, tumblePhase: 0, skewAmp: 0,
                delay: h1 * 0.22, duration: grandMode ? (1.45 + h2 * 0.65) : (1.10 + h2 * 0.40),
                peakOpacity: 0.72 + h3 * 0.20
            )
        }

        // Layer 1：中景主力两波次水彩花瓣 / 翠绿嫩叶 / 白梨花与樱花
        let wave1Count = grandMode ? 24 : 16
        let wave2Count = grandMode ? 18 : 6
        var midList: [BlossomDriftParticle] = []
        midList.reserveCapacity(wave1Count + wave2Count)

        // Wave 1（0ms）：自卡片中心周围 360° 扇形轻盈绽放
        for i in 0..<wave1Count {
            let h1 = hash01(seed: seed, index: i, salt: 211)
            let h2 = hash01(seed: seed, index: i, salt: 223)
            let h3 = hash01(seed: seed, index: i, salt: 229)
            let sprite = pickMidSprite(index: i, seed: seed)
            let angle = (Double(i) / Double(wave1Count)) * .pi * 2.0 + (h1 - 0.5) * 0.26
            let radialSpeed = (grandMode ? 230.0 : 175.0) + h2 * (grandMode ? 260.0 : 165.0)
            let sizePt: Double = {
                if sprite == .dewGoldBokeh { return 14.0 + h3 * 8.0 }
                if sprite.isWholeBlossom { return 34.0 + h3 * 14.0 }
                return 26.0 + h3 * 17.0
            }()
            midList.append(BlossomDriftParticle(
                sprite: sprite,
                normX: 0.50, normY: 0.40, useAnchorOrigin: true,
                vx: cos(angle) * radialSpeed,
                vy: sin(angle) * radialSpeed * 0.88 - (58.0 + h1 * 48.0),
                drag: 2.45 + h3 * 0.95,
                terminalFallSpeed: 34.0 + h2 * 32.0,
                swayAmp: 14.0 + h1 * 18.0,
                swayFreq: 2.1 + h2 * 1.8,
                swayPhase: h3 * .pi * 2.0,
                baseSize: sizePt,
                initialRotDeg: h1 * 360.0,
                spinDegPerSec: (h2 - 0.5) * (sprite.isWholeBlossom ? 86.0 : 145.0),
                tumbleFreq: 2.6 + h3 * 2.8,
                tumblePhase: h1 * .pi * 2.0,
                skewAmp: 0.20 + h2 * 0.14,
                delay: h3 * 0.08,
                duration: grandMode ? (1.85 + h2 * 0.72) : (1.35 + h2 * 0.42),
                peakOpacity: sprite == .dewGoldBokeh ? 0.82 : 0.94
            ))
        }

        // Wave 2（+0.16s ~ +0.42s）：从屏幕中上部错峰补洒花雨，形成盈盈飘落感
        for j in 0..<wave2Count {
            let idx = wave1Count + j
            let h1 = hash01(seed: seed, index: idx, salt: 307)
            let h2 = hash01(seed: seed, index: idx, salt: 313)
            let h3 = hash01(seed: seed, index: idx, salt: 331)
            let sprite = pickMidSprite(index: idx, seed: seed + 5)
            let normX = 0.10 + (Double(j) + h1 * 0.75) / Double(max(1, wave2Count)) * 0.80
            let normY = 0.16 + h2 * 0.24
            let sizePt: Double = {
                if sprite == .dewGoldBokeh { return 12.0 + h3 * 7.0 }
                if sprite.isWholeBlossom { return 32.0 + h3 * 13.0 }
                return 24.0 + h3 * 16.0
            }()
            midList.append(BlossomDriftParticle(
                sprite: sprite,
                normX: normX, normY: normY, useAnchorOrigin: false,
                vx: (h1 - 0.5) * 145.0,
                vy: -55.0 + h2 * 85.0,
                drag: 2.3 + h3 * 0.85,
                terminalFallSpeed: 38.0 + h1 * 34.0,
                swayAmp: 16.0 + h2 * 18.0,
                swayFreq: 1.9 + h3 * 1.6,
                swayPhase: h1 * .pi * 2.0,
                baseSize: sizePt,
                initialRotDeg: h2 * 360.0,
                spinDegPerSec: (h3 - 0.5) * (sprite.isWholeBlossom ? 76.0 : 128.0),
                tumbleFreq: 2.4 + h1 * 2.5,
                tumblePhase: h2 * .pi * 2.0,
                skewAmp: 0.18 + h3 * 0.14,
                delay: 0.16 + h3 * 0.26,
                duration: grandMode ? (1.80 + h1 * 0.50) : (1.28 + h1 * 0.35),
                peakOpacity: sprite == .dewGoldBokeh ? 0.78 : 0.92
            ))
        }
        midParticles = midList

        // Layer 2：晶莹通透虹彩肥皂泡泡（大中小错落，复刻图 4 灵魂！）
        let bubbleCount = grandMode ? 10 : 5
        var bList: [IridescentBubbleParticle] = []
        bList.reserveCapacity(bubbleCount)
        let bubbleSizes: [Double] = [108, 76, 94, 56, 114, 68, 48, 86, 62, 52]
        for i in 0..<bubbleCount {
            let h1 = hash01(seed: seed, index: i, salt: 401)
            let h2 = hash01(seed: seed, index: i, salt: 409)
            let h3 = hash01(seed: seed, index: i, salt: 419)
            let fromCenter = i < (grandMode ? 6 : 4)
            let angle = (Double(i) / Double(bubbleCount)) * .pi * 2.0 + 0.32 + (h1 - 0.5) * 0.38
            let radialSpeed = (fromCenter ? 165.0 : 90.0) + h2 * 165.0
            let baseDia = bubbleSizes[i % bubbleSizes.count] * (grandMode ? 1.0 : 0.85)
            bList.append(IridescentBubbleParticle(
                normX: fromCenter ? 0.50 : (0.18 + h1 * 0.64),
                normY: fromCenter ? 0.44 : (0.34 + h2 * 0.34),
                useAnchorOrigin: fromCenter,
                vx: cos(angle) * radialSpeed,
                vy: sin(angle) * radialSpeed * 0.72 - (28.0 + h3 * 36.0),
                drag: 2.35 + h3 * 0.55,
                buoyancySpeed: 32.0 + h1 * 32.0,
                swayAmp: 12.0 + h2 * 14.0,
                swayFreq: 1.5 + h3 * 1.0,
                swayPhase: h1 * .pi * 2.0,
                diameter: baseDia + (h3 - 0.5) * 10.0,
                wobbleFreq: 2.6 + h2 * 1.4,
                wobblePhase: h1 * .pi * 2.0,
                initialRotDeg: h1 * 360.0,
                spinDegPerSec: (h2 - 0.5) * 18.0,
                delay: 0.02 + Double(i % 5) * 0.055 + h3 * 0.04,
                duration: grandMode ? (1.95 + h2 * 0.55) : (1.35 + h2 * 0.38),
                peakOpacity: 0.84 + h1 * 0.12
            ))
        }
        bubbles = bList

        // Layer 3：前景近镜头大景深柔焦花瓣（4~5 片掠过屏幕左右边缘）
        let fgCount = grandMode ? 5 : 2
        let fgSprites: [BotanicalSprite] = [.petalSakuraB, .petalApricot, .petalSakuraA, .leafTenderA, .petalSakuraB]
        foregroundPetals = (0..<fgCount).map { i in
            let h1 = hash01(seed: seed, index: i, salt: 503)
            let h2 = hash01(seed: seed, index: i, salt: 509)
            let leftSide = (i % 2 == 0)
            let startX = leftSide ? (0.14 + h1 * 0.16) : (0.70 + h1 * 0.16)
            let startY = 0.24 + h2 * 0.30
            return BlossomDriftParticle(
                sprite: fgSprites[i % fgSprites.count],
                normX: startX, normY: startY, useAnchorOrigin: false,
                vx: (leftSide ? -1.0 : 1.0) * (120.0 + h1 * 110.0),
                vy: -40.0 + h2 * 90.0,
                drag: 1.85 + h1 * 0.45,
                terminalFallSpeed: 68.0 + h2 * 38.0,
                swayAmp: 20.0 + h1 * 14.0,
                swayFreq: 1.7 + h2 * 0.9,
                swayPhase: h1 * .pi * 2.0,
                baseSize: 54.0 + h2 * 22.0,
                initialRotDeg: h1 * 360.0,
                spinDegPerSec: (leftSide ? -1.0 : 1.0) * (92.0 + h2 * 64.0),
                tumbleFreq: 2.2 + h1 * 1.8,
                tumblePhase: h2 * .pi * 2.0,
                skewAmp: 0.24,
                delay: 0.05 + Double(i) * 0.06,
                duration: grandMode ? (1.75 + h1 * 0.48) : 1.25,
                peakOpacity: 0.72
            )
        }

        finishSpawn(seed: seed, clearDelay: grandMode ? 2.80 : 1.95)
    }

    private func finishSpawn(seed: Int, clearDelay: Double) {
        activeSeed = seed
        burstStart = Date()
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
            // 迷你邮票活态小圆雀共庆头像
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

                LivingCanopyBirdView(
                    performance: .welcomeWave,
                    size: 40,
                    isStaticExport: false,
                    enableTickleEgg: true,
                    showGroundShadow: false
                )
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

            ArtisanEditorialPillButton(
                title: "盖章留念",
                preset: .compactSeal
            ) {
                cancelAutoDismiss()
                SensoryFeedbackService.shared.lightTap()
                onUpgradeToStamp()
            } leading: {
                Image(systemName: "seal.fill")
                    .font(.system(size: 10, weight: .bold))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(isDark ? Color(hex: 0x16241D).opacity(0.98) : Color(hex: 0xFCFBF7).opacity(0.98))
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
