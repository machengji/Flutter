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

    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseBranchDeg: Double = 0
    @State private var pulseFoliageY: CGFloat = 0
    @State private var swayPhase: Bool = false
    @State private var isRetained: Bool = false
    @State private var lastGustTime: TimeInterval = -1000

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

    private var l3RotationAnchor: UnitPoint {
        switch scene {
        case .plans: return UnitPoint(x: 0.86, y: 0.96)
        case .habits: return UnitPoint(x: 0.82, y: 0.99)
        case .anchors: return UnitPoint(x: 0.78, y: 0.96)
        case .insights: return UnitPoint(x: 0.94, y: 0.96)
        }
    }

    private var l3SwayAmplitudeDeg: Double {
        switch scene {
        case .plans: return 1.5
        case .habits: return 1.8
        case .anchors: return 0.0
        case .insights: return 1.1
        }
    }

    private var l3SwayImpulseFactor: Double {
        switch scene {
        case .plans: return 2.2
        case .habits: return 2.5
        case .anchors: return 0.0
        case .insights: return 1.4
        }
    }

    private var l1AnchorRatio: CGFloat {
        scene == .insights ? 0.16 : 0.86
    }

    private var fgAnchorRatio: CGFloat {
        switch scene {
        case .insights: return 0.82
        case .habits: return 0.56
        case .plans, .anchors: return 0.86
        }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let blend = DayPeriodEngine.periodBlend(for: context.date)
            let weights = DayPeriodEngine.weights(for: blend)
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
                        // Layer 1: 四世界观差异化 L1 远景（独立订阅陀螺仪，不击穿 30fps Canvas 限频）
                        ParallaxMotionL1Wrapper(
                            scene: scene,
                            blend: blend,
                            isDark: isDark,
                            moonCanvasUV: moonCanvasUV,
                            isStaticMode: isStaticMode
                        ) {
                            l1Layer(weights: weights, width: canvasWidth, height: canvasHeight, anchorRatio: l1AnchorRatio)
                        }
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

                        // Layer 1.5: 四大世界专属实时程序化氛围 Canvas（严格 30fps 限频，帧内直读快照）
                        if !subtleOnly && !isStaticMode {
                            SceneAmbientAtmosphereCanvas(
                                scene: scene,
                                isDark: isDark,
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

                        // Layer 2: 右上垂探枝叶层（独立轻量陀螺仪包装）
                        if !subtleOnly, let l2Name = l2AssetName {
                            ParallaxMotionForegroundWrapper(
                                isL3: false,
                                isInsights: scene == .insights,
                                isStaticMode: isStaticMode,
                                baseRotationDeg: 0,
                                rotationAnchor: UnitPoint(x: 0.94, y: 0.14),
                                swayRotationFactor: 0,
                                extraOffsetX: l2Revealed ? 0 : 12,
                                extraOffsetY: (isStaticMode ? 0 : (swayPhase ? 1.5 : -1.5)) + (l2Revealed ? 0 : -8)
                            ) {
                                backdropLayerImage(l2Name, width: canvasWidth, height: canvasHeight, anchorRatio: fgAnchorRatio)
                                    .brightness(fgBrightness)
                                    .saturation(fgSaturation)
                            }
                            .id("l2-\(scene)")
                            .transition(
                                isStaticMode
                                    ? .identity
                                    : .asymmetric(
                                        insertion: .opacity.combined(with: .offset(x: dir * 26)),
                                        removal: .opacity.combined(with: .offset(x: -dir * 20))
                                    )
                            )
                            .animation(
                                isStaticMode
                                    ? .none
                                    : .easeInOut(duration: 6.4).repeatForever(autoreverses: true),
                                value: swayPhase
                            )
                            .opacity(l2Revealed ? 1.0 : 0.0)
                        }

                        // Layer 3: 四世界观差异化前景静物（真实旋转锚点摇曳 + 近景强视差 +14.5pt）
                        if !subtleOnly, let l3Name = l3AssetName {
                            ParallaxMotionForegroundWrapper(
                                isL3: true,
                                isInsights: scene == .insights,
                                isStaticMode: isStaticMode,
                                baseRotationDeg: (isStaticMode || l3SwayAmplitudeDeg == 0) ? 0 : ((swayPhase ? l3SwayAmplitudeDeg : -l3SwayAmplitudeDeg) + pulseBranchDeg * 0.45),
                                rotationAnchor: l3RotationAnchor,
                                swayRotationFactor: l3SwayImpulseFactor,
                                extraOffsetX: l3Revealed ? 0 : 18,
                                extraOffsetY: pulseFoliageY + (l3Revealed ? 0 : 10)
                            ) {
                                backdropLayerImage(l3Name, width: canvasWidth, height: canvasHeight, anchorRatio: fgAnchorRatio)
                                    .brightness(fgBrightness)
                                    .saturation(fgSaturation)
                            }
                            .id("l3-\(scene)")
                            .transition(
                                isStaticMode
                                    ? .identity
                                    : .asymmetric(
                                        insertion: .opacity.combined(with: .offset(x: dir * 38)),
                                        removal: .opacity.combined(with: .offset(x: -dir * 28))
                                    )
                            )
                            .animation(
                                isStaticMode
                                    ? .none
                                    : .easeInOut(duration: 4.8).repeatForever(autoreverses: true),
                                value: swayPhase
                            )
                            .opacity(l3Revealed ? 1.0 : 0.0)
                        }

                        // Layer 3.5: 前景物理粒子层（位于 L3 之上、底部羽化之下，与 L3 同位移及同锚点 2D 旋转对齐）
                        if !subtleOnly && !isStaticMode {
                            SceneForegroundHeroParticlesCanvas(
                                scene: scene,
                                isDark: isDark,
                                horizontalBleed: horizontalBleed,
                                topBleed: topBleed,
                                fgAnchorRatio: fgAnchorRatio,
                                l3RotationAnchor: l3RotationAnchor,
                                l3SwayAmplitudeDeg: l3SwayAmplitudeDeg,
                                l3SwayImpulseFactor: l3SwayImpulseFactor,
                                lastGustTime: lastGustTime
                            )
                            .frame(width: stageGeo.size.width, height: stageHeight)
                            .offset(y: topBleed * 0.15)
                            .id("hero-fx-\(scene)")
                            .opacity(l3Revealed ? 1.0 : 0.0)
                            .allowsHitTesting(false)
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
                    MotionTiltService.shared.retain()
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
                MotionTiltService.shared.release()
            }
        }
        .onChange(of: isStageRevealed) { revealed in
            guard revealed else { return }
            playRevealChoreography(immediate: isStaticMode)
        }
        .onChange(of: absorbPulseKey) { _ in
            guard !isStaticMode, absorbPulseKey > 0 else { return }
            lastGustTime = Date.timeIntervalSinceReferenceDate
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

// MARK: - 独立轻量视差包装层（隔离 60Hz 陀螺仪重建，绝不击穿 30fps Canvas）

private struct ParallaxMotionL1Wrapper<Content: View>: View {
    let scene: EditorialSceneBackdropView.SceneKind
    let blend: Double
    let isDark: Bool
    let moonCanvasUV: CGPoint
    let isStaticMode: Bool
    @ViewBuilder let content: () -> Content

    @ObservedObject private var motionService = MotionTiltService.shared
    @ObservedObject private var scrollGuard = ScrollActivityGuard.shared

    var body: some View {
        let snap = isStaticMode ? MotionSnapshot.zero : motionService.snapshot
        let tilt = snap.tilt
        let effectiveLight = scrollGuard.isPaused ? CGSize.zero : snap.lightVector
        content()
            .editorialAmbientLightModifier(
                lightVector: effectiveLight,
                periodBlend: Float(blend),
                sceneMode: scene.shaderSceneMode,
                isDark: isDark,
                moonUV: moonCanvasUV,
                enabled: !isStaticMode
            )
            .offset(
                x: -tilt.width * (scene == .insights ? 6.2 : 7.5),
                y: -tilt.height * (scene == .insights ? 3.8 : 4.5)
            )
    }
}

private struct ParallaxMotionForegroundWrapper<Content: View>: View {
    let isL3: Bool
    let isInsights: Bool
    let isStaticMode: Bool
    let baseRotationDeg: Double
    let rotationAnchor: UnitPoint
    let swayRotationFactor: Double
    let extraOffsetX: CGFloat
    let extraOffsetY: CGFloat
    @ViewBuilder let content: () -> Content

    @ObservedObject private var motionService = MotionTiltService.shared

    var body: some View {
        let snap = isStaticMode ? MotionSnapshot.zero : motionService.snapshot
        let tilt = snap.tilt
        let sway = snap.swayImpulse
        let xFactor: CGFloat = isL3 ? (isInsights ? 12.2 : 14.5) : (isInsights ? 7.2 : 8.5)
        let yFactor: CGFloat = isL3 ? (isInsights ? 6.2 : 7.5) : (isInsights ? 4.2 : 5.0)
        let swayXFactor: CGFloat = isL3 ? 5.2 : 3.5
        let totalDeg = isStaticMode ? 0.0 : (baseRotationDeg + Double(sway.width) * swayRotationFactor)

        content()
            .rotationEffect(.degrees(totalDeg), anchor: rotationAnchor)
            .offset(
                x: tilt.width * xFactor + sway.width * swayXFactor + extraOffsetX,
                y: tilt.height * yFactor + extraOffsetY
            )
    }
}

// MARK: - Layer 1.5 远景氛围 Canvas（光柱 / 星轨月晕）

private struct SceneAmbientAtmosphereCanvas: View {
    let scene: EditorialSceneBackdropView.SceneKind
    let isDark: Bool
    let periodBlend: Double
    let date: Date
    let horizontalBleed: CGFloat
    let topBleed: CGFloat
    let l1AnchorRatio: CGFloat
    let fgAnchorRatio: CGFloat

    @ObservedObject private var scrollGuard = ScrollActivityGuard.shared

    /// 将 960×680 原图归一化坐标 (nx, ny) 精确投影至当前舞台 Canvas 逻辑坐标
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
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: UISnapshotLaunchConfig.isEnabled || scrollGuard.isPaused)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let snap = MotionTiltService.shared.snapshot
            let tilt = snap.tilt
            Canvas { ctx, size in
                switch scene {
                case .plans, .habits:
                    break
                case .anchors:
                    drawAnchorsArchSunbeams(ctx: &ctx, size: size, t: t, tilt: tilt)
                case .insights:
                    drawInsightsStarTrailsAndMoonHalo(ctx: &ctx, size: size, t: t, tilt: tilt)
                }
            }
        }
    }

    /// 3. 锚点 Anchors 远景：随真实小时与陀螺仪倾角偏转的暖陶拱窗斜射光柱与浮尘
    private func drawAnchorsArchSunbeams(ctx: inout GraphicsContext, size: CGSize, t: TimeInterval, tilt: CGSize) {
        let sw = Double(size.width)
        let sh = Double(size.height)
        let hourAngle = (periodBlend - 1.0) * 0.14
        let tiltShift = Double(tilt.width) * 24.0
        let beamColor = isDark ? Color(hex: 0xF3C688) : Color(hex: 0xFFF3D4)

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

    /// 4. 洞察 Insights 远景：双层极细哑金星轨 + 3 颗柔和拖尾圆点 + L1 弯月呼吸月晕 (0.764, 0.325)
    private func drawInsightsStarTrailsAndMoonHalo(ctx: inout GraphicsContext, size: CGSize, t: TimeInterval, tilt: CGSize) {
        let sw = Double(size.width)
        let sh = Double(size.height)
        let arcGold = isDark ? Color(hex: 0xE8D49E) : Color(hex: 0x9A8664)
        let moonGlow = isDark ? Color(hex: 0xF4E7C3) : Color(hex: 0xFFFFFF)

        let poleNear = CGPoint(x: sw * 0.86 + Double(tilt.width) * 18.0, y: sh * 0.22 + Double(tilt.height) * 10.0)
        let poleFar = CGPoint(x: sw * 0.86 + Double(tilt.width) * 7.5, y: sh * 0.22 + Double(tilt.height) * 4.5)

        // 远层星轨弧线 + 2 颗极细柔光圆点
        for idx in 0..<2 {
            let r = Double(sw * (0.24 + Double(idx) * 0.11))
            let startAng = Angle.degrees(108 + sin(t * 0.12 + Double(idx)) * 3.5)
            let endAng = Angle.degrees(196 + Double(idx) * 14)
            var arc = Path()
            arc.addArc(center: poleFar, radius: CGFloat(r), startAngle: startAng, endAngle: endAng, clockwise: false)
            ctx.stroke(
                arc,
                with: .color(arcGold.opacity(isDark ? 0.18 : 0.14)),
                style: StrokeStyle(lineWidth: 0.75, lineCap: .round, dash: idx == 0 ? [] : [4, 6])
            )

            let orbDeg = 122.0 + ((t * (0.04 + Double(idx) * 0.02)).truncatingRemainder(dividingBy: 1.0)) * 58.0
            let orbRad = orbDeg * .pi / 180.0
            let ox = Double(poleFar.x) + cos(orbRad) * r
            let oy = Double(poleFar.y) + sin(orbRad) * r
            let dotR = 1.4
            ctx.fill(
                Path(ellipseIn: CGRect(x: ox - dotR, y: oy - dotR, width: dotR * 2.0, height: dotR * 2.0)),
                with: .color(arcGold.opacity(isDark ? 0.48 : 0.34))
            )
        }

        // 近层星轨弧线 + 柔和拖尾光点（纯圆形，零五角星）
        let nearR = sw * 0.18
        var nearArc = Path()
        nearArc.addArc(center: poleNear, radius: CGFloat(nearR), startAngle: .degrees(116), endAngle: .degrees(184), clockwise: false)
        ctx.stroke(nearArc, with: .color(arcGold.opacity(isDark ? 0.24 : 0.18)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))

        let orbAngleDeg = 126.0 + (sin(t * 0.22) * 0.5 + 0.5) * 48.0
        for tail in 0..<4 {
            let stepDeg = orbAngleDeg - Double(tail) * 3.2
            let rad = stepDeg * .pi / 180.0
            let ox = Double(poleNear.x) + cos(rad) * nearR
            let oy = Double(poleNear.y) + sin(rad) * nearR
            let r = 2.0 - Double(tail) * 0.35
            let alpha = (isDark ? 0.65 : 0.45) * (1.0 - Double(tail) * 0.22)
            ctx.fill(Path(ellipseIn: CGRect(x: ox - r, y: oy - r, width: r * 2.0, height: r * 2.0)), with: .color(arcGold.opacity(alpha)))
        }

        // 弯月轻柔呼吸月晕 (0.764, 0.325)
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

// MARK: - Layer 3.5 前景物理粒子层（位于 L3 之上、羽化之下，同锚点旋转对齐）

private struct SceneForegroundHeroParticlesCanvas: View {
    let scene: EditorialSceneBackdropView.SceneKind
    let isDark: Bool
    let horizontalBleed: CGFloat
    let topBleed: CGFloat
    let fgAnchorRatio: CGFloat
    let l3RotationAnchor: UnitPoint
    let l3SwayAmplitudeDeg: Double
    let l3SwayImpulseFactor: Double
    let lastGustTime: TimeInterval

    @ObservedObject private var scrollGuard = ScrollActivityGuard.shared

    private func projectImagePoint(nx: Double, ny: Double, stageSize: CGSize) -> CGPoint {
        let canvasW = Double(stageSize.width + horizontalBleed)
        let canvasH = Double(stageSize.height + topBleed)
        let imgH = max(canvasH, canvasW * (680.0 / 960.0))
        let verticalOffset = (canvasH - imgH) * Double(fgAnchorRatio)
        let x = nx * canvasW - Double(horizontalBleed) * 0.5
        let y = ny * imgH + verticalOffset - Double(topBleed) * 0.65
        return CGPoint(x: x, y: y)
    }

    private func projectL3SyncedPoint(nx: Double, ny: Double, stageSize: CGSize, rotDeg: Double, shiftX: Double, shiftY: Double) -> CGPoint {
        let base = projectImagePoint(nx: nx, ny: ny, stageSize: stageSize)
        guard abs(rotDeg) > 0.001 else {
            return CGPoint(x: Double(base.x) + shiftX, y: Double(base.y) + shiftY)
        }
        let canvasW = Double(stageSize.width + horizontalBleed)
        let canvasH = Double(stageSize.height + topBleed)
        let pivotX = Double(l3RotationAnchor.x) * canvasW - Double(horizontalBleed) * 0.5
        let pivotY = Double(l3RotationAnchor.y) * canvasH - Double(topBleed) * 0.65
        let dx = Double(base.x) - pivotX
        let dy = Double(base.y) - pivotY
        let rad = rotDeg * .pi / 180.0
        let rx = pivotX + dx * cos(rad) - dy * sin(rad)
        let ry = pivotY + dx * sin(rad) + dy * cos(rad)
        return CGPoint(x: rx + shiftX, y: ry + shiftY)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: UISnapshotLaunchConfig.isEnabled || scrollGuard.isPaused)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let snap = MotionTiltService.shared.snapshot
            let tilt = snap.tilt
            let sway = snap.swayImpulse
            let isInsights = (scene == .insights)
            let xFactor = isInsights ? 12.2 : 14.5
            let yFactor = isInsights ? 6.2 : 7.5
            let l3ShiftX = Double(tilt.width) * xFactor + Double(sway.width) * 5.2
            let l3ShiftY = Double(tilt.height) * yFactor
            let l3RotDeg = sin(t * .pi / 4.8) * l3SwayAmplitudeDeg + Double(sway.width) * l3SwayImpulseFactor

            Canvas { ctx, size in
                switch scene {
                case .plans:
                    drawDandelionSeeds(ctx: &ctx, size: size, t: t, tilt: tilt, sway: sway, rotDeg: l3RotDeg, shiftX: l3ShiftX, shiftY: l3ShiftY)
                case .habits:
                    drawBambooDewdropsAndLeaves(ctx: &ctx, size: size, t: t, tilt: tilt, sway: sway, rotDeg: l3RotDeg, shiftX: l3ShiftX, shiftY: l3ShiftY)
                case .anchors:
                    drawHourglassSandFlow(ctx: &ctx, size: size, t: t, shiftX: l3ShiftX, shiftY: l3ShiftY)
                case .insights:
                    drawPineMotes(ctx: &ctx, size: size, t: t, rotDeg: l3RotDeg, shiftX: l3ShiftX, shiftY: l3ShiftY)
                }
            }
        }
    }

    /// 蒲公英：14 颗分层伞毛从花球 (0.86, 0.55) / (0.80, 0.71) 起飞 + 完成任务阵风加速
    private func drawDandelionSeeds(
        ctx: inout GraphicsContext,
        size: CGSize,
        t: TimeInterval,
        tilt: CGSize,
        sway: CGSize,
        rotDeg: Double,
        shiftX: Double,
        shiftY: Double
    ) {
        let fluffColor = isDark ? Color(hex: 0xE6EFE6) : Color(hex: 0xFDFBF4)
        let stemColor = isDark ? Color(hex: 0xB8CEBE) : Color(hex: 0x8AA28E)
        let sw = Double(size.width)
        let sh = Double(size.height)
        let gustElapsed = max(0.0, t - lastGustTime)
        let gustBoost = gustElapsed < 2.6 ? sin((gustElapsed / 2.6) * .pi) : 0.0

        let origins: [(Double, Double)] = [(0.86, 0.55), (0.80, 0.71)]
        for i in 0..<14 {
            let depthLayer = i % 3
            let baseOrigin = origins[i % origins.count]
            let syncedOrigin = projectL3SyncedPoint(
                nx: baseOrigin.0 - Double((i % 4)) * 0.014,
                ny: baseOrigin.1 - Double((i % 3)) * 0.018,
                stageSize: size,
                rotDeg: rotDeg,
                shiftX: shiftX,
                shiftY: shiftY
            )
            let speed = (0.036 + Double(depthLayer) * 0.015) * (1.0 + gustBoost * 1.35)
            let u = (t * speed + Double(i) * 0.137).truncatingRemainder(dividingBy: 1.0)
            let travelW = sw * (0.34 + Double(depthLayer) * 0.08 + gustBoost * 0.10)
            let travelH = sh * (0.40 + Double(depthLayer) * 0.07)
            let px = Double(syncedOrigin.x) - u * travelW + sin(t * 1.1 + Double(i) * 1.7) * (8.0 + gustBoost * 8.0) + Double(tilt.width) * 14.0 * u
            let py = Double(syncedOrigin.y) - u * travelH + cos(t * 0.9 + Double(i) * 1.3) * 5.0 + Double(tilt.height) * 8.0 * u
            let alpha = sin(u * .pi) * (isDark ? 0.44 : 0.62) * (depthLayer == 0 ? 0.65 : 1.0)
            let scale = CGFloat(0.68 + Double(depthLayer) * 0.22)
            let angle = -0.35 + sin(t * 1.2 + Double(i)) * 0.28 + Double(sway.width) * 0.3

            var c = ctx
            c.translateBy(x: CGFloat(px), y: CGFloat(py))
            c.rotate(by: .radians(angle))
            c.scaleBy(x: scale, y: scale)

            var stem = Path()
            stem.move(to: .zero)
            stem.addLine(to: CGPoint(x: 0, y: 7.5))
            c.stroke(stem, with: .color(stemColor.opacity(alpha * 0.85)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
            c.fill(Path(ellipseIn: CGRect(x: -1.1, y: 6.8, width: 2.2, height: 3.4)), with: .color(stemColor.opacity(alpha)))

            for ray in -2...2 {
                let rad = Double(ray) * 0.34 - .pi * 0.5
                var rPath = Path()
                rPath.move(to: .zero)
                rPath.addLine(to: CGPoint(x: cos(rad) * 5.2, y: sin(rad) * 4.4))
                c.stroke(rPath, with: .color(fluffColor.opacity(alpha)), style: StrokeStyle(lineWidth: 0.8, lineCap: .round))
            }
            c.fill(Path(ellipseIn: CGRect(x: -4.8, y: -5.2, width: 9.6, height: 4.5)), with: .color(fluffColor.opacity(alpha * 0.30)))
        }
    }

    /// 青竹：两叶尖 (0.623, 0.703) / (0.676, 0.938) 同步摇曳凝露滴落微光涟漪 + 4 片水彩竹叶飘落
    private func drawBambooDewdropsAndLeaves(
        ctx: inout GraphicsContext,
        size: CGSize,
        t: TimeInterval,
        tilt: CGSize,
        sway: CGSize,
        rotDeg: Double,
        shiftX: Double,
        shiftY: Double
    ) {
        let dewTips: [(nx: Double, ny: Double, phaseOffset: Double, fallDistance: Double)] = [
            (0.623, 0.703, 0.0, 40.0),
            (0.676, 0.938, 2.4, 24.0)
        ]
        let dewColor = isDark ? Color(hex: 0xB8EAE2) : Color(hex: 0x7EB7B0)
        let leafColor = isDark ? Color(hex: 0x7BA98C) : Color(hex: 0x5B8A6B)

        for tipSpec in dewTips {
            let cycle = (t + tipSpec.phaseOffset).truncatingRemainder(dividingBy: 5.2)
            let syncedTip = projectL3SyncedPoint(
                nx: tipSpec.nx,
                ny: tipSpec.ny,
                stageSize: size,
                rotDeg: rotDeg,
                shiftX: shiftX,
                shiftY: shiftY
            )
            let originX = Double(syncedTip.x)
            let originY = Double(syncedTip.y)

            if cycle < 1.8 {
                let grow = sin(min(1.0, cycle / 1.8) * .pi * 0.5)
                let r = 1.2 + grow * 1.4
                ctx.fill(Path(ellipseIn: CGRect(x: originX - r, y: originY - r * 0.3, width: r * 2.0, height: r * 2.3)), with: .color(dewColor.opacity((isDark ? 0.44 : 0.50) * grow)))
                ctx.fill(Path(ellipseIn: CGRect(x: originX - r * 0.3, y: originY, width: r * 0.55, height: r * 0.55)), with: .color(Color.white.opacity(0.68 * grow)))
            } else if cycle < 3.4 {
                let u = (cycle - 1.8) / 1.6
                let ease = u * u
                let dx = originX - u * 10.0 + sin(t * 2.2 + tipSpec.phaseOffset) * 2.2 + Double(tilt.width) * u * 5.0
                let dy = originY + tipSpec.fallDistance * ease
                let fade = max(0.0, 1.0 - pow(u, 1.4))
                ctx.fill(Path(ellipseIn: CGRect(x: dx - 1.7, y: dy - 2.6, width: 3.4, height: 5.2)), with: .color(dewColor.opacity((isDark ? 0.52 : 0.58) * fade)))
                ctx.fill(Path(ellipseIn: CGRect(x: dx - 0.6, y: dy - 1.0, width: 1.3, height: 1.6)), with: .color(Color.white.opacity(0.75 * fade)))
            } else if cycle < 4.4 {
                let ru = (cycle - 3.4) / 1.0
                let rx = originX - 10.0
                let ry = originY + tipSpec.fallDistance
                let rad = 3.0 + ru * 11.0
                let fade = (1.0 - ru) * 0.40
                ctx.stroke(
                    Path(ellipseIn: CGRect(x: rx - rad, y: ry - rad * 0.38, width: rad * 2.0, height: rad * 0.76)),
                    with: .color(dewColor.opacity(fade)),
                    style: StrokeStyle(lineWidth: 0.9)
                )
            }
        }

        // 4 片水彩竹叶缓缓飘落
        for i in 0..<4 {
            let leafOrigin = projectL3SyncedPoint(
                nx: 0.64 + Double(i) * 0.055,
                ny: 0.42 + Double(i % 2) * 0.14,
                stageSize: size,
                rotDeg: rotDeg,
                shiftX: shiftX,
                shiftY: shiftY
            )
            let u = (t * (0.055 + Double(i % 2) * 0.018) + Double(i) * 0.27).truncatingRemainder(dividingBy: 1.0)
            let px = Double(leafOrigin.x) - u * 44.0 + sin(t * 1.4 + Double(i) * 1.6) * 8.0 + Double(sway.width) * 4.0
            let py = Double(leafOrigin.y) + u * 66.0
            let alpha = sin(u * .pi) * (isDark ? 0.36 : 0.48)
            var c = ctx
            c.translateBy(x: CGFloat(px), y: CGFloat(py))
            c.rotate(by: .radians(0.45 + sin(t * 1.8 + Double(i)) * 0.4))
            var leaf = Path()
            leaf.move(to: CGPoint(x: -5.5, y: 0))
            leaf.addQuadCurve(to: CGPoint(x: 5.5, y: 0), control: CGPoint(x: 0, y: -2.8))
            leaf.addQuadCurve(to: CGPoint(x: -5.5, y: 0), control: CGPoint(x: 0, y: 2.8))
            c.fill(leaf, with: .color(leafColor.opacity(alpha)))
        }
    }

    /// 沙漏：精准锚定瓶颈 (0.7839, 0.6529) → 沙堆尖 (0.7839, 0.762) 连续金沙柱 + 14 颗重力加速下落沙粒 + 40° 倾角散落消融
    private func drawHourglassSandFlow(
        ctx: inout GraphicsContext,
        size: CGSize,
        t: TimeInterval,
        shiftX: Double,
        shiftY: Double
    ) {
        let neck = projectL3SyncedPoint(nx: 0.7839, ny: 0.6529, stageSize: size, rotDeg: 0, shiftX: shiftX, shiftY: shiftY)
        let cone = projectL3SyncedPoint(nx: 0.7839, ny: 0.762, stageSize: size, rotDeg: 0, shiftX: shiftX, shiftY: shiftY)
        let sandGold = isDark ? Color(hex: 0xF3D495) : Color(hex: 0xDFB462)
        let sandBright = Color.white

        // 细金沙连续柱
        var stream = Path()
        stream.move(to: neck)
        stream.addLine(to: cone)
        ctx.stroke(stream, with: .color(sandGold.opacity(isDark ? 0.56 : 0.64)), style: StrokeStyle(lineWidth: 1.05, lineCap: .round))

        let dropHeight = max(8.0, Double(cone.y - neck.y))
        let slopeAngle = 40.0 * .pi / 180.0

        // 14 颗重力加速下落沙粒 + 落点两侧 40° 滚落散开
        for i in 0..<14 {
            let cycle = (t * (0.85 + Double(i % 3) * 0.14) + Double(i) * 0.093).truncatingRemainder(dividingBy: 1.0)
            if cycle < 0.70 {
                let u = cycle / 0.70
                let py = Double(neck.y) + dropHeight * (u * u)
                let jitter = sin(Double(i) * 4.7 + t * 7.0) * 0.55
                let px = Double(neck.x) + jitter
                let r = 0.85 + Double(i % 2) * 0.35
                ctx.fill(
                    Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2.0, height: r * 2.0)),
                    with: .color((i % 4 == 0 ? sandBright : sandGold).opacity(isDark ? 0.78 : 0.85))
                )
            } else {
                let su = (cycle - 0.70) / 0.30
                let side: Double = (i % 2 == 0) ? 1.0 : -1.0
                let dist = su * (8.0 + Double(i % 3) * 3.0)
                let px = Double(cone.x) + side * cos(slopeAngle) * dist
                let py = Double(cone.y) + sin(slopeAngle) * dist
                let fade = max(0.0, 1.0 - su)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: px - 0.8, y: py - 0.8, width: 1.6, height: 1.6)),
                    with: .color(sandGold.opacity(0.62 * fade))
                )
            }
        }
    }

    /// 松月：松枝风中极柔圆形微光粉尘
    private func drawPineMotes(
        ctx: inout GraphicsContext,
        size: CGSize,
        t: TimeInterval,
        rotDeg: Double,
        shiftX: Double,
        shiftY: Double
    ) {
        let moteColor = isDark ? Color(hex: 0xEAD7A4) : Color(hex: 0xC6B283)
        for i in 0..<5 {
            let origin = projectL3SyncedPoint(
                nx: 0.72 + Double(i) * 0.048,
                ny: 0.48 + Double(i % 3) * 0.09,
                stageSize: size,
                rotDeg: rotDeg,
                shiftX: shiftX,
                shiftY: shiftY
            )
            let u = (t * 0.045 + Double(i) * 0.21).truncatingRemainder(dividingBy: 1.0)
            let px = Double(origin.x) + sin(t * 0.9 + Double(i)) * 7.0
            let py = Double(origin.y) - u * 16.0
            let r = 1.1 + Double(i % 2) * 0.45
            let alpha = sin(u * .pi) * (isDark ? 0.42 : 0.32)
            ctx.fill(Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2.0, height: r * 2.0)), with: .color(moteColor.opacity(alpha)))
        }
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
