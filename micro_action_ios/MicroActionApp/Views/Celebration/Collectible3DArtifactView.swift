import SwiftUI

/// 电影级 3D 藏品资源映射工具（直出 18 件博物馆级光追渲染资产 CollectibleMovie01..18）
private enum CollectibleMovieAsset {
    static func imageName(for order: Int) -> String {
        let clamped = min(max(order, 1), 18)
        return String(format: "CollectibleMovie%02d", clamped)
    }

    static func rarityAccentHex(_ rarity: EcoCollectibleRarity) -> UInt32 {
        switch rarity {
        case .evergreen: return 0x6BBF90
        case .dew: return 0x7EC8D8
        case .spirit: return 0xE2BA78
        case .relic: return 0xE89B73
        }
    }
}

/// 展柜网格轻量缩略图视图（120Hz 零主线程离屏渲染卡顿）
struct Collectible3DThumbnailView: View {
    let spec: EcoCollectibleSpec
    let isUnlocked: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let accent = Color(hex: CollectibleMovieAsset.rarityAccentHex(spec.rarity))
        let isDark = colorScheme == .dark

        ZStack {
            Image(CollectibleMovieAsset.imageName(for: spec.order))
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .saturation(isUnlocked ? 1.04 : 0.14)
                .brightness(isUnlocked ? 0.0 : (isDark ? -0.18 : -0.06))
                .contrast(isUnlocked ? 1.03 : 0.84)
                .opacity(isUnlocked ? 1.0 : 0.62)
                .overlay {
                    if !isUnlocked {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [Color.clear, Color.black.opacity(isDark ? 0.42 : 0.18)],
                                    center: .center,
                                    startRadius: 10,
                                    endRadius: 56
                                )
                            )
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            isUnlocked ? accent.opacity(0.32) : Color.white.opacity(0.10),
                            lineWidth: 1.0
                        )
                )
        }
    }
}

/// 详情页大画幅手势 3D 透视盘玩展台（全息琉璃扫光 + 陀螺仪微联动 + 双指捏合缩放）
struct InteractiveCollectible3DStage: View {
    let spec: EcoCollectibleSpec
    let isUnlocked: Bool
    let isDark: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var motionService = MotionTiltService.shared

    @State private var dragYaw: Double = 0
    @State private var dragPitch: Double = 0
    @State private var baseScale: CGFloat = 1.0
    @State private var pinchScale: CGFloat = 1.0
    @State private var isMotionRetained: Bool = false

    private var isStaticMode: Bool {
        reduceMotion || UISnapshotLaunchConfig.isEnabled
    }

    private var clampedScale: CGFloat {
        min(1.48, max(0.88, baseScale * pinchScale))
    }

    var body: some View {
        let accent = Color(hex: CollectibleMovieAsset.rarityAccentHex(spec.rarity))
        let snap = isStaticMode ? MotionSnapshot.zero : motionService.snapshot
        let totalYaw = max(-26.0, min(26.0, dragYaw + Double(snap.tilt.width) * 11.0))
        let totalPitch = max(-20.0, min(20.0, dragPitch - Double(snap.tilt.height) * 9.0))

        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let artSide = side * 0.82

            ZStack {
                // 1. 博物馆暗房聚光底座光晕
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                accent.opacity(isUnlocked ? (isDark ? 0.28 : 0.18) : 0.08),
                                Color.black.opacity(isDark ? 0.36 : 0.10),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 6,
                            endRadius: artSide * 0.56
                        )
                    )
                    .frame(width: artSide * 0.92, height: artSide * 0.22)
                    .offset(y: artSide * 0.44)
                    .allowsHitTesting(false)

                // 2. 藏品 3D 透视实体
                ZStack {
                    Image(CollectibleMovieAsset.imageName(for: spec.order))
                        .resizable()
                        .interpolation(.high)
                        .scaledToFill()
                        .frame(width: artSide, height: artSide)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .saturation(isUnlocked ? 1.06 : 0.16)
                        .brightness(isUnlocked ? 0.01 : (isDark ? -0.16 : -0.05))
                        .opacity(isUnlocked ? 1.0 : 0.68)
                        .overlay {
                            // 随手势和陀螺仪滑动的全息玻璃扫光条
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color.clear,
                                            Color.white.opacity(isUnlocked ? (isDark ? 0.18 : 0.28) : 0.08),
                                            accent.opacity(isUnlocked ? 0.16 : 0.04),
                                            Color.clear
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .offset(x: CGFloat(totalYaw * 3.0), y: CGFloat(totalPitch * 2.5))
                                .blendMode(.screen)
                                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(isUnlocked ? 0.42 : 0.16),
                                            accent.opacity(isUnlocked ? 0.48 : 0.12),
                                            Color.clear
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.4
                                )
                        )
                }
                .scaleEffect(clampedScale)
                .rotation3DEffect(
                    .degrees(totalYaw),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.50
                )
                .rotation3DEffect(
                    .degrees(totalPitch),
                    axis: (x: 1, y: 0, z: 0),
                    perspective: 0.50
                )
                .shadow(
                    color: accent.opacity(isUnlocked ? 0.24 : 0.08),
                    radius: 20,
                    x: CGFloat(-totalYaw * 0.4),
                    y: 12
                )

                // 3. 展柜微尘光粒 Canvas
                if !isStaticMode && isUnlocked {
                    TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: isStaticMode)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        Canvas { ctx, cSize in
                            let w = Double(cSize.width)
                            let h = Double(cSize.height)
                            for i in 0..<8 {
                                let phase = (t * 0.22 + Double(i) * 0.125).truncatingRemainder(dividingBy: 1.0)
                                let px = w * (0.20 + Double((i * 19) % 60) / 100.0) + sin(t + Double(i)) * 8.0
                                let py = h * (0.85 - phase * 0.70)
                                let alpha = sin(phase * .pi) * 0.55
                                let r = 1.6 + Double(i % 2) * 1.1
                                ctx.fill(
                                    Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)),
                                    with: .color(accent.opacity(alpha))
                                )
                            }
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 3)
                    .onChanged { value in
                        dragYaw = max(-24.0, min(24.0, Double(value.translation.width) * 0.26))
                        dragPitch = max(-18.0, min(18.0, -Double(value.translation.height) * 0.20))
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.52, dampingFraction: 0.74)) {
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
                            baseScale = min(1.48, max(0.88, baseScale * value))
                            pinchScale = 1.0
                        }
                    }
            )
            .onTapGesture(count: 2) {
                SensoryFeedbackService.shared.selection()
                withAnimation(.spring(response: 0.44, dampingFraction: 0.78)) {
                    dragYaw = 0
                    dragPitch = 0
                    baseScale = 1.0
                    pinchScale = 1.0
                }
            }
        }
        .onAppear {
            if !isStaticMode && !isMotionRetained {
                isMotionRetained = true
                motionService.retain()
            }
        }
        .onDisappear {
            if isMotionRetained {
                isMotionRetained = false
                motionService.release()
            }
        }
    }
}
