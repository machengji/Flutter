import SwiftUI

/// 方案 B 唯一精致呼吸条「此刻 · 轻装」：
/// - 左侧主区展示当前最轻的一件并点击直达融合舞台「此刻」频道
/// - 右侧轻胶囊「轻装」直接进入融合舞台「轻装」频道（愿望页默认进愿望，习惯页默认进习惯）
struct NowDeclutterBreathBar: View {
    let declutterScope: DeclutterScope

    @EnvironmentObject private var appState: AppState

    private var accentColor: Color {
        switch appState.smartNowAssessment.mood {
        case .calm: return BotanicalTheme.primary
        case .tense, .overloaded: return BotanicalTheme.warmInk
        case .tired: return BotanicalTheme.info
        }
    }

    private var previewTitle: String {
        let next = appState.smartNextAction()
        if next.kind == .breathe {
            return next.title
        }
        if let step = next.tinyStep, !step.isEmpty {
            return step
        }
        return next.title
    }

    var body: some View {
        HStack(spacing: 10) {
            leftNowTrigger
            rightDeclutterCapsule
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .lightweightListCard(cornerRadius: 17, tint: accentColor)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("now_declutter_breath_bar")
    }

    private var leftNowTrigger: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.presentFusedNow(channel: .now, declutterScope: declutterScope)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: appState.smartNowAssessment.mood.symbolName)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(accentColor)
                    .frame(width: 28, height: 28)
                    .background(accentColor.opacity(0.12))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 1.5) {
                    Text("此刻")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(accentColor)
                    Text(previewTitle)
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
        .accessibilityLabel("打开此刻，专注做这一件")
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
