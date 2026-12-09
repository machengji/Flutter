import SwiftUI

// MARK: - 热启动/冷启动动画重播令牌

private struct HeaderReplayTokenKey: EnvironmentKey {
    static let defaultValue: Int = 0
}

private struct ActiveHeroThemeKey: EnvironmentKey {
    static let defaultValue: HeroBannerTheme? = nil
}

extension EnvironmentValues {
    var headerReplayToken: Int {
        get { self[HeaderReplayTokenKey.self] }
        set { self[HeaderReplayTokenKey.self] = newValue }
    }

    var activeHeroTheme: HeroBannerTheme? {
        get { self[ActiveHeroThemeKey.self] }
        set { self[ActiveHeroThemeKey.self] = newValue }
    }
}

// MARK: - 顶部 Hero 时段画风与主题资源模型

/// 按早/午/晚时段自动轮换 3 套同源日系水彩绘本光影（早·清透晨露 / 午·明媚晴空 / 晚·暖金暮色）
enum HeroDayPeriod: String, CaseIterable {
    case morning // 05:00 - 11:59 清透晨露水彩
    case noon    // 12:00 - 17:59 明媚晴空水彩
    case evening // 18:00 - 04:59 暖金暮色水彩

    static func current(at date: Date = Date()) -> HeroDayPeriod {
        let hour = Calendar.current.component(.hour, from: date)
        if hour >= 5 && hour < 12 { return .morning }
        if hour >= 12 && hour < 18 { return .noon }
        return .evening
    }

    /// 角色环境色温柔和染色（让小芽自然吸收当前时段的晨光/晴空/暮色）
    var mascotAmbientMultiply: Color {
        switch self {
        case .morning: return Color(hex: 0xF7FFF9)
        case .noon: return Color(hex: 0xFFFDF5)
        case .evening: return Color(hex: 0xFFF1DD)
        }
    }

    var rimGlowColor: Color {
        switch self {
        case .morning: return Color(hex: 0xE6FFF2)
        case .noon: return Color(hex: 0xFFF6D6)
        case .evening: return Color(hex: 0xFFD99E)
        }
    }

    var shaderBlendValue: Float {
        switch self {
        case .morning: return 0.0
        case .noon: return 1.0
        case .evening: return 2.0
        }
    }
}

enum HeroBannerTheme: Equatable {
    case plan
    case habit
    case anchor

    var spatialImageName: String {
        switch self {
        case .plan: return "HeroSpatialPlan"
        case .habit: return "HeroSpatialHabit"
        case .anchor: return "HeroSpatialAnchor"
        }
    }

    var depthMapImageName: String {
        switch self {
        case .plan: return "HeroDepthPlan"
        case .habit: return "HeroDepthHabit"
        case .anchor: return "HeroDepthAnchor"
        }
    }

    /// 每个时段提供 2 套不同意境的同源日系水彩画面（共 3×6 = 18 幅）
    func backgroundVariants(for period: HeroDayPeriod) -> [String] {
        switch (self, period) {
        case (.plan, .morning): return ["IllustHeaderHeroMorning", "IllustHeaderHeroMorning2"]
        case (.plan, .noon): return ["IllustHeaderHeroNoon", "IllustHeaderHeroNoon2"]
        case (.plan, .evening): return ["IllustHeaderHeroEvening", "IllustHeaderHeroEvening2"]
        case (.habit, .morning): return ["IllustHeaderHabitMorning", "IllustHeaderHabitMorning2"]
        case (.habit, .noon): return ["IllustHeaderHabitNoon", "IllustHeaderHabitNoon2"]
        case (.habit, .evening): return ["IllustHeaderHabitEvening", "IllustHeaderHabitEvening2"]
        case (.anchor, .morning): return ["IllustHeaderAnchorMorning", "IllustHeaderAnchorMorning2"]
        case (.anchor, .noon): return ["IllustHeaderAnchorNoon", "IllustHeaderAnchorNoon2"]
        case (.anchor, .evening): return ["IllustHeaderAnchorEvening", "IllustHeaderAnchorEvening2"]
        }
    }

    func backgroundImageName(for period: HeroDayPeriod, at date: Date = Date(), manualOffset: Int = 0) -> String {
        let variants = backgroundVariants(for: period)
        let dayIndex = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 0
        let idx = abs(dayIndex + manualOffset) % variants.count
        return variants[idx]
    }

    var mascotKeyframes: [String] {
        switch self {
        case .plan:
            return (1...8).map { "HeroMascotPlanF\($0)" }
        case .habit:
            return (1...8).map { "HeroMascotHabitF\($0)" }
        case .anchor:
            return (1...8).map { "HeroMascotAnchorF\($0)" }
        }
    }

    var sparkleAccentColor: Color {
        switch self {
        case .plan: return Color(hex: 0xF59E0B)
        case .habit: return Color(hex: 0x34D399)
        case .anchor: return Color(hex: 0xE59A3C)
        }
    }

    var groundShadowColor: Color {
        switch self {
        case .plan: return Color(hex: 0x2F5E45)
        case .habit: return Color(hex: 0x267368)
        case .anchor: return Color(hex: 0x9C6330)
        }
    }

    var mascotBaseOffsetY: CGFloat {
        switch self {
        case .plan: return 7
        case .habit: return 6
        case .anchor: return 7
        }
    }
}

// MARK: - 1. 共享高定手绘插画横幅外壳（三时段画风自动切换 + 触发式单轮 8 帧关键帧 + 单次氛围微动，平时静谧定格）

struct EditorialHeaderBannerShell<LeftContent: View, Artwork: View>: View {
    let backgroundImageName: String
    var theme: HeroBannerTheme? = nil
    let borderColor: Color
    let shadowColor: Color
    @ViewBuilder let leftContent: (_ entered: Bool) -> LeftContent
    @ViewBuilder let artwork: (_ pulseTick: Int, _ entered: Bool) -> Artwork
    var onTapBanner: () -> Void

    @Environment(\.headerReplayToken) private var headerReplayToken
    @Environment(\.activeHeroTheme) private var activeHeroTheme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared
    @State private var entered: Bool = false
    @State private var tapPulseTick: Int = 0
    @State private var lightSweepPhase: Double = 0.0
    @State private var isMotionRetained: Bool = false
    @State private var isPressed: Bool = false

    private var isActiveBanner: Bool {
        activeHeroTheme == nil || activeHeroTheme == theme
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let period = HeroDayPeriod.current(at: context.date)
            let resolvedBgName = theme?.spatialImageName ?? backgroundImageName
            let depthName = theme?.depthMapImageName
            let effectiveTilt = (isActiveBanner && !reduceMotion) ? motionService.tilt : .zero

            ZStack(alignment: .trailing) {
                // 1. 博物微距空间摄影底图 + 单图深度图视差 & Metal 实时早午晚日光（右侧静物主体，左侧干净留白）
                Image(resolvedBgName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(height: 108)
                    .clipped()
                    .spatialHeroParallaxAndLight(
                        depthMapName: depthName,
                        tilt: effectiveTilt,
                        periodBlend: period.shaderBlendValue,
                        lightPhase: Float(lightSweepPhase),
                        enabled: !reduceMotion
                    )
                    .overlay(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color(hex: 0x0A1510).opacity(0.76), Color(hex: 0x0A1510).opacity(0.46)]
                                : [Color.white.opacity(0.24), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )

                // 2. 右侧微弱高光氛围层（轻点时绽放一次克制涟漪光环）
                artwork(tapPulseTick, entered)
                    .frame(width: 152, height: 108)
                    .clipped()
                    .allowsHitTesting(false)

                // 3. 左侧业务文案与核心仪表区（预留右侧 118pt 给静物微距主角呼吸）
                HStack(spacing: 0) {
                    leftContent(entered)
                        .padding(.leading, 16)
                        .padding(.trailing, 118)

                    Spacer(minLength: 0)
                }
            }
            .frame(height: 108)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(colorScheme == .dark ? BotanicalTheme.border.opacity(0.85) : borderColor, lineWidth: 0.9)
            )
            .shadow(color: colorScheme == .dark ? BotanicalTheme.shadowLight : shadowColor, radius: 6, y: 2.5)
            .scaleEffect(reduceMotion ? 1.0 : (isPressed ? 0.985 : 1.0))
            .onAppear {
                if !entered {
                    entered = true
                }
                syncMotionRetention()
                if isActiveBanner {
                    tapPulseTick += 1
                }
            }
            .onDisappear {
                releaseMotionIfNeeded()
            }
            .onChange(of: activeHeroTheme) { _ in
                syncMotionRetention()
                if isActiveBanner {
                    tapPulseTick += 1
                }
            }
            .onChange(of: reduceMotion) { _ in
                syncMotionRetention()
            }
            .onChange(of: headerReplayToken) { _ in
                if isActiveBanner {
                    tapPulseTick += 1
                    if !reduceMotion {
                        withAnimation(.easeInOut(duration: 1.1)) {
                            lightSweepPhase += .pi * 0.45
                        }
                    }
                }
            }
            .onTapGesture {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.spring(response: 0.22, dampingFraction: 0.68)) {
                    isPressed = true
                    tapPulseTick += 1
                }
                if !reduceMotion {
                    withAnimation(.easeInOut(duration: 1.1)) {
                        lightSweepPhase += .pi * 0.65
                    }
                }
                onTapBanner()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                        isPressed = false
                    }
                }
            }
        }
    }

    private func syncMotionRetention() {
        let shouldRetain = isActiveBanner && !reduceMotion
        if shouldRetain && !isMotionRetained {
            isMotionRetained = true
            motionService.retain()
        } else if !shouldRetain && isMotionRetained {
            releaseMotionIfNeeded()
        }
    }

    private func releaseMotionIfNeeded() {
        if isMotionRetained {
            isMotionRetained = false
            motionService.release()
        }
    }
}

private extension View {
    @ViewBuilder
    func spatialHeroParallaxAndLight(
        depthMapName: String?,
        tilt: CGSize,
        periodBlend: Float,
        lightPhase: Float,
        enabled: Bool
    ) -> some View {
        if #available(iOS 17.0, *), enabled, let depthMapName {
            self.visualEffect { content, proxy in
                content.layerEffect(
                    ShaderLibrary.spatialDepthParallaxAndLight(
                        .float2(Float(proxy.size.width), Float(proxy.size.height)),
                        .float2(Float(tilt.width), Float(tilt.height)),
                        .float(periodBlend),
                        .float(lightPhase),
                        .image(Image(depthMapName))
                    ),
                    maxSampleOffset: CGSize(width: 14, height: 14)
                )
            }
        } else {
            self
        }
    }
}

// MARK: - 1.5 独立透明小芽 8 帧触发式单轮播放（平时完全静止定格在第 1 帧，0 持续耗电）

private struct HeroMascotKeyframeStage: View {
    let theme: HeroBannerTheme
    let period: HeroDayPeriod
    let entered: Bool
    let playTick: Int
    let cheerTick: Int

    @State private var isPlaying: Bool = false
    @State private var playStartTime: TimeInterval = 0
    @State private var playToken: Int = 0
    @State private var isFastCheer: Bool = false
    @State private var cheerBounce: Bool = false
    @State private var burstOut: Bool = false

    private let normalFrameDuration: TimeInterval = 0.20
    private let cheerFrameDuration: TimeInterval = 0.14

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isPlaying)) { context in
            let now = context.date.timeIntervalSinceReferenceDate
            let frames = theme.mascotKeyframes
            let count = frames.count
            let elapsed = isPlaying ? max(0.0, now - playStartTime) : 0.0
            let stepDuration = isFastCheer ? cheerFrameDuration : normalFrameDuration
            let totalDuration = stepDuration * Double(count)

            // 播完 1 整轮 8 帧后立即回到并定格在第 0 帧（第 1 帧静谧待机态）
            let frameIndex: Int = {
                guard isPlaying else { return 0 }
                let raw = Int(elapsed / stepDuration)
                return raw < count ? raw : 0
            }()

            // 仅在播放这一轮期间叠加柔和的单次呼吸起伏，静止后完全归零不晃动
            let progress = isPlaying ? min(1.0, elapsed / max(totalDuration, 0.01)) : 0.0
            let envelope = isPlaying ? sin(progress * .pi) : 0.0
            let breathY = isPlaying ? CGFloat(-sin(progress * .pi * 2.0)) * 3.2 * CGFloat(envelope) : 0.0
            let swayDeg = isPlaying ? sin(progress * .pi * 2.0) * 2.6 * envelope : 0.0
            let squashX: CGFloat = cheerBounce ? 1.11 : (1.0 + CGFloat(envelope) * 0.025)
            let squashY: CGFloat = cheerBounce ? 1.13 : (1.0 - CGFloat(envelope) * 0.018)

            ZStack {
                // 轻点惊喜柔光爆发环 + 6 颗星芒粒子（单次扩散后彻底隐藏）
                if burstOut || cheerBounce {
                    Circle()
                        .stroke(theme.sparkleAccentColor.opacity(burstOut ? 0.0 : 0.56), lineWidth: 1.8)
                        .frame(width: burstOut ? 86 : 24, height: burstOut ? 86 : 24)
                        .offset(y: -4)

                    ForEach(0..<6, id: \.self) { idx in
                        let angle = Double(idx) * 60.0 + 18.0
                        let rad = angle * .pi / 180.0
                        let radius: CGFloat = burstOut ? 44 : 10
                        Circle()
                            .fill(theme.sparkleAccentColor.opacity(burstOut ? 0.0 : 0.90))
                            .frame(width: idx % 2 == 0 ? 6.5 : 5.0, height: idx % 2 == 0 ? 6.5 : 5.0)
                            .offset(
                                x: cos(rad) * radius,
                                y: sin(rad) * radius - 6
                            )
                    }
                }

                // 脚底动态水彩接触地影（随小芽起跳自动缩小变淡，彻底消除“悬浮贴纸感”）
                let liftAmount = max(0.0, Double(-(breathY + (cheerBounce ? -8.0 : 0.0))))
                let shadowScale = max(0.62, 1.0 - liftAmount * 0.032)
                let shadowOpacity = max(0.10, 0.24 - liftAmount * 0.012)

                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                theme.groundShadowColor.opacity(shadowOpacity),
                                theme.groundShadowColor.opacity(shadowOpacity * 0.45),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: 26
                        )
                    )
                    .frame(width: 52, height: 13)
                    .blur(radius: 2.2)
                    .scaleEffect(x: entered ? shadowScale : 0.5, y: entered ? shadowScale : 0.5)
                    .offset(y: theme.mascotBaseOffsetY + 32)
                    .opacity(entered ? 1.0 : 0.0)
                    .animation(.spring(response: 0.28, dampingFraction: 0.62), value: cheerBounce)

                // 8 帧预加载零闪烁 ZStack（78×78 黄金比例 + 时段环境色温柔光融合）
                ZStack {
                    ForEach(0..<count, id: \.self) { idx in
                        Image(frames[idx])
                            .resizable()
                            .scaledToFit()
                            .opacity(idx == frameIndex ? 1.0 : 0.0)
                    }
                }
                .frame(width: 78, height: 78)
                .colorMultiply(period.mascotAmbientMultiply)
                .shadow(color: period.rimGlowColor.opacity(0.45), radius: 3.5, y: -1)
                .scaleEffect(
                    x: entered ? squashX : 0.78,
                    y: entered ? squashY : 0.78
                )
                .rotationEffect(.degrees(cheerBounce ? -5.0 : swayDeg))
                .offset(
                    y: theme.mascotBaseOffsetY + breathY + (cheerBounce ? -8 : 0)
                )
                .opacity(entered ? 1.0 : 0.0)
                .animation(.spring(response: 0.28, dampingFraction: 0.52), value: cheerBounce)
            }
        }
        .onChange(of: playTick) { _ in
            startSingleCycle(fast: false)
        }
        .onChange(of: cheerTick) { _ in
            startSingleCycle(fast: true)
            burstOut = false
            withAnimation(.spring(response: 0.22, dampingFraction: 0.50)) {
                cheerBounce = true
            }
            withAnimation(.easeOut(duration: 0.58)) {
                burstOut = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.64)) {
                    cheerBounce = false
                }
            }
        }
    }

    private func startSingleCycle(fast: Bool) {
        playToken += 1
        let currentToken = playToken
        isFastCheer = fast
        playStartTime = Date().timeIntervalSinceReferenceDate
        isPlaying = true

        let stepDuration = fast ? cheerFrameDuration : normalFrameDuration
        let totalTime = stepDuration * Double(theme.mascotKeyframes.count) + 0.08
        DispatchQueue.main.asyncAfter(deadline: .now() + totalTime) {
            if playToken == currentToken {
                isPlaying = false
                isFastCheer = false
                burstOut = false
            }
        }
    }
}

// MARK: - 2. 愿望页触发式氛围光效层（单次星芒绽放后静止）

struct PlanStarryCanopyArtwork: View {
    let pulseTick: Int
    let entered: Bool

    @State private var burstRipple: Bool = true
    @State private var starPop: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color(hex: 0xFBBF24).opacity(burstRipple ? 0.0 : 0.45), lineWidth: 1.4)
                .frame(width: burstRipple ? 64 : 20, height: burstRipple ? 64 : 20)
                .offset(x: -10, y: -14)

            Circle()
                .fill(Color(hex: 0xF59E0B).opacity(starPop ? 0.85 : 0.52))
                .frame(width: 7, height: 7)
                .offset(x: -36, y: starPop ? -24 : -19)
                .scaleEffect(entered ? (starPop ? 1.18 : 1.0) : 0.1)
                .opacity(entered ? 1.0 : 0.0)

            Circle()
                .fill(Color(hex: 0x52B788).opacity(starPop ? 0.82 : 0.48))
                .frame(width: 6, height: 6)
                .offset(x: 42, y: starPop ? -27 : -22)
                .scaleEffect(entered ? (starPop ? 1.16 : 1.0) : 0.1)
                .opacity(entered ? 1.0 : 0.0)
        }
        .onChange(of: pulseTick) { _ in
            triggerOnce()
        }
    }

    private func triggerOnce() {
        burstRipple = false
        withAnimation(.easeOut(duration: 0.65)) {
            burstRipple = true
        }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.62)) {
            starPop = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            withAnimation(.easeOut(duration: 0.40)) {
                starPop = false
            }
        }
    }
}

// MARK: - 3. 习惯页触发式氛围光效层（单次水波涟漪扩散后静止）

struct HabitRippleSproutArtwork: View {
    let pulseTick: Int
    let entered: Bool

    @State private var tapWave: Bool = true
    @State private var dewPop: Bool = false

    var body: some View {
        ZStack {
            Ellipse()
                .stroke(Color.white.opacity(tapWave ? 0.0 : 0.70), lineWidth: 1.5)
                .frame(width: tapWave ? 96 : 26, height: tapWave ? 26 : 8)
                .offset(x: 12, y: 30)

            Ellipse()
                .stroke(Color(hex: 0x34D399).opacity(tapWave ? 0.0 : 0.38), lineWidth: 1.1)
                .frame(width: tapWave ? 76 : 22, height: tapWave ? 20 : 6)
                .offset(x: 12, y: 30)

            Circle()
                .fill(Color.white.opacity(dewPop ? 0.90 : 0.45))
                .frame(width: 5.5, height: 5.5)
                .blur(radius: 0.5)
                .offset(x: -34, y: dewPop ? -16 : -12)
                .scaleEffect(entered ? (dewPop ? 1.22 : 1.0) : 0.1)
                .opacity(entered ? 1.0 : 0.0)
        }
        .onChange(of: pulseTick) { _ in
            triggerOnce()
        }
    }

    private func triggerOnce() {
        tapWave = false
        withAnimation(.easeOut(duration: 0.72)) {
            tapWave = true
        }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.65)) {
            dewPop = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.52) {
            withAnimation(.easeOut(duration: 0.38)) {
                dewPop = false
            }
        }
    }
}

// MARK: - 4. 锚点页触发式氛围光效层（单次星轨轻转后静止）

struct AnchorOrbitClockArtwork: View {
    let pulseTick: Int
    let entered: Bool

    @State private var orbitAngle: Double = 0
    @State private var glowPop: Bool = false

    var body: some View {
        ZStack {
            ZStack {
                Circle()
                    .fill(Color(hex: 0xF59E0B).opacity(0.84))
                    .frame(width: 5.5, height: 5.5)
                    .shadow(color: Color(hex: 0xF59E0B).opacity(0.55), radius: 3)
                    .offset(y: -36)

                Circle()
                    .fill(Color.white.opacity(0.80))
                    .frame(width: 4, height: 4)
                    .offset(y: 36)
            }
            .offset(x: 10, y: 2)
            .rotationEffect(.degrees(entered ? orbitAngle : -35))
            .opacity(entered ? 1.0 : 0.0)

            Circle()
                .stroke(Color(hex: 0xFBBF24).opacity(glowPop ? 0.36 : 0.14), lineWidth: 1.2)
                .frame(width: glowPop ? 58 : 50, height: glowPop ? 58 : 50)
                .offset(x: 10, y: 2)
                .scaleEffect(entered ? 1.0 : 0.7)
                .opacity(entered ? 1.0 : 0.0)
        }
        .onChange(of: pulseTick) { _ in
            withAnimation(.spring(response: 0.75, dampingFraction: 0.74)) {
                orbitAngle += 90
                glowPop = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
                withAnimation(.easeOut(duration: 0.38)) {
                    glowPop = false
                }
            }
        }
    }
}
