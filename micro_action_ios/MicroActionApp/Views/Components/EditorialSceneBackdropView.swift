import SwiftUI

/// 1B+ 当代 Apple Today 莫兰迪干笔水粉三时段动态光影背景舞台
/// 统一承载「愿望 / 习惯 / 锚点 / 洞察」四大主 Tab，严格遵循 22 小时稳态平台与浅/深双模羽化消融
struct EditorialSceneBackdropView: View {
    enum SceneKind: Equatable {
        case plans
        case habits
        case anchors
        case insights
    }

    let scene: SceneKind
    var absorbPulseKey: Int = 0
    var subtleOnly: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    @State private var pulseScale: CGFloat = 1.0
    @State private var pulseBranchDeg: Double = 0
    @State private var pulseFoliageY: CGFloat = 0
    @State private var isRetained: Bool = false

    private var isDark: Bool { colorScheme == .dark }
    private var stageHeight: CGFloat { scene == .insights ? 248 : 300 }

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

                ZStack {
                    // L1 远景层（三大主 Tab 三时段原画平滑融合；洞察页双模静态原画）
                    l1Layer(weights: weights)
                        .scaleEffect(pulseScale)
                        .offset(
                            x: tilt.width * (scene == .insights ? 2.0 : 2.6),
                            y: tilt.height * (scene == .insights ? 1.2 : 1.6)
                        )

                    // L2 右上垂探枝叶层
                    if !subtleOnly, let l2Name = l2AssetName {
                        Image(l2Name)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: stageHeight)
                            .clipped()
                            .brightness(fgBrightness)
                            .saturation(fgSaturation)
                            .rotationEffect(.degrees(pulseBranchDeg), anchor: UnitPoint(x: 0.94, y: 0.14))
                            .offset(
                                x: tilt.width * (scene == .insights ? 3.4 : 4.4),
                                y: tilt.height * (scene == .insights ? 2.0 : 2.8)
                            )
                    }

                    // L3 右下前景景物/嫩叶层
                    if !subtleOnly, let l3Name = l3AssetName {
                        Image(l3Name)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: stageHeight)
                            .clipped()
                            .brightness(fgBrightness)
                            .saturation(fgSaturation)
                            .offset(
                                x: tilt.width * 5.8,
                                y: tilt.height * 3.4 + pulseFoliageY
                            )
                    }

                    // 底部自然羽化消融至页面主画布，彻底杜绝生硬图片截断边线
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .clear, location: 0.56),
                            .init(color: BotanicalTheme.canvas.opacity(0.68), location: 0.80),
                            .init(color: BotanicalTheme.canvas, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .frame(maxWidth: .infinity)
                .frame(height: stageHeight)
                .opacity(subtleOnly ? 0.56 : 1.0)
                .clipped()
                .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
        }
        .onAppear {
            if !reduceMotion && !isRetained {
                isRetained = true
                motionService.retain()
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
    private func l1Layer(weights: DayPeriodWeights) -> some View {
        switch scene {
        case .plans:
            ZStack {
                periodImage(isDark ? "CanopyPlansL1MorningDark" : "CanopyPlansL1MorningLight", opacity: weights.morning)
                periodImage(isDark ? "CanopyPlansL1NoonDark" : "CanopyPlansL1NoonLight", opacity: weights.noon)
                periodImage(isDark ? "CanopyPlansL1DuskDark" : "CanopyPlansL1DuskLight", opacity: weights.dusk)
            }
        case .habits:
            ZStack {
                periodImage(isDark ? "CanopyHabitsL1MorningDark" : "CanopyHabitsL1MorningLight", opacity: weights.morning)
                periodImage(isDark ? "CanopyHabitsL1NoonDark" : "CanopyHabitsL1NoonLight", opacity: weights.noon)
                periodImage(isDark ? "CanopyHabitsL1DuskDark" : "CanopyHabitsL1DuskLight", opacity: weights.dusk)
            }
        case .anchors:
            ZStack {
                periodImage(isDark ? "CanopyAnchorsL1MorningDark" : "CanopyAnchorsL1MorningLight", opacity: weights.morning)
                periodImage(isDark ? "CanopyAnchorsL1NoonDark" : "CanopyAnchorsL1NoonLight", opacity: weights.noon)
                periodImage(isDark ? "CanopyAnchorsL1DuskDark" : "CanopyAnchorsL1DuskLight", opacity: weights.dusk)
            }
        case .insights:
            Image(isDark ? "CanopyInsightsL1Dark" : "CanopyInsightsL1Light")
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: stageHeight)
                .clipped()
        }
    }

    @ViewBuilder
    private func periodImage(_ name: String, opacity: Double) -> some View {
        if opacity > 0.004 {
            Image(name)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: stageHeight)
                .clipped()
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
