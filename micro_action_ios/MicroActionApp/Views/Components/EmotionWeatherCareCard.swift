import SwiftUI

/// 情绪天气柔光承接卡（无硬贴图森系无缝柔光头 + 6 态独立氛围动效 + 50pt 小圆雀 + 统一 BotanicalMoodIconView + 紧凑零黑洞 AI 轻语 + 唯一主钮 + 三联轻出口）
struct EmotionWeatherCareCard: View {
    let emotion: SmartEmotionCheckIn
    var isBottomFloating: Bool = true
    var onOpenMoodAnalytics: (() -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }
    private var cardCornerRadius: CGFloat { isBottomFloating ? 28 : 22 }

    private var birdPerformance: CanopyBirdPerformance {
        switch emotion {
        case .joyful:
            return .cheerClap
        case .calm:
            return .welcomeWave
        case .tired:
            return .leafNap
        case .sad, .tense, .anxious:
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
        VStack(alignment: .leading, spacing: 0) {
            blendedAtmosphereHeader

            VStack(alignment: .leading, spacing: 11) {
                weatherQuickSwitcherRow

                validationCopyBlock

                if appState.isAiSmartEnhancementActive {
                    aiWhisperIndependentSlot
                }

                primaryCelebrationButton

                compactTripleExitRow

                if let pearlAnchor = matchingPearlAnchor {
                    realPearlAnchorStrip(pearlAnchor)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .background(palette.cardGradient)
        .clipShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [palette.highlightRim, palette.border],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
        .shadow(color: BotanicalTheme.shadowMedium.opacity(isDark ? 0.62 : 0.30), radius: 18, y: 8)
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

    // MARK: - 层 1：森系无缝径向柔光融合氛围头（无生硬方形贴图 + 6 态细腻动效 + 50pt 小圆雀）

    private var blendedAtmosphereHeader: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isBottomFloating {
                HStack {
                    Spacer()
                    Capsule()
                        .fill(BotanicalTheme.textSecondary.opacity(isDark ? 0.38 : 0.28))
                        .frame(width: 36, height: 4)
                    Spacer()
                }
                .padding(.top, 9)
                .padding(.bottom, 4)
            }

            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(palette.mistTint.opacity(isDark ? 0.16 : 0.42))
                        .frame(width: 60, height: 60)

                    Circle()
                        .fill(palette.badgeBg.opacity(0.92))
                        .frame(width: 54, height: 54)
                        .overlay(
                            Circle()
                                .stroke(palette.highlightRim, lineWidth: 0.9)
                        )

                    LivingCanopyBirdView(
                        performance: birdPerformance,
                        size: 50,
                        isStaticExport: false,
                        enableTickleEgg: false,
                        showGroundShadow: false
                    )
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        BotanicalMoodIconView(emotion: emotion, size: 22, showBackdrop: false)

                        Text(emotion.weatherLabel)
                            .font(.system(size: 18.5, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                    }

                    Text(emotion.isPositive ? "情绪天气 · 留住此刻这份舒展" : "情绪天气 · 慢慢来没关系")
                        .font(.system(size: 12, weight: .medium))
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
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(BotanicalTheme.surface.opacity(isDark ? 0.42 : 0.78))
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(palette.border, lineWidth: 0.7)
                        )
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭情绪天气承接卡")
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .padding(.top, isBottomFloating ? 2 : 12)
            .padding(.bottom, 10)
        }
        .background {
            ZStack {
                RadialGradient(
                    colors: [
                        palette.headerGlow.opacity(isDark ? 0.34 : 0.40),
                        palette.headerGlow.opacity(isDark ? 0.12 : 0.14),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.22, y: 0.15),
                    startRadius: 8,
                    endRadius: 210
                )

                ambientWeatherCanvas
                    .allowsHitTesting(false)
            }
            .clipped()
        }
    }

    // MARK: - 6 态细腻低饱和氛围动效（独立强类型 helper，放于 Header 背景绝不撑高卡片）

    @ViewBuilder
    private var ambientWeatherCanvas: some View {
        let staticOnly = reduceMotion || UISnapshotLaunchConfig.isEnabled
        if staticOnly {
            weatherAtmosphereCanvas(phaseTime: 0)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                weatherAtmosphereCanvas(phaseTime: context.date.timeIntervalSinceReferenceDate)
            }
        }
    }

    private func weatherAtmosphereCanvas(phaseTime: TimeInterval) -> some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            switch emotion {
            case .joyful:
                drawJoyfulAtmosphere(ctx: ctx, size: size, phaseTime: phaseTime)
            case .calm:
                drawCalmAtmosphere(ctx: ctx, size: size, phaseTime: phaseTime)
            case .tense:
                drawTenseAtmosphere(ctx: ctx, size: size, phaseTime: phaseTime)
            case .anxious:
                drawAnxiousAtmosphere(ctx: ctx, size: size, phaseTime: phaseTime)
            case .sad:
                drawSadAtmosphere(ctx: ctx, size: size, phaseTime: phaseTime)
            case .tired:
                drawTiredAtmosphere(ctx: ctx, size: size, phaseTime: phaseTime)
            }
        }
    }

    private func drawJoyfulAtmosphere(ctx: GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        let sway = sin(phaseTime * 0.42) * 8.0
        let sunCenter = CGPoint(x: size.width * 0.80 + CGFloat(sway), y: size.height * 0.16)
        let sunRadius = max(size.width * 0.30, 88)
        let sunGrad = Gradient(stops: [
            .init(color: palette.mistTint.opacity(isDark ? 0.24 : 0.42), location: 0.0),
            .init(color: palette.mistTint.opacity(isDark ? 0.08 : 0.16), location: 0.55),
            .init(color: palette.mistTint.opacity(0.0), location: 1.0)
        ])
        ctx.fill(
            Path(ellipseIn: CGRect(x: sunCenter.x - sunRadius, y: sunCenter.y - sunRadius * 0.85, width: sunRadius * 2, height: sunRadius * 1.7)),
            with: .radialGradient(sunGrad, center: sunCenter, startRadius: 0, endRadius: sunRadius)
        )

        for idx in 0..<6 {
            let seed = Double(idx)
            let x = CGFloat((seed * 0.19 + phaseTime * 0.012 + 0.12).truncatingRemainder(dividingBy: 1.0)) * size.width
            let y = CGFloat(0.16 + 0.62 * ((sin(phaseTime * 0.65 + seed * 1.7) + 1.0) * 0.5)) * size.height
            let r: CGFloat = idx.isMultiple(of: 2) ? 2.6 : 1.7
            let alpha = isDark ? (0.30 + 0.16 * sin(phaseTime + seed)) : (0.45 + 0.18 * sin(phaseTime + seed))
            ctx.fill(
                Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                with: .color(palette.mistTint.opacity(max(0.12, alpha)))
            )
        }
    }

    private func drawCalmAtmosphere(ctx: GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        let sway = sin(phaseTime * 0.40) * 9.0
        for idx in 0..<2 {
            let startX = size.width * (idx == 0 ? 0.66 : 0.84) + CGFloat(sway) * (idx == 0 ? 1.0 : 0.65)
            var beam = Path()
            beam.move(to: CGPoint(x: startX, y: -4))
            beam.addLine(to: CGPoint(x: startX + 32, y: -4))
            beam.addLine(to: CGPoint(x: startX - 24, y: size.height))
            beam.addLine(to: CGPoint(x: startX - 50, y: size.height))
            beam.closeSubpath()
            let beamGrad = Gradient(stops: [
                .init(color: palette.mistTint.opacity(isDark ? 0.14 : 0.24), location: 0.0),
                .init(color: palette.mistTint.opacity(0.0), location: 1.0)
            ])
            ctx.fill(
                beam,
                with: .linearGradient(
                    beamGrad,
                    startPoint: CGPoint(x: startX, y: 0),
                    endPoint: CGPoint(x: startX - 36, y: size.height)
                )
            )
        }
        for idx in 0..<4 {
            let seed = Double(idx)
            let x = CGFloat((seed * 0.24 + phaseTime * 0.014).truncatingRemainder(dividingBy: 1.0)) * size.width
            let y = CGFloat(0.20 + 0.56 * ((sin(phaseTime * 0.50 + seed * 1.9) + 1.0) * 0.5)) * size.height
            let r: CGFloat = idx.isMultiple(of: 2) ? 2.3 : 1.6
            ctx.fill(
                Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                with: .color(palette.mistTint.opacity(isDark ? 0.36 : 0.56))
            )
        }
    }

    private func drawTenseAtmosphere(ctx: GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        for idx in 0..<2 {
            let span = Double(size.width + 130.0)
            let offset = CGFloat((phaseTime * (24.0 + Double(idx) * 9.0) + Double(idx) * 115.0)
                .truncatingRemainder(dividingBy: span)) - 65.0
            let baseY = size.height * (idx == 0 ? 0.30 : 0.62)
            var windPath = Path()
            windPath.move(to: CGPoint(x: offset - 58, y: baseY + 5))
            windPath.addCurve(
                to: CGPoint(x: offset + 58, y: baseY - 4),
                control1: CGPoint(x: offset - 18, y: baseY - 10),
                control2: CGPoint(x: offset + 20, y: baseY + 10)
            )
            ctx.stroke(
                windPath,
                with: .color(palette.mistTint.opacity(isDark ? 0.24 : 0.36)),
                style: StrokeStyle(lineWidth: 1.25, lineCap: .round)
            )
        }
    }

    private func drawAnxiousAtmosphere(ctx: GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        for idx in 0..<3 {
            let seed = Double(idx)
            let drift = sin(phaseTime * (0.24 + seed * 0.06) + seed * 1.4) * 16.0
            let cx = size.width * CGFloat(0.26 + seed * 0.27) + CGFloat(drift)
            let cy = size.height * CGFloat(0.24 + (idx == 1 ? 0.16 : 0.04))
            let rx = size.width * 0.28
            let ry: CGFloat = 28
            let peak = isDark ? 0.15 : 0.30
            let grad = Gradient(stops: [
                .init(color: palette.mistTint.opacity(peak), location: 0.0),
                .init(color: palette.mistTint.opacity(peak * 0.34), location: 0.55),
                .init(color: palette.mistTint.opacity(0.0), location: 1.0)
            ])
            ctx.fill(
                Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)),
                with: .radialGradient(grad, center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: rx)
            )
        }
    }

    private func drawSadAtmosphere(ctx: GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        for idx in 0..<12 {
            let seed = Double(idx)
            let isNear = idx.isMultiple(of: 2)
            let speed = isNear ? 30.0 : 18.0
            let xFrac = (seed * 0.31 + 0.07).truncatingRemainder(dividingBy: 1.0)
            let baseX = CGFloat(xFrac) * size.width
            let rawY = (phaseTime * speed + seed * 21.0).truncatingRemainder(dividingBy: Double(size.height + 20.0))
            let y = CGFloat(rawY) - 10.0
            let len: CGFloat = isNear ? 10.5 : 6.8
            var drop = Path()
            drop.move(to: CGPoint(x: baseX, y: y))
            drop.addLine(to: CGPoint(x: baseX - len * 0.28, y: y + len))
            ctx.stroke(
                drop,
                with: .color(palette.mistTint.opacity(isNear ? (isDark ? 0.30 : 0.34) : (isDark ? 0.16 : 0.20))),
                style: StrokeStyle(lineWidth: isNear ? 1.1 : 0.85, lineCap: .round)
            )
        }
    }

    private func drawTiredAtmosphere(ctx: GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        let driftA = sin(phaseTime * 0.28) * 14.0
        let driftB = cos(phaseTime * 0.22) * 12.0
        let cA = CGPoint(x: size.width * 0.36 + CGFloat(driftA), y: size.height * 0.34)
        let cB = CGPoint(x: size.width * 0.74 - CGFloat(driftB), y: size.height * 0.66)
        let rA = max(size.width * 0.38, 100)
        let rB = max(size.width * 0.34, 92)
        let peak = isDark ? 0.14 : 0.26
        let grad = Gradient(stops: [
            .init(color: palette.mistTint.opacity(peak), location: 0.0),
            .init(color: palette.mistTint.opacity(peak * 0.36), location: 0.52),
            .init(color: palette.mistTint.opacity(0.0), location: 1.0)
        ])
        ctx.fill(
            Path(ellipseIn: CGRect(x: cA.x - rA, y: cA.y - rA * 0.50, width: rA * 2, height: rA)),
            with: .radialGradient(grad, center: cA, startRadius: 0, endRadius: rA)
        )
        ctx.fill(
            Path(ellipseIn: CGRect(x: cB.x - rB, y: cB.y - rB * 0.48, width: rB * 2, height: rB * 0.96)),
            with: .radialGradient(grad, center: cB, startRadius: 0, endRadius: rB)
        )
    }

    // MARK: - 层 2：6 态统一矢量天气紧凑切换条（开心 / 平静 / 紧绷 / 焦虑 / 难过 / 累了）

    private var weatherQuickSwitcherRow: some View {
        HStack(spacing: 4) {
            ForEach(SmartEmotionCheckIn.allCases) { item in
                let isSelected = (item == emotion)
                Button {
                    switchEmotionWeather(to: item)
                } label: {
                    VStack(spacing: 3) {
                        BotanicalMoodIconView(emotion: item, size: 20, showBackdrop: false)

                        Text(item.shortTitle)
                            .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                            .foregroundColor(isSelected ? palette.selectedPillForeground : BotanicalTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.84)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(
                        isSelected
                            ? palette.selectedPillBg
                            : BotanicalTheme.surface.opacity(isDark ? 0.24 : 0.58)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(
                                isSelected ? palette.accent.opacity(0.55) : Color.clear,
                                lineWidth: 1.0
                            )
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                .accessibilityLabel("切换情绪天气为\(item.shortTitle)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func switchEmotionWeather(to item: SmartEmotionCheckIn) {
        guard item != emotion else { return }
        SensoryFeedbackService.shared.selection()
        appState.smartCheckIn(item)
    }

    // MARK: - 层 3A：精炼共情承接（0ms 立即展示，呼吸无黑框）

    private var validationCopyBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(emotion.validationWeightLine)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Text(emotion.weatherFlowLine)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 层 3B：独立零兜底「AI 同伴轻语」槽（使用 overlay 绘制左竖线，彻底杜绝 Capsule 垂直撑空黑洞）

    private var aiWhisperIndependentSlot: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: "bubble.left.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(palette.accent)
                Text("AI 同伴轻语")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(palette.accent)
                Spacer()
            }

            if appState.isLoadingAiEmotionWhisper {
                HStack(spacing: 7) {
                    ProgressView()
                        .tint(palette.accent)
                        .scaleEffect(0.75)
                    Text("正在为你组织一句温柔回应…")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            } else if let whisper = appState.aiEmotionWhisper?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !whisper.isEmpty {
                Text(whisper)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let err = appState.aiEmotionWhisperError, !err.isEmpty {
                HStack(spacing: 8) {
                    Text(err)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button("重试") {
                        SensoryFeedbackService.shared.lightTap()
                        appState.requestAiEmotionWeatherWhisper(for: emotion)
                    }
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(palette.accent)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(palette.badgeBg)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }
            } else {
                HStack(spacing: 8) {
                    Text("点一下请同伴轻声回应现在的你")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                    Spacer(minLength: 4)
                    Button("获取") {
                        SensoryFeedbackService.shared.lightTap()
                        appState.requestAiEmotionWeatherWhisper(for: emotion)
                    }
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(palette.accent)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(palette.badgeBg)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.aiSlotBg)
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(palette.accent.opacity(0.85))
                .frame(width: 2.5)
                .padding(.vertical, 10)
                .padding(.leading, 8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 层 4A：唯一主按钮

    private var primaryCelebrationButton: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.presentEmotionWeatherCelebration(for: emotion)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "seal.fill")
                    .font(.system(size: 13.5, weight: .bold))
                Text(emotion.celebrationActionTitle)
                    .font(.system(size: 14, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
            }
            .foregroundColor(palette.primaryButtonForeground)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(
                LinearGradient(
                    colors: [palette.primaryButtonTop, palette.primaryButtonColor],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(isDark ? 0.22 : 0.35), lineWidth: 0.8)
            )
            .shadow(color: palette.primaryButtonColor.opacity(isDark ? 0.26 : 0.20), radius: 8, y: 3)
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
    }

    // MARK: - 层 4B：底部 1 行紧凑三联轻出口（记一笔心情 · 喘口气 · 看趋势 >）

    private var compactTripleExitRow: some View {
        HStack(spacing: 7) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                let targetEmotion = emotion
                appState.dismissEmotionWeatherCare()
                appState.openMoodReliefSheet(for: targetEmotion)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("记一笔心情")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                }
                .foregroundColor(palette.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(BotanicalTheme.surface.opacity(isDark ? 0.30 : 0.76))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(palette.border, lineWidth: 0.75))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.dismissEmotionWeatherCare()
                appState.presentSelfCompassionBreak(step: 1)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "wind")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("喘口气")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                }
                .foregroundColor(palette.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(BotanicalTheme.surface.opacity(isDark ? 0.30 : 0.76))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(palette.border, lineWidth: 0.75))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

            if let onOpenMoodAnalytics {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.dismissEmotionWeatherCare()
                    onOpenMoodAnalytics()
                } label: {
                    HStack(spacing: 3) {
                        Text("看趋势")
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.84)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(BotanicalTheme.surface.opacity(isDark ? 0.24 : 0.64))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(palette.border, lineWidth: 0.75))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                .accessibilityLabel("查看情绪趋势与手记")
            }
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
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(palette.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("你的情绪急救锚点 · \(tagText)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(palette.accent)
                    Text(cueText)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text("用这一步")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(palette.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(palette.badgeBg)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(BotanicalTheme.surface.opacity(isDark ? 0.28 : 0.64))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(palette.border, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct EmotionWeatherPalette {
    let topColor: Color
    let bottomColor: Color
    let headerGlow: Color
    let accent: Color
    let badgeBg: Color
    let selectedPillBg: Color
    let selectedPillForeground: Color
    let aiSlotBg: Color
    let mistTint: Color
    let highlightRim: Color
    let border: Color
    let primaryButtonTop: Color
    let primaryButtonColor: Color
    var primaryButtonForeground: Color = BotanicalTheme.onPrimary

    var cardGradient: LinearGradient {
        LinearGradient(
            colors: [topColor, bottomColor],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static func forEmotion(_ emotion: SmartEmotionCheckIn, isDark: Bool) -> EmotionWeatherPalette {
        switch emotion {
        case .joyful:
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x221C12 : 0xFCF7EC),
                bottomColor: Color(hex: isDark ? 0x18140D : 0xF5EBD8),
                headerGlow: Color(hex: isDark ? 0xF1BD62 : 0xF4C56C),
                accent: Color(hex: isDark ? 0xF2C26B : 0xA86A14),
                badgeBg: Color(hex: isDark ? 0x352916 : 0xF3E2BE),
                selectedPillBg: Color(hex: isDark ? 0x3C2E18 : 0xF2DEAF),
                selectedPillForeground: Color(hex: isDark ? 0xFFF3D6 : 0x6F4307),
                aiSlotBg: Color(hex: isDark ? 0x261F14 : 0xFFFDF8).opacity(isDark ? 0.76 : 0.88),
                mistTint: Color(hex: isDark ? 0xF7CD7A : 0xFFF4CE),
                highlightRim: Color(hex: isDark ? 0xF2C26B : 0xFFFFFF).opacity(isDark ? 0.30 : 0.82),
                border: Color(hex: isDark ? 0xE5A94C : 0xB5791E).opacity(isDark ? 0.26 : 0.18),
                primaryButtonTop: Color(hex: isDark ? 0xE8B454 : 0xD9962B),
                primaryButtonColor: Color(hex: isDark ? 0xCF9636 : 0xBC7B18),
                primaryButtonForeground: Color(hex: isDark ? 0x1A1205 : 0xFFFFFF)
            )
        case .sad:
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x16222C : 0xEDF3F8),
                bottomColor: Color(hex: isDark ? 0x111B24 : 0xE2EBF3),
                headerGlow: Color(hex: isDark ? 0x7BA8CE : 0x8EB8DB),
                accent: Color(hex: isDark ? 0x99C0E0 : 0x2F5270),
                badgeBg: Color(hex: isDark ? 0x243647 : 0xD6E4F0),
                selectedPillBg: Color(hex: isDark ? 0x283E52 : 0xD4E3F0),
                selectedPillForeground: Color(hex: isDark ? 0xEAF3FB : 0x1E3D58),
                aiSlotBg: Color(hex: isDark ? 0x1A2936 : 0xF7FAFD).opacity(isDark ? 0.72 : 0.85),
                mistTint: Color(hex: isDark ? 0x9BC3E6 : 0xFFFFFF),
                highlightRim: Color(hex: isDark ? 0x99C0E0 : 0xFFFFFF).opacity(isDark ? 0.28 : 0.78),
                border: Color(hex: isDark ? 0x6F99BC : 0x3D6282).opacity(isDark ? 0.24 : 0.16),
                primaryButtonTop: Color(hex: isDark ? 0x6394BE : 0x4A779E),
                primaryButtonColor: Color(hex: isDark ? 0x4E7EA6 : 0x3B6385),
                primaryButtonForeground: Color.white
            )
        case .tired:
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x101A16 : 0xEDF2EF),
                bottomColor: Color(hex: isDark ? 0x0C1411 : 0xE3ECE7),
                headerGlow: Color(hex: isDark ? 0x6E9E87 : 0x8EB9A5),
                accent: Color(hex: isDark ? 0x9AC4B0 : 0x3F5E50),
                badgeBg: Color(hex: isDark ? 0x1F3027 : 0xDFEBE4),
                selectedPillBg: Color(hex: isDark ? 0x22362C : 0xD9E8E0),
                selectedPillForeground: Color(hex: isDark ? 0xEBF5F0 : 0x284337),
                aiSlotBg: Color(hex: isDark ? 0x16241D : 0xF8FBF9).opacity(isDark ? 0.76 : 0.86),
                mistTint: Color(hex: isDark ? 0x8AC2A7 : 0xFFFFFF),
                highlightRim: Color(hex: isDark ? 0x8EC2A9 : 0xFFFFFF).opacity(isDark ? 0.24 : 0.78),
                border: Color(hex: isDark ? 0x7DB89B : 0x27503E).opacity(isDark ? 0.20 : 0.14),
                primaryButtonTop: Color(hex: isDark ? 0x3A6B56 : 0x527565),
                primaryButtonColor: Color(hex: isDark ? 0x2E5746 : 0x426254),
                primaryButtonForeground: Color(hex: isDark ? 0xEEF5F1 : 0xFFFFFF)
            )
        case .tense, .anxious:
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x172420 : 0xEEF4F0),
                bottomColor: Color(hex: isDark ? 0x121C19 : 0xE3ECE7),
                headerGlow: Color(hex: isDark ? 0x76A690 : 0x88B8A2),
                accent: Color(hex: isDark ? 0x9BC7B3 : 0x2E5847),
                badgeBg: Color(hex: isDark ? 0x253831 : 0xD6E5DD),
                selectedPillBg: Color(hex: isDark ? 0x283F37 : 0xD3E5DB),
                selectedPillForeground: Color(hex: isDark ? 0xECF7F1 : 0x1C4233),
                aiSlotBg: Color(hex: isDark ? 0x1B2B25 : 0xF7FBF9).opacity(isDark ? 0.74 : 0.86),
                mistTint: Color(hex: isDark ? 0x92C5AE : 0xFFFFFF),
                highlightRim: Color(hex: isDark ? 0x9BC7B3 : 0xFFFFFF).opacity(isDark ? 0.26 : 0.78),
                border: Color(hex: isDark ? 0x76A690 : 0x345E4C).opacity(isDark ? 0.24 : 0.16),
                primaryButtonTop: BotanicalTheme.primaryLight,
                primaryButtonColor: BotanicalTheme.primary
            )
        case .calm:
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x14231B : 0xEFF6F0),
                bottomColor: Color(hex: isDark ? 0x0F1C15 : 0xE4EFE6),
                headerGlow: Color(hex: isDark ? 0x6ECC9E : 0x78C89E),
                accent: BotanicalTheme.primaryDark,
                badgeBg: BotanicalTheme.primarySoft,
                selectedPillBg: Color(hex: isDark ? 0x244032 : 0xD6EAD9),
                selectedPillForeground: Color(hex: isDark ? 0xECF8F1 : 0x144730),
                aiSlotBg: BotanicalTheme.surface.opacity(isDark ? 0.68 : 0.86),
                mistTint: Color(hex: isDark ? 0x8EDBB4 : 0xFFF9E6),
                highlightRim: Color(hex: isDark ? 0x8FDCB6 : 0xFFFFFF).opacity(isDark ? 0.30 : 0.80),
                border: BotanicalTheme.borderStrong,
                primaryButtonTop: BotanicalTheme.primaryLight,
                primaryButtonColor: BotanicalTheme.primary
            )
        }
    }
}
