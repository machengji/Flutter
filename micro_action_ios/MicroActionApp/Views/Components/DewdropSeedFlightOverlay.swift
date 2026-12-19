import SwiftUI

/// 电影级流光花露归巢动效层（120Hz 单 Canvas 渲染，完整遵循 Reduce Motion）
/// - 卡片收起瞬间从卡片中心凝结为一缕暖金/翡翠流光花露，沿三次贝塞尔曲线先微降蓄力再轻盈扬升至右上角成长树徽标
/// - 28 段渐细丝绸流光彗尾 + 16 枚衰减星尘水雾 + 3 枚真实水彩小花瓣伴飞 + 切线朝向泪珠光核
/// - 抵达瞬间（0.72s）0ms 同步触发 `onArrived`（联动右上角数字平滑跳变与触觉），并在终点续播 0.38s 翡翠花露吸收涟漪
struct DewdropSeedFlightOverlay: View {
    let flightSignal: Int
    var startPoint: CGPoint? = nil
    var targetPoint: CGPoint? = nil
    var useWarmTone: Bool = false
    var onArrived: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flightStart: Date? = nil
    @State private var activeToken: Int = 0
    @State private var mistSpecs: [StardustMistSpec] = []

    private let flightDuration: TimeInterval = 0.72
    private let absorbDuration: TimeInterval = 0.38
    private var totalDuration: TimeInterval { flightDuration + absorbDuration }

    private struct StardustMistSpec {
        let birthU: Double
        let normalDrift: Double
        let riseDrift: Double
        let sizePt: Double
        let lifeSpan: Double
        let twinklePhase: Double
        let opacityScale: Double
    }

    var body: some View {
        GeometryReader { geo in
            let overlayOrigin = geo.frame(in: .global).origin
            let fallbackStart = CGPoint(x: geo.size.width * 0.50, y: geo.size.height * 0.50)
            let fallbackTarget = CGPoint(x: geo.size.width - 36, y: 62)
            let p0 = startPoint.map { CGPoint(x: $0.x - overlayOrigin.x, y: $0.y - overlayOrigin.y) } ?? fallbackStart
            let p3 = targetPoint.map { CGPoint(x: $0.x - overlayOrigin.x, y: $0.y - overlayOrigin.y) } ?? fallbackTarget

            if let start = flightStart, !reduceMotion, !UISnapshotLaunchConfig.isEnabled {
                TimelineView(.animation) { timeline in
                    let elapsed = max(0, timeline.date.timeIntervalSince(start))
                    if elapsed < totalDuration {
                        Canvas { ctx, _ in
                            let bokehImg = ctx.resolve(Image("CelebrationDewGoldBokeh"))
                            let sakuraImg = ctx.resolve(Image("CelebrationPetalSakuraA"))
                            let apricotImg = ctx.resolve(Image("CelebrationPetalApricot"))

                            let controls = makeCubicControls(p0: p0, p3: p3)
                            let p1 = controls.0
                            let p2 = controls.1

                            let primaryColor = useWarmTone ? Color(hex: 0xE8B959) : Color(hex: 0x3D9970)
                            let accentEmerald = Color(hex: 0x56B889)
                            let softGold = Color(hex: 0xFCE7B2)

                            let flightRawT = min(1.0, elapsed / flightDuration)
                            let u = filmEase(flightRawT)

                            // 1. 起点凝露收束环（卡片刚化作流光的刹那）
                            if flightRawT < 0.38 {
                                drawOriginCondenseRing(
                                    ctx: &ctx,
                                    origin: p0,
                                    progress: flightRawT / 0.38,
                                    primaryColor: primaryColor,
                                    softGold: softGold
                                )
                            }

                            // 2. 飞行主体（0.00s ~ 0.72s，末段 0.08s 温柔收尾融入归巢）
                            let tailFade: Double = elapsed <= flightDuration
                                ? 1.0
                                : max(0.0, 1.0 - (elapsed - flightDuration) / 0.14)
                            if tailFade > 0.01 {
                                drawSilkRibbonTrail(
                                    ctx: &ctx,
                                    p0: p0, p1: p1, p2: p2, p3: p3,
                                    headU: u,
                                    globalFade: tailFade,
                                    primaryColor: primaryColor,
                                    accentEmerald: accentEmerald,
                                    softGold: softGold
                                )

                                drawCompanionPetals(
                                    ctx: &ctx,
                                    p0: p0, p1: p1, p2: p2, p3: p3,
                                    headU: u,
                                    elapsed: elapsed,
                                    globalFade: tailFade,
                                    sakuraImg: sakuraImg,
                                    apricotImg: apricotImg
                                )
                            }

                            // 3. 沿轨迹衰减星尘水雾（余韵持续淡化至归巢后）
                            drawStardustMist(
                                ctx: &ctx,
                                p0: p0, p1: p1, p2: p2, p3: p3,
                                headU: u,
                                elapsed: elapsed,
                                bokehImg: bokehImg
                            )

                            // 4. 切线朝向流光泪珠核心
                            if elapsed <= flightDuration {
                                drawFlowingDewHead(
                                    ctx: &ctx,
                                    p0: p0, p1: p1, p2: p2, p3: p3,
                                    u: u,
                                    flightRawT: flightRawT,
                                    primaryColor: primaryColor,
                                    softGold: softGold,
                                    bokehImg: bokehImg
                                )
                            }

                            // 5. 抵达右上角成长树：翡翠花露归巢吸收涟漪（0.72s ~ 1.10s）
                            if elapsed >= flightDuration {
                                let absorbU = min(1.0, (elapsed - flightDuration) / absorbDuration)
                                drawArrivalEmeraldRipple(
                                    ctx: &ctx,
                                    target: p3,
                                    u: absorbU,
                                    accentEmerald: accentEmerald,
                                    softGold: softGold,
                                    bokehImg: bokehImg
                                )
                            }
                        }
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onChange(of: flightSignal) { newValue in
            guard newValue > 0 else { return }
            activeToken = newValue
            if reduceMotion {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    if activeToken == newValue {
                        onArrived?()
                    }
                }
                return
            }

            mistSpecs = buildMistSpecs(seed: newValue)
            flightStart = Date()

            // 抵达瞬间（0.72s）0ms 精准联动右上角数字跳变与触觉反馈
            DispatchQueue.main.asyncAfter(deadline: .now() + flightDuration) {
                if activeToken == newValue {
                    onArrived?()
                }
            }

            // 归巢吸收涟漪播完后释放 TimelineView
            DispatchQueue.main.asyncAfter(deadline: .now() + totalDuration + 0.04) {
                if activeToken == newValue {
                    flightStart = nil
                }
            }
        }
    }

    // MARK: - 曲线几何与电影级缓动

    /// 三次贝塞尔控制点：先微降蓄力轻摆，再舒展大弧从右下方优雅切入右上角徽标，绝不冲出顶部安全区
    private func makeCubicControls(p0: CGPoint, p3: CGPoint) -> (CGPoint, CGPoint) {
        let dx = p3.x - p0.x
        let swingSign: CGFloat = dx >= 0 ? -1.0 : 1.0
        let swingX = min(54.0, max(28.0, abs(dx) * 0.28))
        let p1 = CGPoint(
            x: p0.x + swingSign * swingX,
            y: p0.y + 34.0
        )
        let p2 = CGPoint(
            x: p3.x + swingSign * 34.0,
            y: max(p3.y + 52.0, min(p0.y - 24.0, (p0.y + p3.y) * 0.44))
        )
        return (p1, p2)
    }

    private func cubicPoint(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: Double) -> CGPoint {
        let inv = 1.0 - t
        let inv2 = inv * inv
        let inv3 = inv2 * inv
        let t2 = t * t
        let t3 = t2 * t
        let x = inv3 * Double(p0.x)
            + 3.0 * inv2 * t * Double(p1.x)
            + 3.0 * inv * t2 * Double(p2.x)
            + t3 * Double(p3.x)
        let y = inv3 * Double(p0.y)
            + 3.0 * inv2 * t * Double(p1.y)
            + 3.0 * inv * t2 * Double(p2.y)
            + t3 * Double(p3.y)
        return CGPoint(x: x, y: y)
    }

    private func cubicTangent(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: Double) -> CGVector {
        let inv = 1.0 - t
        let inv2 = inv * inv
        let t2 = t * t
        let dx = 3.0 * inv2 * Double(p1.x - p0.x)
            + 6.0 * inv * t * Double(p2.x - p1.x)
            + 3.0 * t2 * Double(p3.x - p2.x)
        let dy = 3.0 * inv2 * Double(p1.y - p0.y)
            + 6.0 * inv * t * Double(p2.y - p1.y)
            + 3.0 * t2 * Double(p3.y - p2.y)
        return CGVector(dx: dx, dy: dy)
    }

    private func filmEase(_ t: Double) -> Double {
        let clamped = min(1.0, max(0.0, t))
        let smooth = clamped * clamped * (3.0 - 2.0 * clamped)
        let quart: Double = clamped < 0.5
            ? 8.0 * clamped * clamped * clamped * clamped
            : 1.0 - pow(-2.0 * clamped + 2.0, 4.0) / 2.0
        return 0.35 * smooth + 0.65 * quart
    }

    // MARK: - 5 重复合渲染子过程

    private func drawOriginCondenseRing(
        ctx: inout GraphicsContext,
        origin: CGPoint,
        progress p: Double,
        primaryColor: Color,
        softGold: Color
    ) {
        let ease = 1.0 - pow(1.0 - p, 2.2)
        let alpha = (1.0 - p) * (1.0 - p) * 0.55
        guard alpha > 0.01 else { return }

        let ox = Double(origin.x)
        let oy = Double(origin.y)
        let r1 = 10.0 + ease * 26.0
        let rect1 = CGRect(x: ox - r1, y: oy - r1, width: r1 * 2.0, height: r1 * 2.0)
        ctx.stroke(
            Path(ellipseIn: rect1),
            with: .color(primaryColor.opacity(alpha)),
            style: StrokeStyle(lineWidth: CGFloat(max(0.8, 2.0 * (1.0 - p))), lineCap: .round)
        )

        let r2 = 6.0 + ease * 18.0
        let rect2 = CGRect(x: ox - r2, y: oy - r2, width: r2 * 2.0, height: r2 * 2.0)
        ctx.fill(
            Path(ellipseIn: rect2),
            with: .radialGradient(
                Gradient(colors: [softGold.opacity(alpha * 0.65), Color.clear]),
                center: origin,
                startRadius: 1,
                endRadius: CGFloat(r2)
            )
        )
    }

    /// 28 段连续渐细丝绸流光彗尾（外柔光带 + 主流光丝带 + 奶白高亮芯）
    private func drawSilkRibbonTrail(
        ctx: inout GraphicsContext,
        p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint,
        headU: Double,
        globalFade: Double,
        primaryColor: Color,
        accentEmerald: Color,
        softGold: Color
    ) {
        let trailSpan = 0.25
        let startU = max(0.0, headU - trailSpan)
        guard headU - startU > 0.004 else { return }

        let segments = 28
        let step = (headU - startU) / Double(segments)
        for i in 0..<segments {
            let tA = startU + Double(i) * step
            let tB = startU + Double(i + 1) * step
            let frac = Double(i + 1) / Double(segments) // 0(尾) -> 1(头)
            let powerAlpha = pow(frac, 2.35) * globalFade

            let ptA = cubicPoint(p0: p0, p1: p1, p2: p2, p3: p3, t: tA)
            let ptB = cubicPoint(p0: p0, p1: p1, p2: p2, p3: p3, t: tB)

            var seg = Path()
            seg.move(to: ptA)
            seg.addLine(to: ptB)

            // 外层柔和翡翠/暖金光晕带
            ctx.stroke(
                seg,
                with: .color((frac > 0.55 ? primaryColor : accentEmerald).opacity(powerAlpha * 0.28)),
                style: StrokeStyle(lineWidth: CGFloat(1.4 + frac * 8.6), lineCap: .round)
            )
            // 主流光丝绸带
            ctx.stroke(
                seg,
                with: .color(primaryColor.opacity(powerAlpha * 0.68)),
                style: StrokeStyle(lineWidth: CGFloat(0.7 + frac * 4.5), lineCap: .round)
            )
            // 内层奶白高亮丝线
            if frac > 0.28 {
                ctx.stroke(
                    seg,
                    with: .color(softGold.opacity(powerAlpha * 0.90)),
                    style: StrokeStyle(lineWidth: CGFloat(0.4 + (frac - 0.28) * 2.5), lineCap: .round)
                )
            }
        }
    }

    /// 3 枚极娇小真实水彩花瓣沿流光伴飞，抵达前温柔融化入光
    private func drawCompanionPetals(
        ctx: inout GraphicsContext,
        p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint,
        headU: Double,
        elapsed: Double,
        globalFade: Double,
        sakuraImg: GraphicsContext.ResolvedImage,
        apricotImg: GraphicsContext.ResolvedImage
    ) {
        let configs: [(lag: Double, amp: Double, freq: Double, size: Double, isApricot: Bool)] = [
            (0.042, 7.5, 9.0, 14.5, false),
            (0.088, -9.5, 7.5, 12.5, true),
            (0.135, 6.0, 8.2, 11.0, false)
        ]

        for (idx, cfg) in configs.enumerated() {
            let pu = headU - cfg.lag
            guard pu > 0.02 && pu < 0.96 else { continue }

            let basePt = cubicPoint(p0: p0, p1: p1, p2: p2, p3: p3, t: pu)
            let tan = cubicTangent(p0: p0, p1: p1, p2: p2, p3: p3, t: pu)
            let tdx = Double(tan.dx)
            let tdy = Double(tan.dy)
            let len = max(1.0, hypot(tdx, tdy))
            let nx = -tdy / len
            let ny = tdx / len

            let sway = sin(elapsed * cfg.freq + Double(idx) * 2.1) * cfg.amp * (1.0 - pu * 0.55)
            let px = Double(basePt.x) + nx * sway
            let py = Double(basePt.y) + ny * sway

            let fadeIn = pu < 0.14 ? (pu / 0.14) : 1.0
            let dissolveNearTarget = pu > 0.78 ? max(0.0, (0.96 - pu) / 0.18) : 1.0
            let alpha = fadeIn * dissolveNearTarget * globalFade * 0.90
            guard alpha > 0.02 else { continue }

            let scale = (0.65 + 0.35 * dissolveNearTarget)
            let size = cfg.size * scale
            let half = size * 0.5
            let flipX = CGFloat(max(0.28, abs(cos(elapsed * 6.5 + Double(idx) * 1.7))))

            var copy = ctx
            copy.opacity = alpha
            copy.translateBy(x: px, y: py)
            copy.rotate(by: .degrees(elapsed * (idx % 2 == 0 ? 150.0 : -130.0) + Double(idx) * 45.0))
            copy.scaleBy(x: flipX, y: 1.0)
            let rect = CGRect(x: -half, y: -half, width: size, height: size)
            copy.draw(cfg.isApricot ? apricotImg : sakuraImg, in: rect)
        }
    }

    /// 16 枚沿轨迹衰减星尘水雾（掠过即生、轻漂闪烁、柔和淡化）
    private func drawStardustMist(
        ctx: inout GraphicsContext,
        p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint,
        headU: Double,
        elapsed: Double,
        bokehImg: GraphicsContext.ResolvedImage
    ) {
        for m in mistSpecs {
            guard headU >= m.birthU else { continue }
            let birthTime = m.birthU * flightDuration * 0.92
            let age = elapsed - birthTime
            guard age >= 0 && age < m.lifeSpan else { continue }
            let p = age / m.lifeSpan

            let basePt = cubicPoint(p0: p0, p1: p1, p2: p2, p3: p3, t: m.birthU)
            let tan = cubicTangent(p0: p0, p1: p1, p2: p2, p3: p3, t: m.birthU)
            let tdx = Double(tan.dx)
            let tdy = Double(tan.dy)
            let len = max(1.0, hypot(tdx, tdy))
            let nx = -tdy / len
            let ny = tdx / len

            let driftEase = 1.0 - pow(1.0 - p, 2.0)
            let mx = Double(basePt.x) + nx * m.normalDrift * driftEase
            let my = Double(basePt.y) + ny * m.normalDrift * driftEase - m.riseDrift * driftEase

            let twinkle = 0.58 + 0.42 * sin(age * 11.0 + m.twinklePhase)
            let env = p < 0.16 ? (p / 0.16) : pow(max(0.0, 1.0 - (p - 0.16) / 0.84), 1.5)
            let alpha = env * twinkle * m.opacityScale
            guard alpha > 0.015 else { continue }

            let size = m.sizePt * (0.65 + 0.45 * (1.0 - p * 0.5))
            let half = size * 0.5
            var copy = ctx
            copy.opacity = alpha
            copy.draw(bokehImg, in: CGRect(x: mx - half, y: my - half, width: size, height: size))
        }
    }

    /// 切线朝向晶莹泪珠流光核
    private func drawFlowingDewHead(
        ctx: inout GraphicsContext,
        p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint,
        u: Double,
        flightRawT: Double,
        primaryColor: Color,
        softGold: Color,
        bokehImg: GraphicsContext.ResolvedImage
    ) {
        let head = cubicPoint(p0: p0, p1: p1, p2: p2, p3: p3, t: u)
        let hx = Double(head.x)
        let hy = Double(head.y)
        let tan = cubicTangent(p0: p0, p1: p1, p2: p2, p3: p3, t: u)
        let angleRad = atan2(Double(tan.dy), Double(tan.dx))

        let appear = flightRawT < 0.10 ? (flightRawT / 0.10) : 1.0
        let pulse = 1.0 + 0.10 * sin(flightRawT * .pi * 5.0)
        let haloSize = 28.0 * pulse * appear

        var haloCtx = ctx
        haloCtx.opacity = 0.88 * appear
        haloCtx.draw(
            bokehImg,
            in: CGRect(x: hx - haloSize * 0.5, y: hy - haloSize * 0.5, width: haloSize, height: haloSize)
        )

        var coreCtx = ctx
        coreCtx.translateBy(x: head.x, y: head.y)
        coreCtx.rotate(by: .radians(angleRad))

        // 沿飞行方向微微拉长的柔和泪珠体
        let outerOval = CGRect(x: -7.2, y: -4.0, width: 14.4, height: 8.0)
        coreCtx.fill(Path(ellipseIn: outerOval), with: .color(primaryColor.opacity(0.62 * appear)))

        let midOval = CGRect(x: -4.8, y: -2.8, width: 10.6, height: 5.6)
        coreCtx.fill(Path(ellipseIn: midOval), with: .color(softGold.opacity(0.95 * appear)))

        let specOval = CGRect(x: 0.2, y: -1.7, width: 4.4, height: 3.4)
        coreCtx.fill(Path(ellipseIn: specOval), with: .color(Color.white.opacity(0.96 * appear)))
    }

    /// 归巢瞬间在右上角成长树绽开的翡翠+暖金柔润吸收涟漪
    private func drawArrivalEmeraldRipple(
        ctx: inout GraphicsContext,
        target: CGPoint,
        u: Double,
        accentEmerald: Color,
        softGold: Color,
        bokehImg: GraphicsContext.ResolvedImage
    ) {
        let tx = Double(target.x)
        let ty = Double(target.y)

        // 中心柔和吸收光晕
        let glowFade = pow(max(0.0, 1.0 - u), 1.65)
        if glowFade > 0.01 {
            let gr = 14.0 + (1.0 - pow(1.0 - u, 2.2)) * 18.0
            let gRect = CGRect(x: tx - gr, y: ty - gr, width: gr * 2.0, height: gr * 2.0)
            ctx.fill(
                Path(ellipseIn: gRect),
                with: .radialGradient(
                    Gradient(colors: [
                        softGold.opacity(0.55 * glowFade),
                        accentEmerald.opacity(0.32 * glowFade),
                        Color.clear
                    ]),
                    center: target,
                    startRadius: 2,
                    endRadius: CGFloat(gr)
                )
            )
        }

        // 双层错峰扩散翡翠/香槟金细涟漪
        let rings: [(delay: Double, maxR: Double, color: Color, baseW: Double)] = [
            (0.0, 34.0, accentEmerald, 2.0),
            (0.16, 40.0, softGold, 1.4)
        ]
        for ring in rings {
            guard u >= ring.delay else { continue }
            let ru = min(1.0, (u - ring.delay) / (1.0 - ring.delay))
            let ease = 1.0 - pow(1.0 - ru, 2.4)
            let alpha = pow(max(0.0, 1.0 - ru), 1.45) * 0.72
            guard alpha > 0.01 else { continue }
            let r = 6.0 + ease * ring.maxR
            let rect = CGRect(x: tx - r, y: ty - r, width: r * 2.0, height: r * 2.0)
            ctx.stroke(
                Path(ellipseIn: rect),
                with: .color(ring.color.opacity(alpha)),
                style: StrokeStyle(lineWidth: CGFloat(max(0.7, ring.baseW * (1.0 - ru * 0.65))), lineCap: .round)
            )
        }

        // 5 颗极细晨露微滴轻柔散开消融
        let dropletCount = 5
        for i in 0..<dropletCount {
            let angle = (Double(i) / Double(dropletCount)) * .pi * 2.0 + 0.45
            let dist = (1.0 - pow(1.0 - u, 2.3)) * (16.0 + Double(i % 2) * 8.0)
            let dx = tx + cos(angle) * dist
            let dy = ty + sin(angle) * dist
            let alpha = pow(max(0.0, 1.0 - u), 1.55) * 0.85
            guard alpha > 0.02 else { continue }
            let size = 7.5 * (1.0 - u * 0.45)
            var dropCtx = ctx
            dropCtx.opacity = alpha
            dropCtx.draw(bokehImg, in: CGRect(x: dx - size * 0.5, y: dy - size * 0.5, width: size, height: size))
        }
    }

    private func buildMistSpecs(seed: Int) -> [StardustMistSpec] {
        (0..<16).map { i in
            let h1 = Double(abs((seed &* 4219) &+ (i &* 1973)) % 1000) / 1000.0
            let h2 = Double(abs((seed &* 6311) &+ (i &* 3517)) % 1000) / 1000.0
            let side: Double = (i % 2 == 0) ? 1.0 : -1.0
            return StardustMistSpec(
                birthU: 0.05 + (Double(i) / 16.0) * 0.82,
                normalDrift: side * (8.0 + h1 * 18.0),
                riseDrift: 6.0 + h2 * 14.0,
                sizePt: 5.0 + h1 * 7.0,
                lifeSpan: 0.34 + h2 * 0.22,
                twinklePhase: h1 * .pi * 2.0,
                opacityScale: 0.58 + h2 * 0.32
            )
        }
    }
}
