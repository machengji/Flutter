import SwiftUI

/// 主页常驻「小圆雀在路上轻语条」
/// - 紧致单行卡片（约 46pt 高，绝不挤占愿望清单主视野）
/// - 左侧使用去白边高清小圆雀、中间实时呈现在路上/反自我否定轻语、右侧一键唤起倾诉与拆小浮层
struct BirdCompanionWhisperBar: View {
    @EnvironmentObject private var appState: AppState
    var onOpenVenting: () -> Void

    private var activeRadar: BirdMoodRadarSnapshot {
        appState.birdMoodRadar ?? appState.buildLocalBirdRadarSnapshot()
    }

    private var birdPerf: CanopyBirdPerformance {
        CanopyBirdPerformance.fromIllustrationAsset(activeRadar.pose.assetName) ?? .idleCompanion
    }

    var body: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            onOpenVenting()
        } label: {
            HStack(spacing: 9) {
                LivingCanopyBirdView(
                    performance: birdPerf,
                    size: 32,
                    isStaticExport: true,
                    enableTickleEgg: false,
                    showGroundShadow: false
                )
                .frame(width: 32, height: 32)
                .background(
                    Circle()
                        .fill(BotanicalTheme.primarySoft.opacity(0.9))
                )

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(activeRadar.statusLabel)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                        if activeRadar.source == .aiPerception {
                            Text("AI 陪伴")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(BotanicalTheme.warmInk)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(BotanicalTheme.signalSoft)
                                .clipShape(Capsule())
                        }
                    }

                    Text(activeRadar.whisper)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                Spacer(minLength: 4)

                HStack(spacing: 3) {
                    Text("倾诉")
                        .font(.system(size: 11, weight: .bold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6.5)
            .background(BotanicalTheme.surface.opacity(0.88))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(BotanicalTheme.border, lineWidth: 0.9)
            )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.985))
    }
}
