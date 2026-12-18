import SwiftUI

/// 福格行为三要素（动机 · 门槛 · 提示）状态灯胶囊
/// 彻底取代后台 0~100 评分展示，直观呈现「想做 ● · 够小 ● · 有锚 ○」
struct FoggTriadStatusPill: View, Equatable {
    let hasMotivation: Bool
    let isTiny: Bool
    let hasAnchor: Bool
    var compact: Bool = false
    var showWhenAllOff: Bool = true
    var onDarkSurface: Bool = false

    init(
        hasMotivation: Bool,
        isTiny: Bool,
        hasAnchor: Bool,
        compact: Bool = false,
        showWhenAllOff: Bool = true,
        onDarkSurface: Bool = false
    ) {
        self.hasMotivation = hasMotivation
        self.isTiny = isTiny
        self.hasAnchor = hasAnchor
        self.compact = compact
        self.showWhenAllOff = showWhenAllOff
        self.onDarkSurface = onDarkSurface
    }

    init(
        breakdown: PlanFoggScoreBreakdown,
        compact: Bool = false,
        showWhenAllOff: Bool = true,
        onDarkSurface: Bool = false
    ) {
        self.hasMotivation = breakdown.motivationScore >= PlanMotivationLevel.medium.scorePoints
        self.isTiny = breakdown.abilityScore > 0
        self.hasAnchor = breakdown.promptScore > 0
        self.compact = compact
        self.showWhenAllOff = showWhenAllOff
        self.onDarkSurface = onDarkSurface
    }

    init(
        habitBreakdown: HabitFoggScoreBreakdown,
        compact: Bool = false,
        showWhenAllOff: Bool = true,
        onDarkSurface: Bool = false
    ) {
        self.hasMotivation = habitBreakdown.motivationScore >= PlanMotivationLevel.medium.scorePoints
        self.isTiny = habitBreakdown.abilityScore > 0
        self.hasAnchor = habitBreakdown.promptScore > 0
        self.compact = compact
        self.showWhenAllOff = showWhenAllOff
        self.onDarkSurface = onDarkSurface
    }

    var body: some View {
        if hasMotivation || isTiny || hasAnchor || showWhenAllOff {
            HStack(spacing: compact ? 3.5 : 5) {
                triadChip(label: "想做", active: hasMotivation, activeTint: BotanicalTheme.goldInk)
                separatorDot
                triadChip(label: "够小", active: isTiny, activeTint: BotanicalTheme.primary)
                separatorDot
                triadChip(label: "有锚", active: hasAnchor, activeTint: BotanicalTheme.signal)
            }
            .padding(.horizontal, compact ? 6 : 8.5)
            .padding(.vertical, compact ? 2.5 : 4)
            .background(
                onDarkSurface
                    ? Color.white.opacity(0.18)
                    : BotanicalTheme.surfaceMuted
            )
            .overlay(
                Capsule()
                    .stroke(
                        onDarkSurface
                            ? Color.white.opacity(0.28)
                            : BotanicalTheme.border,
                        lineWidth: 0.7
                    )
            )
            .clipShape(Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "福格状态：想做\(hasMotivation ? "已满足" : "待补充")、够小\(isTiny ? "已满足" : "待补充")、有锚\(hasAnchor ? "已满足" : "待补充")"
            )
        }
    }

    private var separatorDot: some View {
        Text("·")
            .font(.system(size: compact ? 11 : 11.5, weight: .bold))
            .foregroundColor(onDarkSurface ? Color.white.opacity(0.6) : BotanicalTheme.textHint)
    }

    private func triadChip(label: String, active: Bool, activeTint: Color) -> some View {
        HStack(spacing: compact ? 2.5 : 3) {
            Text(label)
                .font(.system(size: 11, weight: active ? .bold : .medium))
                .foregroundColor(
                    onDarkSurface
                        ? (active ? Color.white : Color.white.opacity(0.75))
                        : (active ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                )
            Image(systemName: active ? "circle.fill" : "circle")
                .font(.system(size: compact ? 7.5 : 8.5, weight: .bold))
                .foregroundColor(
                    onDarkSurface
                        ? (active ? Color.white : Color.white.opacity(0.65))
                        : (active ? activeTint : BotanicalTheme.textHint)
                )
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }
}
