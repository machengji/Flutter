import SwiftUI

/// 1B+ 莫兰迪干笔水粉静物空态明信片（彻底脱离旧豆眼组件，支持 4 张透明静物图 + 快捷灵感胶囊）
struct BotanicalEmptyPostcardView: View {
    let badgeIcon: String
    let badgeText: String
    let accentColor: Color
    let title: String
    let subtitle: String
    let primaryButtonIcon: String
    let primaryButtonTitle: String
    let onPrimaryTap: () -> Void
    var inspirationHeader: String = ""
    var inspirationChips: [String] = []
    var compact: Bool = false
    var illustrationAsset: String? = nil
    var onTapInspiration: ((String) -> Void)? = nil

    @State private var appeared: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: compact ? 12 : 16) {
            if let assetName = illustrationAsset {
                Image(assetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: compact ? 88 : 112, height: compact ? 88 : 112)
                    .shadow(color: BotanicalTheme.shadowLight, radius: 10, y: 4)
                    .offset(y: appeared && !reduceMotion ? -3 : 0)
                    .onAppear {
                        if !reduceMotion && !UISnapshotLaunchConfig.isEnabled {
                            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                                appeared = true
                            }
                        }
                    }
            } else {
                ZStack {
                    Circle()
                        .fill(BotanicalTheme.surface.opacity(0.90))
                        .frame(width: compact ? 44 : 50, height: compact ? 44 : 50)
                        .overlay(Circle().stroke(BotanicalTheme.border, lineWidth: 1.0))
                        .shadow(color: accentColor.opacity(0.10), radius: 10, y: 4)

                    Image(systemName: badgeIcon)
                        .font(.system(size: compact ? 18 : 20, weight: .semibold))
                        .foregroundColor(accentColor)
                }
            }

            VStack(spacing: 5) {
                Text(title)
                    .font(.system(size: compact ? 16 : 18, weight: .bold, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .multilineTextAlignment(.center)

                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                onPrimaryTap()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: primaryButtonIcon)
                        .font(.system(size: 13, weight: .bold))
                    Text(primaryButtonTitle)
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.onPrimary)
                .padding(.horizontal, 22)
                .padding(.vertical, 11)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
                .shadow(color: BotanicalTheme.primaryGlow, radius: 10, y: 4)
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))

            if !inspirationChips.isEmpty, let onTap = onTapInspiration {
                VStack(spacing: 8) {
                    if !inspirationHeader.isEmpty {
                        Text(inspirationHeader)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textHint)
                    }

                    HStack(spacing: 8) {
                        ForEach(inspirationChips, id: \.self) { chip in
                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                onTap(chip)
                            } label: {
                                Text("+ \(chip)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6.5)
                                    .background(BotanicalTheme.primarySoft)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .stroke(BotanicalTheme.border, lineWidth: 0.8)
                                    )
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, compact ? 14 : 20)
        .frame(maxWidth: .infinity)
        .opacity(appeared ? 1 : 0)
        .offset(y: (appeared || reduceMotion) ? 0 : 8)
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(BotanicalMotion.cardSettle) {
                    appeared = true
                }
            }
        }
    }
}
