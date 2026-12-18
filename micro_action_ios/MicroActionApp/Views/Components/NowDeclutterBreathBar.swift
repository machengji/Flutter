import SwiftUI

/// 方案 B 唯一精致呼吸条「现在做 · 整理」：
/// - 分钟级自动感知时段与当前页上下文（习惯页优先推对时习惯、愿望页优先推对时愿望；极紧急/正到点可跨页提醒）
/// - 完整展示「主体 · 动作」并透明呈现真实推荐理由（无信号只写「现在做」，零兜底）
/// - 保持清爽两段式（不增加多余按钮），点左侧直达 3 层叠卡且首张精准承接
struct NowDeclutterBreathBar: View {
    let declutterScope: DeclutterScope

    @EnvironmentObject private var appState: AppState

    private var accentColor: Color {
        switch appState.smartNowAssessment.mood {
        case .calm: return BotanicalTheme.primary
        case .tense, .overloaded: return BotanicalTheme.warmInk
        case .sad: return Color(hex: 0x5C849B)
        case .tired: return BotanicalTheme.info
        }
    }

    private func headerCaption(for action: SmartNextAction) -> String {
        if let badge = action.reasonBadge?.trimmingCharacters(in: .whitespacesAndNewlines), !badge.isEmpty {
            return "现在做 · \(badge)"
        }
        return "现在做"
    }

    private func previewTitle(for action: SmartNextAction) -> String {
        if action.kind == .breathe {
            return action.title
        }
        if let step = action.tinyStep?.trimmingCharacters(in: .whitespacesAndNewlines),
           !step.isEmpty,
           step != action.title {
            return "\(action.title) · \(step)"
        }
        let cleanContext = action.contextLine.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanContext.isEmpty {
            return "\(action.title) · \(cleanContext)"
        }
        return action.title
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let action = appState.smartBreathBarAction(for: declutterScope, now: context.date)
            HStack(spacing: 10) {
                leftNowTrigger(for: action)
                rightDeclutterCapsule
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .lightweightListCard(cornerRadius: 17, tint: accentColor)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("now_declutter_breath_bar")
        }
    }

    private func leftNowTrigger(for action: SmartNextAction) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.presentFusedNow(
                channel: .now,
                declutterScope: declutterScope,
                initialPinnedActionId: action.kind == .breathe ? nil : action.id
            )
        } label: {
            HStack(spacing: 9) {
                Image(systemName: appState.smartNowAssessment.mood.symbolName)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(accentColor)
                    .frame(width: 28, height: 28)
                    .background(accentColor.opacity(0.12))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(headerCaption(for: action))
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(accentColor)
                        .lineLimit(1)
                    Text(previewTitle(for: action))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
        .accessibilityLabel("打开行动，专注做这一件")
        .accessibilityIdentifier("smart_now_open_button")
    }

    private var rightDeclutterCapsule: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.presentFusedNow(channel: .declutter, declutterScope: declutterScope)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 10.5, weight: .bold))
                Text("整理")
                    .font(.system(size: 11.5, weight: .bold))
            }
            .foregroundColor(BotanicalTheme.primaryDark)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(BotanicalTheme.primarySoft)
            .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityLabel("打开整理")
    }
}
