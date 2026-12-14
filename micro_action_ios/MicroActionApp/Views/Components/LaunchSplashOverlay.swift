import SwiftUI

/// 无印良品（MUJI）极简一笔画简笔画开屏
/// - 纯净暖宣纸白 / 素墨炭灰底色（无杂乱光晕、无厚重圆盘投影）
/// - 0.72 秒单色炭墨细线一气呵成勾勒细枝嫩芽与栖枝小圆雀轮廓
/// - 落笔后轻眨眼 0.14s + 极小森绿嫩芽点睛，「微步」衬线字标优雅淡入
struct LaunchSplashOverlay: View {
    var onWillExit: (() -> Void)? = nil
    let onFinished: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var strokeProgress: CGFloat = 0.0
    @State private var accentVisible: Bool = false
    @State private var isBlinking: Bool = false
    @State private var titleVisible: Bool = false
    @State private var isFadingOut: Bool = false
    @State private var hasFinished: Bool = false
    @State private var exitTask: Task<Void, Never>? = nil

    private var isDark: Bool { colorScheme == .dark }

    private var paperBackground: Color {
        isDark ? Color(hex: 0x141615) : Color(hex: 0xFAF8F4)
    }

    private var inkStrokeColor: Color {
        isDark ? Color(hex: 0xE6E4DE) : Color(hex: 0x262626)
    }

    private var leafDotColor: Color {
        isDark ? Color(hex: 0x6DB892) : Color(hex: 0x3D7A5E)
    }

    var body: some View {
        ZStack {
            paperBackground
                .ignoresSafeArea()

            VStack(spacing: 24) {
                ZStack {
                    // 1. MUJI 炭墨细线一笔画（细枝 + 圆润小圆雀轮廓 + 头顶单片小叶）
                    MujiSingleStrokeBirdShape()
                        .trim(from: 0.0, to: strokeProgress)
                        .stroke(
                            inkStrokeColor,
                            style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
                        )

                    // 2. 落笔后的一点极简森绿嫩叶点睛
                    Circle()
                        .fill(leafDotColor.opacity(accentVisible ? 0.92 : 0.0))
                        .frame(width: 5.5, height: 5.5)
                        .offset(x: 4.5, y: -33.5)
                        .scaleEffect(accentVisible ? 1.0 : 0.4)
                        .animation(.easeOut(duration: 0.25), value: accentVisible)

                    // 3. 点睛眨眼（弯线轻闭 0.14s）
                    MujiBirdEyeMark(isBlinking: isBlinking, color: inkStrokeColor)
                        .opacity(accentVisible ? 1.0 : 0.0)
                        .animation(.easeOut(duration: 0.22), value: accentVisible)
                }
                .frame(width: 96, height: 96)

                Text("微步")
                    .font(.system(size: 24, weight: .regular, design: .serif))
                    .foregroundColor(inkStrokeColor)
                    .tracking(titleVisible ? 9.0 : 12.0)
                    .offset(y: titleVisible ? 0 : 6)
                    .opacity(titleVisible ? 1.0 : 0.0)
                    .animation(.easeOut(duration: 0.36), value: titleVisible)
            }
            .offset(y: -14)
            .scaleEffect(isFadingOut ? 1.018 : 1.0)
        }
        .opacity(isFadingOut ? 0.0 : 1.0)
        .contentShape(Rectangle())
        .allowsHitTesting(!isFadingOut)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ui_snapshot_ready_launch_splash")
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
            accentVisible = true
            titleVisible = true
            isFadingOut = false
            return
        }
        #endif

        if reduceMotion {
            strokeProgress = 1.0
            accentVisible = true
            titleVisible = true
            scheduleExit(after: 0.42)
            return
        }

        withAnimation(.easeInOut(duration: 0.68)) {
            strokeProgress = 1.0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.56) {
            accentVisible = true
            titleVisible = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.72) {
            withAnimation(.easeInOut(duration: 0.09)) {
                isBlinking = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) {
                withAnimation(.easeInOut(duration: 0.11)) {
                    isBlinking = false
                }
            }
        }

        scheduleExit(after: 1.02)
    }

    private func scheduleExit(after delay: Double) {
        exitTask?.cancel()
        exitTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            triggerExit()
        }
    }

    private func triggerExit() {
        guard !hasFinished else { return }
        hasFinished = true
        exitTask?.cancel()
        exitTask = nil
        onWillExit?()
        withAnimation(.easeOut(duration: 0.24)) {
            isFadingOut = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
            onFinished()
        }
    }
}

/// MUJI 风格纯矢量单线细枝 + 圆润栖枝小圆雀简笔画轮廓
private struct MujiSingleStrokeBirdShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        func p(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + nx * w, y: rect.minY + ny * h)
        }

        var path = Path()
        // 1. 从左下优雅一笔微弯细枝划过底座至右端新芽
        path.move(to: p(0.14, 0.78))
        path.addCurve(to: p(0.86, 0.72), control1: p(0.36, 0.75), control2: p(0.64, 0.77))
        // 右侧支梢回转上挑到小圆雀尾部
        path.addQuadCurve(to: p(0.76, 0.58), control: p(0.82, 0.64))
        // 2. 尾羽轻挑 -> 背部圆弧 -> 头顶圆冠
        path.addCurve(to: p(0.50, 0.24), control1: p(0.75, 0.36), control2: p(0.65, 0.23))
        // 3. 头顶小单叶简化弧
        path.addQuadCurve(to: p(0.56, 0.14), control: p(0.50, 0.17))
        path.addQuadCurve(to: p(0.47, 0.24), control: p(0.49, 0.18))
        // 4. 前额 -> 小巧喙尖 -> 饱满圆肚皮落在细枝上
        path.addQuadCurve(to: p(0.30, 0.37), control: p(0.34, 0.25))
        path.addLine(to: p(0.24, 0.39))
        path.addLine(to: p(0.30, 0.42))
        path.addCurve(to: p(0.58, 0.74), control1: p(0.27, 0.58), control2: p(0.40, 0.74))
        // 5. 胸前小翅极简一道内弧收笔
        path.move(to: p(0.49, 0.48))
        path.addQuadCurve(to: p(0.69, 0.60), control: p(0.58, 0.59))

        return path
    }
}

private struct MujiBirdEyeMark: View {
    let isBlinking: Bool
    let color: Color

    var body: some View {
        Group {
            if isBlinking {
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 2))
                    p.addQuadCurve(to: CGPoint(x: 6, y: 2), control: CGPoint(x: 3, y: 4.5))
                }
                .stroke(color, style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
                .frame(width: 6, height: 4)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 3.4, height: 3.4)
            }
        }
        .offset(x: -11, y: -12)
    }
}
