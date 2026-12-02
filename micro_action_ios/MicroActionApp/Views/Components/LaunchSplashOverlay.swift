import SwiftUI

/// 「微步 / TinyStep」东方极简矢量一笔画开屏（60fps 纯贝塞尔嫩芽勾勒 + 衬线字标浮现 + 晨雾消散，全程零震动）
struct LaunchSplashOverlay: View {
    let onFinished: () -> Void

    @State private var strokeProgress: CGFloat = 0.0
    @State private var leafTintVisible: Bool = false
    @State private var titleVisible: Bool = false
    @State private var isFadingOut: Bool = false
    @State private var hasFinished: Bool = false

    var body: some View {
        ZStack {
            // 极净东方宣纸暖白渐变（高定大留白，无任何杂乱色块）
            LinearGradient(
                stops: [
                    .init(color: Color(hex: 0xF8FAF6), location: 0.0),
                    .init(color: Color(hex: 0xFBF9F4), location: 0.52),
                    .init(color: Color(hex: 0xF2F7F3), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                // 1. 纯矢量极细翡翠嫩芽「一笔画」舞台（无方块、无贴纸、60fps 丝滑勾勒）
                ZStack {
                    // 笔锋落定后浮现的一抹极淡翡翠水彩余韵（仅 10% 透明度，温润不厚重）
                    OrientalSproutFillShape()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0x52B788).opacity(0.14),
                                    Color(hex: 0x2D6A4F).opacity(0.06)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .opacity(leafTintVisible ? 1.0 : 0.0)
                        .animation(.easeOut(duration: 0.42), value: leafTintVisible)

                    // 一笔画主线条（大地弧线 -> 细茎抽芽 -> 左叶 -> 右叶一气呵成）
                    OrientalSproutLineShape()
                        .trim(from: 0.0, to: strokeProgress)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0x214E3A),
                                    Color(hex: 0x3A7D5C),
                                    Color(hex: 0x52A57A)
                                ],
                                startPoint: .bottomLeading,
                                endPoint: .topTrailing
                            ),
                            style: StrokeStyle(
                                lineWidth: 2.1,
                                lineCap: .round,
                                lineJoin: .round
                            )
                        )
                }
                .frame(width: 84, height: 84)

                // 2. 东方衬线字标（随笔锋收尾轻柔浮现，字距微收自带呼吸感）
                VStack(spacing: 8) {
                    Text("微步")
                        .font(.system(size: 25, weight: .medium, design: .serif))
                        .foregroundColor(Color(hex: 0x1D3B2D))
                        .tracking(titleVisible ? 7.0 : 11.0)

                    Text("TINYSTEP")
                        .font(.system(size: 9.5, weight: .regular, design: .default))
                        .foregroundColor(Color(hex: 0x2D5A45).opacity(0.45))
                        .tracking(4.5)
                }
                .offset(y: titleVisible ? 0 : 7)
                .opacity(titleVisible ? 1.0 : 0.0)
                .animation(.easeOut(duration: 0.46), value: titleVisible)
            }
            .offset(y: -18)
            .blur(radius: isFadingOut ? 5.0 : 0.0)
            .scaleEffect(isFadingOut ? 1.025 : 1.0)
        }
        .opacity(isFadingOut ? 0.0 : 1.0)
        .contentShape(Rectangle())
        .allowsHitTesting(!isFadingOut)
        .onTapGesture {
            triggerExit()
        }
        .onAppear {
            // 0.04s 起笔：一笔画 60fps 丝滑勾勒嫩芽（0.62s）
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                withAnimation(.timingCurve(0.22, 0.85, 0.36, 1.0, duration: 0.62)) {
                    strokeProgress = 1.0
                }
            }
            // 0.40s 笔锋即将落定：衬线字标与极淡叶韵柔和浮现
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.40) {
                leafTintVisible = true
                titleVisible = true
            }
            // 1.12s 晨雾般柔和消散退场（总计 ~1.44s，全程零震动）
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.12) {
                triggerExit()
            }
        }
    }

    private func triggerExit() {
        guard !hasFinished else { return }
        hasFinished = true
        withAnimation(.easeInOut(duration: 0.32)) {
            isFadingOut = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.33) {
            onFinished()
        }
    }
}

/// 东方极简一笔画嫩芽矢量路径（单笔连贯：微弧大地 -> 轻盈抽茎 -> 左叶回锋 -> 右叶舒展）
private struct OrientalSproutLineShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()

        // 1. 底部极简一抹大地微弧
        p.move(to: CGPoint(x: w * 0.24, y: h * 0.80))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.76, y: h * 0.80),
            control: CGPoint(x: w * 0.50, y: h * 0.73)
        )

        // 2. 从大地中央顺势抽出修长微弯的嫩茎
        p.move(to: CGPoint(x: w * 0.50, y: h * 0.76))
        p.addCurve(
            to: CGPoint(x: w * 0.51, y: h * 0.42),
            control1: CGPoint(x: w * 0.49, y: h * 0.64),
            control2: CGPoint(x: w * 0.52, y: h * 0.52)
        )

        // 3. 左侧舒展嫩叶（饱满外弧 + 轻盈回锋）
        p.addCurve(
            to: CGPoint(x: w * 0.19, y: h * 0.27),
            control1: CGPoint(x: w * 0.44, y: h * 0.25),
            control2: CGPoint(x: w * 0.29, y: h * 0.20)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.51, y: h * 0.45),
            control1: CGPoint(x: w * 0.22, y: h * 0.43),
            control2: CGPoint(x: w * 0.37, y: h * 0.48)
        )

        // 4. 右侧翘起新叶（灵动微仰，呼应向上生长）
        p.addCurve(
            to: CGPoint(x: w * 0.82, y: h * 0.22),
            control1: CGPoint(x: w * 0.57, y: h * 0.24),
            control2: CGPoint(x: w * 0.71, y: h * 0.17)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.51, y: h * 0.45),
            control1: CGPoint(x: w * 0.79, y: h * 0.40),
            control2: CGPoint(x: w * 0.65, y: h * 0.47)
        )

        return p
    }
}

/// 嫩叶内部极淡翡翠水彩余韵填充轮廓
private struct OrientalSproutFillShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()

        // 左叶
        p.move(to: CGPoint(x: w * 0.51, y: h * 0.42))
        p.addCurve(
            to: CGPoint(x: w * 0.19, y: h * 0.27),
            control1: CGPoint(x: w * 0.44, y: h * 0.25),
            control2: CGPoint(x: w * 0.29, y: h * 0.20)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.51, y: h * 0.45),
            control1: CGPoint(x: w * 0.22, y: h * 0.43),
            control2: CGPoint(x: w * 0.37, y: h * 0.48)
        )
        p.closeSubpath()

        // 右叶
        p.move(to: CGPoint(x: w * 0.51, y: h * 0.45))
        p.addCurve(
            to: CGPoint(x: w * 0.82, y: h * 0.22),
            control1: CGPoint(x: w * 0.57, y: h * 0.24),
            control2: CGPoint(x: w * 0.71, y: h * 0.17)
        )
        p.addCurve(
            to: CGPoint(x: w * 0.51, y: h * 0.45),
            control1: CGPoint(x: w * 0.79, y: h * 0.40),
            control2: CGPoint(x: w * 0.65, y: h * 0.47)
        )
        p.closeSubpath()

        return p
    }
}
