import SwiftUI

// MARK: - Build 26 全站唯一统一 Apple HIG 分层 SF Symbols 森系气象图标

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
        let symbolPointSize = showBackdrop ? size * 0.56 : size * 0.84

        ZStack {
            if showBackdrop {
                backdropCircle(isDark: isDark)
            }

            layeredSymbol(pointSize: symbolPointSize, isDark: isDark)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    // MARK: - 极克制同色圆形微底

    private func backdropCircle(isDark: Bool) -> some View {
        let tint = backdropTintColor(isDark: isDark)
        return Circle()
            .fill(tint.opacity(isDark ? 0.20 : 0.13))
            .overlay(
                Circle()
                    .stroke(tint.opacity(isDark ? 0.28 : 0.18), lineWidth: 0.7)
            )
    }

    private func backdropTintColor(isDark: Bool) -> Color {
        switch emotion {
        case .joyful:
            return Color(hex: isDark ? 0xF2BA63 : 0xD98B28)
        case .calm:
            return Color(hex: isDark ? 0x7CC49E : 0x3E7F5E)
        case .tense:
            return Color(hex: isDark ? 0x7BC4C2 : 0x3D8689)
        case .anxious:
            return Color(hex: isDark ? 0xA3B4CC : 0x677996)
        case .sad:
            return Color(hex: isDark ? 0x6EA9DE : 0x3E7BB4)
        case .tired:
            return Color(hex: isDark ? 0x9CB8AA : 0x5C7B6E)
        }
    }

    // MARK: - Apple HIG 分层 SF Symbols（独立强类型分支，深浅双模低饱和森系精调）

    @ViewBuilder
    private func layeredSymbol(pointSize: CGFloat, isDark: Bool) -> some View {
        switch emotion {
        case .joyful:
            Image(systemName: "sun.max.fill")
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: pointSize, weight: .semibold))
                .foregroundStyle(Color(hex: isDark ? 0xF2BA63 : 0xD98B28))

        case .calm:
            Image(systemName: "sun.haze.fill")
                .symbolRenderingMode(.palette)
                .font(.system(size: pointSize, weight: .semibold))
                .foregroundStyle(
                    Color(hex: isDark ? 0xEBC574 : 0xD59A3A),
                    Color(hex: isDark ? 0x7CC49E : 0x3E7F5E)
                )

        case .tense:
            Image(systemName: "wind")
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: pointSize, weight: .semibold))
                .foregroundStyle(Color(hex: isDark ? 0x7BC4C2 : 0x3D8689))

        case .anxious:
            Image(systemName: "cloud.fill")
                .symbolRenderingMode(.hierarchical)
                .font(.system(size: pointSize, weight: .semibold))
                .foregroundStyle(Color(hex: isDark ? 0xA3B4CC : 0x677996))

        case .sad:
            Image(systemName: "cloud.rain.fill")
                .symbolRenderingMode(.palette)
                .font(.system(size: pointSize, weight: .semibold))
                .foregroundStyle(
                    Color(hex: isDark ? 0xB5C7DA : 0x8BA2BA),
                    Color(hex: isDark ? 0x6EA9DE : 0x3E7BB4)
                )

        case .tired:
            Image(systemName: "moon.zzz.fill")
                .symbolRenderingMode(.palette)
                .font(.system(size: pointSize, weight: .semibold))
                .foregroundStyle(
                    Color(hex: isDark ? 0x9CB8AA : 0x5C7B6E),
                    Color(hex: isDark ? 0xC4D9CE : 0x7D9B8E)
                )
        }
    }
}
