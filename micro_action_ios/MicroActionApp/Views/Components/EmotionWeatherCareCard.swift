import SwiftUI

/// 情绪天气柔光承接卡（零白屏 0ms 本地两段共情 + 独立零兜底 AI 同伴轻语 + 唯一柔光庆祝入口 + 至多 2 轻出口 + 真实珍珠锚点）
struct EmotionWeatherCareCard: View {
    let emotion: SmartEmotionCheckIn

    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    private var birdPerformance: CanopyBirdPerformance {
        switch emotion {
        case .tired:
            return .leafNap
        case .sad, .tense, .anxious, .calm:
            return .teaSip
        }
    }

    private var palette: EmotionWeatherPalette {
        EmotionWeatherPalette.forEmotion(emotion, isDark: isDark)
    }

    private var matchingPearlAnchor: AnchorItem? {
        let pearls = appState.anchors.filter { $0.effectiveIsPearlAnchor }
        guard !pearls.isEmpty else { return nil }
        return pearls.first(where: { anchor in
            if let tag = anchor.trimmedPearlEmotionTag {
                return tag.contains(emotion.shortTitle) || emotion.title.contains(tag)
            }
            return false
        }) ?? pearls.first
    }

    var body: some View {
        ZStack {
            ambientWeatherCanvas
                .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 12) {
                headerRow

                weatherQuickSwitcherRow

                twoStageValidationBlock

                if appState.isAiSmartEnhancementActive {
                    aiWhisperIndependentSlot
                }

                primaryCelebrationButton

                gentleExitRow

                if let pearlAnchor = matchingPearlAnchor {
                    realPearlAnchorStrip(pearlAnchor)
                }
            }
            .padding(15)
        }
        .background(palette.cardGradient)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(palette.border, lineWidth: 1.0)
        )
        .shadow(color: BotanicalTheme.shadowLight, radius: 10, y: 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("emotion_weather_care_card")
        .onAppear {
            SensoryFeedbackService.shared.playGentleHeartbeatPulse()
            if appState.isAiSmartEnhancementActive {
                appState.requestAiEmotionWeatherWhisper(for: emotion)
            }
        }
        .onChange(of: emotion) { newEmotion in
            if appState.isAiSmartEnhancementActive {
                appState.requestAiEmotionWeatherWhisper(for: newEmotion)
            }
        }
    }

    // MARK: - 极轻缓微雨 / 薄雾 Canvas（严格尊重 reduceMotion）

    @ViewBuilder
    private var ambientWeatherCanvas: some View {
        let staticOnly = reduceMotion || UISnapshotLaunchConfig.isEnabled
        if staticOnly {
            weatherMistCanvas(phaseTime: 0)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                weatherMistCanvas(phaseTime: context.date.timeIntervalSinceReferenceDate)
            }
        }
    }

    private func weatherMistCanvas(phaseTime: TimeInterval) -> some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }

            // 1. 柔和薄雾带（径向羽化光晕，零硬边）
            let driftA = sin(phaseTime * 0.35) * 14.0
            let driftB = cos(phaseTime * 0.28) * 12.0
            let centerA = CGPoint(x: size.width * 0.40 + driftA, y: size.height * 0.24)
            let radiusA = max(size.width * 0.46, 120)
            let centerB = CGPoint(x: size.width * 0.64 - driftB, y: size.height * 0.72)
            let radiusB = max(size.width * 0.48, 130)
            let peakA = isDark ? 0.12 : 0.30
            let peakB = isDark ? 0.08 : 0.22
            let mistGradA = Gradient(stops: [
                .init(color: palette.mistTint.opacity(peakA), location: 0.0),
                .init(color: palette.mistTint.opacity(peakA * 0.4), location: 0.48),
                .init(color: palette.mistTint.opacity(0.0), location: 1.0)
            ])
            let mistGradB = Gradient(stops: [
                .init(color: palette.mistTint.opacity(peakB), location: 0.0),
                .init(color: palette.mistTint.opacity(peakB * 0.4), location: 0.48),
                .init(color: palette.mistTint.opacity(0.0), location: 1.0)
            ])
            ctx.fill(
                Path(ellipseIn: CGRect(x: centerA.x - radiusA, y: centerA.y - radiusA, width: radiusA * 2, height: radiusA * 2)),
                with: .radialGradient(mistGradA, center: centerA, startRadius: 0, endRadius: radiusA)
            )
            ctx.fill(
                Path(ellipseIn: CGRect(x: centerB.x - radiusB, y: centerB.y - radiusB, width: radiusB * 2, height: radiusB * 2)),
                with: .radialGradient(mistGradB, center: centerB, startRadius: 0, endRadius: radiusB)
            )

            // 2. 阵雨天叠加极轻缓微雨丝
            if emotion == .sad || emotion == .anxious {
                let dropCount = emotion == .sad ? 12 : 7
                let speed = emotion == .sad ? 22.0 : 14.0
                for idx in 0..<dropCount {
                    let seed = Double(idx)
                    let xFrac = ((seed * 0.37).truncatingRemainder(dividingBy: 1.0))
                    let baseX = CGFloat(xFrac) * size.width
                    let rawY = (phaseTime * speed + seed * 31.0).truncatingRemainder(dividingBy: Double(size.height + 24.0))
                    let y = CGFloat(rawY) - 12.0
                    var dropPath = Path()
                    dropPath.move(to: CGPoint(x: baseX, y: y))
                    dropPath.addLine(to: CGPoint(x: baseX - 3.0, y: y + 9.0))
                    ctx.stroke(
                        dropPath,
                        with: .color(palette.accent.opacity(isDark ? 0.22 : 0.18)),
                        style: StrokeStyle(lineWidth: 1.0, lineCap: .round)
                    )
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    // MARK: - 头部（天气图标 + 小圆雀 + 天气名 + 轻关按钮）

    private var headerRow: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(palette.badgeBg)
                    .frame(width: 38, height: 38)
                LivingCanopyBirdView(
                    performance: birdPerformance,
                    size: 32,
                    isStaticExport: false,
                    enableTickleEgg: false,
                    showGroundShadow: false
                )
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Image(systemName: emotion.weatherSymbol)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(palette.accent)
                    Text(emotion.weatherLabel)
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                }
                Text("情绪天气 · 慢慢来没关系")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            Spacer(minLength: 4)

            Button {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.easeOut(duration: 0.2)) {
                    appState.dismissEmotionWeatherCare()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .frame(width: 28, height: 28)
                    .background(BotanicalTheme.surface.opacity(isDark ? 0.35 : 0.72))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭情绪天气承接卡")
        }
    }

    // MARK: - 单行快速切换 5 态天气胶囊

    private var weatherQuickSwitcherRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(SmartEmotionCheckIn.allCases) { item in
                    let isSelected = (item == emotion)
                    Button {
                        switchEmotionWeather(to: item)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: item.weatherSymbol)
                                .font(.system(size: 10, weight: .semibold))
                            Text(item.shortTitle)
                                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                        }
                        .foregroundColor(isSelected ? BotanicalTheme.onPrimary : palette.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(isSelected ? palette.accent : BotanicalTheme.surface.opacity(isDark ? 0.32 : 0.68))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(isSelected ? Color.clear : palette.border, lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                }
            }
        }
    }

    private func switchEmotionWeather(to item: SmartEmotionCheckIn) {
        guard item != emotion else { return }
        SensoryFeedbackService.shared.selection()
        appState.smartCheckIn(item)
        if item == .calm {
            appState.presentEmotionWeatherCare(for: item)
        }
    }

    // MARK: - 两段式本地精调承接语（0ms 立即展示，绝不白屏）

    private var twoStageValidationBlock: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(emotion.validationWeightLine)
                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)

            Text(emotion.weatherFlowLine)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(isDark ? 0.28 : 0.66))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 独立零兜底「AI 同伴轻语」槽位

    private var aiWhisperIndependentSlot: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "bubble.left.fill")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(palette.accent)
                Text("AI 同伴轻语")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(palette.accent)
                Spacer()
            }

            if appState.isLoadingAiEmotionWhisper {
                HStack(spacing: 7) {
                    ProgressView()
                        .tint(palette.accent)
                        .scaleEffect(0.7)
                    Text("正在为你组织一句温柔回应…")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            } else if let whisper = appState.aiEmotionWhisper?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !whisper.isEmpty {
                Text(whisper)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let err = appState.aiEmotionWhisperError, !err.isEmpty {
                HStack(spacing: 8) {
                    Text(err)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button("重试") {
                        SensoryFeedbackService.shared.lightTap()
                        appState.requestAiEmotionWeatherWhisper(for: emotion)
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(palette.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(palette.badgeBg)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }
            } else {
                HStack(spacing: 8) {
                    Text("点一下请同伴轻声回应现在的你")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                    Spacer(minLength: 4)
                    Button("获取") {
                        SensoryFeedbackService.shared.lightTap()
                        appState.requestAiEmotionWeatherWhisper(for: emotion)
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(palette.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(palette.badgeBg)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.aiSlotBg)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(palette.border, lineWidth: 0.75)
        )
    }

    // MARK: - 唯一主按钮

    private var primaryCelebrationButton: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.presentEmotionWeatherCelebration(for: emotion)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "seal.fill")
                    .font(.system(size: 13, weight: .bold))
                Text(emotion.celebrationActionTitle)
                    .font(.system(size: 13.5, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundColor(palette.primaryButtonForeground)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(palette.primaryButtonColor)
            .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
    }

    // MARK: - 最多 2 项可选轻出口

    private var gentleExitRow: some View {
        HStack(spacing: 8) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                let targetEmotion = emotion
                appState.dismissEmotionWeatherCare()
                appState.openMoodReliefSheet(for: targetEmotion)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 11, weight: .semibold))
                    Text("记原因 · 福格解")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .foregroundColor(palette.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(BotanicalTheme.surface.opacity(isDark ? 0.34 : 0.74))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(palette.border, lineWidth: 0.8))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.dismissEmotionWeatherCare()
                appState.presentSelfCompassionBreak(step: 1)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "wind")
                        .font(.system(size: 11, weight: .semibold))
                    Text("先喘口气（60秒）")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .foregroundColor(palette.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(BotanicalTheme.surface.opacity(isDark ? 0.34 : 0.74))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(palette.border, lineWidth: 0.8))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
        }
    }

    // MARK: - 真实自建珍珠急救锚点条（仅真实存在时显示，无则绝不造假）

    private func realPearlAnchorStrip(_ anchor: AnchorItem) -> some View {
        let cueText = anchor.trimmedLifeCueAction ?? anchor.name
        let tagText = anchor.trimmedPearlEmotionTag ?? "急救锚点"
        return Button {
            SensoryFeedbackService.shared.lightTap()
            appState.dismissEmotionWeatherCare()
            appState.triggerPearlAnchorToBirdVenting(anchorId: anchor.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(palette.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text("你的情绪急救锚点 · \(tagText)")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(palette.accent)
                    Text(cueText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text("用这一步")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(palette.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.badgeBg)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(BotanicalTheme.surface.opacity(isDark ? 0.28 : 0.62))
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(palette.border, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct EmotionWeatherPalette {
    let topColor: Color
    let bottomColor: Color
    let accent: Color
    let badgeBg: Color
    let aiSlotBg: Color
    let mistTint: Color
    let border: Color
    let primaryButtonColor: Color
    var primaryButtonForeground: Color = BotanicalTheme.onPrimary

    var cardGradient: LinearGradient {
        LinearGradient(
            colors: [topColor, bottomColor],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func forEmotion(_ emotion: SmartEmotionCheckIn, isDark: Bool) -> EmotionWeatherPalette {
        switch emotion {
        case .sad:
            // 莫兰迪雾雨蓝
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x16222C : 0xECF2F7),
                bottomColor: Color(hex: isDark ? 0x1D2C38 : 0xE0E9F1),
                accent: Color(hex: isDark ? 0x99C0E0 : 0x2F5270),
                badgeBg: Color(hex: isDark ? 0x26394A : 0xD3E1ED),
                aiSlotBg: Color(hex: isDark ? 0x1A2834 : 0xF5F9FC).opacity(0.92),
                mistTint: Color(hex: isDark ? 0x7BA4C7 : 0xFFFFFF),
                border: Color(hex: isDark ? 0x6F99BC : 0x3D6282).opacity(isDark ? 0.30 : 0.20),
                primaryButtonColor: Color(hex: isDark ? 0x4E7EA6 : 0x3B6385)
            )
        case .tired:
            // 同源森雾鼠尾草（与低电量庇护所统一）
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x0D1411 : 0xECF1EE),
                bottomColor: Color(hex: isDark ? 0x111B16 : 0xE4ECE7),
                accent: Color(hex: isDark ? 0x9AC4B0 : 0x3F5E50),
                badgeBg: Color(hex: isDark ? 0x1F3027 : 0xE0EBE4),
                aiSlotBg: Color(hex: isDark ? 0x15211B : 0xF8FBF9).opacity(isDark ? 0.94 : 0.92),
                mistTint: Color(hex: isDark ? 0x6E9E87 : 0xFFFFFF),
                border: Color(hex: isDark ? 0x7DB89B : 0x27503E).opacity(isDark ? 0.16 : 0.12),
                primaryButtonColor: Color(hex: isDark ? 0x2E5746 : 0x466658),
                primaryButtonForeground: Color(hex: isDark ? 0xEEF5F1 : 0xFFFFFF)
            )
        case .tense, .anxious:
            // 柔雾鼠尾草灰蓝
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x192320 : 0xEDF3EF),
                bottomColor: Color(hex: isDark ? 0x202D29 : 0xE2EBE6),
                accent: Color(hex: isDark ? 0x9BC7B3 : 0x345E4C),
                badgeBg: Color(hex: isDark ? 0x273832 : 0xD5E4DC),
                aiSlotBg: Color(hex: isDark ? 0x1C2824 : 0xF6FAF8).opacity(0.92),
                mistTint: Color(hex: isDark ? 0x7EA896 : 0xFFFFFF),
                border: Color(hex: isDark ? 0x76A690 : 0x345E4C).opacity(isDark ? 0.28 : 0.18),
                primaryButtonColor: BotanicalTheme.primary
            )
        case .calm:
            // 清晨微风绿雾
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x15221B : 0xEEF5EF),
                bottomColor: Color(hex: isDark ? 0x1B2B22 : 0xE4EFE6),
                accent: BotanicalTheme.primaryDark,
                badgeBg: BotanicalTheme.primarySoft,
                aiSlotBg: BotanicalTheme.surface.opacity(0.88),
                mistTint: Color(hex: isDark ? 0x6ECC9E : 0xFFFFFF),
                border: BotanicalTheme.borderStrong,
                primaryButtonColor: BotanicalTheme.primary
            )
        }
    }
}
