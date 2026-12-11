import SwiftUI

/// 高定手作釉面 CTA 胶囊按钮（彻底消除突兀荧光纯绿）
/// - 浅色模式：温润暖陶琥珀釉渐变（#B96E4D -> #964F35）+ 顶部柔白玻璃雾光 + 暖香槟金双细边 + 温润象牙白字
/// - 深色模式：深森熏玉磨砂玻璃（#1A3529 -> #10241C，严格守卫 iOS 26 .glassEffect & reduceTransparency）+ 随陀螺仪倾角沿边游走的香槟金流光边框 + 月光米金字
struct ArtisanEditorialPillButton<LeadingContent: View>: View {
    enum SizePreset {
        case primaryCTA   // 高度 50pt，欢迎信底部主 CTA / 空态主按钮
        case compactSeal  // 高度 34pt，L1 浮条「盖章留念」/ 紧凑动作钮
    }

    let title: String
    var preset: SizePreset = .primaryCTA
    var tilt: CGSize = .zero
    var isDisabled: Bool = false
    var expandsToFullWidth: Bool = false
    let action: () -> Void
    @ViewBuilder let leading: () -> LeadingContent

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(
        title: String,
        preset: SizePreset = .primaryCTA,
        tilt: CGSize = .zero,
        isDisabled: Bool = false,
        expandsToFullWidth: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder leading: @escaping () -> LeadingContent
    ) {
        self.title = title
        self.preset = preset
        self.tilt = tilt
        self.isDisabled = isDisabled
        self.expandsToFullWidth = expandsToFullWidth
        self.action = action
        self.leading = leading
    }

    private var isDark: Bool { colorScheme == .dark }
    private var effectiveTilt: CGSize {
        (reduceMotion || UISnapshotLaunchConfig.isEnabled) ? .zero : tilt
    }

    private var height: CGFloat {
        switch preset {
        case .primaryCTA: return 50
        case .compactSeal: return 34
        }
    }

    private var horizontalPadding: CGFloat {
        switch preset {
        case .primaryCTA: return 22
        case .compactSeal: return 12
        }
    }

    private var fontSize: CGFloat {
        switch preset {
        case .primaryCTA: return 14.5
        case .compactSeal: return 11.5
        }
    }

    private var textColor: Color {
        isDark ? Color(hex: 0xF3E2BA) : Color(hex: 0xFFFDF8)
    }

    var body: some View {
        Button {
            action()
        } label: {
            let labelRow = HStack(spacing: preset == .primaryCTA ? 10 : 5) {
                leading()
                Text(title)
                    .font(.system(size: fontSize, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.86)
            }
            .foregroundColor(textColor)
            .padding(.horizontal, horizontalPadding)
            .frame(maxWidth: expandsToFullWidth ? .infinity : nil)
            .frame(height: height)
            .background {
                buttonSurfaceBackground
            }
            .clipShape(Capsule())
            .overlay {
                buttonRimOverlay
            }
            .shadow(
                color: isDark
                    ? Color(hex: 0x050C09).opacity(0.50)
                    : Color(hex: 0x7E4028).opacity(preset == .primaryCTA ? 0.28 : 0.20),
                radius: preset == .primaryCTA ? 12 : 6,
                x: -effectiveTilt.width * 3.0,
                y: preset == .primaryCTA ? 5 : 2.5
            )

            if isDark && !reduceTransparency {
                #if compiler(>=6.2)
                if #available(iOS 26.0, *) {
                    labelRow
                        .glassEffect(.regular.tint(Color(hex: 0x1A3529).opacity(0.28)).interactive(), in: .capsule)
                } else {
                    labelRow
                }
                #else
                labelRow
                #endif
            } else {
                labelRow
            }
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: preset == .primaryCTA ? 0.96 : 0.94))
        .opacity(isDisabled ? 0.48 : 1.0)
        .saturation(isDisabled ? 0.72 : 1.0)
        .disabled(isDisabled)
    }

    private var usesNativeLiquidGlass: Bool {
        guard isDark && !reduceTransparency else { return false }
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            return true
        }
        #endif
        return false
    }

    @ViewBuilder
    private var buttonSurfaceBackground: some View {
        if isDark {
            let topOpacity: Double = reduceTransparency ? 1.0 : (usesNativeLiquidGlass ? 0.62 : 0.94)
            let botOpacity: Double = reduceTransparency ? 1.0 : (usesNativeLiquidGlass ? 0.70 : 0.96)
            ZStack {
                LinearGradient(
                    colors: [
                        Color(hex: 0x1A3529).opacity(topOpacity),
                        Color(hex: 0x10241C).opacity(botOpacity)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // 顶部轻柔月光熏玉微雾
                LinearGradient(
                    stops: [
                        .init(color: Color(hex: 0xEED7A1).opacity(0.14), location: 0.0),
                        .init(color: Color.clear, location: 0.48),
                        .init(color: Color(hex: 0x06100C).opacity(0.24), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        } else {
            ZStack {
                // 温润暖陶琥珀釉渐变（#B96E4D -> #964F35）
                LinearGradient(
                    colors: [
                        Color(hex: 0xB96E4D),
                        Color(hex: 0xA85F41),
                        Color(hex: 0x964F35)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // 顶部柔白玻璃釉光雾
                LinearGradient(
                    stops: [
                        .init(color: Color.white.opacity(0.26), location: 0.0),
                        .init(color: Color.white.opacity(0.06), location: 0.44),
                        .init(color: Color(hex: 0x612A16).opacity(0.14), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // 随陀螺仪柔和扫过的釉面微光
                LinearGradient(
                    colors: [
                        Color.clear,
                        Color(hex: 0xFFE9C9).opacity(0.18),
                        Color.clear
                    ],
                    startPoint: UnitPoint(x: 0.12 + effectiveTilt.width * 0.34, y: 0.0),
                    endPoint: UnitPoint(x: 0.62 + effectiveTilt.width * 0.34, y: 1.0)
                )
            }
        }
    }

    @ViewBuilder
    private var buttonRimOverlay: some View {
        let shimmerAngle = Angle.degrees(Double(effectiveTilt.width) * 58.0 - Double(effectiveTilt.height) * 32.0 - 25.0)
        if isDark {
            // 深色模式：随陀螺仪倾角沿胶囊轮廓游走的香槟金流光边框
            ZStack {
                Capsule()
                    .strokeBorder(
                        AngularGradient(
                            gradient: Gradient(stops: [
                                .init(color: Color(hex: 0xE9CE91).opacity(0.26), location: 0.00),
                                .init(color: Color(hex: 0xFBF0CE).opacity(0.86), location: 0.16),
                                .init(color: Color(hex: 0xD5B26E).opacity(0.32), location: 0.36),
                                .init(color: Color(hex: 0x8AB69E).opacity(0.22), location: 0.64),
                                .init(color: Color(hex: 0xF3DCA5).opacity(0.72), location: 0.84),
                                .init(color: Color(hex: 0xE9CE91).opacity(0.26), location: 1.00)
                            ]),
                            center: .center,
                            angle: shimmerAngle
                        ),
                        lineWidth: 1.15
                    )

                Capsule()
                    .inset(by: 1.3)
                    .strokeBorder(Color(hex: 0xF7E8C3).opacity(0.14), lineWidth: 0.6)
            }
            .allowsHitTesting(false)
        } else {
            // 浅色模式：暖香槟金外细边 + 釉白柔光内细边双细边工艺
            ZStack {
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color(hex: 0xF2D8A7).opacity(0.82),
                                Color(hex: 0xD3A468).opacity(0.55),
                                Color(hex: 0xE8C794).opacity(0.75)
                            ],
                            startPoint: UnitPoint(x: 0.15 + effectiveTilt.width * 0.25, y: 0.0),
                            endPoint: UnitPoint(x: 0.85 + effectiveTilt.width * 0.25, y: 1.0)
                        ),
                        lineWidth: 1.05
                    )

                Capsule()
                    .inset(by: 1.4)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.40),
                                Color.white.opacity(0.06)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.65
                    )
            }
            .allowsHitTesting(false)
        }
    }
}

extension ArtisanEditorialPillButton where LeadingContent == EmptyView {
    init(
        title: String,
        preset: SizePreset = .primaryCTA,
        tilt: CGSize = .zero,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(title: title, preset: preset, tilt: tilt, isDisabled: isDisabled, action: action) {
            EmptyView()
        }
    }
}

/// 柔化选中态微胶囊（替代欢迎信「10 秒小事」等处突兀纯绿填充）
struct ArtisanSoftSelectableChip: View {
    let title: String
    let isSelected: Bool
    let isDark: Bool
    let inkBody: Color
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 3.5) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9.5, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
            }
            .padding(.horizontal, 9.5)
            .padding(.vertical, 6)
            .foregroundColor(
                isSelected
                    ? (isDark ? Color(hex: 0xF6E6BF) : Color(hex: 0x7A3D24))
                    : inkBody
            )
            .background {
                Capsule()
                    .fill(
                        isSelected
                            ? (isDark
                                ? LinearGradient(colors: [Color(hex: 0x3D2B1F).opacity(0.92), Color(hex: 0x2A1F18).opacity(0.96)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                : LinearGradient(colors: [Color(hex: 0xF6E5D6), Color(hex: 0xEDD4BF)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            : LinearGradient(
                                colors: isDark
                                    ? [Color.white.opacity(0.07), Color.white.opacity(0.05)]
                                    : [Color.white.opacity(0.88), Color(hex: 0xFAF6EE).opacity(0.90)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
            }
            .overlay(
                Capsule()
                    .stroke(
                        isSelected
                            ? (isDark ? Color(hex: 0xE6C482).opacity(0.65) : Color(hex: 0xB96E4D).opacity(0.55))
                            : (isDark ? Color(hex: 0x9AD6B6).opacity(0.22) : Color(hex: 0xC6B59C).opacity(0.45)),
                        lineWidth: isSelected ? 1.1 : 0.9
                    )
            )
        }
        .buttonStyle(.plain)
    }
}
