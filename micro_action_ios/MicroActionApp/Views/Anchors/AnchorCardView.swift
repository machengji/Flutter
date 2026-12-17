import SwiftUI

/// 单条福格生活锚点卡片（以生活时段/情景徽章 + 特定触发动作 & 关键物景为核心，保留固定时间小角标与长按快捷菜单）
struct AnchorCardView: View, Equatable {
    let anchor: AnchorItem
    var isNext: Bool = false
    var isOffCycleToday: Bool = false
    let activeItemCount: Int
    let onTap: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onToggleReminder: () -> Void

    static func == (lhs: AnchorCardView, rhs: AnchorCardView) -> Bool {
        lhs.anchor == rhs.anchor &&
        lhs.isNext == rhs.isNext &&
        lhs.isOffCycleToday == rhs.isOffCycleToday &&
        lhs.activeItemCount == rhs.activeItemCount
    }

    private var sceneIconName: String {
        if anchor.effectiveIsPearlAnchor {
            return "drop.fill"
        }
        return anchor.inferredRoughWindow?.iconName ?? "leaf.fill"
    }

    private var sceneTintColor: Color {
        if anchor.effectiveIsPearlAnchor {
            return BotanicalTheme.info
        }
        if isNext {
            return BotanicalTheme.signal
        }
        return anchor.inferredRoughWindow != nil ? BotanicalTheme.warmInk : BotanicalTheme.primaryDark
    }

    private var sceneBadgeBg: Color {
        if anchor.effectiveIsPearlAnchor {
            return BotanicalTheme.info.opacity(0.14)
        }
        if isNext {
            return BotanicalTheme.signalSoft
        }
        return anchor.inferredRoughWindow != nil ? BotanicalTheme.warmBg : BotanicalTheme.primarySoft
    }

    private var hasTimedSchedule: Bool {
        anchor.effectiveTriggerTrack != .lifeCue && anchor.hourAndMinute != nil
    }

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            // 左侧：轻巧时段/情景图标徽章（晨/午/暮/夜/情绪/随时）
            VStack(spacing: 3) {
                Image(systemName: sceneIconName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(isNext ? BotanicalTheme.onPrimary : sceneTintColor)
                    .frame(width: 34, height: 34)
                    .background(isNext ? BotanicalTheme.signal : sceneBadgeBg)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(isNext ? Color.clear : BotanicalTheme.warmBorder.opacity(0.75), lineWidth: 0.8)
                    )

                if let winLabel = anchor.inferredRoughWindow?.shortLabel {
                    Text(winLabel)
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(isNext ? BotanicalTheme.signal : BotanicalTheme.textSecondary)
                }
            }
            .padding(.top, 1)

            // 主信息区：标题 + 特定动作 / 关键物景双标签（未填柔和提示，绝不拿标题顶替）+ 次级尾标
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .center, spacing: 6) {
                    Text(anchor.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(2)

                    if isNext {
                        Text("即将到来")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.signal)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.signalSoft)
                            .clipShape(Capsule())
                    }

                    if anchor.effectiveIsPearlAnchor {
                        Text(anchor.trimmedPearlEmotionTag ?? "情绪急救")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.info)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.info.opacity(0.12))
                            .clipShape(Capsule())
                    }

                    if anchor.canGraduateFromAlarm {
                        Text("可关闹钟")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }

                    Spacer(minLength: 4)

                    // 决策 1：仅当设了固定时间时出现小号时间角标（🔔 HH:mm / 🔕 HH:mm），点击可快速切静音/开启
                    if hasTimedSchedule {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                onToggleReminder()
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: anchor.reminderEnabled ? "bell.fill" : "bell.slash")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text(anchor.triggerTime)
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                if anchor.alarmEnabled && anchor.reminderEnabled {
                                    Image(systemName: "alarm.fill")
                                        .font(.system(size: 8.5, weight: .bold))
                                }
                            }
                            .foregroundColor(anchor.reminderEnabled ? BotanicalTheme.signal : BotanicalTheme.textSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(anchor.reminderEnabled ? BotanicalTheme.signalSoft.opacity(0.85) : BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(anchor.reminderEnabled ? BotanicalTheme.warmBorder : BotanicalTheme.border, lineWidth: 0.7)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(anchor.reminderEnabled ? "定时提醒 \(anchor.triggerTime)，轻点静音" : "已静音 \(anchor.triggerTime)，轻点开启提醒")
                    }
                }

                // 主角区：特定动作 & 关键物景双标签/双行展示
                cueAndPhysicalBlock

                // 次级尾标：关联项数 + 自然想起次数 + 非今日周期标注
                HStack(spacing: 6) {
                    Text(activeItemCount > 0 ? "关联 \(activeItemCount) 项" : "暂无关联")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(activeItemCount > 0 ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)

                    if let naturalCount = anchor.naturalRecallCount, naturalCount > 0 {
                        Text("·")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.textHint)
                        Text("自然想起 \(naturalCount) 次")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.warmInk)
                    }

                    if isOffCycleToday {
                        Text("·")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.textHint)
                        Text("非今日（\(anchor.scheduleLabel)）")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textHint)
                    } else if hasTimedSchedule && anchor.repeatCycle != .daily {
                        Text("·")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.textHint)
                        Text(anchor.scheduleLabel)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }
                .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .opacity(isOffCycleToday ? 0.72 : 1.0)
        .focusIslandCard(
            isNext,
            cornerRadius: 19,
            tint: BotanicalTheme.anchorAccent
        )
        .contentShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
        .onTapGesture(perform: onTap)
        .contextMenu {
            Button {
                SensoryFeedbackService.shared.selection()
                onEdit()
            } label: {
                Label("编辑配方", systemImage: "pencil")
            }

            if hasTimedSchedule {
                Button {
                    SensoryFeedbackService.shared.selection()
                    onToggleReminder()
                } label: {
                    Label(
                        anchor.reminderEnabled ? "静音辅助提醒" : "开启辅助提醒",
                        systemImage: anchor.reminderEnabled ? "bell.slash" : "bell.fill"
                    )
                }
            }

            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("删除锚点", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private var cueAndPhysicalBlock: some View {
        let cue = anchor.trimmedLifeCueAction
        let physical = anchor.trimmedPhysicalCue

        if cue == nil && physical == nil {
            HStack(spacing: 5) {
                Image(systemName: "plus.circle.dashed")
                    .font(.system(size: 11, weight: .semibold))
                Text("待补动作 / 物景 · 点进补全更容易自然想起")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundColor(BotanicalTheme.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4.5)
            .background(BotanicalTheme.surfaceMuted.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        } else {
            VStack(alignment: .leading, spacing: 4) {
                if let cue {
                    HStack(spacing: 5) {
                        Image(systemName: "figure.walk")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                        Text("做完「\(cue)」后")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.primarySoft.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "figure.walk")
                            .font(.system(size: 10, weight: .semibold))
                        Text("待补特定动作")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                }

                if let physical {
                    HStack(spacing: 5) {
                        Image(systemName: "eye.fill")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.warmInk)
                        Text("看见「\(physical)」")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.warmInk)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.warmBg.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "eye")
                            .font(.system(size: 10, weight: .semibold))
                        Text("待补关键物景")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundColor(BotanicalTheme.textHint)
                }
            }
        }
    }
}
