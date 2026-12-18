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

/// 0ms 瞬发高定多波次全屏烟花层（120Hz 原生 SwiftUI Canvas，零卡顿、深浅背景高对比、融合历史好评七彩散景气泡）
/// - 第 0 帧即刻引爆黄金中上部双层菊花礼花 + 暖光瞬闪照亮
/// - +0.15s / +0.29s / +0.44s 左右与高空错峰三波绚丽礼花 + 柳丝垂落闪烁金粉 + 轻盈七彩散景光泡 + 丝绒飘瓣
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
    @State private var shells: [FireworkShellSpec] = []
    @State private var gentleRipples: [GentleCloudRippleSpec] = []
    @State private var glitters: [WillowGlitterSpec] = []
    @State private var bubbles: [PrismBubbleSpec] = []
    @State private var petals: [SilkPetalSpec] = []

    private struct GentleCloudRippleSpec {
        let normX: Double
        let normY: Double
        let delay: Double
        let duration: Double
        let maxRadius: Double
        let ringColor: Color
        let glowColor: Color
    }

    private struct FireworkRaySpec {
        let angle: Double
        let speed: Double
        let drag: Double
        let gravity: Double
        let thickness: CGFloat
        let color: Color
        let coreColor: Color
        let isOuterRing: Bool
    }

    private struct FireworkShellSpec {
        let normX: Double
        let normY: Double
        let delay: Double
        let duration: Double
        let flashColor: Color
        let flashRadius: Double
        let rays: [FireworkRaySpec]
    }

    private struct WillowGlitterSpec {
        let normX: Double
        let normY: Double
        let angle: Double
        let speed: Double
        let gravity: Double
        let delay: Double
        let duration: Double
        let radius: CGFloat
        let twinkleFreq: Double
        let twinklePhase: Double
        let color: Color
    }

    private struct PrismBubbleSpec {
        let normX: Double
        let normY: Double
        let angle: Double
        let radialSpeed: Double
        let riseHeight: Double
        let radius: CGFloat
        let swayFreq: Double
        let swayAmp: Double
        let delay: Double
        let duration: Double
        let ringColor: Color
        let tintColor: Color
    }

    private struct SilkPetalSpec {
        let normX: Double
        let normY: Double
        let angle: Double
        let distance: Double
        let w: CGFloat
        let h: CGFloat
        let rot: Double
        let spinSpeed: Double
        let delay: Double
        let color: Color
    }

    // 深浅双背景皆高对比绚丽的礼花色板（琥珀金 / 珊瑚橘红 / 玫瑰樱粉 / 翡翠孔雀绿 / 晴空钴蓝）
    private static let goldPalette: [Color] = [
        Color(hex: 0xF5A623),
        Color(hex: 0xFFCE54),
        Color(hex: 0xF27D52),
        Color(hex: 0xFFE38E)
    ]

    private static let sakuraPalette: [Color] = [
        Color(hex: 0xF26D5B),
        Color(hex: 0xE86CA8),
        Color(hex: 0xFFA26B),
        Color(hex: 0xFFD670)
    ]

    private static let emeraldPalette: [Color] = [
        Color(hex: 0x2FB980),
        Color(hex: 0x4DA3FF),
        Color(hex: 0x6AD9A8),
        Color(hex: 0xF6C453)
    ]

    var body: some View {
        Group {
            if let start = burstStart, !reduceMotion, !UISnapshotLaunchConfig.isEnabled {
                TimelineView(.animation) { timeline in
                    let elapsed = max(0, timeline.date.timeIntervalSince(start))
                    let totalDur: Double = activeIsGentleWeather ? 1.95 : (activeIsGrand ? 2.25 : 1.15)
                    if elapsed < totalDur {
                        Canvas { ctx, size in
                            let w = Double(size.width)
                            let h = Double(size.height)
                            if activeIsGentleWeather {
                                drawGentleCloudRipples(ctx: &ctx, width: w, height: h, elapsed: elapsed)
                            } else {
                                drawFireworkShells(ctx: &ctx, width: w, height: h, elapsed: elapsed)
                            }
                            drawWillowGlitters(ctx: &ctx, width: w, height: h, elapsed: elapsed)
                            drawPrismBubbles(ctx: &ctx, width: w, height: h, elapsed: elapsed)
                            drawSilkPetals(ctx: &ctx, width: w, height: h, elapsed: elapsed)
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

    private func drawGentleCloudRipples(ctx: inout GraphicsContext, width w: Double, height h: Double, elapsed: Double) {
        for ripple in gentleRipples {
            let localT = elapsed - ripple.delay
            guard localT >= 0 && localT < ripple.duration else { continue }
            let u = localT / ripple.duration
            let ease = 1.0 - pow(1.0 - u, 2.4)
            let cx = w * ripple.normX
            let cy = h * ripple.normY
            let r = max(8.0, ripple.maxRadius * (0.22 + 0.78 * ease))
            let fadeIn = u < 0.16 ? (u / 0.16) : 1.0
            let fadeOut = pow(max(0.0, 1.0 - u), 1.45)
            let alpha = fadeIn * fadeOut

            // 云开柔光晕（低刺激低不透明度）
            let glowRect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
            ctx.fill(
                Path(ellipseIn: glowRect),
                with: .radialGradient(
                    Gradient(colors: [
                        ripple.glowColor.opacity(alpha * 0.24),
                        ripple.ringColor.opacity(alpha * 0.10),
                        Color.clear
                    ]),
                    center: CGPoint(x: cx, y: cy),
                    startRadius: 4,
                    endRadius: CGFloat(r)
                )
            )

            // 轻柔扩开细涟漪
            let ringRect = CGRect(x: cx - r * 0.88, y: cy - r * 0.88, width: r * 1.76, height: r * 1.76)
            ctx.stroke(
                Path(ellipseIn: ringRect),
                with: .color(ripple.ringColor.opacity(alpha * 0.34)),
                style: StrokeStyle(lineWidth: CGFloat(max(0.8, 2.0 * (1.0 - u * 0.65))), lineCap: .round)
            )
        }
    }

    private func drawFireworkShells(ctx: inout GraphicsContext, width w: Double, height h: Double, elapsed: Double) {
        for shell in shells {
            let localT = elapsed - shell.delay
            guard localT >= 0 && localT < shell.duration else { continue }
            let u = localT / shell.duration
            let cx = w * shell.normX
            let cy = h * shell.normY

            // 第 0 帧立刻点亮中心瞬闪耀斑
            if localT < 0.30 {
                let fu = localT / 0.30
                let fAlpha = (1.0 - fu) * (1.0 - fu) * 0.48
                let fr = shell.flashRadius * (0.34 + 0.66 * (1.0 - pow(1.0 - fu, 2.2)))
                let fRect = CGRect(x: cx - fr, y: cy - fr, width: fr * 2, height: fr * 2)
                ctx.fill(
                    Path(ellipseIn: fRect),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color.white.opacity(fAlpha * 0.92),
                            shell.flashColor.opacity(fAlpha * 0.68),
                            Color.clear
                        ]),
                        center: CGPoint(x: cx, y: cy),
                        startRadius: 2,
                        endRadius: CGFloat(fr)
                    )
                )
            }

            let effectiveT = max(localT, 0.018)
            let fadeOut: Double = u < 0.10
                ? (0.35 + 0.65 * (u / 0.10))
                : max(0.0, pow(1.0 - (u - 0.10) / 0.90, 1.45))

            // 纯色外尾迹 + 亮芯两段绘制，避免逐射线创建 LinearGradient 造成 120Hz 分配开销
            for ray in shell.rays {
                let tailSpan = ray.isOuterRing ? 0.135 : 0.095
                let dtTail = max(0.0, effectiveT - tailSpan)
                let dtMid = max(0.0, effectiveT - tailSpan * 0.45)

                let pHead = rayPoint(cx: cx, cy: cy, ray: ray, t: effectiveT)
                let pMid = rayPoint(cx: cx, cy: cy, ray: ray, t: dtMid)
                let pTail = rayPoint(cx: cx, cy: cy, ray: ray, t: dtTail)

                var outerTrail = Path()
                outerTrail.move(to: pTail)
                outerTrail.addQuadCurve(to: pHead, control: pMid)

                var innerTrail = Path()
                innerTrail.move(to: pMid)
                innerTrail.addLine(to: pHead)

                let strokeW = ray.thickness * CGFloat(0.48 + 0.52 * (1.0 - u))
                ctx.stroke(
                    outerTrail,
                    with: .color(ray.color.opacity(0.62 * fadeOut)),
                    style: StrokeStyle(lineWidth: strokeW * 1.18, lineCap: .round)
                )
                ctx.stroke(
                    innerTrail,
                    with: .color(ray.coreColor.opacity(0.94 * fadeOut)),
                    style: StrokeStyle(lineWidth: max(1.1, strokeW * 0.62), lineCap: .round)
                )

                let headR = Double(strokeW) * 0.92
                let glowR = headR * 2.2
                let glowRect = CGRect(x: pHead.x - glowR, y: pHead.y - glowR, width: glowR * 2, height: glowR * 2)
                let headRect = CGRect(x: pHead.x - headR, y: pHead.y - headR, width: headR * 2, height: headR * 2)
                ctx.fill(Path(ellipseIn: glowRect), with: .color(ray.color.opacity(0.32 * fadeOut)))
                ctx.fill(Path(ellipseIn: headRect), with: .color(Color.white.opacity(0.95 * fadeOut)))
            }
        }
    }

    private func drawWillowGlitters(ctx: inout GraphicsContext, width w: Double, height h: Double, elapsed: Double) {
        for g in glitters {
            let localT = elapsed - g.delay
            guard localT >= 0 && localT < g.duration else { continue }
            let u = localT / g.duration
            let cx = w * g.normX
            let cy = h * g.normY
            let travel = (1.0 - exp(-2.4 * localT)) / 2.4
            let gx = cx + cos(g.angle) * g.speed * travel
            let gy = cy + sin(g.angle) * g.speed * travel + 0.5 * g.gravity * localT * localT

            let env = u < 0.12 ? (u / 0.12) : max(0.0, 1.0 - (u - 0.12) / 0.88)
            let twinkle = 0.30 + 0.70 * abs(sin(localT * g.twinkleFreq + g.twinklePhase))
            let alpha = env * twinkle * 0.95
            let r = Double(g.radius) * (0.68 + 0.32 * twinkle)

            let outerRect = CGRect(x: gx - r * 2.0, y: gy - r * 2.0, width: r * 4.0, height: r * 4.0)
            let innerRect = CGRect(x: gx - r, y: gy - r, width: r * 2.0, height: r * 2.0)
            ctx.fill(Path(ellipseIn: outerRect), with: .color(g.color.opacity(alpha * 0.30)))
            ctx.fill(Path(ellipseIn: innerRect), with: .color(g.color.opacity(alpha)))
        }
    }

    private func drawPrismBubbles(ctx: inout GraphicsContext, width w: Double, height h: Double, elapsed: Double) {
        for b in bubbles {
            let localT = elapsed - b.delay
            guard localT >= 0 && localT < b.duration else { continue }
            let u = localT / b.duration
            let cx = w * b.normX
            let cy = h * b.normY
            let ease = 1.0 - pow(1.0 - u, 2.3)
            let bx = cx + cos(b.angle) * b.radialSpeed * ease + sin(u * .pi * b.swayFreq) * b.swayAmp
            let by = cy + sin(b.angle) * (b.radialSpeed * 0.72) * ease - b.riseHeight * u

            let appear = u < 0.14 ? (u / 0.14) : 1.0
            let fadeTail = u > 0.72 ? max(0.0, (1.0 - u) / 0.28) : 1.0
            let scale = 0.58 + 0.42 * min(1.0, u / 0.22)
            let r = Double(b.radius) * scale
            let alpha = appear * fadeTail * 0.72
            let rect = CGRect(x: bx - r, y: by - r, width: r * 2, height: r * 2)

            ctx.fill(Path(ellipseIn: rect), with: .color(b.tintColor.opacity(alpha * 0.18)))
            ctx.stroke(Path(ellipseIn: rect), with: .color(b.ringColor.opacity(alpha * 0.72)), lineWidth: max(1.0, CGFloat(r * 0.09)))
            let hiR = r * 0.26
            let hiRect = CGRect(x: bx - r * 0.38 - hiR, y: by - r * 0.38 - hiR, width: hiR * 2, height: hiR * 2)
            ctx.fill(Path(ellipseIn: hiRect), with: .color(Color.white.opacity(alpha * 0.78)))
        }
    }

    private func drawSilkPetals(ctx: inout GraphicsContext, width w: Double, height h: Double, elapsed: Double) {
        let petalDur = activeIsGentleWeather ? 1.45 : (activeIsGrand ? 1.52 : 0.92)
        for p in petals {
            let localT = elapsed - p.delay
            guard localT >= 0 && localT < petalDur else { continue }
            let u = localT / petalDur
            let cx = w * p.normX
            let cy = h * p.normY
            let ease = 1.0 - pow(1.0 - u, 2.7)
            let flutter = sin(u * .pi * 2.6) * 8.0
            let px = cx + cos(p.angle) * p.distance * ease + flutter
            let py = cy + sin(p.angle) * p.distance * 0.76 * ease - 22.0 * (1.0 - pow(1.0 - u, 1.8)) + 68.0 * u * u
            let alpha = u < 0.14 ? (u / 0.14) : max(0.0, 1.0 - (u - 0.14) / 0.86)
            let flipScale = max(0.28, abs(cos(u * .pi * p.spinSpeed)))

            var copy = ctx
            copy.translateBy(x: px, y: py)
            copy.rotate(by: .degrees(p.rot * u))
            copy.scaleBy(x: 1.0, y: flipScale)
            let rect = CGRect(x: -p.w * 0.5, y: -p.h * 0.5, width: p.w, height: p.h)
            copy.fill(Path(ellipseIn: rect), with: .color(p.color.opacity(alpha * 0.86)))
        }
    }

    private func rayPoint(cx: Double, cy: Double, ray: FireworkRaySpec, t: Double) -> CGPoint {
        let factor = (1.0 - exp(-ray.drag * t)) / ray.drag
        let x = cx + cos(ray.angle) * ray.speed * factor
        let y = cy + sin(ray.angle) * ray.speed * factor + 0.5 * ray.gravity * t * t
        return CGPoint(x: x, y: y)
    }

    private func makeShell(
        normX: Double,
        normY: Double,
        delay: Double,
        duration: Double,
        outerCount: Int,
        innerCount: Int,
        baseSpeed: Double,
        palette: [Color],
        flashColor: Color,
        flashRadius: Double,
        seed: Int
    ) -> FireworkShellSpec {
        var rays: [FireworkRaySpec] = []
        rays.reserveCapacity(outerCount + innerCount)

        for i in 0..<outerCount {
            let h1 = Double((seed * 7919 + i * 3571) % 1000) / 1000.0
            let h2 = Double((seed * 3137 + i * 6133) % 1000) / 1000.0
            let angle = (Double(i) / Double(outerCount)) * .pi * 2.0 + (h1 - 0.5) * 0.14
            let speed = baseSpeed * (0.78 + h2 * 0.40)
            rays.append(FireworkRaySpec(
                angle: angle,
                speed: speed,
                drag: 2.35 + h1 * 0.55,
                gravity: 138.0 + h2 * 46.0,
                thickness: CGFloat(2.2 + h1 * 1.1),
                color: palette[i % palette.count],
                coreColor: Color(hex: 0xFFF9E6),
                isOuterRing: true
            ))
        }

        for i in 0..<innerCount {
            let h1 = Double((seed * 5381 + i * 2903) % 1000) / 1000.0
            let angle = (Double(i) / Double(innerCount)) * .pi * 2.0 + 0.08 + (h1 - 0.5) * 0.16
            let speed = baseSpeed * (0.42 + h1 * 0.24)
            rays.append(FireworkRaySpec(
                angle: angle,
                speed: speed,
                drag: 2.75,
                gravity: 105.0,
                thickness: CGFloat(1.8 + h1 * 0.7),
                color: palette[(i + 1) % palette.count],
                coreColor: Color.white,
                isOuterRing: false
            ))
        }

        return FireworkShellSpec(
            normX: normX,
            normY: normY,
            delay: delay,
            duration: duration,
            flashColor: flashColor,
            flashRadius: flashRadius,
            rays: rays
        )
    }

    private func spawn(seed: Int) {
        let gentleMode = isGentleWeather
        let grandMode = isGrand && !gentleMode
        activeIsGentleWeather = gentleMode
        activeIsGrand = grandMode

        if gentleMode {
            shells = []
            gentleRipples = [
                GentleCloudRippleSpec(
                    normX: 0.50,
                    normY: 0.36,
                    delay: 0.0,
                    duration: 1.55,
                    maxRadius: 156.0,
                    ringColor: Color(hex: 0xF3D48B),
                    glowColor: Color(hex: 0xFCE8B4)
                ),
                GentleCloudRippleSpec(
                    normX: 0.50,
                    normY: 0.36,
                    delay: 0.24,
                    duration: 1.60,
                    maxRadius: 218.0,
                    ringColor: Color(hex: 0xA9C6D9),
                    glowColor: Color(hex: 0xF7E3AF)
                ),
                GentleCloudRippleSpec(
                    normX: 0.50,
                    normY: 0.36,
                    delay: 0.48,
                    duration: 1.45,
                    maxRadius: 268.0,
                    ringColor: Color(hex: 0x9BE3BF),
                    glowColor: Color(hex: 0xD8E8F0)
                )
            ]

            // 柔和暖金细星（低速度轻飘、缓闪烁，零强闪爆裂）
            let glitterCount = 18
            var gList: [WillowGlitterSpec] = []
            gList.reserveCapacity(glitterCount)
            let gentleStarColors = [
                Color(hex: 0xF5D993),
                Color(hex: 0xFCEBC0),
                Color(hex: 0xA8C5D8),
                Color(hex: 0x9AD4B8)
            ]
            for i in 0..<glitterCount {
                let h1 = Double((seed * 4219 + i * 1973) % 1000) / 1000.0
                let h2 = Double((seed * 6311 + i * 3517) % 1000) / 1000.0
                let angle = (Double(i) / Double(glitterCount)) * .pi * 2.0 + (h1 - 0.5) * 0.35
                gList.append(WillowGlitterSpec(
                    normX: 0.50,
                    normY: 0.36,
                    angle: angle,
                    speed: 62.0 + h2 * 96.0,
                    gravity: 34.0 + h1 * 26.0,
                    delay: Double(i % 4) * 0.09 + h1 * 0.08,
                    duration: 1.25 + h2 * 0.38,
                    radius: CGFloat(1.3 + h1 * 1.1),
                    twinkleFreq: 5.5 + h2 * 4.5,
                    twinklePhase: h1 * .pi * 2.0,
                    color: gentleStarColors[i % gentleStarColors.count]
                ))
            }
            glitters = gList

            // 轻柔散景微光气泡
            let bubbleCount = 4
            var bList: [PrismBubbleSpec] = []
            bList.reserveCapacity(bubbleCount)
            let gentleBubbles: [(Color, Color)] = [
                (Color(hex: 0xF3D48B), Color(hex: 0xFCE8B4)),
                (Color(hex: 0x9BC2D6), Color(hex: 0xD2E5F0))
            ]
            for i in 0..<bubbleCount {
                let h1 = Double((seed * 2713 + i * 1609) % 1000) / 1000.0
                let angle = (Double(i) / Double(bubbleCount)) * .pi * 2.0 + 0.4
                let pair = gentleBubbles[i % gentleBubbles.count]
                bList.append(PrismBubbleSpec(
                    normX: 0.50,
                    normY: 0.38,
                    angle: angle,
                    radialSpeed: 46.0 + h1 * 48.0,
                    riseHeight: 36.0 + h1 * 28.0,
                    radius: CGFloat(7.0 + Double(i % 3) * 2.6),
                    swayFreq: 1.2 + h1 * 0.8,
                    swayAmp: 7.0 + h1 * 6.0,
                    delay: 0.08 + Double(i) * 0.08,
                    duration: 1.35 + h1 * 0.25,
                    ringColor: pair.0,
                    tintColor: pair.1
                ))
            }
            bubbles = bList

            // 少数云朵/花瓣轻飘
            let petalCount = 8
            var pList: [SilkPetalSpec] = []
            pList.reserveCapacity(petalCount)
            let gentlePetalColors = [Color(hex: 0xF5DD9E), Color(hex: 0xB8D4E3), Color(hex: 0xA8D9BF)]
            for i in 0..<petalCount {
                let angle = (Double(i) / Double(petalCount)) * .pi * 2.0
                let dist = 54.0 + Double((i * 19 + seed * 5) % 64)
                pList.append(SilkPetalSpec(
                    normX: 0.50,
                    normY: 0.36,
                    angle: angle,
                    distance: dist,
                    w: CGFloat(6.5 + Double(i % 3) * 1.4),
                    h: CGFloat(3.8 + Double(i % 2) * 1.0),
                    rot: Double(((i * 41) % 180) - 90),
                    spinSpeed: 1.0 + Double(i % 2) * 0.4,
                    delay: 0.06 + Double(i % 4) * 0.05,
                    color: gentlePetalColors[i % gentlePetalColors.count]
                ))
            }
            petals = pList

            activeSeed = seed
            burstStart = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                if activeSeed == seed {
                    burstStart = nil
                }
            }
            return
        }

        gentleRipples = []
        var builtShells: [FireworkShellSpec] = []
        if grandMode {
            // 0ms 主礼花居中上部瞬爆（零延迟）
            builtShells.append(makeShell(
                normX: 0.50, normY: 0.34, delay: 0.0, duration: 1.38,
                outerCount: 32, innerCount: 14, baseSpeed: 415.0,
                palette: Self.goldPalette, flashColor: Color(hex: 0xFFB838), flashRadius: 126.0, seed: seed + 1
            ))
            // +0.15s 左上方珊瑚樱粉副礼花
            builtShells.append(makeShell(
                normX: 0.24, normY: 0.26, delay: 0.15, duration: 1.30,
                outerCount: 22, innerCount: 10, baseSpeed: 335.0,
                palette: Self.sakuraPalette, flashColor: Color(hex: 0xF26D5B), flashRadius: 96.0, seed: seed + 11
            ))
            // +0.29s 右上方翡翠晴空副礼花
            builtShells.append(makeShell(
                normX: 0.77, normY: 0.28, delay: 0.29, duration: 1.30,
                outerCount: 22, innerCount: 10, baseSpeed: 345.0,
                palette: Self.emeraldPalette, flashColor: Color(hex: 0x2FB980), flashRadius: 98.0, seed: seed + 23
            ))
            // +0.44s 高空璀璨终章礼花
            builtShells.append(makeShell(
                normX: 0.52, normY: 0.20, delay: 0.44, duration: 1.46,
                outerCount: 26, innerCount: 12, baseSpeed: 385.0,
                palette: Self.goldPalette + Self.sakuraPalette, flashColor: Color(hex: 0xFFCE54), flashRadius: 112.0, seed: seed + 37
            ))
        } else {
            builtShells.append(makeShell(
                normX: 0.50, normY: 0.34, delay: 0.0, duration: 1.05,
                outerCount: 22, innerCount: 10, baseSpeed: 310.0,
                palette: Self.goldPalette, flashColor: Color(hex: 0xFFB838), flashRadius: 92.0, seed: seed + 3
            ))
        }
        shells = builtShells

        // 柳丝垂落闪烁金粉
        let glitterCount = grandMode ? 40 : 16
        var gList: [WillowGlitterSpec] = []
        gList.reserveCapacity(glitterCount)
        let glitterOrigins: [(Double, Double, Double)] = grandMode
            ? [(0.50, 0.34, 0.12), (0.24, 0.26, 0.28), (0.77, 0.28, 0.42), (0.52, 0.20, 0.56)]
            : [(0.50, 0.34, 0.08)]
        for i in 0..<glitterCount {
            let origin = glitterOrigins[i % glitterOrigins.count]
            let h1 = Double((seed * 4219 + i * 1973) % 1000) / 1000.0
            let h2 = Double((seed * 6311 + i * 3517) % 1000) / 1000.0
            let angle = (Double(i) / Double(glitterCount)) * .pi * 2.0 + (h1 - 0.5) * 0.4
            gList.append(WillowGlitterSpec(
                normX: origin.0,
                normY: origin.1,
                angle: angle,
                speed: 170.0 + h2 * 225.0,
                gravity: 165.0 + h1 * 80.0,
                delay: origin.2 + h1 * 0.14,
                duration: grandMode ? (1.12 + h2 * 0.42) : 0.82,
                radius: CGFloat(1.5 + h1 * 1.6),
                twinkleFreq: 16.0 + h2 * 14.0,
                twinklePhase: h1 * .pi * 2.0,
                color: (i % 3 == 0) ? Color(hex: 0xFFCE54) : ((i % 3 == 1) ? Color(hex: 0xF2845C) : Color(hex: 0x4FC397))
            ))
        }
        glitters = gList

        // 轻盈七彩散景气泡点缀（延续高定通透光斑质感）
        let bubbleCount = grandMode ? 8 : 4
        var bList: [PrismBubbleSpec] = []
        bList.reserveCapacity(bubbleCount)
        let bubbleColors: [(Color, Color)] = [
            (Color(hex: 0x4FC397), Color(hex: 0x7EE3B3)),
            (Color(hex: 0xF48CA8), Color(hex: 0xF8BDD0)),
            (Color(hex: 0xF6B94E), Color(hex: 0xFFE38E)),
            (Color(hex: 0x6BB2F5), Color(hex: 0xB8D8F5))
        ]
        for i in 0..<bubbleCount {
            let h1 = Double((seed * 2713 + i * 1609) % 1000) / 1000.0
            let angle = (Double(i) / Double(bubbleCount)) * .pi * 2.0 + 0.35 + (h1 - 0.5) * 0.35
            let pair = bubbleColors[i % bubbleColors.count]
            bList.append(PrismBubbleSpec(
                normX: 0.50,
                normY: 0.38,
                angle: angle,
                radialSpeed: 88.0 + h1 * 115.0,
                riseHeight: 44.0 + h1 * 48.0,
                radius: CGFloat(8.5 + Double(i % 4) * 3.8),
                swayFreq: 1.6 + h1 * 1.4,
                swayAmp: 10.0 + h1 * 10.0,
                delay: 0.04 + Double(i % 4) * 0.06,
                duration: grandMode ? (1.35 + h1 * 0.35) : 0.88,
                ringColor: pair.0,
                tintColor: pair.1
            ))
        }
        bubbles = bList

        // 丝绒飘瓣点缀
        let petalCount = grandMode ? 16 : 8
        var pList: [SilkPetalSpec] = []
        pList.reserveCapacity(petalCount)
        let petalColors = [Color(hex: 0xF28472), Color(hex: 0x4FC397), Color(hex: 0xF5B841), Color(hex: 0xEE8CB4)]
        for i in 0..<petalCount {
            let angle = (Double(i) / Double(petalCount)) * .pi * 2.0 + Double((i % 5) - 2) * 0.12
            let dist = (grandMode ? 95.0 : 62.0) + Double((i * 23 + seed * 7) % 118)
            pList.append(SilkPetalSpec(
                normX: 0.50,
                normY: 0.36,
                angle: angle,
                distance: dist,
                w: CGFloat(7.5 + Double(i % 4) * 1.8),
                h: CGFloat(4.2 + Double(i % 3) * 1.2),
                rot: Double(((i * 53) % 320) - 160),
                spinSpeed: 1.4 + Double(i % 3) * 0.55,
                delay: 0.05 + Double(i % 6) * 0.03,
                color: petalColors[i % petalColors.count]
            ))
        }
        petals = pList

        activeSeed = seed
        burstStart = Date()
        let clearDelay: Double = grandMode ? 2.30 : 1.20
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
