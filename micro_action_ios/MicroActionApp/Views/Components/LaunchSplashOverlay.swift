import SwiftUI

/// 高定水彩小圆雀实景开屏（彻底替换简笔画线条）
/// - 采用像素级脱白边的高清莫兰迪淡青羽小圆雀原画（`CanopyBirdCheer`），在清晨宣纸暖雾 / 深森月夜下弹性跃落亮相
/// - 双层呼吸柔光环 + 柔和晨光流光 + 衬线「微步」品牌字标与极简副标，总时长约 1.15 秒，随时轻点可跳过
struct LaunchSplashOverlay: View {
    var onWillExit: (() -> Void)? = nil
    let onFinished: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var haloExpanded: Bool = false
    @State private var birdVisible: Bool = false
    @State private var birdHoverUp: Bool = false
    @State private var titleVisible: Bool = false
    @State private var isFadingOut: Bool = false
    @State private var hasFinished: Bool = false
    @State private var exitTask: Task<Void, Never>? = nil

    private var isDark: Bool { colorScheme == .dark }

    private var bgGradient: LinearGradient {
        if isDark {
            return LinearGradient(
                stops: [
                    .init(color: Color(hex: 0x0A1611), location: 0.0),
                    .init(color: Color(hex: 0x10221A), location: 0.52),
                    .init(color: Color(hex: 0x152A21), location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            stops: [
                .init(color: Color(hex: 0xF8F6EF), location: 0.0),
                .init(color: Color(hex: 0xFBF9F4), location: 0.50),
                .init(color: Color(hex: 0xEEF5EF), location: 1.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        ZStack {
            bgGradient
                .ignoresSafeArea()

            // 背景柔光圈
            RadialGradient(
                colors: isDark
                    ? [Color(hex: 0x458A68).opacity(0.24), Color.clear]
                    : [Color(hex: 0xB8DFC5).opacity(0.38), Color.clear],
                center: .center,
                startRadius: 10,
                endRadius: 240
            )
            .scaleEffect(haloExpanded ? 1.08 : 0.72)
            .opacity(haloExpanded ? 1.0 : 0.0)
            .ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    // 外层呼吸晨雾波纹环
                    Circle()
                        .stroke(
                            isDark ? Color(hex: 0x8FC6A8).opacity(0.22) : Color(hex: 0x4F8A6B).opacity(0.18),
                            lineWidth: 1.2
                        )
                        .frame(width: 158, height: 158)
                        .scaleEffect(haloExpanded ? 1.06 : 0.78)
                        .opacity(haloExpanded ? 1.0 : 0.0)

                    // 内层温润圆盘托底
                    Circle()
                        .fill(
                            isDark
                                ? Color(hex: 0x183026).opacity(0.82)
                                : Color(hex: 0xFFFDF8).opacity(0.92)
                        )
                        .frame(width: 128, height: 128)
                        .overlay(
                            Circle()
                                .stroke(
                                    isDark ? Color(hex: 0x9BD0B4).opacity(0.26) : Color(hex: 0xD8D0BE).opacity(0.85),
                                    lineWidth: 1.0
                                )
                        )
                        .shadow(
                            color: isDark ? Color.black.opacity(0.42) : Color(hex: 0x62806D).opacity(0.14),
                            radius: 18,
                            y: 8
                        )
                        .scaleEffect(birdVisible ? 1.0 : 0.85)
                        .opacity(birdVisible ? 1.0 : 0.0)

                    // 像素级去白边高清小圆雀
                    Image("CanopyBirdCheer")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 98, height: 98)
                        .scaleEffect(birdVisible ? (birdHoverUp ? 1.03 : 1.0) : 0.65)
                        .offset(y: birdVisible ? (birdHoverUp ? -3.0 : 0) : 14)
                        .rotationEffect(.degrees(birdHoverUp ? -2.2 : 1.2))
                        .opacity(birdVisible ? 1.0 : 0.0)
                }

                VStack(spacing: 8) {
                    Text("微步")
                        .font(.system(size: 28, weight: .medium, design: .serif))
                        .foregroundColor(isDark ? Color(hex: 0xECF4EE) : Color(hex: 0x1D3B2D))
                        .tracking(titleVisible ? 7.5 : 12.0)

                    Text("每一步小事，都算数")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(isDark ? Color(hex: 0xA8C1B2) : Color(hex: 0x567162))
                        .tracking(1.6)
                }
                .offset(y: titleVisible ? 0 : 8)
                .opacity(titleVisible ? 1.0 : 0.0)
            }
            .offset(y: -18)
            .blur(radius: isFadingOut ? 5.0 : 0.0)
            .scaleEffect(isFadingOut ? 1.025 : 1.0)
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
            haloExpanded = true
            birdVisible = true
            birdHoverUp = false
            titleVisible = true
            return
        }
        #endif

        if reduceMotion {
            haloExpanded = true
            birdVisible = true
            titleVisible = true
            exitTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 520_000_000)
                if !Task.isCancelled { triggerExit() }
            }
            return
        }

        exitTask = Task { @MainActor in
            withAnimation(.easeOut(duration: 0.45)) {
                haloExpanded = true
            }
            withAnimation(.spring(response: 0.48, dampingFraction: 0.72)) {
                birdVisible = true
            }
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.40)) {
                titleVisible = true
            }
            withAnimation(.easeInOut(duration: 0.42)) {
                birdHoverUp = true
            }
            try? await Task.sleep(nanoseconds: 420_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.35)) {
                birdHoverUp = false
            }
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard !Task.isCancelled else { return }
            triggerExit()
        }
    }

    private func triggerExit() {
        guard !hasFinished else { return }
        hasFinished = true
        exitTask?.cancel()
        onWillExit?()
        withAnimation(.easeInOut(duration: 0.30)) {
            isFadingOut = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.31) {
            onFinished()
        }
    }
}
