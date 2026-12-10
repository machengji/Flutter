import SwiftUI

/// 1B+ 莫兰迪棉纸 / 深森月夜柔雾氛围底景（用于非四大主 Tab 的弹窗与二级页）
struct ImmersiveBackgroundView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = (colorScheme == .dark)

        ZStack {
            LinearGradient(
                stops: isDark
                    ? [
                        .init(color: Color(hex: 0x0A100D), location: 0.0),
                        .init(color: Color(hex: 0x0D1612), location: 0.34),
                        .init(color: Color(hex: 0x0B120E), location: 0.68),
                        .init(color: Color(hex: 0x070C09), location: 1.0)
                    ]
                    : [
                        .init(color: Color(hex: 0xF0F4EF), location: 0.0),
                        .init(color: Color(hex: 0xF2F6F1), location: 0.30),
                        .init(color: Color(hex: 0xF6F9F4), location: 0.62),
                        .init(color: Color(hex: 0xE9F0E8), location: 1.0)
                    ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            GeometryReader { geo in
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: Color(hex: 0x6ECC9E).opacity(isDark ? 0.10 : 0.14), location: 0.0),
                                    .init(color: Color(hex: 0x9BE3BF).opacity(isDark ? 0.03 : 0.05), location: 0.55),
                                    .init(color: .clear, location: 1.0)
                                ],
                                center: .center,
                                startRadius: 0,
                                endRadius: 190
                            )
                        )
                        .frame(width: 380, height: 380)
                        .position(x: geo.size.width * 0.72, y: 65)

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(hex: 0x3B8D6A).opacity(isDark ? 0.08 : 0.10),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 0,
                                endRadius: 170
                            )
                        )
                        .frame(width: 340, height: 340)
                        .position(x: geo.size.width * 0.78, y: geo.size.height - 36)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
            }
            .ignoresSafeArea()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
