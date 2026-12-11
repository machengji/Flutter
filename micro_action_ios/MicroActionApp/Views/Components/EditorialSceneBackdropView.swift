import SwiftUI

/// 2.0 四大页面「一页一世界」莫兰迪动态光影舞台
/// - 4 套完全差异化的世界观 L1（晨/午/暮 × 浅/深 24 张像素对齐高质量 JPEG）+ 4 套透明 L3 前景静物
/// - 4 套专属实时程序化氛围 Canvas（蒲公英绒毛 / 滴落露珠与涟漪 / 暖陶拱窗斜阳浮尘 / 暮靛星轨与月晕，零禁用符号）
/// - 深度 22pt 级 5 层反向景深 + 四周外扩出血零露白 + iOS 17+ 零纹理 Metal `editorialAmbientLight`
/// - 冷启动 L1 → L2 → L3 分阶画卷苏醒 + 可打断方向性 3 层视差切页转场（完美适配底栏连续快扫拖拽）
struct EditorialSceneBackdropView: View {
    enum SceneKind: Equatable, Hashable {
        case plans
        case habits
        case anchors
        case insights

        var shaderSceneMode: Float {
            switch self {
            case .plans: return 0.0
            case .habits: return 1.0
            case .anchors: return 2.0
            case .insights: return 3.0
            }
        }
    }

    let scene: SceneKind
    var topSafeArea: CGFloat = 54
    var absorbPulseKey: Int = 0
    var subtleOnly: Bool = false
    var transitionDirection: Int = 1
    var isStageRevealed: Bool = true

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseBranchDeg: Double = 0
    @State private var pulseFoliageY: CGFloat = 0
    @State private var swayPhase: Bool = false
    @State private var isRetained: Bool = false

    // 冷启动分阶画卷苏醒（L1 -> L2 -> L3）
    @State private var l1Revealed: Bool
    @State private var l2Revealed: Bool
    @State private var l3Revealed: Bool

    init(
        scene: SceneKind,
        topSafeArea: CGFloat = 54,
        absorbPulseKey: Int = 0,
        subtleOnly: Bool = false,
        transitionDirection: Int = 1,
        isStageRevealed: Bool = true
    ) {
        self.scene = scene
        self.topSafeArea = topSafeArea
        self.absorbPulseKey = absorbPulseKey
        self.subtleOnly = subtleOnly
        self.transitionDirection = transitionDirection
        self.isStageRevealed = isStageRevealed
        let startVisible = UISnapshotLaunchConfig.isEnabled
        self._l1Revealed = State(initialValue: startVisible)
        self._l2Revealed = State(initialValue: startVisible)
        self._l3Revealed = State(initialValue: startVisible)
    }

    private var isDark: Bool { colorScheme == .dark }
    private var isStaticMode: Bool { reduceMotion || UISnapshotLaunchConfig.isEnabled }

    private var stageHeight: CGFloat {
        let baseSafe = max(topSafeArea, 20)
        // 优化洞察页顶图视觉重心，让暮靛弯月与仰望松冠枝影拥有呼吸舒展空间
        return scene == .insights ? (baseSafe + 144) : (baseSafe + 166)
    }

    private var l1AnchorRatio: CGFloat {
        scene == .insights ? 0.16 : 0.86
    }

    private var fgAnchorRatio: CGFloat {
        scene == .insights ? 0.82 : 0.86
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let blend = DayPeriodEngine.periodBlend(for: context.date)
            let weights = DayPeriodEngine.weights(for: blend)
            let snap: MotionSnapshot = isStaticMode ? MotionSnapshot.zero : motionService.snapshot
            let tilt = snap.tilt
            let sway = snap.swayImpulse
            let lightVec = snap.lightVector
            let fgBrightness = DayPeriodEngine.foregroundBrightnessOffset(periodBlend: blend, isDark: isDark)
            let fgSaturation = DayPeriodEngine.foregroundSaturation(periodBlend: blend, isDark: isDark)

            // 深度视差外扩出血：左右共 +48pt，顶部向上出血 14pt，保证 22pt 满幅景深倾斜时四边零露白
            let horizontalBleed: CGFloat = 48
            let topBleed: CGFloat = 14
            let dir: CGFloat = transitionDirection >= 0 ? 1.0 : -1.0

            ZStack(alignment: .top) {
                BotanicalTheme.canvas
                    .ignoresSafeArea()

                GeometryReader { stageGeo in
                    let canvasWidth = stageGeo.size.width + horizontalBleed
                    let canvasHeight = stageHeight + topBleed
                    let l1ImgHeight = max(canvasHeight, canvasWidth * (680.0 / 960.0))
                    let l1VerticalOffset = (canvasHeight - l1ImgHeight) * l1AnchorRatio
                    let moonCanvasUV = CGPoint(
                        x: 0.764,
                        y: (0.325 * l1ImgHeight + l1VerticalOffset) / max(1, canvasHeight)
                    )

                    ZStack {
                        // Layer 1: 四世界观差异化 L1 远景（反向深景深 -7.5pt / -4.5pt + 零纹理 Metal 环境光影）
                        l1Layer(weights: weights, width: canvasWidth, height: canvasHeight, anchorRatio: l1AnchorRatio)
                            .editorialAmbientLightModifier(
                                lightVector: lightVec,
                                periodBlend: Float(blend),
                                sceneMode: scene.shaderSceneMode,
                                isDark: isDark,
                                moonUV: moonCanvasUV,
                                enabled: !isStaticMode
                            )
                            .id("l1-\(scene)")
                            .transition(
                                isStaticMode
                                    ? .identity
                                    : .asymmetric(
                                        insertion: .opacity.combined(with: .offset(x: dir * 14)),
                                        removal: .opacity.combined(with: .offset(x: -dir * 10))
                                    )
                            )
                            .scaleEffect(l1Revealed ? pulseScale : 1.045)
                            .opacity(l1Revealed ? 1.0 : 0.0)
                            .offset(
                                x: -tilt.width * (scene == .insights ? 6.2 : 7.5),
                                y: -tilt.height * (scene == .insights ? 3.8 : 4.5)
                            )

                        // Layer 1.5: 四大世界专属实时程序化氛围 Canvas（零禁用符号，与 L1/L3 原图几何投影像素级对齐）
                        if !subtleOnly && !isStaticMode {
                            SceneAmbientAtmosphereCanvas(
                                scene: scene,
                                isDark: isDark,
                                tilt: tilt,
                                sway: sway,
                                periodBlend: blend,
                                date: context.date,
                                horizontalBleed: horizontalBleed,
                                topBleed: topBleed,
                                l1AnchorRatio: l1AnchorRatio,
                                fgAnchorRatio: fgAnchorRatio
                            )
                            .frame(width: stageGeo.size.width, height: stageHeight)
                            .offset(y: topBleed * 0.15)
                            .id("amb-\(scene)")
                            .transition(.opacity)
                            .opacity(l2Revealed ? 1.0 : 0.0)
                            .allowsHitTesting(false)
                        }

                        // Layer 2: 右上垂探枝叶层（中景正向视差 +8.5pt + 惯性微摆）
                        if !subtleOnly, let l2Name = l2AssetName {
                            backdropLayerImage(l2Name, width: canvasWidth, height: canvasHeight, anchorRatio: fgAnchorRatio)
                                .brightness(fgBrightness)
                                .saturation(fgSaturation)
                                .id("l2-\(scene)")
                                .transition(
                                    isStaticMode
                                        ? .identity
                                        : .asymmetric(
                                            insertion: .opacity.combined(with: .offset(x: dir * 26)),
                                            removal: .opacity.combined(with: .offset(x: -dir * 20))
                                        )
                                )
                                .rotationEffect(
                                    .degrees(
                                        pulseBranchDeg
                                            + (isStaticMode ? 0 : (swayPhase ? 1.25 : -0.75))
                                            + Double(sway.width) * 2.4
                                    ),
                                    anchor: UnitPoint(x: 0.94, y: 0.14)
                                )
                                .animation(
                                    isStaticMode
                                        ? .none
                                        : .easeInOut(duration: 6.4).repeatForever(autoreverses: true),
                                    value: swayPhase
                                )
                                .opacity(l2Revealed ? 1.0 : 0.0)
                                .offset(
                                    x: tilt.width * (scene == .insights ? 7.2 : 8.5) + sway.width * 3.5 + (l2Revealed ? 0 : 12),
                                    y: tilt.height * (scene == .insights ? 4.2 : 5.0) + (l2Revealed ? 0 : -8)
                                )
                        }

                        // Layer 3: 四世界观差异化前景静物（近景强视差 +14.5pt，相对 L1 总景深 22pt！）
                        if !subtleOnly, let l3Name = l3AssetName {
                            backdropLayerImage(l3Name, width: canvasWidth, height: canvasHeight, anchorRatio: fgAnchorRatio)
                                .brightness(fgBrightness)
                                .saturation(fgSaturation)
                                .id("l3-\(scene)")
                                .transition(
                                    isStaticMode
                                        ? .identity
                                        : .asymmetric(
                                            insertion: .opacity.combined(with: .offset(x: dir * 38)),
                                            removal: .opacity.combined(with: .offset(x: -dir * 28))
                                        )
                                )
                                .rotationEffect(
                                    .degrees(
                                        (isStaticMode ? 0 : (swayPhase ? -1.15 : 0.80))
                                            + Double(sway.width) * 2.8
                                    ),
                                    anchor: UnitPoint(x: 0.84, y: 0.90)
                                )
                                .animation(
                                    isStaticMode
                                        ? .none
                                        : .easeInOut(duration: 4.8).repeatForever(autoreverses: true),
                                    value: swayPhase
                                )
                                .opacity(l3Revealed ? 1.0 : 0.0)
                                .offset(
                                    x: tilt.width * (scene == .insights ? 12.2 : 14.5) + sway.width * 5.2 + (l3Revealed ? 0 : 18),
                                    y: tilt.height * (scene == .insights ? 6.2 : 7.5) + pulseFoliageY + (l3Revealed ? 0 : 10)
                                )
                        }

                        // 底部平滑羽化消融至页面主画布，确保筛选条上方零生硬接缝
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .clear, location: 0.62),
                                .init(color: BotanicalTheme.canvas.opacity(0.68), location: 0.84),
                                .init(color: BotanicalTheme.canvas, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .frame(width: canvasWidth, height: canvasHeight)
                    .offset(x: -horizontalBleed * 0.5, y: -topBleed * 0.65)
                    .animation(isStaticMode ? .none : .spring(response: 0.38, dampingFraction: 0.84), value: scene)
                }
                .frame(height: stageHeight)
                .opacity(subtleOnly ? 0.52 : 1.0)
                .clipped()
                .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
        }
        .onAppear {
            if isStaticMode {
                l1Revealed = true
                l2Revealed = true
                l3Revealed = true
            } else {
                if !isRetained {
                    isRetained = true
                    motionService.retain()
                }
                swayPhase = true
                if isStageRevealed {
                    playRevealChoreography(immediate: false)
                } else {
                    l1Revealed = false
                    l2Revealed = false
                    l3Revealed = false
                }
            }
        }
        .onDisappear {
            if isRetained {
                isRetained = false
                motionService.release()
            }
        }
        .onChange(of: isStageRevealed) { revealed in
            guard revealed else { return }
            playRevealChoreography(immediate: isStaticMode)
        }
        .onChange(of: absorbPulseKey) { _ in
            guard !isStaticMode, absorbPulseKey > 0 else { return }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                pulseScale = 1.018
                pulseBranchDeg = -2.2
                pulseFoliageY = -4.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) {
                withAnimation(.spring(response: 0.44, dampingFraction: 0.78)) {
                    pulseScale = 1.0
                    pulseBranchDeg = 0
                    pulseFoliageY = 0
                }
            }
        }
    }

    private func playRevealChoreography(immediate: Bool) {
        if immediate {
            l1Revealed = true
            l2Revealed = true
            l3Revealed = true
            return
        }
        withAnimation(.easeOut(duration: 0.46)) {
            l1Revealed = true
        }
        withAnimation(.spring(response: 0.54, dampingFraction: 0.84).delay(0.07)) {
            l2Revealed = true
        }
        withAnimation(.spring(response: 0.58, dampingFraction: 0.80).delay(0.14)) {
            l3Revealed = true
        }
    }

    @ViewBuilder
    private func backdropLayerImage(_ name: String, width: CGFloat, height: CGFloat, anchorRatio: CGFloat) -> some View {
        // 原画为 960x680 横幅（约 1.412:1），右置并按层独立垂向锚定（Insights L1 留出弯月空域，L3 贴紧底沿）
        let imgHeight = max(height, width * (680.0 / 960.0))
        let verticalOffset = (height - imgHeight) * anchorRatio
        Image(name)
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: width, height: imgHeight)
            .offset(y: verticalOffset)
            .frame(width: width, height: height, alignment: .topTrailing)
    }

    @ViewBuilder
    private func l1Layer(weights: DayPeriodWeights, width: CGFloat, height: CGFloat, anchorRatio: CGFloat) -> some View {
        let prefix: String = {
            switch scene {
            case .plans: return "CanopyPlansL1"
            case .habits: return "CanopyHabitsL1"
            case .anchors: return "CanopyAnchorsL1"
            case .insights: return "CanopyInsightsL1"
            }
        }()
        let mode = isDark ? "Dark" : "Light"
        ZStack {
            periodImage("\(prefix)Morning\(mode)", opacity: weights.morning, width: width, height: height, anchorRatio: anchorRatio)
            periodImage("\(prefix)Noon\(mode)", opacity: weights.noon, width: width, height: height, anchorRatio: anchorRatio)
            periodImage("\(prefix)Dusk\(mode)", opacity: weights.dusk, width: width, height: height, anchorRatio: anchorRatio)
        }
    }

    @ViewBuilder
    private func periodImage(_ name: String, opacity: Double, width: CGFloat, height: CGFloat, anchorRatio: CGFloat) -> some View {
        if opacity > 0.004 {
            backdropLayerImage(name, width: width, height: height, anchorRatio: anchorRatio)
                .opacity(opacity)
        }
    }

    private var l2AssetName: String? {
        switch scene {
        case .plans: return "CanopyPlansL2"
        case .habits: return "CanopyHabitsL2"
        case .anchors: return "CanopyAnchorsL2"
        case .insights: return "CanopyInsightsL2"
        }
    }

    private var l3AssetName: String? {
        switch scene {
        case .plans: return "CanopyPlansL3"
        case .habits: return "CanopyHabitsL3"
        case .anchors: return "CanopyAnchorsL3"
        case .insights: return "CanopyInsightsL3"
        }
    }
}

// MARK: - 四大页面专属实时程序化氛围 Canvas（零禁用符号，全部响应陀螺仪）

private struct SceneAmbientAtmosphereCanvas: View {
    let scene: EditorialSceneBackdropView.SceneKind
    let isDark: Bool
    let tilt: CGSize
    let sway: CGSize
    let periodBlend: Double
    let date: Date
    let horizontalBleed: CGFloat
    let topBleed: CGFloat
    let l1AnchorRatio: CGFloat
    let fgAnchorRatio: CGFloat

    /// 将 960×680 原图归一化坐标 (nx, ny) 精确投影至当前舞台 Canvas 逻辑坐标（全机型 0px 错位）
    private func projectImagePoint(nx: Double, ny: Double, stageSize: CGSize, anchorRatio: CGFloat) -> CGPoint {
        let canvasW = Double(stageSize.width + horizontalBleed)
        let canvasH = Double(stageSize.height + topBleed)
        let imgH = max(canvasH, canvasW * (680.0 / 960.0))
        let verticalOffset = (canvasH - imgH) * Double(anchorRatio)
        let x = nx * canvasW - Double(horizontalBleed) * 0.5
        let y = ny * imgH + verticalOffset - Double(topBleed) * 0.65
        return CGPoint(x: x, y: y)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: UISnapshotLaunchConfig.isEnabled)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                switch scene {
                case .plans:
                    drawPlansDandelionDrifts(ctx: &ctx, size: size, t: t)
                case .habits:
                    drawHabitsDewdropRipples(ctx: &ctx, size: size, t: t)
                case .anchors:
                    drawAnchorsArchSunbeams(ctx: &ctx, size: size, t: t)
                case .insights:
                    drawInsightsStarTrailsAndMoonHalo(ctx: &ctx, size: size, t: t)
                }
            }
        }
    }

    /// 1. 愿望 Plans：随微风与陀螺仪重力斜飘的半透明蒲公英绒毛
    private func drawPlansDandelionDrifts(ctx: inout GraphicsContext, size: CGSize, t: TimeInterval) {
        let fluffColor = isDark ? Color(hex: 0xE6EFE6) : Color(hex: 0xFDFBF4)
        let stemColor = isDark ? Color(hex: 0xB8CEBE) : Color(hex: 0x8AA28E)
        let sw = Double(size.width)
        let sh = Double(size.height)
        let driftX = Double(tilt.width) * 18.0 + Double(sway.width) * 10.0
        let driftY = Double(tilt.height) * 10.0
        let l3ShiftX = Double(tilt.width) * 14.5 + Double(sway.width) * 5.2
        let l3ShiftY = Double(tilt.height) * 7.5

        for i in 0..<7 {
            let speed = 0.042 + Double(i % 3) * 0.012
            let u = (t * speed + Double(i) * 0.173).truncatingRemainder(dividingBy: 1.0)
            // 从右下蒲公英花球投影点向左上方缓缓飘散
            let flowerOrigin = projectImagePoint(
                nx: 0.85 - Double(i % 4) * 0.045,
                ny: 0.72 - Double(i % 3) * 0.07,
                stageSize: size,
                anchorRatio: fgAnchorRatio
            )
            let startX = Double(flowerOrigin.x) + l3ShiftX
            let startY = Double(flowerOrigin.y) + l3ShiftY
            let px = startX - u * sw * 0.44 + sin(t * 1.1 + Double(i) * 1.7) * 10.0 + driftX * u
            let py = startY - u * sh * 0.46 + cos(t * 0.9 + Double(i) * 1.3) * 6.0 + driftY * u
            let alpha = sin(u * .pi) * (isDark ? 0.46 : 0.62)
            let scale = CGFloat(0.75 + Double(i % 3) * 0.22)
            let angle = -0.35 + sin(t * 1.2 + Double(i)) * 0.28 + Double(sway.width) * 0.3

            var c = ctx
            c.translateBy(x: CGFloat(px), y: CGFloat(py))
            c.rotate(by: .radians(angle))
            c.scaleBy(x: scale, y: scale)

            // 细茎与种籽
            var stem = Path()
            stem.move(to: CGPoint(x: 0, y: 0))
            stem.addLine(to: CGPoint(x: 0, y: 7.5))
            c.stroke(stem, with: .color(stemColor.opacity(alpha * 0.85)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
            c.fill(Path(ellipseIn: CGRect(x: -1.1, y: 6.8, width: 2.2, height: 3.4)), with: .color(stemColor.opacity(alpha)))

            // 顶部伞状绒毛
            for ray in -2...2 {
                let rad = Double(ray) * 0.34 - .pi * 0.5
                var rPath = Path()
                rPath.move(to: .zero)
                rPath.addLine(to: CGPoint(x: cos(rad) * 5.2, y: sin(rad) * 4.4))
                c.stroke(rPath, with: .color(fluffColor.opacity(alpha)), style: StrokeStyle(lineWidth: 0.8, lineCap: .round))
            }
            c.fill(Path(ellipseIn: CGRect(x: -4.8, y: -5.2, width: 9.6, height: 4.5)), with: .color(fluffColor.opacity(alpha * 0.32)))
        }
    }

    /// 2. 习惯 Habits：每 ~4.5s 从水培绿萝叶尖精准滴入玻璃瓶中轴水面，并随 L3 同步视差
    private func drawHabitsDewdropRipples(ctx: inout GraphicsContext, size: CGSize, t: TimeInterval) {
        let cycle = t.truncatingRemainder(dividingBy: 4.5)
        let l3ShiftX = Double(tilt.width) * 14.5 + Double(sway.width) * 5.2
        let l3ShiftY = Double(tilt.height) * 7.5
        let leafTip = projectImagePoint(nx: 0.847, ny: 0.625, stageSize: size, anchorRatio: fgAnchorRatio)
        let waterPt = projectImagePoint(nx: 0.847, ny: 0.795, stageSize: size, anchorRatio: fgAnchorRatio)
        let originX = Double(leafTip.x) + l3ShiftX
        let leafTipY = Double(leafTip.y) + l3ShiftY
        let waterSurfaceY = Double(waterPt.y) + l3ShiftY
        let dewColor = isDark ? Color(hex: 0xB8EAE2) : Color(hex: 0x7EB7B0)
        let specColor = Color.white

        if cycle < 1.1 {
            // 露珠在叶尖缓缓凝聚饱满
            let grow = min(1.0, cycle / 1.1)
            let r = 1.6 + grow * 2.2
            let rect = CGRect(x: originX - r, y: leafTipY - r * 0.4, width: r * 2.0, height: r * 2.4)
            ctx.fill(Path(ellipseIn: rect), with: .color(dewColor.opacity(isDark ? 0.55 : 0.62)))
            ctx.fill(Path(ellipseIn: CGRect(x: originX - r * 0.35, y: leafTipY, width: r * 0.6, height: r * 0.6)), with: .color(specColor.opacity(0.75 * grow)))
        } else if cycle < 1.65 {
            // 自由落体滴入瓶内水面
            let u = (cycle - 1.1) / 0.55
            let fall = u * u
            let dy = leafTipY + (waterSurfaceY - leafTipY) * fall
            let dx = originX + Double(tilt.width) * fall * 3.5
            let rect = CGRect(x: dx - 2.3, y: dy - 3.6, width: 4.6, height: 7.2)
            ctx.fill(Path(ellipseIn: rect), with: .color(dewColor.opacity(isDark ? 0.65 : 0.72)))
            ctx.fill(Path(ellipseIn: CGRect(x: dx - 0.8, y: dy - 1.4, width: 1.8, height: 2.2)), with: .color(specColor.opacity(0.82)))
        } else if cycle < 3.45 {
            // 瓶内水面泛起两圈柔润同心椭圆微涟漪（直径匹配瓶内径）
            let u = (cycle - 1.65) / 1.80
            for ring in 0..<2 {
                let ru = max(0.0, min(1.0, u - Double(ring) * 0.16) / 0.84)
                guard ru > 0.01 && ru < 0.99 else { continue }
                let ease = 1.0 - pow(1.0 - ru, 2.4)
                let rx = 3.5 + ease * 19.0
                let ry = rx * 0.28
                let alpha = (1.0 - ru) * (isDark ? 0.42 : 0.48)
                let rect = CGRect(x: originX - rx, y: waterSurfaceY - ry, width: rx * 2.0, height: ry * 2.0)
                ctx.stroke(Path(ellipseIn: rect), with: .color(dewColor.opacity(alpha)), lineWidth: 1.05)
            }
        }
    }

    /// 3. 锚点 Anchors：随真实小时与陀螺仪倾角偏转的暖陶拱窗斜射光柱与浮尘
    private func drawAnchorsArchSunbeams(ctx: inout GraphicsContext, size: CGSize, t: TimeInterval) {
        let sw = Double(size.width)
        let sh = Double(size.height)
        let hourAngle = (periodBlend - 1.0) * 0.14
        let tiltShift = Double(tilt.width) * 24.0
        let beamColor = isDark ? Color(hex: 0xF3C688) : Color(hex: 0xFFF3D4)

        // 2 条极柔斜射日光带
        for i in 0..<2 {
            let xTop = sw * (0.76 + Double(i) * 0.09) + tiltShift * 0.4
            let xBot = xTop - sw * (0.28 + hourAngle) + tiltShift * 0.9
            let wTop = i == 0 ? 44.0 : 28.0
            let wBot = i == 0 ? 78.0 : 52.0

            var p = Path()
            p.move(to: CGPoint(x: xTop - wTop * 0.5, y: 0))
            p.addLine(to: CGPoint(x: xTop + wTop * 0.5, y: 0))
            p.addLine(to: CGPoint(x: xBot + wBot * 0.5, y: sh))
            p.addLine(to: CGPoint(x: xBot - wBot * 0.5, y: sh))
            p.closeSubpath()

            let alpha = (i == 0 ? 1.0 : 0.62) * (isDark ? 0.075 : 0.11)
            ctx.fill(
                p,
                with: .linearGradient(
                    Gradient(colors: [beamColor.opacity(alpha), beamColor.opacity(alpha * 0.45), .clear]),
                    startPoint: CGPoint(x: xTop, y: 0),
                    endPoint: CGPoint(x: xBot, y: sh)
                )
            )
        }

        // 暖光柱中的 9 粒极细暖金浮尘
        for i in 0..<9 {
            let seed = Double(i) * 2.13
            let u = (t * 0.032 + seed * 0.19).truncatingRemainder(dividingBy: 1.0)
            let px = sw * (0.56 + 0.34 * ((sin(seed * 3.1) * 0.5) + 0.5)) + sin(t * 0.7 + seed) * 7.0 + Double(tilt.width) * 10.0
            let py = sh * (0.18 + 0.68 * u) + Double(tilt.height) * 5.0
            let r = 1.1 + Double(i % 3) * 0.55
            let alpha = sin(u * .pi) * (isDark ? 0.38 : 0.42)
            ctx.fill(Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2.0, height: r * 2.0)), with: .color(beamColor.opacity(alpha)))
        }
    }

    /// 4. 洞察 Insights：随陀螺仪产生球面透视错位的双层极细哑金星轨弧线 + 精准锚定 L1 弯月的淡月晕呼吸
    private func drawInsightsStarTrailsAndMoonHalo(ctx: inout GraphicsContext, size: CGSize, t: TimeInterval) {
        let sw = Double(size.width)
        let sh = Double(size.height)
        let arcGold = isDark ? Color(hex: 0xE8D49E) : Color(hex: 0x9A8664)
        let moonGlow = isDark ? Color(hex: 0xF4E7C3) : Color(hex: 0xFFFFFF)

        // 天球极点微偏（双层不同视差权重产生真实穹顶球面错位）
        let poleNear = CGPoint(x: sw * 0.86 + Double(tilt.width) * 18.0, y: sh * 0.22 + Double(tilt.height) * 10.0)
        let poleFar = CGPoint(x: sw * 0.86 + Double(tilt.width) * 7.5, y: sh * 0.22 + Double(tilt.height) * 4.5)

        // 远层星轨弧线
        for idx in 0..<2 {
            let r = CGFloat(sw * (0.24 + Double(idx) * 0.11))
            let startAng = Angle.degrees(108 + sin(t * 0.12 + Double(idx)) * 3.5)
            let endAng = Angle.degrees(196 + Double(idx) * 14)
            var arc = Path()
            arc.addArc(center: poleFar, radius: r, startAngle: startAng, endAngle: endAng, clockwise: false)
            ctx.stroke(
                arc,
                with: .color(arcGold.opacity(isDark ? 0.18 : 0.14)),
                style: StrokeStyle(lineWidth: 0.75, lineCap: .round, dash: idx == 0 ? [] : [4, 6])
            )
        }

        // 近层极细哑金星轨弧线 + 温柔光点（纯圆形，零五角星）
        let nearR = sw * 0.18
        var nearArc = Path()
        nearArc.addArc(center: poleNear, radius: CGFloat(nearR), startAngle: .degrees(116), endAngle: .degrees(184), clockwise: false)
        ctx.stroke(nearArc, with: .color(arcGold.opacity(isDark ? 0.24 : 0.18)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))

        let orbAngle = (128.0 + (sin(t * 0.22) * 0.5 + 0.5) * 44.0) * .pi / 180.0
        let ox = Double(poleNear.x) + cos(orbAngle) * nearR
        let oy = Double(poleNear.y) + sin(orbAngle) * nearR
        ctx.fill(Path(ellipseIn: CGRect(x: ox - 1.8, y: oy - 1.8, width: 3.6, height: 3.6)), with: .color(arcGold.opacity(isDark ? 0.65 : 0.45)))

        // 弯月轻柔呼吸月晕（精确投影 L1 实测弯月中心 (0.764, 0.325) 并同步 L1 反向视差）
        let breath = 0.5 + 0.5 * sin(t * 1.15)
        let moonBase = projectImagePoint(nx: 0.764, ny: 0.325, stageSize: size, anchorRatio: l1AnchorRatio)
        let moonCenter = CGPoint(
            x: Double(moonBase.x) - Double(tilt.width) * 6.2,
            y: Double(moonBase.y) - Double(tilt.height) * 3.8
        )
        let haloR = 34.0 + breath * 10.0
        ctx.fill(
            Path(ellipseIn: CGRect(x: Double(moonCenter.x) - haloR, y: Double(moonCenter.y) - haloR, width: haloR * 2.0, height: haloR * 2.0)),
            with: .radialGradient(
                Gradient(colors: [moonGlow.opacity((isDark ? 0.16 : 0.20) * (0.7 + 0.3 * breath)), .clear]),
                center: moonCenter,
                startRadius: 4,
                endRadius: CGFloat(haloR)
            )
        )
    }
}

private extension View {
    @ViewBuilder
    func editorialAmbientLightModifier(
        lightVector: CGSize,
        periodBlend: Float,
        sceneMode: Float,
        isDark: Bool,
        moonUV: CGPoint,
        enabled: Bool
    ) -> some View {
        if #available(iOS 17.0, *), enabled {
            self.visualEffect { content, proxy in
                content.layerEffect(
                    ShaderLibrary.editorialAmbientLight(
                        .float2(Float(proxy.size.width), Float(proxy.size.height)),
                        .float2(Float(lightVector.width), Float(lightVector.height)),
                        .float(periodBlend),
                        .float(sceneMode),
                        .float(isDark ? 1.0 : 0.0),
                        .float2(Float(moonUV.x), Float(moonUV.y))
                    ),
                    maxSampleOffset: .zero
                )
            }
        } else {
            self
        }
    }
}
