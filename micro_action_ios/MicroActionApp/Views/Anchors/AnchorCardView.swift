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
            // 左侧紧凑徽章：纯生活动作轨展示大致时段（不显示假时间），双轨/固定时间轨展示 HH:mm
            HStack(spacing: 4) {
                Image(systemName: anchor.effectiveTriggerTrack == .lifeCue ? "leaf.fill" : "clock.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(isNext ? BotanicalTheme.onPrimary : BotanicalTheme.signal)
                Text(anchor.displayTriggerBadge)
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

            // 中间锚点名称 + 尾动作/视线物 + 即将到来 + 自然想起计数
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

                    if anchor.effectiveIsPearlAnchor {
                        Text(anchor.trimmedPearlEmotionTag.map { "珍珠·\($0)" } ?? "珍珠锚点")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.info)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.info.opacity(0.12))
                            .clipShape(Capsule())
                    }

                    if anchor.canGraduateFromAlarm {
                        Text("可毕业退铃")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }

                    if let naturalCount = anchor.naturalRecallCount, naturalCount > 0 {
                        Text("自然想起 \(naturalCount)")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.warmInk)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.warmBg)
                            .clipShape(Capsule())
                    }
                }

                if let cue = anchor.trimmedLifeCueAction {
                    Text("在「\(cue)」之后")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .lineLimit(1)
                }

                HStack(spacing: 5) {
                    Text(anchor.effectiveTriggerTrack == .lifeCue ? "心智生活锚点" : anchor.scheduleLabel)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.anchorAccent)

                    if anchor.effectiveTriggerTrack != .lifeCue && anchor.alarmEnabled && anchor.reminderEnabled {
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

                    if let physical = anchor.trimmedPhysicalCue {
                        Text("· 见\(physical)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
                .lineLimit(1)
            }

            Spacer(minLength: 4)

            // 右侧状态/铃铛提醒一键开关
            if anchor.effectiveTriggerTrack == .lifeCue {
                HStack(spacing: 4) {
                    Image(systemName: "eye.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text("免打扰")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.warmInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(BotanicalTheme.warmBg)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(BotanicalTheme.warmBorder, lineWidth: 0.9)
                )
            } else {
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
