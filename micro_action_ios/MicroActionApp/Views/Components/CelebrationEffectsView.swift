import SwiftUI
import UIKit

/// 0.72 秒视触三感合一蓄力共振按钮（兼容 Reduce Motion，无旧星芒/旧贴图）
struct ChargeToShineButton: View {
    let label: String
    var chargingLabel: String = "正在共振..."
    var completedLabel: String = "已记下此刻"
    var allowQuickTapClose: Bool = false
    var resetAfterCompletion: Bool = false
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
    var tilt: CGSize = .zero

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
        .frame(height: useOrbPulse ? 112 : 48)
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
        let activeProgress = completedOnce ? 1.0 : (isPressing ? progress : 0.0)

        ZStack {
            // 1. 印章背后随蓄力渐强的温柔暖金背光晕
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(hex: 0xF3D48B).opacity(
                                completedOnce ? 0.42 : (isPressing ? (0.16 + 0.34 * progress) : (isIdleBreathing ? 0.24 : 0.10))
                            ),
                            Color(hex: 0xE6B07A).opacity(isPressing ? 0.14 * progress : 0.04),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 26,
                        endRadius: 68
                    )
                )
                .frame(width: 132, height: 132)
                .scaleEffect(isPressing ? (1.0 + 0.16 * progress) : (isIdleBreathing ? 1.06 : 0.94))
                .allowsHitTesting(false)

            // 2. 按住时双圈向内温柔收缩的聚能光波
            if isPressing && !reduceMotion {
                ForEach(0..<2, id: \.self) { idx in
                    let wavePhase = (elapsed * 1.45 + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1.0)
                    let ringAlpha = sin(wavePhase * .pi) * (0.28 + 0.42 * progress)
                    Circle()
                        .stroke(
                            Color(hex: 0xF5DEA6).opacity(ringAlpha),
                            lineWidth: 2.2 * (1.0 - wavePhase * 0.45)
                        )
                        .frame(width: 96, height: 96)
                        .scaleEffect(1.48 - wavePhase * 0.50)
                        .allowsHitTesting(false)
                }
            }

            // 3. 满格瞬间：印章外环震碎波纹 + 12 粒暖金微晶迸射
            if burstRingOpacity > 0.001 {
                Circle()
                    .stroke(Color(hex: 0xF6DFA2), lineWidth: 3.2)
                    .frame(width: 96, height: 96)
                    .scaleEffect(burstRingScale * 1.24)
                    .opacity(burstRingOpacity)
                    .allowsHitTesting(false)

                ForEach(0..<12, id: \.self) { idx in
                    let angle = (Double(idx) / 12.0) * .pi * 2.0 + 0.18
                    let dist = 48.0 + (Double(burstRingScale) - 1.0) * 165.0
                    Circle()
                        .fill(idx.isMultiple(of: 2) ? Color(hex: 0xFBE5A4) : Color(hex: 0xE8B49A))
                        .frame(width: idx.isMultiple(of: 3) ? 5.0 : 3.5, height: idx.isMultiple(of: 3) ? 5.0 : 3.5)
                        .offset(x: cos(angle) * dist, y: sin(angle) * dist)
                        .opacity(burstRingOpacity)
                        .allowsHitTesting(false)
                }
            }

            // 4. 外绕细线底轨 + 香槟金渐进聚能进度圆环
            Circle()
                .stroke(
                    Color(hex: 0xD8AE62).opacity(isPressing || completedOnce ? 0.24 : 0.34),
                    style: StrokeStyle(lineWidth: 1.4, dash: [4, 3.5])
                )
                .frame(width: 102, height: 102)
                .allowsHitTesting(false)

            if activeProgress > 0.005 {
                Circle()
                    .trim(from: 0, to: CGFloat(activeProgress))
                    .stroke(
                        AngularGradient(
                            colors: [
                                Color(hex: 0xDFB15E),
                                Color(hex: 0xFCE8AD),
                                Color(hex: 0xE69E7A),
                                Color(hex: 0xDFB15E)
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 3.2, lineCap: .round)
                    )
                    .frame(width: 102, height: 102)
                    .rotationEffect(.degrees(-90))
                    .shadow(color: Color(hex: 0xF5D284).opacity(0.45), radius: 5)
                    .allowsHitTesting(false)
            }

            // 5. 核心 90pt 暖陶手工有机火漆圆章 + 居中活态小圆雀
            ArtisanWaxSealView(
                diameter: 90,
                birdAsset: "CanopyBirdStamp",
                birdScale: 0.72,
                livingPerformance: completedOnce
                    ? .cheerClap
                    : .stampPush(progress: CGFloat(progress), stamped: false),
                tilt: tilt,
                rotationDegrees: completedOnce ? -4 : (isPressing ? -2.0 * progress : 0),
                isStaticExport: false,
                showSoftRimGlow: true
            )
            .scaleEffect(completedOnce ? 1.07 : (isPressing ? 0.94 : 1.0))
            .scaleEffect(0.97 + 0.06 * bloomOpacity)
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
        .frame(width: 112, height: 112)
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

/// 烟花气泡 2.0：印章光环震碎 + 高定七彩透明光斑气泡 + 柔光烟花礼花束 + 莫兰迪立体水彩飘瓣（120Hz 原生 Canvas，零五角星、零禁用符号）
struct BotanicalPetalDewBurstLayer: View {
    let burstId: Int
    var isGrand: Bool = true
    var originPoint: CGPoint? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burstStart: Date? = nil
    @State private var activeSeed: Int = 0
    @State private var petals: [MorandiPetalSpec] = []
    @State private var bubbles: [PrismBubbleSpec] = []
    @State private var fireworkTrails: [FireworkTrailSpec] = []
    @State private var shatterSparks: [ShatterSparkSpec] = []

    private static let palette: [Color] = [
        Color(hex: 0xE8B49B),
        Color(hex: 0x99C4A7),
        Color(hex: 0xE5C17A),
        Color(hex: 0xEECEC0),
        Color(hex: 0x7CA78D),
        Color(hex: 0xF3DDB4)
    ]

    private static let prismRings: [(Color, Color, Color)] = [
        (Color(hex: 0xA8DFCF), Color(hex: 0xF7C7D4), Color(hex: 0xF6DC97)),
        (Color(hex: 0xB8D8F5), Color(hex: 0xEAD4F4), Color(hex: 0xF5D29A)),
        (Color(hex: 0xF5CEB8), Color(hex: 0xBCE3C7), Color(hex: 0xF7E3AC))
    ]

    private struct MorandiPetalSpec {
        let angle: Double
        let distance: Double
        let w: CGFloat
        let h: CGFloat
        let rot: Double
        let spinSpeed: Double
        let delay: Double
        let color: Color
    }

    private struct PrismBubbleSpec {
        let angle: Double
        let radialSpeed: Double
        let riseHeight: Double
        let radius: CGFloat
        let swayFreq: Double
        let swayAmp: Double
        let delay: Double
        let popAt: Double
        let ringIndex: Int
        let baseAlpha: Double
    }

    private struct FireworkTrailSpec {
        let angle: Double
        let length: Double
        let curveLift: Double
        let delay: Double
        let color: Color
        let headRadius: CGFloat
    }

    private struct ShatterSparkSpec {
        let angle: Double
        let distance: Double
        let radius: CGFloat
        let color: Color
    }

    var body: some View {
        Group {
            if let start = burstStart, !reduceMotion, !UISnapshotLaunchConfig.isEnabled {
                TimelineView(.animation) { timeline in
                    let elapsed = max(0, timeline.date.timeIntervalSince(start))
                    let totalDur: Double = isGrand ? 1.55 : 0.96
                    if elapsed < totalDur {
                        Canvas { ctx, size in
                            let cx: Double
                            let cy: Double
                            if let op = originPoint, op.x > 1, op.y > 1 {
                                cx = Double(op.x)
                                cy = Double(op.y)
                            } else {
                                cx = Double(size.width) * 0.5
                                cy = Double(size.height) * (isGrand ? 0.66 : 0.34)
                            }

                            // 1. 印章光环震碎层（3 圈柔和扩散环 + 暖金微晶迸裂）
                            for ringIdx in 0..<3 {
                                let localT = max(0, elapsed - Double(ringIdx) * 0.065)
                                let u = min(1.0, localT / 0.62)
                                if localT > 0 && u < 1.0 {
                                    let ease = 1.0 - pow(1.0 - u, 3.0)
                                    let maxR = ringIdx == 0 ? 176.0 : (ringIdx == 1 ? 136.0 : 98.0)
                                    let r = 24.0 + ease * maxR
                                    let alpha = (1.0 - u) * (ringIdx == 0 ? 0.52 : 0.34)
                                    let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                                    let strokeColor = ringIdx == 1 ? Color(hex: 0x9AD2B6) : Color(hex: 0xE7BF71)
                                    ctx.stroke(Path(ellipseIn: rect), with: .color(strokeColor.opacity(alpha)), lineWidth: 2.0 - CGFloat(u) * 0.9)
                                }
                            }

                            let sparkU = min(1.0, elapsed / 0.56)
                            if sparkU < 1.0 {
                                let se = 1.0 - pow(1.0 - sparkU, 2.8)
                                let sAlpha = (1.0 - sparkU) * 0.92
                                for sp in shatterSparks {
                                    let sx = cx + cos(sp.angle) * sp.distance * se
                                    let sy = cy + sin(sp.angle) * sp.distance * se
                                    ctx.fill(
                                        Path(ellipseIn: CGRect(x: sx - Double(sp.radius), y: sy - Double(sp.radius), width: Double(sp.radius * 2), height: Double(sp.radius * 2))),
                                        with: .color(sp.color.opacity(sAlpha))
                                    )
                                }
                            }

                            // 2. 柔光烟花礼花束（带微弧抛物尾迹与末端光珠）
                            let trailDur = isGrand ? 0.96 : 0.64
                            for tr in fireworkTrails {
                                let localT = max(0, elapsed - tr.delay)
                                let u = min(1.0, localT / trailDur)
                                guard localT > 0 && u < 1.0 else { continue }
                                let headEase = 1.0 - pow(1.0 - u, 2.6)
                                let tailEase = 1.0 - pow(1.0 - max(0, u - 0.19), 2.2)

                                let hx = cx + cos(tr.angle) * tr.length * headEase
                                let hy = cy + sin(tr.angle) * tr.length * headEase - tr.curveLift * headEase + 28.0 * headEase * headEase
                                let tx = cx + cos(tr.angle) * tr.length * tailEase
                                let ty = cy + sin(tr.angle) * tr.length * tailEase - tr.curveLift * tailEase + 28.0 * tailEase * tailEase

                                let alpha = u < 0.14 ? (u / 0.14) : max(0, 1.0 - (u - 0.14) / 0.86)
                                var trailPath = Path()
                                trailPath.move(to: CGPoint(x: tx, y: ty))
                                trailPath.addLine(to: CGPoint(x: hx, y: hy))
                                ctx.stroke(
                                    trailPath,
                                    with: .linearGradient(
                                        Gradient(colors: [tr.color.opacity(0.02), tr.color.opacity(0.74 * alpha)]),
                                        startPoint: CGPoint(x: tx, y: ty),
                                        endPoint: CGPoint(x: hx, y: hy)
                                    ),
                                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                                )
                                let hr = Double(tr.headRadius) * (0.7 + 0.3 * (1.0 - u))
                                ctx.fill(
                                    Path(ellipseIn: CGRect(x: hx - hr, y: hy - hr, width: hr * 2, height: hr * 2)),
                                    with: .color(Color.white.opacity(0.85 * alpha))
                                )
                            }

                            // 3. 高定七彩透明光斑气泡（Prism Bokeh Bubbles）
                            let bubbleDur = isGrand ? 1.48 : 0.90
                            for b in bubbles {
                                let localT = max(0, elapsed - b.delay)
                                let u = min(1.0, localT / bubbleDur)
                                guard localT > 0 && u < 1.0 else { continue }

                                let ease = 1.0 - pow(1.0 - u, 2.2)
                                let bx = cx + cos(b.angle) * b.radialSpeed * ease + sin(u * .pi * b.swayFreq) * b.swayAmp
                                let by = cy + sin(b.angle) * (b.radialSpeed * 0.72) * ease - b.riseHeight * u

                                let colors = Self.prismRings[b.ringIndex % Self.prismRings.count]
                                if u < b.popAt {
                                    let appear = u < 0.12 ? (u / 0.12) : 1.0
                                    let fadeTail = u > (b.popAt - 0.14) ? max(0, (b.popAt - u) / 0.14) : 1.0
                                    let popScale = u > (b.popAt - 0.08) ? (1.0 + ((u - (b.popAt - 0.08)) / 0.08) * 0.22) : (0.55 + 0.45 * min(1.0, u / 0.20))
                                    let r = Double(b.radius) * popScale
                                    let alpha = b.baseAlpha * appear * fadeTail
                                    let rect = CGRect(x: bx - r, y: by - r, width: r * 2, height: r * 2)

                                    // 通透散景内核
                                    ctx.fill(
                                        Path(ellipseIn: rect),
                                        with: .radialGradient(
                                            Gradient(colors: [
                                                Color.white.opacity(0.05 * alpha),
                                                colors.0.opacity(0.14 * alpha),
                                                colors.1.opacity(0.24 * alpha)
                                            ]),
                                            center: CGPoint(x: bx, y: by),
                                            startRadius: CGFloat(r * 0.15),
                                            endRadius: CGFloat(r)
                                        )
                                    )
                                    // 虹彩薄膜边缘光环
                                    ctx.stroke(
                                        Path(ellipseIn: rect),
                                        with: .linearGradient(
                                            Gradient(colors: [
                                                colors.0.opacity(0.68 * alpha),
                                                colors.1.opacity(0.62 * alpha),
                                                colors.2.opacity(0.66 * alpha)
                                            ]),
                                            startPoint: CGPoint(x: bx - r, y: by - r),
                                            endPoint: CGPoint(x: bx + r, y: by + r)
                                        ),
                                        lineWidth: max(0.9, r * 0.085)
                                    )
                                    // 左上晶莹月牙反光点
                                    let specW = r * 0.34
                                    let specH = r * 0.19
                                    var specCtx = ctx
                                    specCtx.translateBy(x: bx - r * 0.34, y: by - r * 0.36)
                                    specCtx.rotate(by: .degrees(-36))
                                    specCtx.fill(
                                        Path(ellipseIn: CGRect(x: -specW * 0.5, y: -specH * 0.5, width: specW, height: specH)),
                                        with: .color(Color.white.opacity(0.76 * alpha))
                                    )
                                    // 右下微弱暖金折射光点
                                    let dotR = max(1.2, r * 0.10)
                                    ctx.fill(
                                        Path(ellipseIn: CGRect(x: bx + r * 0.36 - dotR, y: by + r * 0.36 - dotR, width: dotR * 2, height: dotR * 2)),
                                        with: .color(colors.2.opacity(0.55 * alpha))
                                    )
                                } else {
                                    // 气泡破灭水雾余韵（3 颗极微星雾点）
                                    let pu = (u - b.popAt) / max(0.05, 1.0 - b.popAt)
                                    let pAlpha = (1.0 - pu) * 0.45 * b.baseAlpha
                                    for k in 0..<3 {
                                        let ka = Double(k) * 2.094 + b.angle
                                        let kd = Double(b.radius) * (1.05 + pu * 0.9)
                                        let mr = max(1.0, Double(b.radius) * 0.12 * (1.0 - pu * 0.5))
                                        ctx.fill(
                                            Path(ellipseIn: CGRect(x: bx + cos(ka) * kd - mr, y: by + sin(ka) * kd - mr, width: mr * 2, height: mr * 2)),
                                            with: .color(colors.0.opacity(pAlpha))
                                        )
                                    }
                                }
                            }

                            // 4. 莫兰迪立体水彩飘瓣
                            let petalDur = isGrand ? 1.38 : 0.88
                            for p in petals {
                                let localT = max(0, elapsed - p.delay)
                                let u = min(1.0, localT / max(0.3, petalDur - p.delay))
                                guard localT > 0 && u < 1.0 else { continue }
                                let ease = 1.0 - pow(1.0 - u, 2.8)
                                let flutter = sin(u * .pi * 2.4) * 7.5
                                let dx = cos(p.angle) * p.distance * ease + flutter
                                let dy = sin(p.angle) * p.distance * 0.78 * ease - 38.0 * (1.0 - pow(1.0 - u, 1.8)) + 44.0 * u * u
                                let alpha = u < 0.14 ? (u / 0.14) : max(0, 1.0 - (u - 0.14) / 0.86)
                                let flipScale = max(0.28, abs(cos(u * .pi * p.spinSpeed)))

                                var copy = ctx
                                copy.translateBy(x: cx + dx, y: cy + dy)
                                copy.rotate(by: .degrees(p.rot * u))
                                copy.scaleBy(x: 1.0, y: flipScale)
                                let rect = CGRect(x: -p.w * 0.5, y: -p.h * 0.5, width: p.w, height: p.h)
                                copy.fill(Path(ellipseIn: rect), with: .color(p.color.opacity(alpha * 0.92)))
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
        // 1. 印章震碎微晶
        let sparkCount = isGrand ? 18 : 10
        var spList: [ShatterSparkSpec] = []
        spList.reserveCapacity(sparkCount)
        for i in 0..<sparkCount {
            let a = (Double(i) / Double(sparkCount)) * .pi * 2.0 + Double(i % 3) * 0.08
            spList.append(ShatterSparkSpec(
                angle: a,
                distance: (isGrand ? 64.0 : 48.0) + Double((i * 17 + seed * 5) % 58),
                radius: CGFloat(1.6 + Double(i % 3) * 0.7),
                color: i.isMultiple(of: 2) ? Color(hex: 0xFCE6A6) : Color(hex: 0xF0C2A8)
            ))
        }
        shatterSparks = spList

        // 2. 柔光烟花礼花束
        let trailCount = isGrand ? 22 : 12
        var trList: [FireworkTrailSpec] = []
        trList.reserveCapacity(trailCount)
        for i in 0..<trailCount {
            // 扇形向上与四周均匀铺开
            let baseAngle = -Double.pi * 0.5 + ((Double(i) / Double(trailCount)) - 0.5) * .pi * 1.65
            let trailColors: [Color] = [
                Color(hex: 0xF6D98F),
                Color(hex: 0xF1BEA8),
                Color(hex: 0xCBE6D3),
                Color(hex: 0xFFF7E2)
            ]
            trList.append(FireworkTrailSpec(
                angle: baseAngle + Double((i % 3) - 1) * 0.06,
                length: (isGrand ? 128.0 : 88.0) + Double((i * 23 + seed * 11) % 94),
                curveLift: 24.0 + Double(i % 5) * 8.0,
                delay: Double(i % 4) * 0.025,
                color: trailColors[i % trailColors.count],
                headRadius: CGFloat(2.0 + Double(i % 3) * 0.5)
            ))
        }
        fireworkTrails = trList

        // 3. 高定七彩透明光斑气泡
        let bubbleCount = isGrand ? 28 : 16
        var bList: [PrismBubbleSpec] = []
        bList.reserveCapacity(bubbleCount)
        for i in 0..<bubbleCount {
            let spreadAngle = -Double.pi * 0.5 + ((Double(i) / Double(bubbleCount)) - 0.5) * .pi * 1.48
            bList.append(PrismBubbleSpec(
                angle: spreadAngle + Double((i % 5) - 2) * 0.07,
                radialSpeed: (isGrand ? 76.0 : 52.0) + Double((i * 29 + seed * 13) % 116),
                riseHeight: (isGrand ? 95.0 : 62.0) + Double((i * 19) % 90),
                radius: CGFloat(6.5 + Double((i * 7 + seed) % 15)),
                swayFreq: 1.8 + Double(i % 4) * 0.45,
                swayAmp: 6.0 + Double(i % 5) * 2.5,
                delay: 0.02 + Double(i % 6) * 0.032,
                popAt: 0.78 + Double(i % 5) * 0.035,
                ringIndex: i % Self.prismRings.count,
                baseAlpha: 0.68 + Double(i % 4) * 0.08
            ))
        }
        bubbles = bList

        // 4. 莫兰迪立体水彩飘瓣
        let petalCount = isGrand ? 28 : 16
        var pList: [MorandiPetalSpec] = []
        pList.reserveCapacity(petalCount)
        for i in 0..<petalCount {
            let angle = (Double(i) / Double(petalCount)) * .pi * 2.0 + Double((i % 5) - 2) * 0.11
            let dist = (isGrand ? 72.0 : 48.0) + Double((i * 21 + seed * 7) % 108)
            pList.append(MorandiPetalSpec(
                angle: angle,
                distance: dist,
                w: CGFloat(8.5 + Double(i % 4) * 2.2),
                h: CGFloat(5.0 + Double(i % 3) * 1.4),
                rot: Double(((i * 53) % 340) - 170),
                spinSpeed: 1.3 + Double(i % 3) * 0.65,
                delay: Double(i % 6) * 0.024,
                color: Self.palette[i % Self.palette.count]
            ))
        }
        petals = pList

        activeSeed = seed
        burstStart = Date()
        let clearDelay: Double = isGrand ? 1.60 : 1.00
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
