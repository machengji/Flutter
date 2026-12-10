import SwiftUI

// MARK: - 热启动/冷启动动画重播令牌（保持环境变量向后兼容）

private struct HeaderReplayTokenKey: EnvironmentKey {
    static let defaultValue: Int = 0
}

private struct ActiveHeroThemeKey: EnvironmentKey {
    static let defaultValue: HeroBannerTheme? = nil
}

extension EnvironmentValues {
    var headerReplayToken: Int {
        get { self[HeaderReplayTokenKey.self] }
        set { self[HeaderReplayTokenKey.self] = newValue }
    }

    var activeHeroTheme: HeroBannerTheme? {
        get { self[ActiveHeroThemeKey.self] }
        set { self[ActiveHeroThemeKey.self] = newValue }
    }
}

enum HeroBannerTheme: Equatable {
    case plan
    case habit
    case anchor
}

/// 极简轻柔顶部情绪横幅容器（已全面卸载旧小芽/死图，适配 1B+ 莫兰迪无界画卷透出）
struct EditorialHeaderBannerShell<LeftContent: View, Artwork: View>: View {
    let backgroundImageName: String
    var theme: HeroBannerTheme? = nil
    let borderColor: Color
    let shadowColor: Color
    @ViewBuilder let leftContent: (_ entered: Bool) -> LeftContent
    @ViewBuilder let artwork: (_ pulseTick: Int, _ entered: Bool) -> Artwork
    var onTapBanner: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var entered: Bool = true
    @State private var tapPulseTick: Int = 0
    @State private var isPressed: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            leftContent(entered)
            Spacer(minLength: 8)
            artwork(tapPulseTick, entered)
                .frame(width: 56, height: 56)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(BotanicalTheme.surfaceElevated.opacity(colorScheme == .dark ? 0.78 : 0.84))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
                )
        )
        .shadow(color: BotanicalTheme.shadowLight, radius: 10, y: 4)
        .scaleEffect(reduceMotion ? 1.0 : (isPressed ? 0.985 : 1.0))
        .onTapGesture {
            SensoryFeedbackService.shared.lightTap()
            tapPulseTick += 1
            onTapBanner()
        }
    }
}

struct PlanStarryCanopyArtwork: View {
    let pulseTick: Int
    let entered: Bool

    var body: some View {
        Image("CanopyCrestSproutBranch")
            .resizable()
            .scaledToFit()
            .frame(width: 44, height: 34)
            .opacity(0.92)
    }
}

struct HabitRippleSproutArtwork: View {
    let pulseTick: Int
    let entered: Bool

    var body: some View {
        Image("CanopyCrestSproutBranch")
            .resizable()
            .scaledToFit()
            .frame(width: 44, height: 34)
            .opacity(0.92)
    }
}

struct AnchorOrbitClockArtwork: View {
    let pulseTick: Int
    let entered: Bool

    var body: some View {
        Image("CanopyCrestSproutBranch")
            .resizable()
            .scaledToFit()
            .frame(width: 44, height: 34)
            .opacity(0.92)
    }
}
