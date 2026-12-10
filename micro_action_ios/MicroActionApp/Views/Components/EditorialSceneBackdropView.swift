import SwiftUI

/// 1B+ 当代 Apple Today 莫兰迪干笔水粉三时段动态光影背景舞台（1:1 像素对齐 Web `EditorialSceneBackdrop.tsx`）
/// - 高度严格对齐 Web：默认 `topSafeArea + 162`（iPhone 16 Pro 约 `216pt`）、洞察页 `topSafeArea + 122`（约 `176pt`）
/// - 景物精准右置贴底（等价 Web `object-fit: cover; object-position: right 86%`），让山峦/叠石/日晷落在大标题右侧、筛选胶囊上方
/// - 补齐 L2 垂探枝叶与 L3 前景花叶慢呼吸微风摇摆动画（尊重 `accessibilityReduceMotion`）
struct EditorialSceneBackdropView: View {
    enum SceneKind: Equatable {
        case plans
        case habits
        case anchors
        case insights
    }

    let scene: SceneKind
    var topSafeArea: CGFloat = 54
    var absorbPulseKey: Int = 0
    var subtleOnly: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseBranchDeg: Double = 0
    @State private var pulseFoliageY: CGFloat = 0
    @State private var swayPhase: Bool = false
    @State private var isRetained: Bool = false

    private var isDark: Bool { colorScheme == .dark }
    private var stageHeight: CGFloat {
        let baseSafe = max(topSafeArea, 20)
        return scene == .insights ? (baseSafe + 122) : (baseSafe + 162)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let blend = DayPeriodEngine.periodBlend(for: context.date)
            let weights = DayPeriodEngine.weights(for: blend)
            let tilt = reduceMotion ? .zero : motionService.tilt
            let fgBrightness = DayPeriodEngine.foregroundBrightnessOffset(periodBlend: blend, isDark: isDark)
            let fgSaturation = DayPeriodEngine.foregroundSaturation(periodBlend: blend, isDark: isDark)

            ZStack(alignment: .top) {
                BotanicalTheme.canvas
                    .ignoresSafeArea()

                GeometryReader { stageGeo in
                    let canvasWidth = stageGeo.size.width + 20

                    ZStack {
                        // L1 三时段远景层（右置贴近 86% 锚点对齐）
                        l1Layer(weights: weights, width: canvasWidth)
                            .scaleEffect(pulseScale)
                            .offset(
                                x: tilt.width * (scene == .insights ? 2.0 : 2.6),
                                y: tilt.height * (scene == .insights ? 1.2 : 1.6)
                            )

                        // L2 右上垂探枝叶层（慢呼吸微风摆动）
                        if !subtleOnly, let l2Name = l2AssetName {
                            backdropLayerImage(l2Name, width: canvasWidth)
                                .brightness(fgBrightness)
                                .saturation(fgSaturation)
                                .rotationEffect(
                                    .degrees(pulseBranchDeg + ((reduceMotion || UISnapshotLaunchConfig.isEnabled) ? 0 : (swayPhase ? 1.25 : -0.75))),
                                    anchor: UnitPoint(x: 0.94, y: 0.14)
                                )
                                .animation(
                                    (reduceMotion || UISnapshotLaunchConfig.isEnabled)
                                        ? .none
                                        : .easeInOut(duration: 6.4).repeatForever(autoreverses: true),
                                    value: swayPhase
                                )
                                .offset(
                                    x: tilt.width * (scene == .insights ? 3.4 : 4.4),
                                    y: tilt.height * (scene == .insights ? 2.0 : 2.8)
                                )
                        }

                        // L3 右下前景景物/嫩叶层（反相轻柔摇曳）
                        if !subtleOnly, let l3Name = l3AssetName {
                            backdropLayerImage(l3Name, width: canvasWidth)
                                .brightness(fgBrightness)
                                .saturation(fgSaturation)
                                .rotationEffect(
                                    .degrees((reduceMotion || UISnapshotLaunchConfig.isEnabled) ? 0 : (swayPhase ? -1.3 : 0.85)),
                                    anchor: UnitPoint(x: 0.82, y: 0.88)
                                )
                                .animation(
                                    (reduceMotion || UISnapshotLaunchConfig.isEnabled)
                                        ? .none
                                        : .easeInOut(duration: 4.8).repeatForever(autoreverses: true),
                                    value: swayPhase
                                )
                                .offset(
                                    x: tilt.width * 5.8,
                                    y: tilt.height * 3.4 + pulseFoliageY
                                )
                        }

                        // 底部平滑羽化消融至页面主画布，确保筛选条上方零生硬接缝
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .clear, location: 0.62),
                                .init(color: BotanicalTheme.canvas.opacity(0.68), location: 0.83),
                                .init(color: BotanicalTheme.canvas, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .frame(width: canvasWidth, height: stageHeight)
                    .offset(x: -10)
                }
                .frame(height: stageHeight)
                .opacity(subtleOnly ? 0.52 : 1.0)
                .clipped()
                .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
        }
        .onAppear {
            if !reduceMotion {
                if !isRetained {
                    isRetained = true
                    motionService.retain()
                }
                swayPhase = true
            }
        }
        .onDisappear {
            if isRetained {
                isRetained = false
                motionService.release()
            }
        }
        .onChange(of: absorbPulseKey) { _ in
            guard !reduceMotion, absorbPulseKey > 0 else { return }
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

    @ViewBuilder
    private func backdropLayerImage(_ name: String, width: CGFloat) -> some View {
        // 原画为 960x680 横幅（约 1.412:1），右置且 86% 垂向对齐精确等价 Web `object-fit: cover; object-position: right 86%`
        let imgHeight = max(stageHeight, width * (680.0 / 960.0))
        let verticalOffset = (stageHeight - imgHeight) * 0.86
        Image(name)
            .resizable()
            .interpolation(.high)
            .scaledToFill()
            .frame(width: width, height: imgHeight)
            .offset(y: verticalOffset)
            .frame(width: width, height: stageHeight, alignment: .topTrailing)
    }

    @ViewBuilder
    private func l1Layer(weights: DayPeriodWeights, width: CGFloat) -> some View {
        switch scene {
        case .plans:
            ZStack {
                periodImage(isDark ? "CanopyPlansL1MorningDark" : "CanopyPlansL1MorningLight", opacity: weights.morning, width: width)
                periodImage(isDark ? "CanopyPlansL1NoonDark" : "CanopyPlansL1NoonLight", opacity: weights.noon, width: width)
                periodImage(isDark ? "CanopyPlansL1DuskDark" : "CanopyPlansL1DuskLight", opacity: weights.dusk, width: width)
            }
        case .habits:
            ZStack {
                periodImage(isDark ? "CanopyHabitsL1MorningDark" : "CanopyHabitsL1MorningLight", opacity: weights.morning, width: width)
                periodImage(isDark ? "CanopyHabitsL1NoonDark" : "CanopyHabitsL1NoonLight", opacity: weights.noon, width: width)
                periodImage(isDark ? "CanopyHabitsL1DuskDark" : "CanopyHabitsL1DuskLight", opacity: weights.dusk, width: width)
            }
        case .anchors:
            ZStack {
                periodImage(isDark ? "CanopyAnchorsL1MorningDark" : "CanopyAnchorsL1MorningLight", opacity: weights.morning, width: width)
                periodImage(isDark ? "CanopyAnchorsL1NoonDark" : "CanopyAnchorsL1NoonLight", opacity: weights.noon, width: width)
                periodImage(isDark ? "CanopyAnchorsL1DuskDark" : "CanopyAnchorsL1DuskLight", opacity: weights.dusk, width: width)
            }
        case .insights:
            backdropLayerImage(isDark ? "CanopyInsightsL1Dark" : "CanopyInsightsL1Light", width: width)
        }
    }

    @ViewBuilder
    private func periodImage(_ name: String, opacity: Double, width: CGFloat) -> some View {
        if opacity > 0.004 {
            backdropLayerImage(name, width: width)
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
        case .insights: return nil
        }
    }
}
