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

/// 1B+ 当代 Apple Today 莫兰迪绘本全宽透明无界 Hero（1:1 复刻 Web `EditorialTabHero.tsx`）
/// - 零白盒底框、零中英小眉标、左大标题 + 轻点可换副标题 + 底缘渐隐细线 + 右下景物隐形互动热区
struct EditorialTabHeroView: View {
    let title: String
    let subtitle: String
    var accessibilityHintLabel: String = "轻点右上景物查看详情"
    var onSubtitleCycle: (() -> Void)? = nil
    var onTapScene: (() -> Void)? = nil

    @State private var subtitleAnimKey: Int = 0

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 23, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
                    .shadow(color: BotanicalTheme.canvas.opacity(0.68), radius: 8, x: 0, y: 1)

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    subtitleAnimKey += 1
                    onSubtitleCycle?()
                } label: {
                    Text(subtitle)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.90)
                        .id(subtitleAnimKey)
                        .transition(.opacity)
                }
                .buttonStyle(.plain)
                .disabled(onSubtitleCycle == nil)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
            .padding(.bottom, 12)
            .overlay(alignment: .bottom) {
                LinearGradient(
                    stops: [
                        .init(color: BotanicalTheme.divider, location: 0.0),
                        .init(color: BotanicalTheme.border, location: 0.48),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 1)
                .opacity(0.42)
            }

            if let onTapScene {
                Button {
                    SensoryFeedbackService.shared.selection()
                    onTapScene()
                } label: {
                    Color.clear
                        .frame(width: 108, height: 68)
                        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityHintLabel)
            }
        }
        .padding(.horizontal, 2)
    }
}

/// 1B+ 极简分组标头（圆点 + 标名 + 柔和数字胶囊，1:1 复刻 Web `.editorial-section-head`）
struct EditorialSectionHeaderView: View {
    let title: String
    let count: Int
    var accent: Color = BotanicalTheme.primary
    var isWarmBadge: Bool = false

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(accent)
                .frame(width: 6, height: 6)

            Text(title)
                .font(.system(size: 12.5, weight: .bold))
                .tracking(0.3)
                .foregroundColor(isWarmBadge ? accent : BotanicalTheme.textSecondary)

            Text("\(count)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(isWarmBadge ? accent : BotanicalTheme.textSecondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 1.5)
                .background(isWarmBadge ? BotanicalTheme.signalSoft : BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())

            Spacer()
        }
        .padding(.horizontal, 2)
        .padding(.top, 4)
        .padding(.bottom, 2)
    }
}

/// 1B+ 焦点浮岛卡片修饰器（暖浮岛底色 + 左侧 3pt 暖琥珀渐变竖光条，1:1 复刻 Web `.focus-island-card`）
struct FocusIslandCardModifier: ViewModifier {
    let isActive: Bool
    var cornerRadius: CGFloat = 19
    var tint: Color = BotanicalTheme.primaryLight

    func body(content: Content) -> some View {
        if isActive {
            content
                .padding(.leading, 5)
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(BotanicalTheme.warmBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(BotanicalTheme.warmBorder, lineWidth: 1.0)
                )
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 99, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [BotanicalTheme.gold, BotanicalTheme.signal],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 3)
                        .padding(.leading, 6)
                        .padding(.vertical, 14)
                        .shadow(color: BotanicalTheme.signal.opacity(0.24), radius: 4)
                        .allowsHitTesting(false)
                }
                .shadow(color: BotanicalTheme.shadowLight, radius: 10, y: 4)
        } else {
            content
                .lightweightListCard(cornerRadius: cornerRadius, tint: tint)
        }
    }
}

extension View {
    func focusIslandCard(
        _ isActive: Bool,
        cornerRadius: CGFloat = 19,
        tint: Color = BotanicalTheme.primaryLight
    ) -> some View {
        modifier(FocusIslandCardModifier(isActive: isActive, cornerRadius: cornerRadius, tint: tint))
    }
}

// MARK: - 向后兼容历史符号（供可能存在的跨文件编译引用保留）

struct EditorialHeaderBannerShell<LeftContent: View, Artwork: View>: View {
    let backgroundImageName: String
    var theme: HeroBannerTheme? = nil
    let borderColor: Color
    let shadowColor: Color
    @ViewBuilder let leftContent: (_ entered: Bool) -> LeftContent
    @ViewBuilder let artwork: (_ pulseTick: Int, _ entered: Bool) -> Artwork
    var onTapBanner: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            leftContent(true)
            Spacer(minLength: 8)
            artwork(0, true)
                .frame(width: 48, height: 48)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture {
            SensoryFeedbackService.shared.lightTap()
            onTapBanner()
        }
    }
}

struct PlanStarryCanopyArtwork: View {
    let pulseTick: Int
    let entered: Bool
    var body: some View { EmptyView() }
}

struct HabitRippleSproutArtwork: View {
    let pulseTick: Int
    let entered: Bool
    var body: some View { EmptyView() }
}

struct AnchorOrbitClockArtwork: View {
    let pulseTick: Int
    let entered: Bool
    var body: some View { EmptyView() }
}
