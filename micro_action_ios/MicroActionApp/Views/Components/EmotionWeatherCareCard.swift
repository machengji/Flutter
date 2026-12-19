import SwiftUI

/// 情绪天气微互动疗愈承接卡（极简去文字 + 去「AI」贴牌 + 沉浸微互动疗愈舞台 + 6 态统一 Apple HIG 分层 SF Symbols + 底部双轻钮）
struct EmotionWeatherCareCard: View {
    let emotion: SmartEmotionCheckIn
    var isBottomFloating: Bool = true
    var onOpenMoodAnalytics: (() -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    // 微互动舞台状态（切换情绪时自动重置）
    @State private var clearProgress: Double = 0.0
    @State private var lastClearHapticTier: Int = 0
    @State private var lastSwipePoint: CGPoint? = nil

    @State private var breathStartDate: Date? = nil
    @State private var breathCompleted: Bool = false
    @State private var breathPulseBucket: Int = -1

    @State private var warmRipples: [WarmGlowRipple] = []
    @State private var warmTapCount: Int = 0

    private struct WarmGlowRipple: Identifiable {
        let id = UUID()
        let point: CGPoint
        let createdAt: Date
    }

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

    private var conciseOneLineWhisper: String {
        if appState.isAiSmartEnhancementActive,
           let whisper = appState.aiEmotionWhisper?.trimmingCharacters(in: .whitespacesAndNewlines),
           !whisper.isEmpty {
            return whisper
        }
        switch emotion {
        case .joyful: return "留住此刻这份舒展暖光"
        case .calm: return "按自己的步调慢慢来"
        case .tense: return "先松松肩，急风很快会过"
        case .anxious: return "拨开眼前一缕云雾就够了"
        case .sad: return "阵雨路过，先陪自己喘口气"
        case .tired: return "电量见底，歇会儿同样算数"
        }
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
            compactAtmosphereHeader

            VStack(alignment: .leading, spacing: 11) {
                weatherQuickSwitcherRow

                interactiveHealingStage

                bottomDualActionsRow

                if let pearlAnchor = matchingPearlAnchor {
                    realPearlAnchorStrip(pearlAnchor)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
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
            resetInteractiveStageState()
            if appState.isAiSmartEnhancementActive {
                appState.requestAiEmotionWeatherWhisper(for: newEmotion)
            }
        }
    }

    private func resetInteractiveStageState() {
        clearProgress = 0.0
        lastClearHapticTier = 0
        lastSwipePoint = nil
        breathStartDate = nil
        breathCompleted = false
        breathPulseBucket = -1
        warmRipples = []
        warmTapCount = 0
    }

    // MARK: - 层 1：极简无缝氛围头（50pt 小圆雀 + 1 行短轻语 + 右上角看趋势/关闭轻钮）

    private var compactAtmosphereHeader: some View {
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
                .padding(.bottom, 2)
            }

            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(palette.badgeBg.opacity(0.92))
                        .frame(width: 50, height: 50)
                        .overlay(
                            Circle()
                                .stroke(palette.highlightRim, lineWidth: 0.85)
                        )

                    LivingCanopyBirdView(
                        performance: birdPerformance,
                        size: 46,
                        isStaticExport: false,
                        enableTickleEgg: false,
                        showGroundShadow: false
                    )
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        BotanicalMoodIconView(emotion: emotion, size: 20, showBackdrop: false)

                        Text(emotion.weatherLabel)
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                    }

                    Text(conciseOneLineWhisper)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 2)

                HStack(spacing: 0) {
                    if let onOpenMoodAnalytics {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            appState.dismissEmotionWeatherCare()
                            onOpenMoodAnalytics()
                        } label: {
                            Image(systemName: "chart.bar.xaxis")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(palette.accent)
                                .frame(width: 30, height: 30)
                                .background(BotanicalTheme.surface.opacity(isDark ? 0.40 : 0.76))
                                .clipShape(Circle())
                                .overlay(Circle().stroke(palette.border, lineWidth: 0.7))
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("查看情绪趋势")
                    }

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
                            .background(BotanicalTheme.surface.opacity(isDark ? 0.40 : 0.76))
                            .clipShape(Circle())
                            .overlay(Circle().stroke(palette.border, lineWidth: 0.7))
                            .frame(width: 44, height: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭情绪天气承接卡")
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 6)
            .padding(.top, isBottomFloating ? 2 : 12)
            .padding(.bottom, 8)
        }
        .background {
            RadialGradient(
                colors: [
                    palette.headerGlow.opacity(isDark ? 0.28 : 0.34),
                    Color.clear
                ],
                center: UnitPoint(x: 0.20, y: 0.15),
                startRadius: 6,
                endRadius: 200
            )
            .allowsHitTesting(false)
        }
    }

    // MARK: - 层 2：6 态统一分层 SF Symbols 紧凑切换条

    private var weatherQuickSwitcherRow: some View {
        HStack(spacing: 4) {
            ForEach(SmartEmotionCheckIn.allCases) { item in
                let isSelected = (item == emotion)
                Button {
                    switchEmotionWeather(to: item)
                } label: {
                    VStack(spacing: 3) {
                        BotanicalMoodIconView(emotion: item, size: 19, showBackdrop: false)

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
                            .stroke(isSelected ? palette.accent.opacity(0.55) : Color.clear, lineWidth: 1.0)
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

    // MARK: - 层 3：核心沉浸微互动疗愈舞台（约 156pt 高，拆分为 3 个独立强类型子视图）

    @ViewBuilder
    private var interactiveHealingStage: some View {
        switch emotion {
        case .tense, .anxious:
            swipeToClearStageView
        case .sad, .tired:
            breathingHaloStageView
        case .joyful, .calm:
            warmGlowRippleStageView
        }
    }

    // MARK: 舞台 A（紧绷 / 焦虑）：划一划，拨散云雾 / 抚平急风

    private var swipeToClearStageView: some View {
        let isCleared = clearProgress >= 0.98
        let hintText: String = {
            if isCleared { return "松了一点" }
            return emotion == .anxious ? "划一划，拨散云雾" : "划一划，抚平急风"
        }()

        return ZStack {
            swipeClearCanvasView

            VStack(spacing: 6) {
                Spacer(minLength: 0)

                if isCleared {
                    HStack(spacing: 5) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(palette.warmRevealColor)
                        Text(hintText)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                } else {
                    HStack(spacing: 5) {
                        Image(systemName: "hand.draw")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(palette.accent)
                        Text(hintText)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary.opacity(0.88))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.surface.opacity(isDark ? 0.45 : 0.72))
                    .clipShape(Capsule())
                }

                Spacer(minLength: 0)

                HStack(spacing: 8) {
                    GeometryReader { barGeo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(BotanicalTheme.textSecondary.opacity(isDark ? 0.18 : 0.14))
                            Capsule()
                                .fill(isCleared ? palette.warmRevealColor : palette.accent)
                                .frame(width: max(6, barGeo.size.width * CGFloat(clearProgress)))
                        }
                    }
                    .frame(height: 4)

                    if isCleared {
                        Button("再来一次") {
                            SensoryFeedbackService.shared.lightTap()
                            withAnimation(.easeOut(duration: 0.25)) {
                                clearProgress = 0.0
                                lastClearHapticTier = 0
                            }
                        }
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(palette.accent)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
            }
        }
        .frame(height: 156)
        .frame(maxWidth: .infinity)
        .background(palette.stageSurfaceBg)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(palette.border, lineWidth: 0.8)
        )
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    handleSwipeClearDrag(location: value.location)
                }
                .onEnded { _ in
                    lastSwipePoint = nil
                }
        )
        .accessibilityLabel(hintText)
    }

    private func handleSwipeClearDrag(location: CGPoint) {
        if let prev = lastSwipePoint {
            let dx = location.x - prev.x
            let dy = location.y - prev.y
            let dist = hypot(dx, dy)
            if dist > 1.5 && clearProgress < 1.0 {
                let next = min(1.0, clearProgress + Double(dist) / 360.0)
                clearProgress = next
                let tier = Int(floor(next * 4.0))
                if tier > lastClearHapticTier {
                    lastClearHapticTier = tier
                    if next >= 0.98 {
                        SensoryFeedbackService.shared.playGentleHeartbeatPulse()
                    } else {
                        SensoryFeedbackService.shared.lightTap()
                    }
                }
            }
        }
        lastSwipePoint = location
    }

    @ViewBuilder
    private var swipeClearCanvasView: some View {
        let staticOnly = reduceMotion || UISnapshotLaunchConfig.isEnabled
        if staticOnly {
            swipeClearCanvas(phaseTime: 0)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                swipeClearCanvas(phaseTime: context.date.timeIntervalSinceReferenceDate)
            }
        }
    }

    private func swipeClearCanvas(phaseTime: TimeInterval) -> some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            drawWarmRevealBackdrop(ctx: ctx, size: size, progress: clearProgress)
            if emotion == .anxious {
                drawClearingClouds(ctx: ctx, size: size, phaseTime: phaseTime, progress: clearProgress)
            } else {
                drawCalmingWindLines(ctx: ctx, size: size, phaseTime: phaseTime, progress: clearProgress)
            }
        }
        .allowsHitTesting(false)
    }

    private func drawWarmRevealBackdrop(ctx: GraphicsContext, size: CGSize, progress: Double) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.44)
        let radius = max(size.width * 0.48, 120) * CGFloat(0.55 + 0.45 * progress)
        let peak = (isDark ? 0.14 : 0.20) + progress * (isDark ? 0.24 : 0.34)
        let grad = Gradient(stops: [
            .init(color: palette.warmRevealColor.opacity(peak), location: 0.0),
            .init(color: palette.warmRevealColor.opacity(peak * 0.35), location: 0.55),
            .init(color: palette.warmRevealColor.opacity(0.0), location: 1.0)
        ])
        ctx.fill(
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius * 0.8, width: radius * 2, height: radius * 1.6)),
            with: .radialGradient(grad, center: center, startRadius: 0, endRadius: radius)
        )
    }

    private func drawClearingClouds(ctx: GraphicsContext, size: CGSize, phaseTime: TimeInterval, progress: Double) {
        let remain = max(0.0, 1.0 - progress)
        guard remain > 0.02 else { return }
        let basePeak = (isDark ? 0.28 : 0.52) * remain
        for idx in 0..<5 {
            let seed = Double(idx)
            let dir: CGFloat = idx.isMultiple(of: 2) ? -1.0 : 1.0
            let spread = dir * CGFloat(progress) * size.width * 0.52
            let drift = CGFloat(sin(phaseTime * (0.35 + seed * 0.07) + seed * 1.3) * 10.0)
            let cx = size.width * CGFloat(0.22 + seed * 0.14) + spread + drift
            let cy = size.height * CGFloat(0.28 + (idx.isMultiple(of: 2) ? 0.10 : 0.26))
            let rx = size.width * 0.26
            let ry: CGFloat = 34
            let grad = Gradient(stops: [
                .init(color: palette.mistTint.opacity(basePeak), location: 0.0),
                .init(color: palette.mistTint.opacity(basePeak * 0.42), location: 0.52),
                .init(color: palette.mistTint.opacity(0.0), location: 1.0)
            ])
            ctx.fill(
                Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)),
                with: .radialGradient(grad, center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: rx)
            )
        }
    }

    private func drawCalmingWindLines(ctx: GraphicsContext, size: CGSize, phaseTime: TimeInterval, progress: Double) {
        let remain = max(0.0, 1.0 - progress)
        guard remain > 0.02 else { return }
        let speedScale = 0.25 + 0.75 * remain
        let amp = CGFloat(12.0 * remain)
        for idx in 0..<3 {
            let seed = Double(idx)
            let span = Double(size.width + 150.0)
            let offset = CGFloat((phaseTime * (42.0 * speedScale + seed * 12.0) + seed * 110.0)
                .truncatingRemainder(dividingBy: span)) - 75.0
            let y = size.height * CGFloat(0.24 + seed * 0.24)
            var path = Path()
            path.move(to: CGPoint(x: offset - 68, y: y + amp * 0.5))
            path.addCurve(
                to: CGPoint(x: offset + 68, y: y - amp * 0.4),
                control1: CGPoint(x: offset - 22, y: y - amp),
                control2: CGPoint(x: offset + 22, y: y + amp)
            )
            ctx.stroke(
                path,
                with: .color(palette.mistTint.opacity((isDark ? 0.36 : 0.48) * remain)),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
            )
        }
    }

    // MARK: 舞台 B（难过 / 累了）：轻点或按住，跟着呼吸 10 秒

    private var breathingHaloStageView: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let metrics = computeBreathMetrics(at: context.date)
            breathingHaloStageContent(metrics: metrics)
                .onChange(of: metrics.hapticBucket) { newBucket in
                    if newBucket > breathPulseBucket && breathStartDate != nil {
                        breathPulseBucket = newBucket
                        SensoryFeedbackService.shared.playGentleHeartbeatPulse()
                        if newBucket >= 3 {
                            breathCompleted = true
                            breathStartDate = nil
                        }
                    }
                }
        }
    }

    private struct BreathMetrics {
        let isRunning: Bool
        let phaseProgress: Double
        let expansion: Double
        let remainingSeconds: Int
        let phaseLabel: String
        let hapticBucket: Int
    }

    private func computeBreathMetrics(at now: Date) -> BreathMetrics {
        guard let start = breathStartDate else {
            return BreathMetrics(
                isRunning: false,
                phaseProgress: breathCompleted ? 1.0 : 0.0,
                expansion: 0.35,
                remainingSeconds: 10,
                phaseLabel: breathCompleted ? "喘过一口气了" : "轻点跟着呼吸 10 秒",
                hapticBucket: -1
            )
        }
        let elapsed = max(0.0, now.timeIntervalSince(start))
        let totalDuration = 10.0
        let progress = min(1.0, elapsed / totalDuration)
        let remaining = max(0, Int(ceil(totalDuration - elapsed)))
        let cycle = elapsed.truncatingRemainder(dividingBy: 8.0)
        let isInhale = cycle < 4.0
        let localT = isInhale ? (cycle / 4.0) : ((cycle - 4.0) / 4.0)
        let smooth = 0.5 - 0.5 * cos(localT * .pi)
        let expansion = isInhale ? smooth : (1.0 - smooth)
        let bucket: Int = {
            if elapsed >= totalDuration { return 3 }
            if elapsed >= 8.0 { return 2 }
            if elapsed >= 4.0 { return 1 }
            return 0
        }()
        let label = progress >= 1.0 ? "喘过一口气了" : (isInhale ? "慢慢吸气…" : "轻轻呼出…")
        return BreathMetrics(
            isRunning: true,
            phaseProgress: progress,
            expansion: expansion,
            remainingSeconds: remaining,
            phaseLabel: label,
            hapticBucket: bucket
        )
    }

    private func breathingHaloStageContent(metrics: BreathMetrics) -> some View {
        let calmFactor = metrics.isRunning ? (1.0 - metrics.phaseProgress * 0.7) : (breathCompleted ? 0.25 : 1.0)
        let outerScale: CGFloat = reduceMotion ? 1.0 : CGFloat(0.76 + 0.30 * metrics.expansion)
        let midScale: CGFloat = reduceMotion ? 1.0 : CGFloat(0.82 + 0.22 * metrics.expansion)
        let coreOpacity: Double = reduceMotion ? (0.45 + 0.35 * metrics.expansion) : 0.85

        return ZStack {
            breathingRainMistCanvas(calmFactor: calmFactor)

            ZStack {
                Circle()
                    .fill(palette.accent.opacity(isDark ? 0.14 : 0.12))
                    .frame(width: 112, height: 112)
                    .scaleEffect(outerScale)

                Circle()
                    .fill(palette.accent.opacity(isDark ? 0.22 : 0.18))
                    .frame(width: 82, height: 82)
                    .scaleEffect(midScale)

                Circle()
                    .fill(palette.badgeBg.opacity(coreOpacity))
                    .frame(width: 58, height: 58)
                    .overlay(
                        Circle()
                            .stroke(palette.accent.opacity(0.45), lineWidth: 1.0)
                    )

                if metrics.isRunning {
                    Text("\(metrics.remainingSeconds)s")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(palette.accent)
                } else {
                    Image(systemName: breathCompleted ? "checkmark" : "wind")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(palette.accent)
                }
            }
            .offset(y: -8)

            VStack {
                Spacer()
                Text(metrics.phaseLabel)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary.opacity(0.86))
                    .padding(.bottom, 12)
            }
        }
        .frame(height: 156)
        .frame(maxWidth: .infinity)
        .background(palette.stageSurfaceBg)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(palette.border, lineWidth: 0.8)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            toggleBreathingSession()
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(metrics.phaseLabel)
    }

    private func toggleBreathingSession() {
        if breathStartDate != nil {
            SensoryFeedbackService.shared.lightTap()
            breathStartDate = nil
            breathPulseBucket = -1
        } else {
            breathCompleted = false
            breathPulseBucket = 0
            breathStartDate = Date()
            SensoryFeedbackService.shared.playGentleHeartbeatPulse()
        }
    }

    @ViewBuilder
    private func breathingRainMistCanvas(calmFactor: Double) -> some View {
        let staticOnly = reduceMotion || UISnapshotLaunchConfig.isEnabled
        if staticOnly {
            drawBreathBackdropCanvas(phaseTime: 0, calmFactor: calmFactor)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                drawBreathBackdropCanvas(
                    phaseTime: context.date.timeIntervalSinceReferenceDate,
                    calmFactor: calmFactor
                )
            }
        }
    }

    private func drawBreathBackdropCanvas(phaseTime: TimeInterval, calmFactor: Double) -> some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            if emotion == .sad {
                for idx in 0..<10 {
                    let seed = Double(idx)
                    let speed = 26.0 * (0.4 + 0.6 * calmFactor)
                    let baseX = CGFloat((seed * 0.29 + 0.08).truncatingRemainder(dividingBy: 1.0)) * size.width
                    let rawY = (phaseTime * speed + seed * 19.0).truncatingRemainder(dividingBy: Double(size.height + 18.0))
                    let y = CGFloat(rawY) - 9.0
                    var drop = Path()
                    drop.move(to: CGPoint(x: baseX, y: y))
                    drop.addLine(to: CGPoint(x: baseX - 2.4, y: y + 8.5))
                    ctx.stroke(
                        drop,
                        with: .color(palette.mistTint.opacity((isDark ? 0.26 : 0.30) * calmFactor)),
                        style: StrokeStyle(lineWidth: 1.0, lineCap: .round)
                    )
                }
            } else {
                let drift = CGFloat(sin(phaseTime * 0.30) * 14.0)
                let center = CGPoint(x: size.width * 0.5 + drift, y: size.height * 0.52)
                let r = max(size.width * 0.44, 110)
                let peak = (isDark ? 0.14 : 0.24) * calmFactor
                let grad = Gradient(stops: [
                    .init(color: palette.mistTint.opacity(peak), location: 0.0),
                    .init(color: palette.mistTint.opacity(0.0), location: 1.0)
                ])
                ctx.fill(
                    Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r * 0.5, width: r * 2, height: r)),
                    with: .radialGradient(grad, center: center, startRadius: 0, endRadius: r)
                )
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: 舞台 C（开心 / 平静）：点一点，留住此刻暖光

    private var warmGlowRippleStageView: some View {
        let hasTapped = warmTapCount > 0
        let captionText = hasTapped
            ? "已点亮此刻微光（\(warmTapCount)）"
            : "点一点，留住此刻暖光"

        return ZStack {
            warmGlowCanvasView

            VStack(spacing: 6) {
                BotanicalMoodIconView(emotion: emotion, size: 32, showBackdrop: true)
                Text(captionText)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textPrimary.opacity(0.88))
            }
            .allowsHitTesting(false)
        }
        .frame(height: 156)
        .frame(maxWidth: .infinity)
        .background(palette.stageSurfaceBg)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(palette.border, lineWidth: 0.8)
        )
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onEnded { value in
                    let moved = hypot(value.translation.width, value.translation.height)
                    guard moved < 14 else { return }
                    triggerWarmGlowRipple(at: value.location)
                }
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(captionText)
    }

    private func triggerWarmGlowRipple(at point: CGPoint) {
        SensoryFeedbackService.shared.selection()
        let now = Date()
        warmTapCount += 1
        warmRipples.removeAll { now.timeIntervalSince($0.createdAt) > 1.3 }
        warmRipples.append(WarmGlowRipple(point: point, createdAt: now))
        if warmRipples.count > 6 {
            warmRipples.removeFirst(warmRipples.count - 6)
        }
    }

    @ViewBuilder
    private var warmGlowCanvasView: some View {
        let shouldAnimate = !reduceMotion && !UISnapshotLaunchConfig.isEnabled && !warmRipples.isEmpty
        if shouldAnimate {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                drawWarmRipplesCanvas(now: context.date)
            }
        } else {
            drawWarmRipplesCanvas(now: Date())
        }
    }

    private func drawWarmRipplesCanvas(now: Date) -> some View {
        Canvas { ctx, size in
            guard size.width > 0, size.height > 0 else { return }
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let baseR = max(size.width * 0.36, 95)
            let glowBoost = min(0.18, Double(warmTapCount) * 0.03)
            let ambientGrad = Gradient(stops: [
                .init(color: palette.warmRevealColor.opacity((isDark ? 0.18 : 0.26) + glowBoost), location: 0.0),
                .init(color: palette.warmRevealColor.opacity(0.0), location: 1.0)
            ])
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - baseR, y: center.y - baseR * 0.72, width: baseR * 2, height: baseR * 1.44)),
                with: .radialGradient(ambientGrad, center: center, startRadius: 0, endRadius: baseR)
            )

            for ripple in warmRipples {
                let age = now.timeIntervalSince(ripple.createdAt)
                guard age >= 0 && age <= 1.25 else { continue }
                let t = reduceMotion ? 0.45 : (age / 1.25)
                let eased = 1.0 - pow(1.0 - t, 2.4)
                let radius = CGFloat(14.0 + eased * 82.0)
                let alpha = (1.0 - t) * (isDark ? 0.55 : 0.65)
                let ringRect = CGRect(x: ripple.point.x - radius, y: ripple.point.y - radius, width: radius * 2, height: radius * 2)
                ctx.stroke(
                    Path(ellipseIn: ringRect),
                    with: .color(palette.warmRevealColor.opacity(alpha)),
                    style: StrokeStyle(lineWidth: CGFloat(2.0 * (1.0 - t * 0.6)))
                )
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - 层 4：底部极简双轻钮（盖枚章 + 记一笔）

    private var bottomDualActionsRow: some View {
        HStack(spacing: 10) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.presentEmotionWeatherCelebration(for: emotion)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "seal.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("盖枚章")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundColor(palette.primaryButtonForeground)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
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
                        .stroke(Color.white.opacity(isDark ? 0.22 : 0.34), lineWidth: 0.8)
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

            Button {
                SensoryFeedbackService.shared.lightTap()
                let targetEmotion = emotion
                appState.dismissEmotionWeatherCare()
                appState.openMoodReliefSheet(for: targetEmotion)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13, weight: .semibold))
                    Text("记一笔")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(palette.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(BotanicalTheme.surface.opacity(isDark ? 0.34 : 0.78))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(palette.border, lineWidth: 0.85))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        }
    }

    // MARK: - 真实自建珍珠急救锚点条（仅真实存在时显示，绝不造假）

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
    let stageSurfaceBg: Color
    let warmRevealColor: Color
    let accent: Color
    let badgeBg: Color
    let selectedPillBg: Color
    let selectedPillForeground: Color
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
                headerGlow: Color(hex: isDark ? 0xF2BA63 : 0xF4C56C),
                stageSurfaceBg: Color(hex: isDark ? 0x292114 : 0xFFFBF1).opacity(isDark ? 0.72 : 0.85),
                warmRevealColor: Color(hex: isDark ? 0xF2BA63 : 0xE5A033),
                accent: Color(hex: isDark ? 0xF2C26B : 0xA86A14),
                badgeBg: Color(hex: isDark ? 0x352916 : 0xF3E2BE),
                selectedPillBg: Color(hex: isDark ? 0x3C2E18 : 0xF2DEAF),
                selectedPillForeground: Color(hex: isDark ? 0xFFF3D6 : 0x6F4307),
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
                headerGlow: Color(hex: isDark ? 0x6EA9DE : 0x8EB8DB),
                stageSurfaceBg: Color(hex: isDark ? 0x1A2936 : 0xF7FAFD).opacity(isDark ? 0.74 : 0.85),
                warmRevealColor: Color(hex: isDark ? 0x8AC0EA : 0x4E8AC0),
                accent: Color(hex: isDark ? 0x99C0E0 : 0x2F5270),
                badgeBg: Color(hex: isDark ? 0x243647 : 0xD6E4F0),
                selectedPillBg: Color(hex: isDark ? 0x283E52 : 0xD4E3F0),
                selectedPillForeground: Color(hex: isDark ? 0xEAF3FB : 0x1E3D58),
                mistTint: Color(hex: isDark ? 0x9BC3E6 : 0x5B86A8),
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
                headerGlow: Color(hex: isDark ? 0x89B5A2 : 0x8EB9A5),
                stageSurfaceBg: Color(hex: isDark ? 0x16241D : 0xF8FBF9).opacity(isDark ? 0.76 : 0.86),
                warmRevealColor: Color(hex: isDark ? 0x9AC4B0 : 0x4F7564),
                accent: Color(hex: isDark ? 0x9AC4B0 : 0x3F5E50),
                badgeBg: Color(hex: isDark ? 0x1F3027 : 0xDFEBE4),
                selectedPillBg: Color(hex: isDark ? 0x22362C : 0xD9E8E0),
                selectedPillForeground: Color(hex: isDark ? 0xEBF5F0 : 0x284337),
                mistTint: Color(hex: isDark ? 0x8AC2A7 : 0x6A8C7C),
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
                headerGlow: Color(hex: isDark ? 0x7BC4C2 : 0x88B8A2),
                stageSurfaceBg: Color(hex: isDark ? 0x1B2B25 : 0xF7FBF9).opacity(isDark ? 0.74 : 0.86),
                warmRevealColor: Color(hex: isDark ? 0xF0C26E : 0xE2A642),
                accent: Color(hex: isDark ? 0x9BC7B3 : 0x2E5847),
                badgeBg: Color(hex: isDark ? 0x253831 : 0xD6E5DD),
                selectedPillBg: Color(hex: isDark ? 0x283F37 : 0xD3E5DB),
                selectedPillForeground: Color(hex: isDark ? 0xECF7F1 : 0x1C4233),
                mistTint: Color(hex: isDark ? 0xA3B4CC : 0x6F849E),
                highlightRim: Color(hex: isDark ? 0x9BC7B3 : 0xFFFFFF).opacity(isDark ? 0.26 : 0.78),
                border: Color(hex: isDark ? 0x76A690 : 0x345E4C).opacity(isDark ? 0.24 : 0.16),
                primaryButtonTop: BotanicalTheme.primaryLight,
                primaryButtonColor: BotanicalTheme.primary
            )
        case .calm:
            return EmotionWeatherPalette(
                topColor: Color(hex: isDark ? 0x14231B : 0xEFF6F0),
                bottomColor: Color(hex: isDark ? 0x0F1C15 : 0xE4EFE6),
                headerGlow: Color(hex: isDark ? 0x7CC49E : 0x78C89E),
                stageSurfaceBg: BotanicalTheme.surface.opacity(isDark ? 0.64 : 0.84),
                warmRevealColor: Color(hex: isDark ? 0x7CC49E : 0x3D8A65),
                accent: BotanicalTheme.primaryDark,
                badgeBg: BotanicalTheme.primarySoft,
                selectedPillBg: Color(hex: isDark ? 0x244032 : 0xD6EAD9),
                selectedPillForeground: Color(hex: isDark ? 0xECF8F1 : 0x144730),
                mistTint: Color(hex: isDark ? 0x8EDBB4 : 0xFFF9E6),
                highlightRim: Color(hex: isDark ? 0x8FDCB6 : 0xFFFFFF).opacity(isDark ? 0.30 : 0.80),
                border: BotanicalTheme.borderStrong,
                primaryButtonTop: BotanicalTheme.primaryLight,
                primaryButtonColor: BotanicalTheme.primary
            )
        }
    }
}
