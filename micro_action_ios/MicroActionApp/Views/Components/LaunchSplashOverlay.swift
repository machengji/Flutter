import SwiftUI

/// 「微步 / TinyStep」专属 8 帧「一滴晨露，破土成芽」开屏动画
/// 黄金 1.4 秒电影级节奏 + 水滴落玉 / 破土成芽两拍微触觉 + 晨光涟漪散开退场 + 轻点随时跳过
struct LaunchSplashOverlay: View {
    let onFinished: () -> Void

    @State private var appeared: Bool = false
    @State private var activeFrame: Int = 0
    @State private var dewRippleExpand: Bool = false
    @State private var showDewRipple: Bool = false
    @State private var bloomGlowActive: Bool = false
    @State private var titleRevealed: Bool = false
    @State private var exitRippleExpand: Bool = false
    @State private var isFadingOut: Bool = false
    @State private var hasFinished: Bool = false

    private let splashFrames = (1...8).map { "SplashSproutF\($0)" }

    var body: some View {
        ZStack {
            ImmersiveBackgroundView()

            // 1. 背景翡翠与晨金柔光晕（随破土瞬间温润绽放）
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(hex: 0xFFE8A3).opacity(bloomGlowActive ? 0.36 : 0.08),
                            BotanicalTheme.primaryLight.opacity(bloomGlowActive ? 0.26 : 0.14),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: 165
                    )
                )
                .frame(width: 330, height: 330)
                .scaleEffect(exitRippleExpand ? 1.55 : (bloomGlowActive ? 1.15 : 0.72))
                .opacity(appeared ? (isFadingOut ? 0 : 1) : 0)

            // 2. 第 3 帧晨露触碰种子瞬间：晶莹水波向外轻柔扩散
            if showDewRipple {
                Circle()
                    .stroke(Color(hex: 0x67D5C4).opacity(dewRippleExpand ? 0.0 : 0.65), lineWidth: 1.8)
                    .frame(width: dewRippleExpand ? 196 : 44, height: dewRippleExpand ? 196 : 44)
                    .offset(y: -20)

                Circle()
                    .stroke(Color.white.opacity(dewRippleExpand ? 0.0 : 0.75), lineWidth: 1.2)
                    .frame(width: dewRippleExpand ? 148 : 32, height: dewRippleExpand ? 148 : 32)
                    .offset(y: -20)
            }

            // 3. 退场晨光涟漪散开圆环
            if exitRippleExpand {
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [Color(hex: 0xFFE38F).opacity(0.0), BotanicalTheme.primaryLight.opacity(0.0)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 2.0
                    )
                    .frame(width: 420, height: 420)
            }

            VStack(spacing: 16) {
                // 主视觉：8 帧预加载零闪烁「一滴晨露，破土成芽」手绘关键帧舞台
                ZStack {
                    // 破土成芽瞬间绽放的 6 颗极轻暖金晨光微尘
                    if bloomGlowActive {
                        ForEach(0..<6, id: \.self) { idx in
                            let angle = Double(idx) * 60.0 + 22.0
                            let rad = angle * .pi / 180.0
                            let radius: CGFloat = exitRippleExpand ? 96 : 74
                            Circle()
                                .fill(idx % 2 == 0 ? Color(hex: 0xF5C259) : Color(hex: 0x74C69D))
                                .frame(width: idx % 2 == 0 ? 6 : 4.5, height: idx % 2 == 0 ? 6 : 4.5)
                                .offset(x: cos(rad) * radius, y: sin(rad) * radius - 8)
                                .opacity(isFadingOut ? 0 : 0.75)
                        }
                    }

                    ForEach(0..<splashFrames.count, id: \.self) { idx in
                        Image(splashFrames[idx])
                            .resizable()
                            .scaledToFit()
                            .opacity(idx == activeFrame ? 1.0 : 0.0)
                    }
                }
                .frame(width: 160, height: 160)
                .scaleEffect(
                    isFadingOut
                        ? 1.08
                        : (appeared ? (activeFrame == 5 ? 1.05 : 1.0) : 0.88)
                )
                .offset(y: appeared ? (activeFrame >= 5 ? -4 : 0) : 10)
                .opacity(appeared ? 1.0 : 0.0)
                .animation(.spring(response: 0.28, dampingFraction: 0.66), value: activeFrame)

                // 品牌字样（随破土成芽优雅浮现）
                VStack(spacing: 5) {
                    Text("微步")
                        .font(.system(size: 25, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .tracking(4)

                    Text("让小步自然长成大树")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.primaryDark.opacity(0.72))
                        .tracking(0.8)
                }
                .offset(y: titleRevealed ? 0 : 10)
                .opacity(titleRevealed ? 1.0 : 0.0)
                .animation(.easeOut(duration: 0.34), value: titleRevealed)
            }
        }
        .opacity(isFadingOut ? 0.0 : 1.0)
        .contentShape(Rectangle())
        .allowsHitTesting(!isFadingOut)
        .onTapGesture {
            triggerExit()
        }
        .onAppear {
            startCinematicSequence()
        }
    }

    private func startCinematicSequence() {
        withAnimation(.easeOut(duration: 0.24)) {
            appeared = true
        }

        // 0.14s: F2 晨露坠落
        scheduleStep(after: 0.14) {
            activeFrame = 1
        }
        // 0.26s: F3 晨露触碰种子 + 水滴落玉微震 + 水波涟漪
        scheduleStep(after: 0.26) {
            activeFrame = 2
            showDewRipple = true
            SensoryFeedbackService.shared.playSplashDewDrop()
            withAnimation(.easeOut(duration: 0.56)) {
                dewRippleExpand = true
            }
        }
        // 0.40s: F4 种子破土抽出嫩芽
        scheduleStep(after: 0.40) {
            activeFrame = 3
        }
        // 0.54s: F5 嫩芽舒展，小芽精灵探头
        scheduleStep(after: 0.54) {
            activeFrame = 4
            titleRevealed = true
        }
        // 0.68s: F6 小芽破土跃出 + 萌芽柔震 + 暖金晨光绽放
        scheduleStep(after: 0.68) {
            activeFrame = 5
            SensoryFeedbackService.shared.playSplashSproutBloom()
            withAnimation(.spring(response: 0.44, dampingFraction: 0.72)) {
                bloomGlowActive = true
            }
        }
        // 0.86s: F7 小芽伸展绽放小金星
        scheduleStep(after: 0.86) {
            activeFrame = 6
        }
        // 1.02s: F8 小芽俏皮眨眼招手定格
        scheduleStep(after: 1.02) {
            activeFrame = 7
        }
        // 1.20s: 晨光涟漪温柔散开退场，总计 ~1.45s 丝滑进入主页面
        scheduleStep(after: 1.20) {
            triggerExit()
        }
    }

    private func scheduleStep(after delay: TimeInterval, action: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard !hasFinished, !isFadingOut else { return }
            action()
        }
    }

    private func triggerExit() {
        guard !hasFinished else { return }
        hasFinished = true
        withAnimation(.easeOut(duration: 0.28)) {
            exitRippleExpand = true
            isFadingOut = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.29) {
            onFinished()
        }
    }
}
