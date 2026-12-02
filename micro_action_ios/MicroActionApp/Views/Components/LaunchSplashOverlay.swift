import SwiftUI

/// 「微步 / TinyStep」小芽苏醒开屏过渡（复用 HeroMascotPlanF1~F4：闭眼浅笑 → 睁眼亮晶晶 → 舒展 → 微笑）
struct LaunchSplashOverlay: View {
    let onFinished: () -> Void

    @State private var appeared: Bool = false
    @State private var mistExpanded: Bool = false
    @State private var isFadingOut: Bool = false
    @State private var activeFrame: Int = 0

    private let wakeFrames = [
        "HeroMascotPlanF1",
        "HeroMascotPlanF2",
        "HeroMascotPlanF3",
        "HeroMascotPlanF4"
    ]

    var body: some View {
        ZStack {
            ImmersiveBackgroundView()

            // 极轻柔扩散的清晨翡翠柔雾光晕
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            BotanicalTheme.primaryLight.opacity(0.30),
                            BotanicalTheme.primarySoft.opacity(0.10),
                            .clear
                        ],
                        center: .center,
                        startRadius: 8,
                        endRadius: 118
                    )
                )
                .frame(width: 236, height: 236)
                .scaleEffect(mistExpanded ? 1.28 : 0.72)
                .opacity(appeared ? (isFadingOut ? 0 : 1) : 0)

            VStack(spacing: 14) {
                // 4 帧预加载零闪烁小芽苏醒序列
                ZStack {
                    ForEach(0..<wakeFrames.count, id: \.self) { idx in
                        Image(wakeFrames[idx])
                            .resizable()
                            .scaledToFit()
                            .opacity(idx == activeFrame ? 1.0 : 0.0)
                    }
                }
                .frame(width: 128, height: 128)
                .scaleEffect(appeared ? (activeFrame == 3 ? 1.04 : 1.0) : 0.86)
                .offset(y: appeared ? (activeFrame >= 2 ? -3 : 0) : 10)
                .opacity(appeared ? 1.0 : 0.0)
                .animation(.spring(response: 0.28, dampingFraction: 0.72), value: activeFrame)

                VStack(spacing: 4) {
                    Text("微步")
                        .font(.system(size: 24, weight: .heavy))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .tracking(3)

                    Text("让小步自然长成大树")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.primaryDark.opacity(0.72))
                }
                .offset(y: appeared ? 0 : 8)
                .opacity(appeared ? 1.0 : 0.0)
            }
        }
        .opacity(isFadingOut ? 0.0 : 1.0)
        .allowsHitTesting(!isFadingOut)
        .onAppear {
            withAnimation(.easeOut(duration: 0.36)) {
                appeared = true
            }
            withAnimation(.easeInOut(duration: 0.82)) {
                mistExpanded = true
            }
            // 0.22s 睁眼亮晶晶并配 1 次极轻唤醒震动 -> 0.44s 舒展 -> 0.66s 欢呼微笑 -> 0.85s 丝滑淡出
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                activeFrame = 1
                SensoryFeedbackService.shared.lightTap()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.44) {
                activeFrame = 2
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.66) {
                activeFrame = 3
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                withAnimation(.easeOut(duration: 0.28)) {
                    isFadingOut = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.29) {
                    onFinished()
                }
            }
        }
    }
}
