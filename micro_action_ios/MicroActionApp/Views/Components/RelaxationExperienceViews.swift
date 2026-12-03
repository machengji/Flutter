import SwiftUI

/// 极简底部放松轻提醒卡片：结合真实行为状态智能浮现，温柔提醒「不一定要完成所有任务，先放松一下」
struct GentleRelaxReminderSheet: View {
    let reason: StressSignalReason
    let onDismiss: (_ dwellSeconds: TimeInterval) -> Void

    private static let simpleSuggestions: [String] = [
        "先喝一口温水，润润嗓子",
        "把肩膀沉下去，伸个大懒腰",
        "放下手机，看看窗外发呆 10 秒",
        "闭上眼睛，慢慢吐出一口长气",
        "站起来走两步，活动一下脖子",
        "松开紧咬的牙关，允许自己慢下来",
        "把手掌轻轻覆在眼睛上，安静歇 15 秒",
        "今天挑一件最不想做的事，理直气壮地跳过它"
    ]

    @State private var pickedSuggestions: [String] = []
    @State private var appearedAt: Date = Date()

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 10.5, weight: .bold))
                    Text(reason.badgeText)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft.opacity(0.85))
                .clipShape(Capsule())

                Text(reason.headline)
                    .font(.system(size: 19, weight: .bold, design: .serif))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .multilineTextAlignment(.center)

                Text(reason.gentleMessage)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 8)

            VStack(spacing: 8) {
                ForEach(pickedSuggestions, id: \.self) { tip in
                    HStack(spacing: 9) {
                        Circle()
                            .fill(BotanicalTheme.primary.opacity(0.75))
                            .frame(width: 6, height: 6)
                        Text(tip)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(Color(hex: 0x1E3328))
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.78))
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
            }

            Spacer(minLength: 2)

            Button {
                SensoryFeedbackService.shared.lightTap()
                let dwell = max(0, Date().timeIntervalSince(appearedAt))
                onDismiss(dwell)
            } label: {
                Text("好的，先松一口气")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xF7FAF7), Color(hex: 0xEEF5F0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .onAppear {
            appearedAt = Date()
            if pickedSuggestions.isEmpty {
                pickedSuggestions = Array(Self.simpleSuggestions.shuffled().prefix(3))
            }
        }
    }
}
