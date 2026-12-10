import SwiftUI

/// 兼容入口：所有庆祝仪式、感官与同步设置已统一收拢至 `SettingsSheet`
struct ShineJarSheet: View {
    var body: some View {
        SettingsSheet()
    }
}

/// 可复用的「庆祝内容出现概率」调节卡（温柔夸夸 / 今日松弛签 / 轻松一笑，合计 100%，推荐 65/25/10）
struct CelebrationRatioControlCard: View {
    @EnvironmentObject private var appState: AppState
    var useLiquidGlass: Bool = false

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                if useLiquidGlass {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)
                }
                Text("庆祝内容出现概率")
                    .font(.system(size: useLiquidGlass ? 15.5 : 14.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("合计 100%")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            GeometryReader { geo in
                HStack(spacing: 2) {
                    if appState.rainbowRatio > 0 {
                        Capsule()
                            .fill(BotanicalTheme.primary)
                            .frame(width: max(8, geo.size.width * CGFloat(appState.rainbowRatio) / 100.0))
                    }
                    if appState.fortuneRatio > 0 {
                        Capsule()
                            .fill(BotanicalTheme.gold)
                            .frame(width: max(8, geo.size.width * CGFloat(appState.fortuneRatio) / 100.0))
                    }
                    if appState.coldJokeRatio > 0 {
                        Capsule()
                            .fill(BotanicalTheme.signal)
                            .frame(width: max(8, geo.size.width * CGFloat(appState.coldJokeRatio) / 100.0))
                    }
                }
            }
            .frame(height: 8)

            HStack(spacing: 8) {
                quickChip(title: "推荐 65/25/10", selected: appState.rainbowRatio == 65 && appState.fortuneRatio == 25) {
                    SensoryFeedbackService.shared.selection()
                    appState.setSpotlightRatios(rainbow: 65, fortune: 25)
                }
                quickChip(title: "纯温柔夸夸", selected: appState.rainbowRatio == 100 && appState.fortuneRatio == 0) {
                    SensoryFeedbackService.shared.selection()
                    appState.setSpotlightRatios(rainbow: 100, fortune: 0)
                }
                quickChip(title: "轻松均分", selected: appState.rainbowRatio == 40 && appState.fortuneRatio == 30) {
                    SensoryFeedbackService.shared.selection()
                    appState.setSpotlightRatios(rainbow: 40, fortune: 30)
                }
            }

            VStack(spacing: 8) {
                VStack(spacing: 4) {
                    HStack {
                        Text("温柔夸夸")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        Text("\(appState.rainbowRatio)%")
                            .font(.system(size: 12, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.primary)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(appState.rainbowRatio) },
                            set: { val in
                                let r = Int(val.rounded())
                                let f = min(appState.fortuneRatio, 100 - r)
                                appState.setSpotlightRatios(rainbow: r, fortune: f)
                            }
                        ),
                        in: 0...100,
                        step: 5
                    )
                    .tint(BotanicalTheme.primary)
                }

                VStack(spacing: 4) {
                    HStack {
                        Text("今日松弛签")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        Text("\(appState.fortuneRatio)%")
                            .font(.system(size: 12, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.gold)
                    }
                    Slider(
                        value: Binding(
                            get: { Double(appState.fortuneRatio) },
                            set: { val in
                                let maxF = max(0, 100 - appState.rainbowRatio)
                                let f = min(maxF, Int(val.rounded()))
                                appState.setSpotlightRatios(rainbow: appState.rainbowRatio, fortune: f)
                            }
                        ),
                        in: 0...Double(max(1, 100 - appState.rainbowRatio)),
                        step: 5
                    )
                    .tint(BotanicalTheme.gold)
                    .disabled(appState.rainbowRatio >= 100)
                }

                HStack {
                    Text("轻松一笑（自动补足剩余比例）")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                    Spacer()
                    Text("\(appState.coldJokeRatio)%")
                        .font(.system(size: 12, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.signal)
                }
            }
        }
        .padding(18)

        if useLiquidGlass {
            content
                .liquidGlassCard(cornerRadius: 24, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 12)
        } else {
            content
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    private func quickChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(selected ? BotanicalTheme.onPrimary : BotanicalTheme.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7.5)
                .background(selected ? BotanicalTheme.primary : BotanicalTheme.primarySoft)
                .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
    }
}
