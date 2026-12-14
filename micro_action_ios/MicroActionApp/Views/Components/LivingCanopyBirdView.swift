import SwiftUI

/// 12 套历史兼容小圆雀表情标识符（供心情雷达与外部状态持久化共用）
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
}

/// 4 组 16 帧真手绘关键帧动画序列（Idle / Cheer / Stamp / Rest）
enum CanopyBirdKeyFrameGroup: String, Equatable, Sendable {
    case idle
    case cheer
    case stamp
    case rest

    var frameAssets: [String] {
        switch self {
        case .idle:
            return ["CanopyBirdKFIdle0", "CanopyBirdKFIdle1", "CanopyBirdKFIdle2", "CanopyBirdKFIdle3"]
        case .cheer:
            return ["CanopyBirdKFCheer0", "CanopyBirdKFCheer1", "CanopyBirdKFCheer2", "CanopyBirdKFCheer3"]
        case .stamp:
            return ["CanopyBirdKFStamp0", "CanopyBirdKFStamp1", "CanopyBirdKFStamp2", "CanopyBirdKFStamp3"]
        case .rest:
            return ["CanopyBirdKFRest0", "CanopyBirdKFRest1", "CanopyBirdKFRest2", "CanopyBirdKFRest3"]
        }
    }
}

/// 12 种上下文情绪表演状态机
enum CanopyBirdPerformance: Equatable, Sendable {
    case idleCompanion
    case welcomeWave
    case cheerClap
    case jokeThinking
    case blushGiggle
    case famousContemplate
    case fortuneShake
    case stampPush(progress: CGFloat, stamped: Bool)
    case teaSip
    case leafNap
    case milestoneFestival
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

/// 小圆雀真 16 帧手绘关键帧动画引擎
/// - 彻底去除橡胶伸缩变形与 Metal UV 果冻扭曲，仅播 4 组实绘逐帧图（CanopyBirdKF*）
/// - 保留极轻接地软影、刚体轻跳位移、陀螺仪微倾重心平衡与轻点扑棱彩蛋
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

    // MARK: - 静态导出 / 减少动态 / 快照清晰帧

    private var staticBirdStage: some View {
        let asset = staticFrameAsset(for: performance)
        return ZStack {
            if showGroundShadow {
                groundShadowEllipse(scale: 1.0, alpha: isDark ? 0.34 : 0.14, offsetX: 0)
            }

            Image(asset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
        }
    }

    // MARK: - 真手绘逐帧关键帧播放舞台

    private var animatedBirdStage: some View {
        let baseSpec = sequenceSpec(for: performance)
        return TimelineView(.periodic(from: animStartDate, by: baseSpec.frameDuration)) { timeline in
            let now = timeline.date
            let t = now.timeIntervalSinceReferenceDate
            let snap = motionService.snapshot
            let tickleElapsed = tickleStartDate.map { now.timeIntervalSince($0) }
            let isTickling = (tickleElapsed != nil && (tickleElapsed ?? 9) < 0.84)

            let resolved = resolveFrame(
                now: now,
                t: t,
                baseSpec: baseSpec,
                tilt: snap.tilt,
                sway: snap.swayImpulse,
                tickleElapsed: isTickling ? tickleElapsed : nil
            )

            ZStack {
                if showGroundShadow {
                    let liftNorm = min(1.0, max(0.0, Double(-resolved.hopY) / Double(max(12, size * 0.22))))
                    groundShadowEllipse(
                        scale: CGFloat(1.0 - liftNorm * 0.32),
                        alpha: (isDark ? 0.36 : 0.16) * (1.0 - liftNorm * 0.40),
                        offsetX: snap.tilt.width * 2.2
                    )
                }

                if performance == .leafNap && !isTickling {
                    napBreathRippleCanvas(t: t)
                        .allowsHitTesting(false)
                } else if performance == .milestoneFestival && !isTickling {
                    festivalPetalOrbitCanvas(t: t)
                        .allowsHitTesting(false)
                }

                Image(resolved.assetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .rotationEffect(.degrees(resolved.rotationDeg), anchor: .bottom)
                    .offset(x: resolved.offsetX, y: resolved.hopY)
                    .shadow(
                        color: Color.black.opacity(isDark ? 0.24 : 0.08),
                        radius: max(4, size * 0.08),
                        x: -snap.tilt.width * 2.0,
                        y: 3
                    )

                if performance == .teaSip && !isTickling {
                    teaSteamCanvas(t: t, swayX: Double(snap.swayImpulse.width))
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func groundShadowEllipse(scale: CGFloat, alpha: Double, offsetX: CGFloat) -> some View {
        Ellipse()
            .fill(
                RadialGradient(
                    colors: [Color.black.opacity(alpha), Color.clear],
                    center: .center,
                    startRadius: 2,
                    endRadius: size * 0.32
                )
            )
            .frame(width: size * 0.58, height: max(6, size * 0.115))
            .scaleEffect(x: scale, y: scale)
            .offset(x: offsetX, y: size * 0.445)
            .allowsHitTesting(false)
    }

    // MARK: - 序列编排与帧选择

    private struct KeyFrameSequenceSpec {
        let group: CanopyBirdKeyFrameGroup
        let indices: [Int]
        let frameDuration: TimeInterval
    }

    private struct ResolvedBirdFrame {
        let assetName: String
        let rotationDeg: Double
        let offsetX: CGFloat
        let hopY: CGFloat
    }

    private func sequenceSpec(for performance: CanopyBirdPerformance) -> KeyFrameSequenceSpec {
        switch performance {
        case .idleCompanion:
            return KeyFrameSequenceSpec(group: .idle, indices: [0, 0, 0, 0, 1, 2, 3, 2, 1, 0], frameDuration: 0.18)
        case .jokeThinking, .famousContemplate:
            return KeyFrameSequenceSpec(group: .idle, indices: [1, 2, 2, 3, 2, 1, 0, 0], frameDuration: 0.22)
        case .fortuneShake:
            return KeyFrameSequenceSpec(group: .idle, indices: [0, 1, 2, 1, 3, 2, 1, 0], frameDuration: 0.16)
        case .welcomeWave, .cheerClap, .blushGiggle, .milestoneFestival, .tickleSurprise:
            return KeyFrameSequenceSpec(group: .cheer, indices: [0, 1, 2, 3, 2, 1], frameDuration: 0.13)
        case .stampPush(_, let stamped):
            if stamped {
                return KeyFrameSequenceSpec(group: .cheer, indices: [0, 1, 2, 3, 2, 1], frameDuration: 0.14)
            } else {
                return KeyFrameSequenceSpec(group: .stamp, indices: [0, 1, 2, 3], frameDuration: 0.14)
            }
        case .teaSip, .leafNap:
            return KeyFrameSequenceSpec(group: .rest, indices: [0, 0, 1, 2, 3, 2, 1, 0], frameDuration: 0.26)
        }
    }

    private func resolveFrame(
        now: Date,
        t: TimeInterval,
        baseSpec: KeyFrameSequenceSpec,
        tilt: CGSize,
        sway: CGSize,
        tickleElapsed: TimeInterval?
    ) -> ResolvedBirdFrame {
        let gyroDeg = -Double(tilt.width) * 4.0 - Double(sway.width) * 1.6
        let gyroOffsetX = tilt.width * (size * 0.028)

        // 1. 轻点扑棱彩蛋：切欢呼连帧 + 轻刚体小跳（无缩放拉伸）
        if let te = tickleElapsed {
            let u = min(1.0, max(0.0, te / 0.84))
            let cheerAssets = CanopyBirdKeyFrameGroup.cheer.frameAssets
            let stepIdx = min(cheerAssets.count - 1, Int((u * 6.0)) % cheerAssets.count)
            let hop: CGFloat = (u > 0.10 && u < 0.72)
                ? -CGFloat(sin(((u - 0.10) / 0.62) * .pi)) * (size * 0.14)
                : 0
            let rockDeg = sin(u * .pi * 4.0) * 5.0 * (1.0 - u)
            return ResolvedBirdFrame(
                assetName: cheerAssets[stepIdx],
                rotationDeg: rockDeg + gyroDeg,
                offsetX: gyroOffsetX,
                hopY: hop
            )
        }

        // 2. 推印进度的手眼随动：按 progress 0..1 精准切换 Stamp 0..3 帧
        if case .stampPush(let progress, let stamped) = performance, !stamped {
            let p = min(1.0, max(0.0, Double(progress)))
            let stampAssets = CanopyBirdKeyFrameGroup.stamp.frameAssets
            let idx: Int
            if p < 0.25 {
                idx = 0
            } else if p < 0.55 {
                idx = 1
            } else if p < 0.85 {
                idx = 2
            } else {
                idx = 3
            }
            return ResolvedBirdFrame(
                assetName: stampAssets[idx],
                rotationDeg: (p * 3.5) + gyroDeg * 0.6,
                offsetX: gyroOffsetX * 0.5,
                hopY: 0
            )
        }

        // 3. 常规序列逐帧播放
        let elapsed = max(0.0, now.timeIntervalSince(animStartDate))
        let tick = Int(floor(elapsed / max(0.08, baseSpec.frameDuration)))
        let frameIndex = baseSpec.indices[tick % baseSpec.indices.count]
        let assets = baseSpec.group.frameAssets
        let safeIdx = min(max(0, frameIndex), assets.count - 1)

        var subtleHop: CGFloat = 0
        var subtleDeg: Double = gyroDeg
        switch performance {
        case .cheerClap, .milestoneFestival, .tickleSurprise:
            let stepPhase = Double(tick % 4)
            if stepPhase == 1 || stepPhase == 2 {
                subtleHop = -size * 0.032
            }
            subtleDeg += (stepPhase == 1 ? -2.2 : (stepPhase == 2 ? 2.2 : 0))
        case .teaSip, .leafNap:
            subtleDeg = sin(t * 0.9) * 1.4 + gyroDeg * 0.45
        default:
            break
        }

        return ResolvedBirdFrame(
            assetName: assets[safeIdx],
            rotationDeg: subtleDeg,
            offsetX: gyroOffsetX,
            hopY: subtleHop
        )
    }

    private func staticFrameAsset(for performance: CanopyBirdPerformance) -> String {
        switch performance {
        case .idleCompanion, .jokeThinking, .famousContemplate, .fortuneShake:
            return CanopyBirdKeyFrameGroup.idle.frameAssets[0]
        case .welcomeWave, .cheerClap, .blushGiggle, .milestoneFestival, .tickleSurprise:
            return CanopyBirdKeyFrameGroup.cheer.frameAssets[1]
        case .stampPush(let progress, let stamped):
            if stamped { return CanopyBirdKeyFrameGroup.cheer.frameAssets[2] }
            let idx = progress >= 0.75 ? 3 : (progress >= 0.45 ? 2 : (progress >= 0.15 ? 1 : 0))
            return CanopyBirdKeyFrameGroup.stamp.frameAssets[idx]
        case .teaSip, .leafNap:
            return CanopyBirdKeyFrameGroup.rest.frameAssets[0]
        }
    }

    private func triggerTickleEgg() {
        SensoryFeedbackService.shared.lightTap()
        tickleClearTask?.cancel()
        tickleStartDate = Date()
        tickleClearTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 880_000_000)
            guard !Task.isCancelled else { return }
            tickleStartDate = nil
        }
    }

    // MARK: - 原生 Canvas 微氛围（零禁用符号）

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
}
