import SwiftUI

/// 电影微距光追 3D 生态球交互舞台（Terrarium）
/// - 以 6 套 1024×1024 实渲微距光追生态球（TerrariumMovie0..5）为视觉核心
/// - 支持单指双轴 3D 透视盘玩（rotation3DEffect）、陀螺仪裸眼立体叠加、双指捏合缩放、双击归位、轻点触发暖金光脉冲
/// - 叠加随倾角游动的玻璃弧面扫光、顶部丁达尔暖光束、5 阶生态星轨节点与随步数成长的活态萤火粒子
struct Terrarium3DSceneView: View {
    let speciesIndex: Int
    let visibleLeafCount: Int
    let ecoUnlockedCount: Int
    let isDark: Bool
    var pulseTrigger: Int = 0
    var onTapTerrarium: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    @State private var dragYaw: Double = 0
    @State private var dragPitch: Double = 0
    @State private var baseScale: CGFloat = 1.0
    @State private var pinchScale: CGFloat = 1.0
    @State private var pulseRingPhase: CGFloat = 0
    @State private var showPulseRing: Bool = false
    @State private var isMotionRetained: Bool = false
    @State private var pulseTask: Task<Void, Never>? = nil

    private var assetName: String {
        let clamped = ((speciesIndex % 6) + 6) % 6
        return "TerrariumMovie\(clamped)"
    }

    private var isStaticMode: Bool {
        reduceMotion || UISnapshotLaunchConfig.isEnabled
    }

    private var growthFraction: Double {
        min(1.0, max(0.0, Double(visibleLeafCount) / 180.0))
    }

    private var clampedScale: CGFloat {
        min(1.42, max(0.88, baseScale * pinchScale))
    }

    private var particleCount: Int {
        4 + min(14, max(0, visibleLeafCount / 12))
    }

    var body: some View {
        let snap = isStaticMode ? MotionSnapshot.zero : motionService.snapshot
        let totalYaw = max(-14.0, min(14.0, dragYaw + Double(snap.tilt.width) * 6.0))
        let totalPitch = max(-14.0, min(14.0, dragPitch - Double(snap.tilt.height) * 5.0))

        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let orbSide = side * 0.94

            ZStack {
                // 1. 生态球微距光追全屏暗房融合舞台（无圆框、无硬边、无塑料反光贴纸，径向暗角自然融底 #090B0A）
                ZStack {
                    Image(assetName)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: orbSide, height: orbSide)
                        .saturation(0.94 + growthFraction * 0.14)
                        .brightness(-0.02 + growthFraction * 0.03)
                        .mask(
                            RadialGradient(
                                stops: [
                                    .init(color: .white, location: 0.0),
                                    .init(color: .white, location: 0.62),
                                    .init(color: .white.opacity(0.68), location: 0.82),
                                    .init(color: .white.opacity(0.18), location: 0.92),
                                    .init(color: .clear, location: 0.98),
                                    .init(color: .clear, location: 1.0)
                                ],
                                center: .center,
                                startRadius: 0,
                                endRadius: orbSide * 0.50
                            )
                        )

                    // 2. 脉动共鸣金环
                    if showPulseRing {
                        Circle()
                            .stroke(Color(hex: 0xE3C88D).opacity(Double(1.0 - pulseRingPhase) * 0.58), lineWidth: 1.8)
                            .frame(
                                width: orbSide * (0.68 + pulseRingPhase * 0.28),
                                height: orbSide * (0.68 + pulseRingPhase * 0.28)
                            )
                            .allowsHitTesting(false)
                    }
                }
                .scaleEffect(clampedScale)
                .rotation3DEffect(
                    .degrees(totalYaw),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.48
                )
                .rotation3DEffect(
                    .degrees(totalPitch),
                    axis: (x: 1, y: 0, z: 0),
                    perspective: 0.48
                )

                // 3. 球体内活态萤火微粒 Canvas
                if !isStaticMode {
                    TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: isStaticMode)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        Canvas { ctx, cSize in
                            let w = Double(cSize.width)
                            let h = Double(cSize.height)
                            let rBase = Double(orbSide) * 0.32
                            for i in 0..<particleCount {
                                let speed = 0.26 + Double(i % 4) * 0.09
                                let ang = t * speed + Double(i) * 1.37
                                let radius = rBase * (0.35 + 0.52 * (sin(t * 0.4 + Double(i)) * 0.5 + 0.5))
                                let px = w * 0.5 + cos(ang) * radius + totalYaw * 0.35
                                let py = h * 0.5 + sin(ang * 0.8) * radius * 0.68 - Double(i % 3) * 5.0
                                let alpha = 0.22 + 0.44 * (sin(t * 1.8 + Double(i) * 0.9) * 0.5 + 0.5)
                                let dotSize = 1.8 + Double(i % 3) * 1.1
                                let color = i % 2 == 0 ? Color(hex: 0xE3C88D) : Color(hex: 0x8ECAA8)
                                ctx.fill(
                                    Path(ellipseIn: CGRect(x: px - dotSize * 0.5, y: py - dotSize * 0.5, width: dotSize, height: dotSize)),
                                    with: .color(color.opacity(alpha))
                                )
                            }
                        }
                    }
                    .allowsHitTesting(false)
                }

                // 4. 底座 5 阶生态星轨指示节点
                HStack(spacing: 10) {
                    ForEach(0..<5, id: \.self) { idx in
                        let unlocked = idx < ecoUnlockedCount
                        Circle()
                            .fill(unlocked ? Color(hex: 0xE3C88D) : Color.white.opacity(0.18))
                            .frame(width: unlocked ? 6.5 : 4.5, height: unlocked ? 6.5 : 4.5)
                            .shadow(color: unlocked ? Color(hex: 0xE3C88D).opacity(0.55) : .clear, radius: 4)
                    }
                }
                .offset(y: orbSide * 0.45)
                .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        dragYaw = max(-14.0, min(14.0, Double(value.translation.width) * 0.14))
                        dragPitch = max(-14.0, min(14.0, -Double(value.translation.height) * 0.14))
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.56, dampingFraction: 0.72)) {
                            dragYaw = 0
                            dragPitch = 0
                        }
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        pinchScale = value
                    }
                    .onEnded { value in
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
                            baseScale = min(1.42, max(0.88, baseScale * value))
                            pinchScale = 1.0
                        }
                    }
            )
            .onTapGesture(count: 2) {
                SensoryFeedbackService.shared.selection()
                withAnimation(.spring(response: 0.46, dampingFraction: 0.78)) {
                    dragYaw = 0
                    dragPitch = 0
                    baseScale = 1.0
                    pinchScale = 1.0
                }
            }
            .onTapGesture(count: 1) {
                SensoryFeedbackService.shared.lightTap()
                firePulseRing()
                onTapTerrarium?()
            }
        }
        .onChange(of: pulseTrigger) { _ in
            firePulseRing()
        }
        .onAppear {
            if !isStaticMode && !isMotionRetained {
                isMotionRetained = true
                motionService.retain()
            }
        }
        .onDisappear {
            pulseTask?.cancel()
            pulseTask = nil
            if isMotionRetained {
                isMotionRetained = false
                motionService.release()
            }
        }
    }

    private func firePulseRing() {
        guard !isStaticMode else { return }
        pulseTask?.cancel()
        pulseRingPhase = 0
        showPulseRing = true
        withAnimation(.easeOut(duration: 0.85)) {
            pulseRingPhase = 1.0
        }
        pulseTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 880_000_000)
            guard !Task.isCancelled else { return }
            showPulseRing = false
            pulseRingPhase = 0
        }
    }
}
