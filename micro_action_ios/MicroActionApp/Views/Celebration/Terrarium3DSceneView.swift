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
        let totalYaw = max(-24.0, min(24.0, dragYaw + Double(snap.tilt.width) * 10.0))
        let totalPitch = max(-18.0, min(18.0, dragPitch - Double(snap.tilt.height) * 8.0))
        let stageGlow = isDark ? Color(hex: 0xD8B467) : Color(hex: 0x52B788)

        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let orbSide = side * 0.90

            ZStack {
                // 1. 暗房 / 晨雾环境底座倒影光盘
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                stageGlow.opacity(isDark ? 0.24 : 0.16),
                                Color.black.opacity(isDark ? 0.42 : 0.12),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 8,
                            endRadius: orbSide * 0.56
                        )
                    )
                    .frame(width: orbSide * 0.96, height: orbSide * 0.24)
                    .offset(y: orbSide * 0.42)
                    .allowsHitTesting(false)

                // 2. 顶部斜射丁达尔暖光束（随视角轻微摆动）
                LinearGradient(
                    colors: [
                        Color(hex: 0xF9E3A6).opacity(isDark ? 0.16 : 0.22),
                        Color(hex: 0xF9E3A6).opacity(0.04),
                        Color.clear
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(width: orbSide * 0.86, height: orbSide * 0.96)
                .clipShape(Circle())
                .offset(x: CGFloat(totalYaw * 0.45), y: -orbSide * 0.04)
                .blendMode(.screen)
                .allowsHitTesting(false)

                // 3. 生态球 3D 透视核心舞台
                ZStack {
                    Image(assetName)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: orbSide, height: orbSide)
                        .clipShape(Circle())
                        .saturation(0.92 + growthFraction * 0.16)
                        .brightness(isDark ? (-0.03 + growthFraction * 0.04) : (0.01 + growthFraction * 0.02))
                        .mask(
                            RadialGradient(
                                stops: [
                                    .init(color: .white, location: 0.0),
                                    .init(color: .white, location: 0.80),
                                    .init(color: .white.opacity(0.70), location: 0.92),
                                    .init(color: .clear, location: 1.0)
                                ],
                                center: .center,
                                startRadius: 0,
                                endRadius: orbSide * 0.50
                            )
                        )
                        .overlay {
                            // 玻璃弧面跟随倾角的光学扫光（Specular Glint）
                            Circle()
                                .strokeBorder(
                                    AngularGradient(
                                        gradient: Gradient(colors: [
                                            Color.white.opacity(isDark ? 0.34 : 0.52),
                                            stageGlow.opacity(0.24),
                                            Color.clear,
                                            Color.white.opacity(0.18),
                                            Color.clear
                                        ]),
                                        center: .center,
                                        angle: .degrees(totalYaw * 2.4 - 35)
                                    ),
                                    lineWidth: 1.4
                                )
                                .padding(orbSide * 0.04)
                        }
                        .overlay {
                            // 球面反射弧形高光带
                            Ellipse()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(isDark ? 0.16 : 0.28),
                                            Color.clear
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: orbSide * 0.62, height: orbSide * 0.24)
                                .rotationEffect(.degrees(-26))
                                .offset(
                                    x: -orbSide * 0.14 + CGFloat(totalYaw * 0.7),
                                    y: -orbSide * 0.24 + CGFloat(totalPitch * 0.5)
                                )
                                .blendMode(.screen)
                        }

                    // 4. 脉动共鸣金环
                    if showPulseRing {
                        Circle()
                            .stroke(Color(hex: 0xF4D58D).opacity(Double(1.0 - pulseRingPhase) * 0.72), lineWidth: 2.2)
                            .frame(
                                width: orbSide * (0.76 + pulseRingPhase * 0.36),
                                height: orbSide * (0.76 + pulseRingPhase * 0.36)
                            )
                            .allowsHitTesting(false)
                    }
                }
                .scaleEffect(clampedScale)
                .rotation3DEffect(
                    .degrees(totalYaw),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.52
                )
                .rotation3DEffect(
                    .degrees(totalPitch),
                    axis: (x: 1, y: 0, z: 0),
                    perspective: 0.52
                )
                .shadow(
                    color: stageGlow.opacity(isDark ? 0.22 : 0.14),
                    radius: 22,
                    x: CGFloat(-totalYaw * 0.4),
                    y: 12
                )

                // 5. 活态萤火微粒 Canvas
                if !isStaticMode {
                    TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: false)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        Canvas { ctx, cSize in
                            let w = Double(cSize.width)
                            let h = Double(cSize.height)
                            let rBase = Double(orbSide) * 0.40
                            for i in 0..<particleCount {
                                let speed = 0.28 + Double(i % 4) * 0.10
                                let ang = t * speed + Double(i) * 1.37
                                let radius = rBase * (0.45 + 0.48 * (sin(t * 0.4 + Double(i)) * 0.5 + 0.5))
                                let px = w * 0.5 + cos(ang) * radius + totalYaw * 0.5
                                let py = h * 0.5 + sin(ang * 0.8) * radius * 0.72 - Double(i % 3) * 6.0
                                let alpha = 0.28 + 0.52 * (sin(t * 1.9 + Double(i) * 0.9) * 0.5 + 0.5)
                                let dotSize = 2.0 + Double(i % 3) * 1.2
                                let color = i % 2 == 0 ? Color(hex: 0xF7DFA0) : Color(hex: 0x9BE0B8)
                                ctx.fill(
                                    Path(ellipseIn: CGRect(x: px - dotSize * 0.5, y: py - dotSize * 0.5, width: dotSize, height: dotSize)),
                                    with: .color(color.opacity(alpha))
                                )
                            }
                        }
                    }
                    .allowsHitTesting(false)
                }

                // 6. 底座 5 阶生态星轨指示节点
                HStack(spacing: 10) {
                    ForEach(0..<5, id: \.self) { idx in
                        let unlocked = idx < ecoUnlockedCount
                        Circle()
                            .fill(unlocked ? Color(hex: 0xEBD29B) : Color.white.opacity(isDark ? 0.18 : 0.28))
                            .frame(width: unlocked ? 7 : 5, height: unlocked ? 7 : 5)
                            .shadow(color: unlocked ? Color(hex: 0xEBD29B).opacity(0.65) : .clear, radius: 4)
                    }
                }
                .offset(y: orbSide * 0.47)
                .allowsHitTesting(false)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        dragYaw = max(-22.0, min(22.0, Double(value.translation.width) * 0.22))
                        dragPitch = max(-16.0, min(16.0, -Double(value.translation.height) * 0.18))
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
