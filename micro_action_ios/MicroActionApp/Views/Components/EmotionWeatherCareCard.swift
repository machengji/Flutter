import SwiftUI

/// 情绪天气柔光承接卡（132pt 沉浸天气画卷 + 54pt 小圆雀 + 0ms 本地两段共情 + 独立零兜底 AI 轻语 + 唯一柔光庆祝入口 + 轻出口 + 情绪气象站入口 + 真实珍珠锚点）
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
        case .tired:
            return .leafNap
        case .calm:
            return .welcomeWave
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
            weatherSceneHeader

            VStack(alignment: .leading, spacing: 12) {
                weatherQuickSwitcherRow

                twoStageValidationBlock

                if appState.isAiSmartEnhancementActive {
                    aiWhisperIndependentSlot
                }

                primaryCelebrationButton

                gentleExitRow

                if let onOpenMoodAnalytics {
                    moodAnalyticsEntryRow(action: onOpenMoodAnalytics)
                }

                if let pearlAnchor = matchingPearlAnchor {
                    realPearlAnchorStrip(pearlAnchor)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .background(palette.cardGradient)
        .clipShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            palette.highlightRim,
                            palette.border
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
        .shadow(color: BotanicalTheme.shadowMedium.opacity(isDark ? 0.65 : 0.35), radius: 18, y: 8)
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

    // MARK: - 顶部 132pt 沉浸式森系天气画卷舞台 + 54pt 小圆雀

    private var weatherSceneHeader: some View {
        ZStack(alignment: .bottomLeading) {
            // 锁定严格 132pt 高度与父容器宽度，杜绝图片或 Canvas 贪婪拉伸撑破布局
            Color.clear
                .frame(height: 132)
                .frame(maxWidth: .infinity)
                .background {
                    Image(emotion.weatherSceneAssetName)
                        .resizable()
                        .scaledToFill()
                }
                .overlay {
                    ambientWeatherCanvas
                        .allowsHitTesting(false)
                }
                .overlay {
                    // 上缘柔保护 + 下缘平滑融进卡片底色
                    LinearGradient(
                        stops: [
                            .init(color: palette.sceneTopVeil, location: 0.0),
                            .init(color: Color.clear, location: 0.34),
                            .init(color: palette.topColor.opacity(0.62), location: 0.72),
                            .init(color: palette.topColor, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                }
                .clipped()

            if isBottomFloating {
                VStack {
                    Capsule()
                        .fill(Color.white.opacity(isDark ? 0.36 : 0.62))
                        .frame(width: 36, height: 4)
                        .padding(.top, 9)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
                .frame(height: 132)
                .allowsHitTesting(false)
            }

            // 右上角轻关按钮（44pt 舒适热区）
            VStack {
                HStack {
                    Spacer()
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        withAnimation(.easeOut(duration: 0.2)) {
                            appState.dismissEmotionWeatherCare()
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(isDark ? Color.white.opacity(0.86) : BotanicalTheme.textPrimary.opacity(0.82))
                            .frame(width: 30, height: 30)
                            .background(
                                Circle()
                                    .fill(isDark ? Color.black.opacity(0.32) : Color.white.opacity(0.76))
                            )
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(isDark ? 0.18 : 0.65), lineWidth: 0.7)
                            )
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭情绪天气承接卡")
                }
                .padding(.top, 4)
                .padding(.trailing, 4)
                Spacer()
            }
            .frame(height: 132)

            // 底部 54pt 小圆雀 + 天气主副标题
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(palette.mistTint.opacity(isDark ? 0.16 : 0.45))
                        .frame(width: 66, height: 66)

                    Circle()
                        .fill(palette.badgeBg.opacity(0.92))
                        .frame(width: 58, height: 58)
                        .overlay(
                            Circle()
                                .stroke(palette.highlightRim, lineWidth: 0.9)
                        )

                    LivingCanopyBirdView(
                        performance: birdPerformance,
                        size: 54,
                        isStaticExport: false,
                        enableTickleEgg: false,
                        showGroundShadow: false
                    )
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(emotion.weatherArtIconName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 22, height: 22)

                        Text(emotion.weatherLabel)
                            .font(.system(size: 19, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                    }

                    Text("情绪天气 · 慢慢来没关系")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }

                Spacer(minLength: 4)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .frame(height: 132)
    }

    // MARK: - 5 态细腻天气氛围动效 Canvas（限定于 132pt 顶幕，严格尊重 reduceMotion）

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
            case .calm:
                drawCalmAtmosphere(ctx: &ctx, size: size, phaseTime: phaseTime)
            case .tense:
                drawTenseAtmosphere(ctx: &ctx, size: size, phaseTime: phaseTime)
            case .anxious:
                drawAnxiousAtmosphere(ctx: &ctx, size: size, phaseTime: phaseTime)
            case .sad:
                drawSadAtmosphere(ctx: &ctx, size: size, phaseTime: phaseTime)
            case .tired:
                drawTiredAtmosphere(ctx: &ctx, size: size, phaseTime: phaseTime)
            }
        }
    }

    private func drawCalmAtmosphere(ctx: inout GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        // 暖曦林隙微光束 + 缓飘绒絮光点
        let sway = CGFloat(sin(phaseTime * 0.45) * 10.0)
        for idx in 0..<2 {
            let startX: CGFloat = size.width * (idx == 0 ? 0.62 : 0.80) + sway * (idx == 0 ? 1.0 : 0.7)
            var beam = Path()
            beam.move(to: CGPoint(x: startX, y: -6))
            beam.addLine(to: CGPoint(x: startX + 36, y: -6))
            beam.addLine(to: CGPoint(x: startX - 28, y: size.height * 0.92))
            beam.addLine(to: CGPoint(x: startX - 58, y: size.height * 0.92))
            beam.closeSubpath()
            let beamGrad = Gradient(stops: [
                .init(color: palette.mistTint.opacity(isDark ? 0.16 : 0.28), location: 0.0),
                .init(color: palette.mistTint.opacity(0.0), location: 1.0)
            ])
            ctx.fill(
                beam,
                with: .linearGradient(
                    beamGrad,
                    startPoint: CGPoint(x: startX, y: 0),
                    endPoint: CGPoint(x: startX - 40, y: size.height)
                )
            )
        }
        for idx in 0..<5 {
            let seed = Double(idx)
            let xFrac = (seed * 0.23 + phaseTime * 0.015).truncatingRemainder(dividingBy: 1.0)
            let yFrac = 0.18 + 0.56 * ((sin(phaseTime * 0.5 + seed * 1.9) + 1.0) * 0.5)
            let x = CGFloat(xFrac) * size.width
            let y = CGFloat(yFrac) * size.height
            let r: CGFloat = idx.isMultiple(of: 2) ? 2.6 : 1.8
            ctx.fill(
                Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                with: .color(palette.mistTint.opacity(isDark ? 0.42 : 0.65))
            )
        }
    }

    private func drawTenseAtmosphere(ctx: inout GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        // 2 条柔滑贝塞尔林风气流弧线
        let totalSpan = Double(size.width) + 140.0
        for idx in 0..<2 {
            let rawOffset = (phaseTime * (26.0 + Double(idx) * 10.0) + Double(idx) * 120.0)
                .truncatingRemainder(dividingBy: totalSpan)
            let offset = CGFloat(rawOffset) - 70.0
            let baseY = size.height * (idx == 0 ? 0.30 : 0.56)
            var windPath = Path()
            windPath.move(to: CGPoint(x: offset - 65, y: baseY + 6))
            windPath.addCurve(
                to: CGPoint(x: offset + 65, y: baseY - 4),
                control1: CGPoint(x: offset - 20, y: baseY - 12),
                control2: CGPoint(x: offset + 22, y: baseY + 12)
            )
            ctx.stroke(
                windPath,
                with: .color(palette.mistTint.opacity(isDark ? 0.28 : 0.42)),
                style: StrokeStyle(lineWidth: 1.3, lineCap: .round)
            )
        }
    }

    private func drawAnxiousAtmosphere(ctx: inout GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        // 3 朵径向羽化水粉云影层叠缓移
        let peak: Double = isDark ? 0.16 : 0.34
        let grad = Gradient(stops: [
            .init(color: palette.mistTint.opacity(peak), location: 0.0),
            .init(color: palette.mistTint.opacity(peak * 0.35), location: 0.55),
            .init(color: palette.mistTint.opacity(0.0), location: 1.0)
        ])
        for idx in 0..<3 {
            let seed = Double(idx)
            let drift = CGFloat(sin(phaseTime * (0.24 + seed * 0.06) + seed * 1.4) * 18.0)
            let cx = size.width * CGFloat(0.24 + seed * 0.28) + drift
            let cy = size.height * CGFloat(0.22 + (idx == 1 ? 0.14 : 0.04))
            let rx = size.width * 0.30
            let ry: CGFloat = 34
            ctx.fill(
                Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)),
                with: .radialGradient(grad, center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: rx)
            )
        }
    }

    private func drawSadAtmosphere(ctx: inout GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        // 近远双景深柔和斜雨丝
        let maxY = Double(size.height) + 24.0
        for idx in 0..<14 {
            let seed = Double(idx)
            let isNear = idx.isMultiple(of: 2)
            let speed: Double = isNear ? 34.0 : 20.0
            let xFrac = (seed * 0.31 + 0.07).truncatingRemainder(dividingBy: 1.0)
            let baseX = CGFloat(xFrac) * size.width
            let rawY = (phaseTime * speed + seed * 23.0).truncatingRemainder(dividingBy: maxY)
            let y = CGFloat(rawY) - 12.0
            let len: CGFloat = isNear ? 12.0 : 7.5
            var drop = Path()
            drop.move(to: CGPoint(x: baseX, y: y))
            drop.addLine(to: CGPoint(x: baseX - len * 0.28, y: y + len))
            let alpha: Double = isNear ? (isDark ? 0.34 : 0.38) : (isDark ? 0.18 : 0.22)
            ctx.stroke(
                drop,
                with: .color(palette.mistTint.opacity(alpha)),
                style: StrokeStyle(lineWidth: isNear ? 1.15 : 0.85, lineCap: .round)
            )
        }
    }

    private func drawTiredAtmosphere(ctx: inout GraphicsContext, size: CGSize, phaseTime: TimeInterval) {
        // 双层鼠尾草流动柔雾
        let driftA = CGFloat(sin(phaseTime * 0.28) * 16.0)
        let driftB = CGFloat(cos(phaseTime * 0.22) * 14.0)
        let cA = CGPoint(x: size.width * 0.35 + driftA, y: size.height * 0.34)
        let cB = CGPoint(x: size.width * 0.72 - driftB, y: size.height * 0.62)
        let rA: CGFloat = max(size.width * 0.42, 110)
        let rB: CGFloat = max(size.width * 0.38, 100)
        let peak: Double = isDark ? 0.15 : 0.30
        let grad = Gradient(stops: [
            .init(color: palette.mistTint.opacity(peak), location: 0.0),
            .init(color: palette.mistTint.opacity(peak * 0.38), location: 0.52),
            .init(color: palette.mistTint.opacity(0.0), location: 1.0)
        ])
        ctx.fill(
            Path(ellipseIn: CGRect(x: cA.x - rA, y: cA.y - rA * 0.55, width: rA * 2, height: rA * 1.1)),
            with: .radialGradient(grad, center: cA, startRadius: 0, endRadius: rA)
        )
        ctx.fill(
            Path(ellipseIn: CGRect(x: cB.x - rB, y: cB.y - rB * 0.5, width: rB * 2, height: rB)),
            with: .radialGradient(grad, center: cB, startRadius: 0, endRadius: rB)
        )
    }

    // MARK: - 5 态艺术天气均分切换胶囊条（一屏全览、零裁切）

    private var weatherQuickSwitcherRow: some View {
        HStack(spacing: 5) {
            ForEach(SmartEmotionCheckIn.allCases) { item in
                let isSelected = (item == emotion)
                Button {
                    switchEmotionWeather(to: item)
                } label: {
                    VStack(spacing: 3) {
                        Image(item.weatherArtIconName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 21, height: 21)

                        Text(item.shortTitle)
                            .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                            .foregroundColor(isSelected ? palette.selectedPillForeground : BotanicalTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        isSelected
                            ? palette.selectedPillBg
                            : BotanicalTheme.surface.opacity(isDark ? 0.24 : 0.56)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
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
        if item == .calm {
            appState.presentEmotionWeatherCare(for: item)
        }
    }

    // MARK: - 两段式手账信笺承接语（去黑框，0ms 立即展示，绝不白屏）

    private var twoStageValidationBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(emotion.validationWeightLine)
                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)

            Text(emotion.weatherFlowLine)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 独立零兜底「AI 同伴轻语」手账引用笺（左侧 2.5pt 竖线，去生硬套框）

    private var aiWhisperIndependentSlot: some View {
        HStack(alignment: .top, spacing: 10) {
            Capsule()
                .fill(palette.accent.opacity(0.85))
                .frame(width: 2.5)
                .padding(.vertical, 2)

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
                        .lineSpacing(3.5)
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
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.aiSlotBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 唯一主按钮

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
            .shadow(color: palette.primaryButtonColor.opacity(isDark ? 0.28 : 0.22), radius: 8, y: 3)
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
    }

    // MARK: - 2 项可选轻出口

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
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("记原因 · 福格解")
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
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
                HStack(spacing: 5) {
                    Image(systemName: "wind")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("先喘口气（60秒）")
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .foregroundColor(palette.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(BotanicalTheme.surface.opacity(isDark ? 0.30 : 0.76))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(palette.border, lineWidth: 0.75))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
        }
    }

    // MARK: - 跳转「情绪气象站」轻入口

    private func moodAnalyticsEntryRow(action: @escaping () -> Void) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            appState.dismissEmotionWeatherCare()
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(palette.accent)
                Text("看情绪气象")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Spacer()
                Text("趋势与手记")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .background(BotanicalTheme.surface.opacity(isDark ? 0.22 : 0.56))
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
        .accessibilityLabel("查看情绪气象站趋势与手记")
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
    let accent: Color
    let badgeBg: Color
    let selectedPillBg: Color
    let selectedPillForeground: Color
    let aiSlotBg: Color
    let mistTint: Color
    let sceneTopVeil: Color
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
        case .sad:
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x16222C : 0xEDF3F8),
                bottomColor: Color(hex: isDark ? 0x111B24 : 0xE2EBF3),
                accent: Color(hex: isDark ? 0x99C0E0 : 0x2F5270),
                badgeBg: Color(hex: isDark ? 0x243647 : 0xD6E4F0),
                selectedPillBg: Color(hex: isDark ? 0x283E52 : 0xD4E3F0),
                selectedPillForeground: Color(hex: isDark ? 0xEAF3FB : 0x1E3D58),
                aiSlotBg: Color(hex: isDark ? 0x1A2936 : 0xF7FAFD).opacity(isDark ? 0.72 : 0.85),
                mistTint: Color(hex: isDark ? 0x9BC3E6 : 0xFFFFFF),
                sceneTopVeil: Color(hex: isDark ? 0x0A131A : 0x1E3346).opacity(isDark ? 0.34 : 0.14),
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
                accent: Color(hex: isDark ? 0x9AC4B0 : 0x3F5E50),
                badgeBg: Color(hex: isDark ? 0x1F3027 : 0xDFEBE4),
                selectedPillBg: Color(hex: isDark ? 0x22362C : 0xD9E8E0),
                selectedPillForeground: Color(hex: isDark ? 0xEBF5F0 : 0x284337),
                aiSlotBg: Color(hex: isDark ? 0x16241D : 0xF8FBF9).opacity(isDark ? 0.76 : 0.86),
                mistTint: Color(hex: isDark ? 0x8AC2A7 : 0xFFFFFF),
                sceneTopVeil: Color(hex: isDark ? 0x070E0B : 0x1D3228).opacity(isDark ? 0.36 : 0.12),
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
                accent: Color(hex: isDark ? 0x9BC7B3 : 0x2E5847),
                badgeBg: Color(hex: isDark ? 0x253831 : 0xD6E5DD),
                selectedPillBg: Color(hex: isDark ? 0x283F37 : 0xD3E5DB),
                selectedPillForeground: Color(hex: isDark ? 0xECF7F1 : 0x1C4233),
                aiSlotBg: Color(hex: isDark ? 0x1B2B25 : 0xF7FBF9).opacity(isDark ? 0.74 : 0.86),
                mistTint: Color(hex: isDark ? 0x92C5AE : 0xFFFFFF),
                sceneTopVeil: Color(hex: isDark ? 0x091310 : 0x1C352B).opacity(isDark ? 0.34 : 0.14),
                highlightRim: Color(hex: isDark ? 0x9BC7B3 : 0xFFFFFF).opacity(isDark ? 0.26 : 0.78),
                border: Color(hex: isDark ? 0x76A690 : 0x345E4C).opacity(isDark ? 0.24 : 0.16),
                primaryButtonTop: BotanicalTheme.primaryLight,
                primaryButtonColor: BotanicalTheme.primary
            )
        case .calm:
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x14231B : 0xEFF6F0),
                bottomColor: Color(hex: isDark ? 0x0F1C15 : 0xE4EFE6),
                accent: BotanicalTheme.primaryDark,
                badgeBg: BotanicalTheme.primarySoft,
                selectedPillBg: Color(hex: isDark ? 0x244032 : 0xD6EAD9),
                selectedPillForeground: Color(hex: isDark ? 0xECF8F1 : 0x144730),
                aiSlotBg: BotanicalTheme.surface.opacity(isDark ? 0.68 : 0.86),
                mistTint: Color(hex: isDark ? 0x8EDBB4 : 0xFFF9E6),
                sceneTopVeil: Color(hex: isDark ? 0x08130D : 0x173B2A).opacity(isDark ? 0.30 : 0.12),
                highlightRim: Color(hex: isDark ? 0x8FDCB6 : 0xFFFFFF).opacity(isDark ? 0.30 : 0.80),
                border: BotanicalTheme.borderStrong,
                primaryButtonTop: BotanicalTheme.primaryLight,
                primaryButtonColor: BotanicalTheme.primary
            )
        }
    }
}
