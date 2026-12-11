import SwiftUI

/// 12 套高清透明小圆雀表情动作帧
enum CanopyBirdPose: String, CaseIterable, Equatable, Sendable {
    case cheer = "CanopyBirdCheer"
    case clap = "CanopyBirdClap"
    case tea = "CanopyBirdTea"
    case nap = "CanopyBirdNap"
    case stamp = "CanopyBirdStamp"
    case celebrateL3 = "CanopyBirdCelebrateL3"
    case curious = "CanopyBirdCurious"
    case blush = "CanopyBirdBlush"
    case sing = "CanopyBirdSing"
    case fortune = "CanopyBirdFortune"
    case tickle = "CanopyBirdTickle"
    case breathe = "CanopyBirdBreathe"

    var assetName: String { rawValue }

    /// 睁眼圆瞳姿势的精确左右瞳孔归一化 UV（由 512x512 透明资产实测；其余弯月笑眼/闭眼姿势返回 nil）
    var openEyeCenters: (left: CGPoint, right: CGPoint)? {
        switch self {
        case .curious:
            return (CGPoint(x: 0.327, y: 0.275), CGPoint(x: 0.527, y: 0.333))
        case .sing:
            return (CGPoint(x: 0.356, y: 0.276), CGPoint(x: 0.557, y: 0.334))
        case .fortune:
            return (CGPoint(x: 0.355, y: 0.276), CGPoint(x: 0.555, y: 0.333))
        case .tickle:
            return (CGPoint(x: 0.345, y: 0.285), CGPoint(x: 0.553, y: 0.345))
        default:
            return nil
        }
    }
}

/// 12 种上下文情绪表演状态机
enum CanopyBirdPerformance: Equatable, Sendable {
    /// 常规待机：自主穿插好奇 Curious ↔ 欢呼 Cheer ↔ 温柔深呼吸 Breathe
    case idleCompanion
    /// 挥翅迎客：Cheer ↔ Sing 轻快呼应
    case welcomeWave
    /// 欢呼鼓掌：微蹲蓄力 → 跃起离地 → Clap ↔ Sing 连击 → 弹性回落
    case cheerClap
    /// 冷笑话未揭晓：Curious 歪头思索
    case jokeThinking
    /// 土味情话 / 笑点揭晓：Blush 捧颊害羞偷笑
    case blushGiggle
    /// 名人名言：Curious 慢点头沉思
    case famousContemplate
    /// 松弛签：Fortune 节奏摇签期待
    case fortuneShake
    /// 推印进度联动：Stamp 随 0~1 迈步前倾 → 蓄力高举 → 落印切 Clap
    case stampPush(progress: CGFloat, stamped: Bool)
    /// 捧茶吹雾：Tea + 原生 Canvas 袅袅茶烟
    case teaSip
    /// 落叶打盹：Nap + 柔和呼吸涟漪
    case leafNap
    /// L3 盛典：CelebrateL3 展翅欢舞 + 柔瓣轻扬
    case milestoneFestival
    /// 受惊轻跳：Tickle 离地扑棱
    case tickleSurprise

    /// 由空态图片名自动映射对应活态表演模式
    static func fromIllustrationAsset(_ asset: String) -> CanopyBirdPerformance? {
        switch asset {
        case "CanopyBirdCheer": return .welcomeWave
        case "CanopyBirdTea": return .teaSip
        case "CanopyBirdNap": return .leafNap
        case "CanopyBirdClap": return .cheerClap
        case "CanopyBirdStamp": return .stampPush(progress: 0, stamped: false)
        case "CanopyBirdCelebrateL3": return .milestoneFestival
        case "CanopyBirdCurious": return .jokeThinking
        case "CanopyBirdBlush": return .blushGiggle
        case "CanopyBirdSing": return .welcomeWave
        case "CanopyBirdFortune": return .fortuneShake
        case "CanopyBirdTickle": return .tickleSurprise
        case "CanopyBirdBreathe": return .idleCompanion
        default: return nil
        }
    }
}

/// 小圆雀 120Hz 活态动画引擎（真正像动画一样的多表情帧 + Live2D Metal 局部柔性形变 + 体积守恒呼吸 + 陀螺仪重心平衡 + 全局轻点扑棱彩蛋）
struct LivingCanopyBirdView: View {
    let performance: CanopyBirdPerformance
    var size: CGFloat = 88
    var isStaticExport: Bool = false
    var enableTickleEgg: Bool = true
    var showGroundShadow: Bool = true
    var onTapBird: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    @State private var tickleStartDate: Date? = nil
    @State private var clapBurstStartDate: Date? = nil
    @State private var tickleClearTask: Task<Void, Never>? = nil
    @State private var isMotionRetained: Bool = false
    @State private var animStartDate: Date = Date()

    private var isDark: Bool { colorScheme == .dark }

    private var isAnimationPaused: Bool {
        reduceMotion || isStaticExport || UISnapshotLaunchConfig.isEnabled
    }

    private var isTapInteractive: Bool {
        !isStaticExport && (enableTickleEgg || onTapBird != nil)
    }

    var body: some View {
        Group {
            if isAnimationPaused {
                staticBirdStage
            } else {
                animatedBirdStage
            }
        }
        .frame(width: size, height: size)
        .birdInteractiveTap(enabled: isTapInteractive) {
            if enableTickleEgg {
                triggerTickleEgg()
            }
            onTapBird?()
        }
        .onAppear {
            animStartDate = Date()
            if !isAnimationPaused && !isMotionRetained {
                isMotionRetained = true
                motionService.retain()
            }
            if performance == .cheerClap && !isAnimationPaused {
                clapBurstStartDate = Date()
            }
        }
        .onChange(of: performance) { newPerf in
            if newPerf == .cheerClap && !isAnimationPaused {
                clapBurstStartDate = Date()
            }
        }
        .onDisappear {
            tickleClearTask?.cancel()
            tickleClearTask = nil
            if isMotionRetained {
                isMotionRetained = false
                motionService.release()
            }
        }
    }

    // MARK: - 静态导出 / 减少动态 / UI 快照清晰模式

    private var staticBirdStage: some View {
        let pose = staticPose(for: performance)
        return ZStack {
            if showGroundShadow {
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.black.opacity(isDark ? 0.34 : 0.14),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: size * 0.30
                        )
                    )
                    .frame(width: size * 0.56, height: max(6, size * 0.11))
                    .offset(y: size * 0.44)
                    .allowsHitTesting(false)
            }

            Image(pose.assetName)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
        }
    }

    // MARK: - 120Hz 活态动画舞台

    private var animatedBirdStage: some View {
        TimelineView(.animation(paused: false)) { timeline in
            let now = timeline.date
            let t = now.timeIntervalSinceReferenceDate
            let elapsed = max(0.0, now.timeIntervalSince(animStartDate))
            let snap = motionService.snapshot
            let tickleElapsed = tickleStartDate.map { now.timeIntervalSince($0) }
            let isTickling = (tickleElapsed != nil && (tickleElapsed ?? 9) < 0.86)

            let state = evaluateAnimationState(
                t: t,
                now: now,
                tilt: snap.tilt,
                sway: snap.swayImpulse,
                tickleElapsed: isTickling ? tickleElapsed : nil
            )
            let blinkAmp = evaluateNaturalBlink(elapsed: elapsed, pose: state.pose, isTickling: isTickling)
            let eyes = state.pose.openEyeCenters ?? (left: CGPoint(x: 0.35, y: 0.28), right: CGPoint(x: 0.55, y: 0.33))

            ZStack {
                // 1. 脚底接地柔雾椭圆投影（随离地跃起高度真实收缩与变淡）
                if showGroundShadow {
                    let liftNorm = min(1.0, max(0.0, Double(-state.hopY) / Double(max(12, size * 0.22))))
                    let shadowScale = CGFloat(1.0 - liftNorm * 0.36)
                    let shadowAlpha = (isDark ? 0.36 : 0.16) * (1.0 - liftNorm * 0.42)

                    Ellipse()
                        .fill(
                            RadialGradient(
                                colors: [Color.black.opacity(shadowAlpha), Color.clear],
                                center: .center,
                                startRadius: 2,
                                endRadius: size * 0.32
                            )
                        )
                        .frame(width: size * 0.58, height: max(6, size * 0.115))
                        .scaleEffect(x: shadowScale, y: shadowScale)
                        .offset(x: snap.tilt.width * 2.5, y: size * 0.445)
                        .allowsHitTesting(false)
                }

                // 2. 专属情境后景氛围（落叶打盹柔和呼吸波 / 盛典柔和花瓣光环）
                if performance == .leafNap && !isTickling {
                    napBreathRippleCanvas(t: t)
                        .allowsHitTesting(false)
                } else if performance == .milestoneFestival && !isTickling {
                    festivalPetalOrbitCanvas(t: t)
                        .allowsHitTesting(false)
                }

                // 3. 小圆雀活态本体（多表情帧 + 体积守恒缩放 + Live2D Metal 局部骨骼形变与自然轻眨眼 + 陀螺仪平衡）
                Image(state.pose.assetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .livingBirdLive2DModifier(
                        time: Float(elapsed),
                        swayImpulse: snap.swayImpulse,
                        breathAmp: state.breathAmp,
                        wingFlapAmp: state.wingFlapAmp,
                        headNod: state.headNod,
                        blinkAmp: blinkAmp,
                        leftEye: eyes.left,
                        rightEye: eyes.right,
                        birdSize: size
                    )
                    .scaleEffect(x: state.scaleX, y: state.scaleY, anchor: .bottom)
                    .rotationEffect(.degrees(state.rotationDeg), anchor: .bottom)
                    .offset(x: state.offsetX, y: state.hopY)
                    .shadow(
                        color: Color.black.opacity(isDark ? 0.24 : 0.08),
                        radius: max(4, size * 0.08),
                        x: -snap.tilt.width * 2.2,
                        y: 3
                    )

                // 4. 专属前景微氛围（捧茶袅袅茶烟 / 害羞淡暖晕）
                if performance == .teaSip && !isTickling {
                    teaSteamCanvas(t: t, swayX: Double(snap.swayImpulse.width))
                        .allowsHitTesting(false)
                }
            }
        }
    }

    // MARK: - 120Hz 表演状态求解器

    private struct BirdFrameState {
        let pose: CanopyBirdPose
        let scaleX: CGFloat
        let scaleY: CGFloat
        let rotationDeg: Double
        let offsetX: CGFloat
        let hopY: CGFloat
        let breathAmp: Float
        let wingFlapAmp: Float
        let headNod: Float
    }

    private func evaluateAnimationState(
        t: TimeInterval,
        now: Date,
        tilt: CGSize,
        sway: CGSize,
        tickleElapsed: TimeInterval?
    ) -> BirdFrameState {
        // 陀螺仪重心平衡（±6° 反倾自平衡，带来真实手掌托着活物的重心感）
        let gyroBalanceDeg = -Double(tilt.width) * 5.6 - Double(sway.width) * 2.2
        let gyroOffsetX = tilt.width * (size * 0.032)

        // 1. 最高优先级：全局轻点扑棱受惊彩蛋（0.86s 完整起跳→扑棱→弹性回落）
        if let te = tickleElapsed {
            let u = min(1.0, max(0.0, te / 0.86))
            let hopHeight: CGFloat
            let sy: CGFloat
            let rockDeg: Double
            if u < 0.14 {
                // 微蹲蓄力
                let k = u / 0.14
                hopHeight = 0
                sy = CGFloat(1.0 - 0.10 * sin(k * .pi))
                rockDeg = -4.0 * k
            } else if u < 0.68 {
                // 离地扑棱小跳
                let k = (u - 0.14) / 0.54
                hopHeight = -CGFloat(sin(k * .pi)) * (size * 0.18)
                sy = CGFloat(1.0 + 0.07 * sin(k * .pi))
                rockDeg = sin(k * .pi * 5.0) * 8.5
            } else {
                // 落地柔和回弹
                let k = (u - 0.68) / 0.32
                hopHeight = 0
                sy = CGFloat(1.0 - 0.06 * sin(k * .pi) * (1.0 - k))
                rockDeg = sin(k * .pi * 2.0) * 2.5 * (1.0 - k)
            }
            let sx = 1.0 / max(0.84, sy)
            let pose: CanopyBirdPose = u < 0.78 ? .tickle : .blush
            return BirdFrameState(
                pose: pose,
                scaleX: sx,
                scaleY: sy,
                rotationDeg: rockDeg + gyroBalanceDeg * 0.5,
                offsetX: gyroOffsetX,
                hopY: hopHeight,
                breathAmp: 0.45,
                wingFlapAmp: u < 0.72 ? 1.55 : 0.40,
                headNod: Float(sin(u * .pi * 4.0) * 0.8)
            )
        }

        // 体积守恒基础呼吸（scaleX * scaleY == 1.0）
        let baseBreath = sin(t * 2.45)

        switch performance {
        case .idleCompanion:
            // 11 秒自然节拍循环：Curious (0~3.2s) -> Cheer (3.2~6.4s) -> Breathe (6.4~9.2s) -> Curious 轻歪头 (9.2~11s)
            let cycle = t.truncatingRemainder(dividingBy: 11.0)
            let pose: CanopyBirdPose
            let tiltExtra: Double
            let wingAmp: Float
            if cycle < 3.2 {
                pose = .curious
                tiltExtra = sin(cycle * 1.4) * 3.8
                wingAmp = 0.22
            } else if cycle < 6.4 {
                pose = .cheer
                tiltExtra = sin(cycle * 2.2) * 2.4
                wingAmp = 0.52
            } else if cycle < 9.2 {
                pose = .breathe
                tiltExtra = sin(cycle * 1.1) * 1.4
                wingAmp = 0.16
            } else {
                pose = .curious
                tiltExtra = -4.2 * sin((cycle - 9.2) / 1.8 * .pi)
                wingAmp = 0.25
            }
            let sy = CGFloat(1.0 + 0.022 * baseBreath)
            return BirdFrameState(
                pose: pose,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: tiltExtra + gyroBalanceDeg,
                offsetX: gyroOffsetX,
                hopY: CGFloat(-max(0.0, sin(t * 2.45)) * 1.4),
                breathAmp: 0.55,
                wingFlapAmp: wingAmp,
                headNod: Float(sin(t * 1.5) * 0.35)
            )

        case .welcomeWave:
            // 挥翅迎客：Cheer ↔ Sing 愉悦呼应
            let cycle = t.truncatingRemainder(dividingBy: 5.2)
            let pose: CanopyBirdPose = (cycle > 2.4 && cycle < 4.1) ? .sing : .cheer
            let bounce = abs(sin(t * 3.1))
            let sy = CGFloat(1.0 + 0.028 * sin(t * 3.1))
            return BirdFrameState(
                pose: pose,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: sin(t * 2.6) * 3.6 + gyroBalanceDeg,
                offsetX: gyroOffsetX,
                hopY: -CGFloat(bounce * 3.0),
                breathAmp: 0.60,
                wingFlapAmp: pose == .sing ? 0.92 : 0.65,
                headNod: Float(sin(t * 3.1) * 0.45)
            )

        case .cheerClap:
            // 欢呼鼓掌：进入时先做 1.05s 蓄力起跳鼓掌盛典，随后持续 Clap ↔ Sing 节拍连击
            let burstT = clapBurstStartDate.map { now.timeIntervalSince($0) } ?? 9.0
            let sy: CGFloat
            let hopY: CGFloat
            let pose: CanopyBirdPose
            let wingAmp: Float
            if burstT < 1.05 {
                let u = max(0.0, burstT / 1.05)
                if u < 0.18 {
                    let k = u / 0.18
                    sy = CGFloat(1.0 - 0.10 * sin(k * .pi))
                    hopY = 0
                    pose = .cheer
                    wingAmp = 0.5
                } else if u < 0.72 {
                    let k = (u - 0.18) / 0.54
                    sy = CGFloat(1.0 + 0.07 * sin(k * .pi))
                    hopY = -CGFloat(sin(k * .pi)) * (size * 0.14)
                    pose = (Int(u * 10) % 2 == 0) ? .clap : .sing
                    wingAmp = 1.35
                } else {
                    let k = (u - 0.72) / 0.28
                    sy = CGFloat(1.0 - 0.05 * sin(k * .pi))
                    hopY = 0
                    pose = .clap
                    wingAmp = 0.95
                }
            } else {
                let beat = t.truncatingRemainder(dividingBy: 2.8)
                pose = (beat > 1.35 && beat < 2.25) ? .sing : .clap
                let pulse = sin(t * 4.4)
                sy = CGFloat(1.0 + 0.032 * pulse)
                hopY = -CGFloat(max(0.0, pulse) * 4.2)
                wingAmp = 1.05
            }
            return BirdFrameState(
                pose: pose,
                scaleX: 1.0 / max(0.86, sy),
                scaleY: sy,
                rotationDeg: sin(t * 4.2) * 3.8 + gyroBalanceDeg,
                offsetX: gyroOffsetX,
                hopY: hopY,
                breathAmp: 0.65,
                wingFlapAmp: wingAmp,
                headNod: Float(sin(t * 4.4) * 0.55)
            )

        case .jokeThinking:
            // 冷笑话未揭晓：Curious 俏皮歪头思索
            let tiltWave = sin(t * 1.45)
            let sy = CGFloat(1.0 + 0.020 * baseBreath)
            return BirdFrameState(
                pose: .curious,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: 5.5 + tiltWave * 3.6 + gyroBalanceDeg,
                offsetX: gyroOffsetX,
                hopY: 0,
                breathAmp: 0.45,
                wingFlapAmp: 0.22,
                headNod: Float(sin(t * 1.45 + 0.8) * 0.4)
            )

        case .blushGiggle:
            // 土味情话 / 笑点揭晓：Blush 捧颊偷笑轻晃
            let giggle = sin(t * 5.2)
            let sy = CGFloat(1.0 + 0.026 * sin(t * 4.6))
            return BirdFrameState(
                pose: .blush,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: giggle * 4.8 + gyroBalanceDeg,
                offsetX: gyroOffsetX,
                hopY: -CGFloat(abs(sin(t * 3.4)) * 2.4),
                breathAmp: 0.60,
                wingFlapAmp: 0.35,
                headNod: Float(abs(giggle) * 0.55)
            )

        case .famousContemplate:
            // 名人名言：Curious 舒缓点头沉思，偶尔温柔深呼吸
            let cycle = t.truncatingRemainder(dividingBy: 8.4)
            let pose: CanopyBirdPose = cycle > 5.8 ? .breathe : .curious
            let nod = sin(t * 1.65)
            let sy = CGFloat(1.0 + 0.018 * baseBreath)
            return BirdFrameState(
                pose: pose,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: sin(t * 0.9) * 2.2 + gyroBalanceDeg,
                offsetX: gyroOffsetX,
                hopY: 0,
                breathAmp: 0.50,
                wingFlapAmp: 0.15,
                headNod: Float(nod * 0.85)
            )

        case .fortuneShake:
            // 松弛签：Fortune 节奏摇签筒期待感
            let shakePhase = t.truncatingRemainder(dividingBy: 2.6)
            let activeShake = shakePhase < 1.35 ? sin(shakePhase * .pi / 1.35) : 0.0
            let rattle = sin(t * 15.0) * activeShake
            let sy = CGFloat(1.0 + 0.028 * abs(rattle) + 0.018 * baseBreath)
            return BirdFrameState(
                pose: .fortune,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: rattle * 6.5 + gyroBalanceDeg * 0.8,
                offsetX: gyroOffsetX + CGFloat(rattle * 1.8),
                hopY: -CGFloat(abs(rattle) * 3.0),
                breathAmp: 0.45,
                wingFlapAmp: Float(0.25 + activeShake * 0.55),
                headNod: Float(rattle * 0.6)
            )

        case .stampPush(let progress, let stamped):
            if stamped {
                let pulse = sin(t * 4.5)
                let sy = CGFloat(1.0 + 0.032 * pulse)
                return BirdFrameState(
                    pose: .clap,
                    scaleX: 1.0 / sy,
                    scaleY: sy,
                    rotationDeg: sin(t * 4.0) * 3.5 + gyroBalanceDeg,
                    offsetX: gyroOffsetX,
                    hopY: -CGFloat(max(0.0, pulse) * 3.8),
                    breathAmp: 0.60,
                    wingFlapAmp: 1.0,
                    headNod: Float(pulse * 0.5)
                )
            }
            let p = max(0.0, min(1.0, Double(progress)))
            let trot = p > 0.02 ? abs(sin(p * .pi * 6.0)) : 0.0
            let lift = p > 0.72 ? (p - 0.72) / 0.28 : 0.0
            let sy = CGFloat(1.0 + 0.024 * baseBreath + 0.06 * lift)
            return BirdFrameState(
                pose: .stamp,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: p * 10.5 - lift * 6.0 + gyroBalanceDeg * 0.6,
                offsetX: gyroOffsetX,
                hopY: -CGFloat(trot * 3.8 + lift * 4.5),
                breathAmp: 0.50,
                wingFlapAmp: Float(0.35 + p * 0.55),
                headNod: Float(lift * 0.7)
            )

        case .teaSip:
            // 捧茶吹雾：Tea 轻柔慢摇 + 舒缓深呼吸
            let sy = CGFloat(1.0 + 0.024 * sin(t * 1.85))
            return BirdFrameState(
                pose: .tea,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: sin(t * 1.2) * 2.4 + gyroBalanceDeg * 0.85,
                offsetX: gyroOffsetX,
                hopY: 0,
                breathAmp: 0.65,
                wingFlapAmp: 0.14,
                headNod: Float(sin(t * 1.85) * 0.35)
            )

        case .leafNap:
            // 落叶打盹：深度慢呼吸起伏
            let deepBreath = sin(t * 1.35)
            let sy = CGFloat(1.0 + 0.032 * deepBreath)
            return BirdFrameState(
                pose: .nap,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: sin(t * 0.8) * 1.2 + gyroBalanceDeg * 0.45,
                offsetX: gyroOffsetX * 0.5,
                hopY: 0,
                breathAmp: 0.85,
                wingFlapAmp: 0.08,
                headNod: Float(deepBreath * 0.25)
            )

        case .milestoneFestival:
            // L3 盛典：戴帽展翅欢舞
            let dance = sin(t * 3.6)
            let sy = CGFloat(1.0 + 0.035 * abs(dance))
            return BirdFrameState(
                pose: .celebrateL3,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: dance * 5.2 + gyroBalanceDeg,
                offsetX: gyroOffsetX,
                hopY: -CGFloat(abs(dance) * 4.8),
                breathAmp: 0.65,
                wingFlapAmp: 1.12,
                headNod: Float(dance * 0.5)
            )

        case .tickleSurprise:
            let flutter = sin(t * 6.5)
            let sy = CGFloat(1.0 + 0.035 * abs(flutter))
            return BirdFrameState(
                pose: .tickle,
                scaleX: 1.0 / sy,
                scaleY: sy,
                rotationDeg: flutter * 5.0 + gyroBalanceDeg,
                offsetX: gyroOffsetX,
                hopY: -CGFloat(abs(flutter) * 4.2),
                breathAmp: 0.50,
                wingFlapAmp: 1.25,
                headNod: Float(flutter * 0.45)
            )
        }
    }

    private func staticPose(for performance: CanopyBirdPerformance) -> CanopyBirdPose {
        switch performance {
        case .idleCompanion: return .curious
        case .welcomeWave: return .cheer
        case .cheerClap: return .clap
        case .jokeThinking: return .curious
        case .blushGiggle: return .blush
        case .famousContemplate: return .curious
        case .fortuneShake: return .fortune
        case .stampPush(_, let stamped): return stamped ? .clap : .stamp
        case .teaSip: return .tea
        case .leafNap: return .nap
        case .milestoneFestival: return .celebrateL3
        case .tickleSurprise: return .tickle
        }
    }

    private func triggerTickleEgg() {
        SensoryFeedbackService.shared.lightTap()
        tickleClearTask?.cancel()
        tickleStartDate = Date()
        tickleClearTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard !Task.isCancelled else { return }
            tickleStartDate = nil
        }
    }

    /// 程序化自然轻眨眼曲线（4.2s 节拍 0.14s 优雅闭合；每 3 轮附带一次 0.24s 间隔轻双眨，仅作用于睁眼圆瞳帧）
    private func evaluateNaturalBlink(elapsed: TimeInterval, pose: CanopyBirdPose, isTickling: Bool) -> Float {
        guard !isTickling, pose.openEyeCenters != nil else { return 0.0 }
        let period = 4.2
        let cycleIndex = Int(elapsed / period)
        let local = elapsed.truncatingRemainder(dividingBy: period)

        // 主眨眼窗口 [1.60s, 1.74s]
        if local >= 1.60 && local <= 1.74 {
            let u = (local - 1.60) / 0.14
            return Float(sin(u * .pi))
        }
        // 每 3 轮偶发一次灵动轻双眨 [1.98s, 2.11s]
        if cycleIndex % 3 == 2 && local >= 1.98 && local <= 2.11 {
            let u = (local - 1.98) / 0.13
            return Float(sin(u * .pi) * 0.92)
        }
        return 0.0
    }

    // MARK: - 原生 Canvas 微氛围（零禁用符号）

    /// 捧茶袅袅茶烟（3 缕轻盈弧线随陀螺仪微偏缓缓上升消融）
    private func teaSteamCanvas(t: TimeInterval, swayX: Double) -> some View {
        Canvas { ctx, cSize in
            let steamColor = isDark ? Color(hex: 0xE6EFE8) : Color(hex: 0xFFFFFF)
            let w = Double(cSize.width)
            let h = Double(cSize.height)
            for i in 0..<3 {
                let phase = (t * 0.42 + Double(i) * 0.33).truncatingRemainder(dividingBy: 1.0)
                let startX = w * (0.44 + Double(i) * 0.065)
                let startY = h * 0.46
                let rise = h * 0.30 * phase
                let alpha = sin(phase * .pi) * (isDark ? 0.36 : 0.52)

                var p = Path()
                p.move(to: CGPoint(x: startX, y: startY - rise * 0.25))
                p.addCurve(
                    to: CGPoint(x: startX + swayX * 8.0 + sin(t * 2.0 + Double(i)) * 4.5, y: startY - rise - h * 0.14),
                    control1: CGPoint(x: startX - 4.5, y: startY - rise * 0.65),
                    control2: CGPoint(x: startX + 5.5 + swayX * 4.0, y: startY - rise * 0.95)
                )
                ctx.stroke(
                    p,
                    with: .color(steamColor.opacity(alpha)),
                    style: StrokeStyle(lineWidth: CGFloat(max(1.1, w * 0.018)), lineCap: .round)
                )
            }
        }
    }

    /// 落叶打盹柔和同心呼吸涟漪
    private func napBreathRippleCanvas(t: TimeInterval) -> some View {
        Canvas { ctx, cSize in
            let ringColor = isDark ? Color(hex: 0x9AD6B6) : Color(hex: 0x7BA990)
            let w = Double(cSize.width)
            let h = Double(cSize.height)
            for i in 0..<2 {
                let phase = (t * 0.32 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1.0)
                let r = w * (0.26 + phase * 0.24)
                let alpha = sin(phase * .pi) * (isDark ? 0.20 : 0.24)
                let rect = CGRect(
                    x: w * 0.5 - r,
                    y: h * 0.56 - r * 0.72,
                    width: r * 2.0,
                    height: r * 1.44
                )
                ctx.stroke(Path(ellipseIn: rect), with: .color(ringColor.opacity(alpha)), lineWidth: 1.1)
            }
        }
    }

    /// L3 盛典柔瓣轻扬（纯椭圆莫兰迪花瓣，零五角星）
    private func festivalPetalOrbitCanvas(t: TimeInterval) -> some View {
        Canvas { ctx, cSize in
            let colors: [Color] = [Color(hex: 0xEBD29B), Color(hex: 0xE6B89C), Color(hex: 0x9BC5AA)]
            let w = Double(cSize.width)
            let h = Double(cSize.height)
            for i in 0..<6 {
                let angle = t * 0.75 + Double(i) * (.pi / 3.0)
                let radiusX = w * (0.42 + 0.04 * sin(t * 1.6 + Double(i)))
                let radiusY = h * (0.36 + 0.04 * cos(t * 1.4 + Double(i)))
                let px = w * 0.5 + cos(angle) * radiusX
                let py = h * 0.48 + sin(angle) * radiusY
                let alpha = 0.32 + 0.24 * (sin(t * 2.2 + Double(i) * 1.1) * 0.5 + 0.5)

                var copy = ctx
                copy.translateBy(x: CGFloat(px), y: CGFloat(py))
                copy.rotate(by: .radians(angle + 0.6))
                let pw = max(3.5, w * 0.055)
                let ph = max(2.2, h * 0.032)
                copy.fill(
                    Path(ellipseIn: CGRect(x: -pw * 0.5, y: -ph * 0.5, width: pw, height: ph)),
                    with: .color(colors[i % colors.count].opacity(alpha))
                )
            }
        }
    }
}

private extension View {
    @ViewBuilder
    func birdInteractiveTap(enabled: Bool, action: @escaping () -> Void) -> some View {
        if enabled {
            self
                .contentShape(Circle())
                .onTapGesture(perform: action)
        } else {
            self.allowsHitTesting(false)
        }
    }

    @ViewBuilder
    func livingBirdLive2DModifier(
        time: Float,
        swayImpulse: CGSize,
        breathAmp: Float,
        wingFlapAmp: Float,
        headNod: Float,
        blinkAmp: Float,
        leftEye: CGPoint,
        rightEye: CGPoint,
        birdSize: CGFloat
    ) -> some View {
        if #available(iOS 17.0, *) {
            let maxPad = max(14.0, ceil(birdSize * 0.18))
            self.visualEffect { content, proxy in
                content.distortionEffect(
                    ShaderLibrary.livingBirdLive2DSway(
                        .float2(Float(proxy.size.width), Float(proxy.size.height)),
                        .float(time),
                        .float2(Float(swayImpulse.width), Float(swayImpulse.height)),
                        .float(breathAmp),
                        .float(wingFlapAmp),
                        .float(headNod),
                        .float(blinkAmp),
                        .float4(Float(leftEye.x), Float(leftEye.y), Float(rightEye.x), Float(rightEye.y))
                    ),
                    maxSampleOffset: CGSize(width: maxPad, height: maxPad)
                )
            }
        } else {
            self
        }
    }
}
