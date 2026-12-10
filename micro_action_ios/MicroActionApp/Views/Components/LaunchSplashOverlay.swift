import SwiftUI

/// 1B+ 三时段双模晨雾开屏（1.25s 优雅淡出，双叶嫩枝徽标 + 纯净中文品牌，无英文 TINYSTEP，兼容 Reduce Motion）
struct LaunchSplashOverlay: View {
    let onFinished: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var revealed: Bool = false
    @State private var fadingOut: Bool = false
    @State private var didComplete: Bool = false

    private var isDark: Bool { colorScheme == .dark }
    private var periodId: DayPeriodId { DayPeriodEngine.periodId(for: Date()) }

    private var subtitleText: String {
        switch periodId {
        case .morning: return "清晨的第一步，轻一点也算数"
        case .noon: return "午后慢呼吸，把大事拆小就好"
        case .dusk: return "夜色里不急着赶路，照顾好自己"
        }
    }

    private var backgroundHaloColor: Color {
        if isDark {
            return periodId == .dusk ? Color(hex: 0xD4A676).opacity(0.15) : Color(hex: 0x6ECC9E).opacity(0.15)
        }
        return periodId == .dusk ? Color(hex: 0xE0B28A).opacity(0.24) : Color(hex: 0x90CEAA).opacity(0.22)
    }

    var body: some View {
        ZStack {
            BotanicalTheme.canvas
                .ignoresSafeArea()

            // 三时段呼吸柔光晕
            Circle()
                .fill(
                    RadialGradient(
                        colors: [backgroundHaloColor, Color.clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 150
                    )
                )
                .frame(width: 280, height: 280)
                .scaleEffect(revealed ? 1.06 : 0.88)
                .animation(reduceMotion ? .none : .easeOut(duration: 0.72), value: revealed)

            VStack(spacing: 18) {
                Image("CanopyCrestSproutBranch")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .shadow(
                        color: isDark ? Color(hex: 0x6ECC9E).opacity(0.22) : Color(hex: 0x1B5E42).opacity(0.12),
                        radius: 14, y: 6
                    )
                    .opacity(revealed ? 1 : 0)
                    .offset(y: (revealed || reduceMotion) ? 0 : 10)
                    .scaleEffect((revealed || reduceMotion) ? 1.0 : 0.92)
                    .animation(reduceMotion ? .none : .spring(response: 0.56, dampingFraction: 0.84), value: revealed)

                VStack(spacing: 10) {
                    Text("微步")
                        .font(.system(size: 30, weight: .semibold, design: .serif))
                        .tracking(revealed ? 8 : 11)
                        .padding(.leading, revealed ? 8 : 11)
                        .foregroundColor(isDark ? Color(hex: 0xEFF5F1) : Color(hex: 0x15241C))

                    Text(subtitleText)
                        .font(.system(size: 13.5, weight: .medium))
                        .tracking(0.8)
                        .foregroundColor(isDark ? Color(hex: 0xB6CABE).opacity(0.88) : Color(hex: 0x2A523E).opacity(0.80))
                }
                .opacity(revealed ? 1 : 0)
                .offset(y: (revealed || reduceMotion) ? 0 : 8)
                .animation(reduceMotion ? .none : .easeOut(duration: 0.48).delay(0.10), value: revealed)
            }
            .offset(y: -20)
        }
        .opacity(fadingOut ? 0 : 1)
        .scaleEffect((fadingOut && !reduceMotion) ? 1.018 : 1.0)
        .animation(reduceMotion ? .easeInOut(duration: 0.16) : .easeInOut(duration: 0.28), value: fadingOut)
        .contentShape(Rectangle())
        .onTapGesture {
            finishEarly()
        }
        .onAppear {
            if reduceMotion {
                revealed = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { fadingOut = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.60) { completeOnce() }
            } else {
                SensoryFeedbackService.shared.playSplashDewDrop()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { revealed = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) { fadingOut = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.25) { completeOnce() }
            }
        }
    }

    private func finishEarly() {
        guard !didComplete else { return }
        fadingOut = true
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.10 : 0.22)) {
            completeOnce()
        }
    }

    private func completeOnce() {
        guard !didComplete else { return }
        didComplete = true
        onFinished()
    }
}
