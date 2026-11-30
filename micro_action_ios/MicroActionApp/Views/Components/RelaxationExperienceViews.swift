import SwiftUI

/// 极简底部轻提醒卡片：察觉状态可能紧绷时，温柔提醒先做点简单的事（每天最多触发 1 次）
struct GentleRelaxReminderSheet: View {
    let reason: StressSignalReason
    let onDismiss: () -> Void

    private static let simpleSuggestions: [String] = [
        "先喝一口温水，润润嗓子",
        "把肩膀沉下去，伸个大懒腰",
        "放下手机，看看窗外发呆 10 秒",
        "闭上眼睛，慢慢吐出一口长气",
        "站起来走两步，活动一下脖子",
        "松开紧咬的牙关，允许自己慢下来"
    ]

    @State private var pickedSuggestions: [String] = []

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text(reason.headline)
                    .font(.system(size: 19, weight: .bold, design: .serif))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Text("如果此刻感觉状态不对或有点压力，先别急着看清单，挑件简单的事放松一下：")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.horizontal, 8)
            }
            .padding(.top, 10)

            VStack(spacing: 8) {
                ForEach(pickedSuggestions, id: \.self) { tip in
                    HStack(spacing: 9) {
                        Circle()
                            .fill(BotanicalTheme.primary.opacity(0.75))
                            .frame(width: 6, height: 6)
                        Text(tip)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Color(hex: 0x1E3328))
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.76))
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
            }

            Spacer(minLength: 2)

            Button {
                SensoryFeedbackService.shared.lightTap()
                onDismiss()
            } label: {
                Text("知道了")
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
            if pickedSuggestions.isEmpty {
                pickedSuggestions = Array(Self.simpleSuggestions.shuffled().prefix(3))
            }
        }
    }
}
