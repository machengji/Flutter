import SwiftUI

// MARK: - Build 25 全站唯一统一森系柔光渐变矢量气象图标

struct BotanicalMoodIconView: View {
    let emotion: SmartEmotionCheckIn
    var size: CGFloat = 20
    var showBackdrop: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    init(emotion: SmartEmotionCheckIn, size: CGFloat = 20, showBackdrop: Bool = false) {
        self.emotion = emotion
        self.size = size
        self.showBackdrop = showBackdrop
    }

    init(mood: SmartNowMood, size: CGFloat = 20, showBackdrop: Bool = false) {
        switch mood {
        case .calm:
            self.emotion = .calm
        case .tense, .overloaded:
            self.emotion = .tense
        case .sad:
            self.emotion = .sad
        case .tired:
            self.emotion = .tired
        }
        self.size = size
        self.showBackdrop = showBackdrop
    }

    var body: some View {
        let isDark = (colorScheme == .dark)
        let glyphScale: CGFloat = showBackdrop ? 0.68 : 1.0

        ZStack {
            if showBackdrop {
                backdropCircle(isDark: isDark)
            }

            glyphView(isDark: isDark)
                .frame(width: size * glyphScale, height: size * glyphScale)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    // MARK: - 同色系极浅柔光圆形底衬

    @ViewBuilder
    private func backdropCircle(isDark: Bool) -> some View {
        let tint = backdropTintColor(isDark: isDark)
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        tint.opacity(isDark ? 0.28 : 0.18),
                        tint.opacity(isDark ? 0.12 : 0.08)
                    ],
                    center: .topLeading,
                    startRadius: 1,
                    endRadius: size * 0.75
                )
            )
            .overlay(
                Circle()
                    .stroke(tint.opacity(isDark ? 0.34 : 0.20), lineWidth: max(0.75, size * 0.035))
            )
    }

    private func backdropTintColor(isDark: Bool) -> Color {
        switch emotion {
        case .joyful:
            return Color(hex: isDark ? 0xF1BD62 : 0xE5A94C)
        case .calm:
            return Color(hex: isDark ? 0x6BB88B : 0x3D7A5A)
        case .tense:
            return Color(hex: isDark ? 0xEE9856 : 0xD97B34)
        case .anxious:
            return Color(hex: isDark ? 0x99AEC7 : 0x7A8EA8)
        case .sad:
            return Color(hex: isDark ? 0x7FA8CA : 0x5B86A8)
        case .tired:
            return Color(hex: isDark ? 0x93AB9F : 0x6F877D)
        }
    }

    // MARK: - 6 态分发（拆分为独立强类型 helper，防编译器推断超时）

    @ViewBuilder
    private func glyphView(isDark: Bool) -> some View {
        switch emotion {
        case .joyful:
            joyfulWeatherGlyph(isDark: isDark)
        case .calm:
            calmWeatherGlyph(isDark: isDark)
        case .tense:
            tenseWeatherGlyph(isDark: isDark)
        case .anxious:
            anxiousWeatherGlyph(isDark: isDark)
        case .sad:
            sadWeatherGlyph(isDark: isDark)
        case .tired:
            tiredWeatherGlyph(isDark: isDark)
        }
    }

    /// 1. 晴空暖阳（joyful）：暖杏金圆润太阳核心 + 8 道圆润短光束
    private func joyfulWeatherGlyph(isDark: Bool) -> some View {
        let coreLight = Color(hex: isDark ? 0xFFE5A3 : 0xF8D57E)
        let coreDeep = Color(hex: isDark ? 0xEA9E3B : 0xE5A94C)
        let rayColor = Color(hex: isDark ? 0xF4BD64 : 0xDE9636)

        return GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            let rayWidth = max(1.6, s * 0.105)
            let rayLength = max(2.2, s * 0.145)
            let rayRadius = s * 0.38

            ZStack {
                ForEach(0..<8, id: \.self) { idx in
                    Capsule(style: .continuous)
                        .fill(rayColor.opacity(0.92))
                        .frame(width: rayWidth, height: rayLength)
                        .offset(y: -rayRadius)
                        .rotationEffect(.degrees(Double(idx) * 45.0))
                }

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [coreLight, coreDeep],
                            center: UnitPoint(x: 0.36, y: 0.32),
                            startRadius: 0,
                            endRadius: s * 0.32
                        )
                    )
                    .frame(width: s * 0.48, height: s * 0.48)
                    .shadow(color: coreDeep.opacity(isDark ? 0.35 : 0.22), radius: s * 0.10, y: s * 0.03)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// 2. 晴朗微风（calm）：鼠尾草绿嫩叶日轮 + 1 道柔风弧线
    private func calmWeatherGlyph(isDark: Bool) -> some View {
        let leafTop = Color(hex: isDark ? 0x8ED1A8 : 0x62AC81)
        let leafBottom = Color(hex: isDark ? 0x4E946D : 0x357252)
        let breezeColor = Color(hex: isDark ? 0xB5E2C6 : 0x7AB996)

        return GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)

            ZStack {
                // 背景柔润微暖日轮
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(hex: isDark ? 0xCBE8D6 : 0xE6F4EB),
                                Color(hex: isDark ? 0x5EA37A : 0x9AD0B0).opacity(0.32)
                            ],
                            center: UnitPoint(x: 0.35, y: 0.3),
                            startRadius: 0,
                            endRadius: s * 0.36
                        )
                    )
                    .frame(width: s * 0.62, height: s * 0.62)
                    .offset(x: -s * 0.06, y: -s * 0.06)

                // 鼠尾草嫩叶核心
                BotanicalLeafShape()
                    .fill(
                        LinearGradient(
                            colors: [leafTop, leafBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: s * 0.56, height: s * 0.56)
                    .offset(x: -s * 0.04, y: -s * 0.04)

                // 底部一道柔风弧线
                BotanicalBreezeCurveShape()
                    .stroke(
                        breezeColor,
                        style: StrokeStyle(lineWidth: max(1.5, s * 0.088), lineCap: .round, lineJoin: .round)
                    )
                    .frame(width: s * 0.68, height: s * 0.24)
                    .offset(x: s * 0.10, y: s * 0.24)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// 3. 林间起风（tense）：两条平行律动清风弧 + 1 枚小叶点
    private func tenseWeatherGlyph(isDark: Bool) -> some View {
        let windStart = Color(hex: isDark ? 0xF3AF74 : 0xE48B48)
        let windEnd = Color(hex: isDark ? 0xD98245 : 0xC66828)
        let leafTint = Color(hex: isDark ? 0x86C79F : 0x4E8E68)

        return GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            let strokeW = max(1.5, s * 0.095)

            ZStack {
                BotanicalWindSpiralShape(hasCurl: true)
                    .stroke(
                        LinearGradient(colors: [windStart, windEnd], startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: strokeW, lineCap: .round, lineJoin: .round)
                    )
                    .frame(width: s * 0.80, height: s * 0.34)
                    .offset(x: -s * 0.02, y: -s * 0.14)

                BotanicalWindSpiralShape(hasCurl: false)
                    .stroke(
                        LinearGradient(colors: [windStart.opacity(0.82), windEnd.opacity(0.88)], startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: strokeW * 0.90, lineCap: .round, lineJoin: .round)
                    )
                    .frame(width: s * 0.66, height: s * 0.22)
                    .offset(x: -s * 0.06, y: s * 0.18)

                BotanicalLeafShape()
                    .fill(leafTint)
                    .frame(width: s * 0.22, height: s * 0.22)
                    .rotationEffect(.degrees(22))
                    .offset(x: s * 0.31, y: s * 0.16)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// 4. 云层偏厚（anxious）：双层景深叠云（柔薰雾灰蓝）
    private func anxiousWeatherGlyph(isDark: Bool) -> some View {
        let backCloudTop = Color(hex: isDark ? 0x8C9FB7 : 0xB8C6D8)
        let backCloudBottom = Color(hex: isDark ? 0x6C8099 : 0x91A3BA)
        let frontCloudTop = Color(hex: isDark ? 0xBCCAE0 : 0xDCE5F0)
        let frontCloudBottom = Color(hex: isDark ? 0x8FA3BD : 0xA8B9CF)

        return GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)

            ZStack {
                BotanicalCloudShape()
                    .fill(
                        LinearGradient(
                            colors: [backCloudTop, backCloudBottom],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: s * 0.70, height: s * 0.44)
                    .offset(x: s * 0.11, y: -s * 0.13)

                BotanicalCloudShape()
                    .fill(
                        LinearGradient(
                            colors: [frontCloudTop, frontCloudBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: s * 0.78, height: s * 0.50)
                    .offset(x: -s * 0.05, y: s * 0.11)
                    .shadow(color: backCloudBottom.opacity(0.24), radius: s * 0.06, y: s * 0.03)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// 5. 阵雨路过（sad）：温润圆云 + 3 滴错落小雨露（静谧雾蓝）
    private func sadWeatherGlyph(isDark: Bool) -> some View {
        let cloudTop = Color(hex: isDark ? 0xA2C2DC : 0xC2D9EB)
        let cloudBottom = Color(hex: isDark ? 0x6D96B8 : 0x7BA4C4)
        let dropTop = Color(hex: isDark ? 0x8EC3EA : 0x639AC4)
        let dropBottom = Color(hex: isDark ? 0x578BB5 : 0x4579A3)

        return GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            let dropGrad = LinearGradient(colors: [dropTop, dropBottom], startPoint: .top, endPoint: .bottom)

            ZStack {
                BotanicalCloudShape()
                    .fill(
                        LinearGradient(
                            colors: [cloudTop, cloudBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: s * 0.80, height: s * 0.48)
                    .offset(y: -s * 0.13)

                BotanicalRaindropShape()
                    .fill(dropGrad)
                    .frame(width: s * 0.14, height: s * 0.21)
                    .offset(x: -s * 0.20, y: s * 0.23)

                BotanicalRaindropShape()
                    .fill(dropGrad)
                    .frame(width: s * 0.15, height: s * 0.23)
                    .offset(x: 0, y: s * 0.29)

                BotanicalRaindropShape()
                    .fill(dropGrad)
                    .frame(width: s * 0.14, height: s * 0.21)
                    .offset(x: s * 0.20, y: s * 0.21)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// 6. 薄雾漫来（tired）：柔润弯月半掩柔雾条（暮雾绿）
    private func tiredWeatherGlyph(isDark: Bool) -> some View {
        let moonTop = Color(hex: isDark ? 0xB8CEC2 : 0x8EA99B)
        let moonBottom = Color(hex: isDark ? 0x7A9687 : 0x617B6E)
        let mistTop = Color(hex: isDark ? 0xC6D8CE : 0xB3C7BC)
        let mistBottom = Color(hex: isDark ? 0x8FA69A : 0x8CA296)

        return GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)

            ZStack {
                BotanicalMoonCrescentShape()
                    .fill(
                        LinearGradient(
                            colors: [moonTop, moonBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: s * 0.56, height: s * 0.56)
                    .offset(x: -s * 0.08, y: -s * 0.09)

                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [mistTop.opacity(0.92), mistBottom.opacity(0.84)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: s * 0.66, height: max(2.0, s * 0.125))
                    .offset(x: s * 0.06, y: s * 0.13)

                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [mistTop.opacity(0.75), mistBottom.opacity(0.68)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: s * 0.50, height: max(1.8, s * 0.11))
                    .offset(x: -s * 0.06, y: s * 0.30)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

// MARK: - 矢量基础几何形状

private struct BotanicalLeafShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.16, y: h * 0.84))
        p.addCurve(
            to: CGPoint(x: w * 0.88, y: h * 0.14),
            control1: CGPoint(x: w * 0.12, y: h * 0.30),
            control2: CGPoint(x: w * 0.50, y: h * 0.10)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.16, y: h * 0.84),
            control1: CGPoint(x: w * 0.86, y: h * 0.58),
            control2: CGPoint(x: w * 0.58, y: h * 0.88)
        )
        p.closeSubpath()
        return p
    }
}

private struct BotanicalBreezeCurveShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.04, y: h * 0.65))
        p.addCurve(
            to: CGPoint(x: w * 0.94, y: h * 0.42),
            control1: CGPoint(x: w * 0.34, y: h * 0.18),
            control2: CGPoint(x: w * 0.64, y: h * 0.88)
        )
        return p
    }
}

private struct BotanicalWindSpiralShape: Shape {
    let hasCurl: Bool

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        if hasCurl {
            p.move(to: CGPoint(x: w * 0.05, y: h * 0.66))
            p.addCurve(
                to: CGPoint(x: w * 0.78, y: h * 0.66),
                control1: CGPoint(x: w * 0.32, y: h * 0.52),
                control2: CGPoint(x: w * 0.54, y: h * 0.76)
            )
            p.addCurve(
                to: CGPoint(x: w * 0.72, y: h * 0.18),
                control1: CGPoint(x: w * 0.96, y: h * 0.66),
                control2: CGPoint(x: w * 0.94, y: h * 0.16)
            )
            p.addCurve(
                to: CGPoint(x: w * 0.60, y: h * 0.36),
                control1: CGPoint(x: w * 0.62, y: h * 0.18),
                control2: CGPoint(x: w * 0.58, y: h * 0.28)
            )
        } else {
            p.move(to: CGPoint(x: w * 0.06, y: h * 0.50))
            p.addCurve(
                to: CGPoint(x: w * 0.92, y: h * 0.50),
                control1: CGPoint(x: w * 0.36, y: h * 0.22),
                control2: CGPoint(x: w * 0.66, y: h * 0.78)
            )
        }
        return p
    }
}

private struct BotanicalCloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        let baseY = h * 0.88
        let leftRadius = h * 0.28
        let rightRadius = h * 0.24
        p.move(to: CGPoint(x: w * 0.24, y: baseY))
        p.addLine(to: CGPoint(x: w * 0.78, y: baseY))
        p.addArc(
            center: CGPoint(x: w * 0.78, y: baseY - rightRadius),
            radius: rightRadius,
            startAngle: .degrees(90),
            endAngle: .degrees(-70),
            clockwise: true
        )
        p.addCurve(
            to: CGPoint(x: w * 0.34, y: h * 0.28),
            control1: CGPoint(x: w * 0.76, y: h * 0.08),
            control2: CGPoint(x: w * 0.44, y: h * 0.02)
        )
        p.addArc(
            center: CGPoint(x: w * 0.24, y: baseY - leftRadius),
            radius: leftRadius,
            startAngle: .degrees(-110),
            endAngle: .degrees(90),
            clockwise: true
        )
        p.closeSubpath()
        return p
    }
}

private struct BotanicalRaindropShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.50, y: 0))
        p.addCurve(
            to: CGPoint(x: w * 0.96, y: h * 0.64),
            control1: CGPoint(x: w * 0.74, y: h * 0.26),
            control2: CGPoint(x: w * 0.96, y: h * 0.46)
        )
        p.addArc(
            center: CGPoint(x: w * 0.50, y: h * 0.64),
            radius: w * 0.46,
            startAngle: .degrees(0),
            endAngle: .degrees(180),
            clockwise: false
        )
        p.addCurve(
            to: CGPoint(x: w * 0.50, y: 0),
            control1: CGPoint(x: w * 0.04, y: h * 0.46),
            control2: CGPoint(x: w * 0.26, y: h * 0.26)
        )
        p.closeSubpath()
        return p
    }
}

private struct BotanicalMoonCrescentShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.62, y: h * 0.08))
        p.addCurve(
            to: CGPoint(x: w * 0.90, y: h * 0.72),
            control1: CGPoint(x: w * 0.14, y: h * 0.16),
            control2: CGPoint(x: w * 0.20, y: h * 0.88)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.62, y: h * 0.08),
            control1: CGPoint(x: w * 0.50, y: h * 0.68),
            control2: CGPoint(x: w * 0.40, y: h * 0.30)
        )
        p.closeSubpath()
        return p
    }
}
