import SwiftUI

/// 单条福格时间锚点卡片（完整复刻原版 AnchorCard 暖阳松果视觉、快捷编辑/删除按钮与底部定时提醒状态条）
struct AnchorCardView: View, Equatable {
    let anchor: AnchorItem
    var isNext: Bool = false
    let activeItemCount: Int
    let onTap: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onToggleReminder: () -> Void

    static func == (lhs: AnchorCardView, rhs: AnchorCardView) -> Bool {
        lhs.anchor == rhs.anchor &&
        lhs.isNext == rhs.isNext &&
        lhs.activeItemCount == rhs.activeItemCount
    }

    private var itemCount: Int {
        activeItemCount
    }

    var body: some View {
        HStack(alignment: .center, spacing: 11) {
            // 左侧紧凑暖阳时间徽章（即将到来锚点实心暖琥珀高定，1:1 对齐 Web）
            HStack(spacing: 4) {
                Image(systemName: "clock.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(isNext ? BotanicalTheme.onPrimary : BotanicalTheme.signal)
                Text(anchor.triggerTime)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(isNext ? BotanicalTheme.onPrimary : BotanicalTheme.signal)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(isNext ? BotanicalTheme.signal : BotanicalTheme.signalSoft)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(isNext ? Color.clear : BotanicalTheme.warmBorder, lineWidth: 0.9)
            )

            // 中间锚点名称 + 即将到来胶囊 + 单行轻量标签
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(anchor.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(2)

                    if isNext {
                        Text("即将到来")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(BotanicalTheme.signal)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.signalSoft)
                            .clipShape(Capsule())
                    }
                }

                HStack(spacing: 5) {
                    Text(anchor.scheduleLabel)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.anchorAccent)

                    if anchor.alarmEnabled && anchor.reminderEnabled {
                        Image(systemName: "alarm.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(BotanicalTheme.signal)
                    }

                    Text("·")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.textHint)

                    Text(itemCount > 0 ? "已关联 \(itemCount) 项" : "暂无关联")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(itemCount > 0 ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                }
                .lineLimit(1)
            }

            Spacer(minLength: 4)

            // 右侧铃铛提醒一键开关微胶囊
            Button {
                SensoryFeedbackService.shared.selection()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                    onToggleReminder()
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: anchor.reminderEnabled ? "bell.fill" : "bell.slash")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(anchor.reminderEnabled ? "提醒" : "静音")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(anchor.reminderEnabled ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(anchor.reminderEnabled ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(
                            anchor.reminderEnabled ? BotanicalTheme.trayBorder : BotanicalTheme.border,
                            lineWidth: 0.9
                        )
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .focusIslandCard(
            isNext,
            cornerRadius: 19,
            tint: BotanicalTheme.anchorAccent
        )
        .contentShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
        .onTapGesture(perform: onTap)
    }
}
