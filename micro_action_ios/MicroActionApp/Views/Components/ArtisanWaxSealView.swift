import SwiftUI

/// 高定手工暖陶有机火漆印章组件
/// - 采用全新去白晕 `CanopyWaxSealOrganicBase` 有机暖陶火漆底座，彻底替代突兀纯绿圆章
/// - 居中浮雕嵌印小圆雀（支持静态导出与实时陀螺仪反方向柔和投影 + 表面丝缎釉光）
struct ArtisanWaxSealView: View {
    var diameter: CGFloat = 62
    var birdAsset: String = "CanopyBirdStamp"
    var birdScale: CGFloat = 0.72
    var livingPerformance: CanopyBirdPerformance? = nil
    var tilt: CGSize = .zero
    var rotationDegrees: Double = 0
    var isStaticExport: Bool = false
    var showSoftRimGlow: Bool = true

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var effectiveTilt: CGSize {
        (isStaticExport || reduceMotion || UISnapshotLaunchConfig.isEnabled) ? .zero : tilt
    }

    var body: some View {
        let isDark = (colorScheme == .dark)
        let shadowX = -effectiveTilt.width * 4.5
        let shadowY = max(2.5, 4.5 - effectiveTilt.height * 3.0)
        let birdOffsetX = effectiveTilt.width * 1.8
        let birdOffsetY = effectiveTilt.height * 1.4

        ZStack {
            // 1. 手工暖陶有机波浪火漆底座
            Image("CanopyWaxSealOrganicBase")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: diameter, height: diameter)
                .brightness(isDark ? -0.04 : 0.0)
                .saturation(isDark ? 0.96 : 1.0)
                .waxSealSheenModifier(tilt: effectiveTilt, enabled: !isStaticExport && !reduceMotion && !UISnapshotLaunchConfig.isEnabled)

            // 2. 内圈温润香槟金釉面高光环（随陀螺仪斜向偏转）
            if showSoftRimGlow {
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color(hex: 0xFFF3D4).opacity(isDark ? 0.44 : 0.56),
                                Color(hex: 0xD9A96A).opacity(0.18),
                                Color(hex: 0x7A3D26).opacity(0.28)
                            ],
                            startPoint: UnitPoint(x: 0.15 - effectiveTilt.width * 0.25, y: 0.10 - effectiveTilt.height * 0.25),
                            endPoint: UnitPoint(x: 0.85 - effectiveTilt.width * 0.25, y: 0.90 - effectiveTilt.height * 0.25)
                        ),
                        lineWidth: max(0.9, diameter * 0.018)
                    )
                    .frame(width: diameter * 0.67, height: diameter * 0.67)
                    .allowsHitTesting(false)
            }

            // 3. 居中嵌印小圆雀（支持活态动画或静态浮雕导出，带柔和暖陶落影）
            Group {
                if let livingPerformance, !isStaticExport {
                    LivingCanopyBirdView(
                        performance: livingPerformance,
                        size: diameter * birdScale,
                        isStaticExport: false,
                        enableTickleEgg: false,
                        showGroundShadow: false
                    )
                } else {
                    Image(birdAsset)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: diameter * birdScale, height: diameter * birdScale)
                }
            }
            .shadow(
                color: Color(hex: 0x3D1C10).opacity(isDark ? 0.42 : 0.28),
                radius: max(1.5, diameter * 0.045),
                x: -effectiveTilt.width * 1.4,
                y: max(1.0, diameter * 0.028)
            )
            .offset(x: birdOffsetX, y: birdOffsetY)
        }
        .frame(width: diameter, height: diameter)
        .rotationEffect(.degrees(rotationDegrees))
        .shadow(
            color: Color(hex: isDark ? 0x050C08 : 0x3A1E12).opacity(isDark ? 0.48 : 0.28),
            radius: max(4, diameter * 0.11),
            x: shadowX,
            y: shadowY
        )
    }
}

private extension View {
    @ViewBuilder
    func waxSealSheenModifier(tilt: CGSize, enabled: Bool) -> some View {
        if #available(iOS 17.0, *), enabled {
            self.visualEffect { content, proxy in
                content.layerEffect(
                    ShaderLibrary.tactilePaperSheen(
                        .float2(Float(proxy.size.width), Float(proxy.size.height)),
                        .float2(Float(tilt.width), Float(tilt.height))
                    ),
                    maxSampleOffset: .zero
                )
            }
        } else {
            self
        }
    }
}
