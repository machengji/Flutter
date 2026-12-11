import SwiftUI

/// 「微步」无印呼吸一笔画唤醒小圆雀开屏
/// - 60fps 纯矢量细枝 + 栖枝小圆雀一笔画勾勒（零分叉叶、零英文副标、零开屏震动）
/// - 笔锋落定后青玉淡彩洇染，小圆雀自然轻眨眼 0.16s，「微步」衬线字距优雅收拢，晨雾模糊轻褪入主页
struct LaunchSplashOverlay: View {
    var onWillExit: (() -> Void)? = nil
    let onFinished: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var strokeProgress: CGFloat = 0.0
    @State private var washVisible: Bool = false
    @State private var isBlinking: Bool = false
    @State private var titleVisible: Bool = false
    @State private var isFadingOut: Bool = false
    @State private var hasFinished: Bool = false
    @State private var exitTask: Task<Void, Never>? = nil

    private var isDark: Bool { colorScheme == .dark }

    private var bgGradient: LinearGradient {
        if isDark {
            return LinearGradient(
                stops: [
                    .init(color: Color(hex: 0x0A1510), location: 0.0),
                    .init(color: Color(hex: 0x0F1F18), location: 0.55),
                    .init(color: Color(hex: 0x13261E), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            stops: [
                .init(color: Color(hex: 0xF8FAF6), location: 0.0),
                .init(color: Color(hex: 0xFBF9F4), location: 0.52),
                .init(color: Color(hex: 0xF2F7F3), location: 1.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        ZStack {
            bgGradient
                .ignoresSafeArea()

            VStack(spacing: 26) {
                ZStack {
                    // 1. 笔锋收尾后洇出的莫兰迪青玉水彩余韵
                    MinimalistBirdBranchFillShape()
                        .fill(
                            LinearGradient(
                                colors: isDark
                                    ? [
                                        Color(hex: 0x6FAF8E).opacity(0.22),
                                        Color(hex: 0x3D6E57).opacity(0.12)
                                    ]
                                    : [
                                        Color(hex: 0x86B59C).opacity(0.22),
                                        Color(hex: 0x5B8F74).opacity(0.10)
                                    ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .opacity(washVisible ? 1.0 : 0.0)
                        .animation(.easeOut(duration: 0.42), value: washVisible)

                    // 2. 一笔画矢量细枝 + 小圆雀背弧轮廓 + 嫩芽单叶
                    MinimalistBirdBranchLineShape()
                        .trim(from: 0.0, to: strokeProgress)
                        .stroke(
                            LinearGradient(
                                colors: isDark
                                    ? [Color(hex: 0x9BD0B4), Color(hex: 0xD7EBDF)]
                                    : [Color(hex: 0x264D3B), Color(hex: 0x4E8369)],
                                startPoint: .bottomLeading,
                                endPoint: .topTrailing
                            ),
                            style: StrokeStyle(lineWidth: 2.15, lineCap: .round, lineJoin: .round)
                        )

                    // 3. 灵动点睛：笔锋落定后轻眨眼 0.16s（微笑弯眼轻闭再舒展）
                    MinimalistBirdEyeBlinkMark(isBlinking: isBlinking, isDark: isDark)
                        .opacity(washVisible ? 1.0 : 0.0)
                        .animation(.easeOut(duration: 0.28), value: washVisible)
                }
                .frame(width: 96, height: 96)

                Text("微步")
                    .font(.system(size: 26, weight: .medium, design: .serif))
                    .foregroundColor(isDark ? Color(hex: 0xE6F1EA) : Color(hex: 0x1D3B2D))
                    .tracking(titleVisible ? 7.0 : 11.0)
                    .offset(y: titleVisible ? 0 : 7)
                    .opacity(titleVisible ? 1.0 : 0.0)
                    .animation(.easeOut(duration: 0.44), value: titleVisible)
            }
            .offset(y: -16)
            .blur(radius: isFadingOut ? 5.0 : 0.0)
            .scaleEffect(isFadingOut ? 1.024 : 1.0)
        }
        .opacity(isFadingOut ? 0.0 : 1.0)
        .contentShape(Rectangle())
        .allowsHitTesting(!isFadingOut)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_splash")
        .onTapGesture {
            triggerExit()
        }
        .onAppear {
            startChoreography()
        }
        .onDisappear {
            exitTask?.cancel()
            exitTask = nil
        }
    }

    private func startChoreography() {
        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled {
            strokeProgress = 1.0
            washVisible = true
            titleVisible = true
            return
        }
        #endif

        if reduceMotion {
            strokeProgress = 1.0
            washVisible = true
            titleVisible = true
            exitTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 520_000_000)
                if !Task.isCancelled { triggerExit() }
            }
            return
        }

        exitTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 40_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.timingCurve(0.22, 0.85, 0.36, 1.0, duration: 0.62)) {
                strokeProgress = 1.0
            }

            try? await Task.sleep(nanoseconds: 380_000_000)
            guard !Task.isCancelled else { return }
            washVisible = true
            titleVisible = true

            // 自然轻眨眼 0.16s
            try? await Task.sleep(nanoseconds: 220_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.08)) { isBlinking = true }
            try? await Task.sleep(nanoseconds: 140_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.10)) { isBlinking = false }

            // 停驻留白 0.42s 后晨雾般模糊淡出
            try? await Task.sleep(nanoseconds: 420_000_000)
            guard !Task.isCancelled else { return }
            triggerExit()
        }
    }

    private func triggerExit() {
        guard !hasFinished else { return }
        hasFinished = true
        exitTask?.cancel()
        onWillExit?()
        withAnimation(.easeInOut(duration: 0.32)) {
            isFadingOut = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.33) {
            onFinished()
        }
    }
}

/// 极简「栖枝小圆雀」一笔画矢量路径：细枝弧 -> 枝梢单叶 -> 小圆雀浑圆背腹 -> 头顶一叶嫩芽
private struct MinimalistBirdBranchLineShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()

        // 1. 下方微扬细枝
        p.move(to: CGPoint(x: w * 0.16, y: h * 0.77))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.84, y: h * 0.67),
            control: CGPoint(x: w * 0.48, y: h * 0.74)
        )

        // 2. 枝梢左端一点单叶
        p.move(to: CGPoint(x: w * 0.24, y: h * 0.75))
        p.addCurve(
            to: CGPoint(x: w * 0.14, y: h * 0.56),
            control1: CGPoint(x: w * 0.16, y: h * 0.70),
            control2: CGPoint(x: w * 0.12, y: h * 0.62)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.27, y: h * 0.72),
            control1: CGPoint(x: w * 0.23, y: h * 0.56),
            control2: CGPoint(x: w * 0.29, y: h * 0.64)
        )

        // 3. 小圆雀浑圆轮廓（胸腹底部 -> 头顶 -> 圆背 -> 微翘小尾）
        p.move(to: CGPoint(x: w * 0.42, y: h * 0.70))
        p.addCurve(
            to: CGPoint(x: w * 0.35, y: h * 0.44),
            control1: CGPoint(x: w * 0.30, y: h * 0.66),
            control2: CGPoint(x: w * 0.29, y: h * 0.52)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.66, y: h * 0.36),
            control1: CGPoint(x: w * 0.41, y: h * 0.30),
            control2: CGPoint(x: w * 0.58, y: h * 0.28)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.76, y: h * 0.62),
            control1: CGPoint(x: w * 0.75, y: h * 0.43),
            control2: CGPoint(x: w * 0.78, y: h * 0.54)
        )
        // 小尾巴一撇 + 收回腹底
        p.addLine(to: CGPoint(x: w * 0.86, y: h * 0.55))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.42, y: h * 0.70),
            control: CGPoint(x: w * 0.66, y: h * 0.71)
        )

        // 4. 头顶 1 片舒展嫩芽单叶
        p.move(to: CGPoint(x: w * 0.49, y: h * 0.31))
        p.addCurve(
            to: CGPoint(x: w * 0.61, y: h * 0.17),
            control1: CGPoint(x: w * 0.49, y: h * 0.22),
            control2: CGPoint(x: w * 0.54, y: h * 0.17)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.50, y: h * 0.31),
            control1: CGPoint(x: w * 0.60, y: h * 0.25),
            control2: CGPoint(x: w * 0.55, y: h * 0.30)
        )

        return p
    }
}

/// 淡青羽水彩洇墨填充轮廓
private struct MinimalistBirdBranchFillShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()

        // 小圆雀背羽晕染
        p.move(to: CGPoint(x: w * 0.35, y: h * 0.47))
        p.addCurve(
            to: CGPoint(x: w * 0.66, y: h * 0.36),
            control1: CGPoint(x: w * 0.41, y: h * 0.30),
            control2: CGPoint(x: w * 0.58, y: h * 0.28)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.76, y: h * 0.62),
            control1: CGPoint(x: w * 0.75, y: h * 0.43),
            control2: CGPoint(x: w * 0.78, y: h * 0.54)
        )
        p.addQuadCurve(
            to: CGPoint(x: w * 0.35, y: h * 0.47),
            control: CGPoint(x: w * 0.55, y: h * 0.56)
        )
        p.closeSubpath()

        // 头顶单叶微绿
        p.move(to: CGPoint(x: w * 0.49, y: h * 0.31))
        p.addCurve(
            to: CGPoint(x: w * 0.61, y: h * 0.17),
            control1: CGPoint(x: w * 0.49, y: h * 0.22),
            control2: CGPoint(x: w * 0.54, y: h * 0.17)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.50, y: h * 0.31),
            control1: CGPoint(x: w * 0.60, y: h * 0.25),
            control2: CGPoint(x: w * 0.55, y: h * 0.30)
        )
        p.closeSubpath()

        return p
    }
}

/// 极简笑眼（含 0.16s 眨眼状态）与点睛暖杏小喙
private struct MinimalistBirdEyeBlinkMark: View {
    let isBlinking: Bool
    let isDark: Bool

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let ink = isDark ? Color(hex: 0xD7EBDF) : Color(hex: 0x264D3B)
            let beakColor = Color(hex: 0xDFA273)

            // 眼睛（微笑上弯 vs 眨眼下平）
            var eye = Path()
            let ex = w * 0.43
            let ey = h * 0.48
            eye.move(to: CGPoint(x: ex - 4.5, y: ey))
            eye.addQuadCurve(
                to: CGPoint(x: ex + 4.5, y: ey),
                control: CGPoint(x: ex, y: isBlinking ? ey + 2.5 : ey - 4.0)
            )
            ctx.stroke(eye, with: .color(ink), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))

            // 点睛暖杏小喙
            var beak = Path()
            beak.move(to: CGPoint(x: w * 0.34, y: h * 0.49))
            beak.addLine(to: CGPoint(x: w * 0.275, y: h * 0.515))
            beak.addLine(to: CGPoint(x: w * 0.335, y: h * 0.54))
            beak.closeSubpath()
            ctx.fill(beak, with: .color(beakColor))
        }
        .allowsHitTesting(false)
    }
}
