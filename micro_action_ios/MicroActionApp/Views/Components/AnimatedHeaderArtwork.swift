import SwiftUI

// MARK: - 热启动/冷启动动画重播令牌

private struct HeaderReplayTokenKey: EnvironmentKey {
    static let defaultValue: Int = 0
}

extension EnvironmentValues {
    var headerReplayToken: Int {
        get { self[HeaderReplayTokenKey.self] }
        set { self[HeaderReplayTokenKey.self] = newValue }
    }
}

// MARK: - 顶部 Hero 时段画风与主题资源模型

/// 按早/午/晚时段自动轮换 3 套核心画风（无需手动切换）
enum HeroDayPeriod: String, CaseIterable {
    case morning // 05:00 - 11:59 日系手绘水彩绘本风
    case noon    // 12:00 - 17:59 扁平肌理噪点编辑风
    case evening // 18:00 - 04:59 细腻 3D 黏土柔光治愈风

    static func current(at date: Date = Date()) -> HeroDayPeriod {
        let hour = Calendar.current.component(.hour, from: date)
        if hour >= 5 && hour < 12 { return .morning }
        if hour >= 12 && hour < 18 { return .noon }
        return .evening
    }
}

enum HeroBannerTheme {
    case plan
    case habit
    case anchor

    func backgroundImageName(for period: HeroDayPeriod) -> String {
        switch (self, period) {
        case (.plan, .morning): return "IllustHeaderHeroMorning"
        case (.plan, .noon): return "IllustHeaderHeroNoon"
        case (.plan, .evening): return "IllustHeaderHeroEvening"
        case (.habit, .morning): return "IllustHeaderHabitMorning"
        case (.habit, .noon): return "IllustHeaderHabitNoon"
        case (.habit, .evening): return "IllustHeaderHabitEvening"
        case (.anchor, .morning): return "IllustHeaderAnchorMorning"
        case (.anchor, .noon): return "IllustHeaderAnchorNoon"
        case (.anchor, .evening): return "IllustHeaderAnchorEvening"
        }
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

    var mascotBaseOffsetY: CGFloat {
        switch self {
        case .plan: return 4
        case .habit: return 2
        case .anchor: return 4
        }
    }
}

// MARK: - 1. 共享高定手绘插画横幅外壳（三时段画风自动切换 + 独立小芽 4 帧关键帧动画 + 氛围粒子 + 轻点惊喜互动）

struct EditorialHeaderBannerShell<LeftContent: View, Artwork: View>: View {
    let backgroundImageName: String
    var theme: HeroBannerTheme? = nil
    let borderColor: Color
    let shadowColor: Color
    @ViewBuilder let leftContent: (_ entered: Bool) -> LeftContent
    @ViewBuilder let artwork: (_ pulseTick: Int, _ entered: Bool) -> Artwork
    var onTapBanner: () -> Void

    @Environment(\.headerReplayToken) private var headerReplayToken
    @State private var entered: Bool = false
    @State private var tapPulseTick: Int = 0
    @State private var mascotCheerTick: Int = 0
    @State private var isPressed: Bool = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let period = HeroDayPeriod.current(at: context.date)
            let resolvedBgName = theme?.backgroundImageName(for: period) ?? backgroundImageName

            ZStack(alignment: .trailing) {
                // 1. 三时段自动切换的高定场景横幅底图
                Image(resolvedBgName)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 104)
                    .clipped()
                    .id(resolvedBgName)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.45), value: resolvedBgName)

                // 2. 右侧氛围光效粒子层（星尘 / 水波露珠 / 星轨）
                artwork(tapPulseTick, entered)
                    .frame(width: 152, height: 104)
                    .clipped()
                    .allowsHitTesting(false)

                // 3. 右侧独立透明小芽 4 帧手绘关键帧循环 + 惊喜弹跳互动
                if let activeTheme = theme {
                    HeroMascotKeyframeStage(
                        theme: activeTheme,
                        entered: entered,
                        cheerTick: mascotCheerTick
                    )
                    .frame(width: 112, height: 104)
                    .padding(.trailing, 8)
                    .allowsHitTesting(false)
                }

                // 4. 左侧完全自定义的专属业务内容区
                HStack(spacing: 0) {
                    leftContent(entered)
                        .padding(.leading, 16)
                        .padding(.trailing, 118)

                    Spacer(minLength: 0)
                }
            }
            .frame(height: 104)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(borderColor, lineWidth: 1.0)
            )
            .shadow(color: shadowColor, radius: 6, y: 2.5)
            .scaleEffect(isPressed ? 0.985 : 1.0)
            .onAppear {
                if !entered {
                    entered = true
                }
            }
            .onChange(of: headerReplayToken) { _ in
                tapPulseTick += 1
            }
            .onTapGesture {
                SensoryFeedbackService.shared.lightTap()
                withAnimation(.spring(response: 0.22, dampingFraction: 0.68)) {
                    isPressed = true
                    tapPulseTick += 1
                    mascotCheerTick += 1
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
}

// MARK: - 1.5 独立透明小芽 8 帧高流畅连续关键帧 + 60fps 物理呼吸微动与轻点欢呼冲刺

private struct HeroMascotKeyframeStage: View {
    let theme: HeroBannerTheme
    let entered: Bool
    let cheerTick: Int

    @State private var isCheering: Bool = false
    @State private var cheerBounce: Bool = false
    @State private var burstOut: Bool = false
    @State private var cheerStartTime: TimeInterval = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
            let now = context.date.timeIntervalSinceReferenceDate
            let frames = theme.mascotKeyframes
            let count = frames.count

            // 平时 0.22s/帧（约 4.5fps 治愈绘本节奏）；轻点欢呼时加速到 0.11s/帧（约 9fps 冲刺播完一轮）
            let frameIndex: Int = {
                if isCheering {
                    let elapsed = max(0, now - cheerStartTime)
                    let fastIdx = Int(elapsed / 0.11)
                    return (3 + fastIdx) % count
                } else {
                    return abs(Int(now / 0.22)) % count
                }
            }()

            // 连续高频物理呼吸与微倾摆动，让帧与帧之间如丝般顺滑连贯
            let breathY = CGFloat(sin(now * 2.5)) * 2.6
            let swayDeg = sin(now * 1.7) * 2.2
            let squashX: CGFloat = cheerBounce ? 1.12 : (1.0 + CGFloat(cos(now * 2.5)) * 0.018)
            let squashY: CGFloat = cheerBounce ? 1.14 : (1.0 - CGFloat(cos(now * 2.5)) * 0.018)

            ZStack {
                // 轻点惊喜柔光爆发环 + 6 颗星芒粒子
                if burstOut || isCheering {
                    Circle()
                        .stroke(theme.sparkleAccentColor.opacity(burstOut ? 0.0 : 0.58), lineWidth: 1.8)
                        .frame(width: burstOut ? 88 : 24, height: burstOut ? 88 : 24)
                        .offset(y: -4)

                    ForEach(0..<6, id: \.self) { idx in
                        let angle = Double(idx) * 60.0 + 18.0
                        let rad = angle * .pi / 180.0
                        let radius: CGFloat = burstOut ? 44 : 10
                        FourPointStarShape()
                            .fill(theme.sparkleAccentColor.opacity(burstOut ? 0.0 : 0.92))
                            .frame(width: idx % 2 == 0 ? 8.5 : 6.0, height: idx % 2 == 0 ? 8.5 : 6.0)
                            .offset(
                                x: cos(rad) * radius,
                                y: sin(rad) * radius - 6
                            )
                    }
                }

                // 8 帧预加载零闪烁 ZStack，彻底消除纹理切帧顿挫
                ZStack {
                    ForEach(0..<count, id: \.self) { idx in
                        Image(frames[idx])
                            .resizable()
                            .scaledToFit()
                            .opacity(idx == frameIndex ? 1.0 : 0.0)
                    }
                }
                .frame(width: 94, height: 94)
                .shadow(color: Color.black.opacity(0.08), radius: 5, y: 3)
                .scaleEffect(
                    x: entered ? squashX : 0.72,
                    y: entered ? squashY : 0.72
                )
                .rotationEffect(.degrees(cheerBounce ? -5.5 : swayDeg))
                .offset(
                    y: theme.mascotBaseOffsetY + breathY + (cheerBounce ? -9 : 0)
                )
                .opacity(entered ? 1.0 : 0.0)
                .animation(.spring(response: 0.28, dampingFraction: 0.50), value: cheerBounce)
            }
        }
        .onChange(of: cheerTick) { _ in
            cheerStartTime = Date().timeIntervalSinceReferenceDate
            isCheering = true
            burstOut = false
            withAnimation(.spring(response: 0.22, dampingFraction: 0.48)) {
                cheerBounce = true
            }
            withAnimation(.easeOut(duration: 0.60)) {
                burstOut = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.62)) {
                    cheerBounce = false
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.92) {
                isCheering = false
            }
        }
    }
}

// MARK: - 2. 愿望页细节微动画叠加层（柔和星芒脉冲 + 漂浮星尘）

struct PlanStarryCanopyArtwork: View {
    let pulseTick: Int
    let entered: Bool

    @State private var twinkle: Bool = false
    @State private var floatPhase: Bool = false
    @State private var burstRipple: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color(hex: 0xF59E0B).opacity(twinkle ? 0.30 : 0.10), lineWidth: 1.1)
                .frame(width: twinkle ? 38 : 28, height: twinkle ? 38 : 28)
                .offset(x: -10, y: -14)
                .scaleEffect(entered ? 1.0 : 0.4)
                .opacity(entered ? 1.0 : 0.0)
                .animation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true), value: twinkle)

            Circle()
                .stroke(Color(hex: 0xFBBF24).opacity(burstRipple ? 0.0 : 0.45), lineWidth: 1.5)
                .frame(width: burstRipple ? 62 : 20, height: burstRipple ? 62 : 20)
                .offset(x: -10, y: -14)

            FourPointStarShape()
                .fill(Color(hex: 0xF59E0B).opacity(twinkle ? 0.82 : 0.34))
                .frame(width: 9, height: 9)
                .offset(x: -36, y: floatPhase ? -24 : -17)
                .scaleEffect(entered ? (twinkle ? 1.15 : 0.85) : 0.1)
                .opacity(entered ? 1.0 : 0.0)
                .animation(.spring(response: 0.44, dampingFraction: 0.68).delay(0.16), value: entered)
                .animation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true), value: twinkle)
                .animation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true), value: floatPhase)

            FourPointStarShape()
                .fill(Color(hex: 0x52B788).opacity(twinkle ? 0.45 : 0.80))
                .frame(width: 7.5, height: 7.5)
                .offset(x: 42, y: floatPhase ? -28 : -21)
                .scaleEffect(entered ? (twinkle ? 0.88 : 1.14) : 0.1)
                .opacity(entered ? 1.0 : 0.0)
                .animation(.spring(response: 0.44, dampingFraction: 0.68).delay(0.22), value: entered)
                .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: floatPhase)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) {
                twinkle = true
                floatPhase = true
            }
        }
        .onChange(of: pulseTick) { _ in
            burstRipple = false
            withAnimation(.easeOut(duration: 0.55)) {
                burstRipple = true
            }
        }
    }
}

// MARK: - 3. 习惯页细节微动画叠加层（向外扩散的水波光环 + 晶莹露珠闪烁）

struct HabitRippleSproutArtwork: View {
    let pulseTick: Int
    let entered: Bool

    @State private var rippleExpand: Bool = false
    @State private var dewGlow: Bool = false
    @State private var tapWave: Bool = false

    var body: some View {
        ZStack {
            Ellipse()
                .stroke(Color.white.opacity(rippleExpand ? 0.0 : 0.58), lineWidth: 1.3)
                .frame(width: rippleExpand ? 92 : 34, height: rippleExpand ? 24 : 9)
                .offset(x: 12, y: 30)
                .opacity(entered ? 1.0 : 0.0)
                .animation(.easeOut(duration: 2.8).repeatForever(autoreverses: false), value: rippleExpand)

            Ellipse()
                .stroke(Color(hex: 0x34D399).opacity(rippleExpand ? 0.0 : 0.36), lineWidth: 1.1)
                .frame(width: rippleExpand ? 76 : 26, height: rippleExpand ? 20 : 7)
                .offset(x: 12, y: 30)
                .opacity(entered ? 1.0 : 0.0)
                .animation(.easeOut(duration: 2.8).delay(1.3).repeatForever(autoreverses: false), value: rippleExpand)

            Ellipse()
                .stroke(Color.white.opacity(tapWave ? 0.0 : 0.72), lineWidth: 1.6)
                .frame(width: tapWave ? 100 : 28, height: tapWave ? 28 : 8)
                .offset(x: 12, y: 30)

            Circle()
                .fill(Color.white.opacity(dewGlow ? 0.88 : 0.28))
                .frame(width: 5.5, height: 5.5)
                .blur(radius: 0.6)
                .offset(x: -34, y: dewGlow ? -16 : -10)
                .scaleEffect(entered ? (dewGlow ? 1.2 : 0.8) : 0.1)
                .opacity(entered ? 1.0 : 0.0)
                .animation(.spring(response: 0.44, dampingFraction: 0.70).delay(0.18), value: entered)
                .animation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true), value: dewGlow)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) {
                rippleExpand = true
                dewGlow = true
            }
        }
        .onChange(of: pulseTick) { _ in
            tapWave = false
            withAnimation(.easeOut(duration: 0.60)) {
                tapWave = true
            }
        }
    }
}

// MARK: - 4. 锚点页细节微动画叠加层（金色星轨公转 + 暖光脉动）

struct AnchorOrbitClockArtwork: View {
    let pulseTick: Int
    let entered: Bool

    @State private var orbitAngle: Double = 0
    @State private var glowPulse: Bool = false

    var body: some View {
        ZStack {
            ZStack {
                Circle()
                    .fill(Color(hex: 0xF59E0B).opacity(0.84))
                    .frame(width: 5.5, height: 5.5)
                    .shadow(color: Color(hex: 0xF59E0B).opacity(0.65), radius: 3)
                    .offset(y: -36)

                Circle()
                    .fill(Color.white.opacity(0.80))
                    .frame(width: 4, height: 4)
                    .offset(y: 36)
            }
            .offset(x: 10, y: 2)
            .rotationEffect(.degrees(entered ? orbitAngle : -45))
            .opacity(entered ? 1.0 : 0.0)
            .animation(.spring(response: 0.56, dampingFraction: 0.78).delay(0.10), value: entered)

            Circle()
                .stroke(Color(hex: 0xFBBF24).opacity(glowPulse ? 0.34 : 0.10), lineWidth: 1.2)
                .frame(width: glowPulse ? 58 : 48, height: glowPulse ? 58 : 48)
                .offset(x: 10, y: 2)
                .scaleEffect(entered ? 1.0 : 0.6)
                .opacity(entered ? 1.0 : 0.0)
                .animation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true), value: glowPulse)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) {
                glowPulse = true
                withAnimation(.linear(duration: 26).repeatForever(autoreverses: false)) {
                    orbitAngle = 360
                }
            }
        }
        .onChange(of: pulseTick) { _ in
            withAnimation(.spring(response: 0.45, dampingFraction: 0.68)) {
                orbitAngle += 72
            }
        }
    }
}

// MARK: - 矢量形状辅助

private struct FourPointStarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width * 0.5
        let ry = rect.height * 0.5
        let inner = min(rx, ry) * 0.26

        var p = Path()
        p.move(to: CGPoint(x: cx, y: cy - ry))
        p.addQuadCurve(to: CGPoint(x: cx + rx, y: cy), control: CGPoint(x: cx + inner, y: cy - inner))
        p.addQuadCurve(to: CGPoint(x: cx, y: cy + ry), control: CGPoint(x: cx + inner, y: cy + inner))
        p.addQuadCurve(to: CGPoint(x: cx - rx, y: cy), control: CGPoint(x: cx - inner, y: cy + inner))
        p.addQuadCurve(to: CGPoint(x: cx, y: cy - ry), control: CGPoint(x: cx - inner, y: cy - inner))
        p.closeSubpath()
        return p
    }
}
