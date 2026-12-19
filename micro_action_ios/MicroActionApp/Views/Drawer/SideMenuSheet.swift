import SwiftUI
import UIKit

/// 侧边栏目标功能页路由枚举
enum SideMenuDestination: Identifiable {
    case search, settings, archive, help, legal
    var id: Int { hashValue }
}

/// 1B+ 莫兰迪森林双模左侧滑出抽屉（紧凑 Pro 轻条 + 规划与常用 / 系统与说明 3 组精简布局）
struct SideDrawerOverlay: View {
    @Binding var isPresented: Bool
    var topInset: CGFloat = 0
    var bottomInset: CGFloat = 0
    let onSelectDestination: (SideMenuDestination) -> Void

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    @State private var dragOffset: CGFloat = 0

    private var isDark: Bool { colorScheme == .dark }
    private var isIncreasedContrast: Bool { colorSchemeContrast == .increased }

    var body: some View {
        GeometryReader { geo in
            let drawerWidth = min(geo.size.width * 0.82, 316)

            ZStack(alignment: .leading) {
                if isPresented {
                    Color.black.opacity(isDark ? 0.48 : 0.30)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { closeDrawer() }
                        .transition(.opacity)
                        .zIndex(0)
                }

                if isPresented {
                    drawerContent(drawerWidth: drawerWidth, topInset: topInset, bottomInset: bottomInset)
                        .frame(width: drawerWidth)
                        .frame(maxHeight: .infinity)
                        .background(
                            Group {
                                if reduceTransparency {
                                    BotanicalTheme.canvas
                                } else {
                                    ZStack {
                                        Rectangle().fill(.ultraThinMaterial)
                                        BotanicalTheme.surface.opacity(0.92)
                                    }
                                }
                            }
                        )
                        .clipShape(RightRoundedCornerShape(radius: 28))
                        .overlay(
                            RightRoundedCornerShape(radius: 28)
                                .stroke(
                                    isIncreasedContrast
                                        ? BotanicalTheme.borderStrong
                                        : (isDark ? BotanicalTheme.borderStrong : Color.white.opacity(0.85)),
                                    lineWidth: isIncreasedContrast ? 1.5 : 1
                                )
                        )
                        .shadow(color: Color.black.opacity(isDark ? 0.42 : 0.14), radius: 26, x: 8, y: 0)
                        .offset(x: min(0, dragOffset))
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 16)
                                .onChanged { value in
                                    if value.translation.width < 0 {
                                        dragOffset = value.translation.width
                                    }
                                }
                                .onEnded { value in
                                    if value.translation.width < -65 || value.predictedEndTranslation.width < -110 {
                                        closeDrawer()
                                    } else {
                                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                            dragOffset = 0
                                        }
                                    }
                                }
                        )
                        .transition(.move(edge: .leading))
                        .zIndex(1)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("ui_snapshot_ready_drawer")
                }
            }
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: isPresented)
        }
        .ignoresSafeArea()
        .allowsHitTesting(isPresented)
    }

    private func drawerContent(drawerWidth: CGFloat, topInset: CGFloat, bottomInset: CGFloat) -> some View {
        let headerHeight = max(topInset, 24) + 132
        let archivedCount = appState.archivedPlans.filter { $0.parentId == nil }.count

        return VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Image(isDark ? "CanopyDrawerHeaderDark" : "CanopyDrawerHeaderLight")
                    .resizable()
                    .scaledToFill()
                    .frame(width: drawerWidth, height: headerHeight)
                    .clipped()

                LinearGradient(
                    stops: [
                        .init(color: BotanicalTheme.surface.opacity(0.0), location: 0.0),
                        .init(color: BotanicalTheme.surface.opacity(0.28), location: 0.56),
                        .init(color: BotanicalTheme.surface.opacity(0.95), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                HStack(spacing: 12) {
                    Image("BrandAppIcon1B")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.white.opacity(isDark ? 0.24 : 0.72), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.14), radius: 7, y: 3)

                    VStack(alignment: .leading, spacing: 2.5) {
                        Text("微步")
                            .font(.system(size: 23, weight: .heavy, design: .serif))
                            .foregroundColor(BotanicalTheme.textPrimary)

                        Text("每一小步，都温柔算数")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primary)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
            }
            .frame(width: drawerWidth, height: headerHeight)
            .clipped()
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(BotanicalTheme.border)
                    .frame(height: 0.8)
            }

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // 组 0：紧凑单行 Pro 轻条（48pt）
                    compactProStripButton

                    // 组 1：规划与常用
                    VStack(alignment: .leading, spacing: 6) {
                        sectionHeaderLabel("规划与常用")

                        insetGroupCard {
                            VStack(spacing: 0) {
                                groupedMoodRow(
                                    label: "整理与规划",
                                    subtitle: "理愿望、排明天与习惯"
                                ) {
                                    openDeclutterWorkspace()
                                }

                                insetDivider

                                groupedIconRow(
                                    icon: "magnifyingglass",
                                    label: "全局搜索",
                                    color: BotanicalTheme.primary
                                ) {
                                    navigate(to: .search)
                                }

                                insetDivider

                                groupedIconRow(
                                    icon: "archivebox",
                                    label: "留白归档",
                                    color: BotanicalTheme.textSecondary,
                                    badgeCount: archivedCount
                                ) {
                                    navigate(to: .archive)
                                }
                            }
                        }
                    }

                    // 组 2：系统与说明（原生 InsetGrouped 紧凑合并卡片）
                    VStack(alignment: .leading, spacing: 6) {
                        sectionHeaderLabel("系统与说明")

                        insetGroupCard {
                            VStack(spacing: 0) {
                                groupedIconRow(
                                    icon: "gearshape.fill",
                                    label: "设置中心",
                                    color: BotanicalTheme.secondary
                                ) {
                                    navigate(to: .settings)
                                }

                                insetDivider

                                groupedIconRow(
                                    icon: "book.pages",
                                    label: "使用帮助",
                                    color: BotanicalTheme.primary
                                ) {
                                    navigate(to: .help)
                                }

                                insetDivider

                                groupedIconRow(
                                    icon: "hand.raised.fill",
                                    label: "隐私与协议",
                                    color: BotanicalTheme.primaryDark
                                ) {
                                    navigate(to: .legal)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)
            }

            HStack {
                Spacer()
                Text("微步 · v2.0.0")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.surfaceMuted.opacity(isDark ? 0.72 : 0.86))
                    .clipShape(Capsule())
                Spacer()
            }
            .padding(.top, 6)
            .padding(.bottom, max(bottomInset, 16) + 10)
        }
    }

    // MARK: - 紧凑单行 Pro 轻条（48pt）

    private var compactProStripButton: some View {
        Button {
            SensoryFeedbackService.shared.selection()
            closeDrawer()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                appState.presentProPaywall(context: .general)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "crown.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.goldInk)
                    .frame(width: 30, height: 30)
                    .background(BotanicalTheme.gold.opacity(isDark ? 0.20 : 0.16))
                    .clipShape(Circle())

                Text(proStore.isPro ? "微步 Pro 已解锁" : "升级微步 Pro")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text(proStore.isPro ? "查看权益" : "同步与导出")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.primaryDark)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(.horizontal, 12)
            .frame(height: 48)
            .background(
                LinearGradient(
                    colors: isDark
                        ? [Color(hex: 0x1A2C23), Color(hex: 0x16241D)]
                        : [Color(hex: 0xFBF6EA), Color(hex: 0xF2F7F3)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(BotanicalTheme.warmBorder, lineWidth: 0.9)
            )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
    }

    // MARK: - 原生 InsetGrouped 分组卡片与行组件

    private func sectionHeaderLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundColor(BotanicalTheme.textHint)
            .padding(.horizontal, 6)
    }

    private func insetGroupCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .background(BotanicalTheme.surfaceMuted.opacity(isDark ? 0.65 : 0.72))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        isIncreasedContrast ? BotanicalTheme.borderStrong : BotanicalTheme.border,
                        lineWidth: isIncreasedContrast ? 1.25 : 0.85
                    )
            )
    }

    private var insetDivider: some View {
        Rectangle()
            .fill(BotanicalTheme.divider)
            .frame(height: 0.6)
            .padding(.leading, 54)
    }

    private func groupedMoodRow(
        label: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            action()
        } label: {
            HStack(spacing: 12) {
                Group {
                    if let manual = appState.activeManualSmartCheckIn {
                        BotanicalMoodIconView(emotion: manual, size: 20, showBackdrop: false)
                    } else {
                        BotanicalMoodIconView(mood: appState.smartNowAssessment.mood, size: 20, showBackdrop: false)
                    }
                }
                .frame(width: 32, height: 32)
                .background(BotanicalTheme.primarySoft)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(label)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func groupedIconRow(
        icon: String,
        label: String,
        color: Color,
        badgeCount: Int? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(color)
                    .frame(width: 32, height: 32)
                    .background(color.opacity(0.13))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                Text(label)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if let count = badgeCount, count > 0 {
                    Text("\(count)")
                        .font(.system(size: 11.5, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(color.opacity(0.15))
                        .clipShape(Capsule())
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func navigate(to destination: SideMenuDestination) {
        closeDrawer()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
            onSelectDestination(destination)
        }
    }

    private func openDeclutterWorkspace() {
        closeDrawer()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
            appState.presentFusedNow(channel: .declutter)
        }
    }

    private func closeDrawer() {
        dragOffset = 0
        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
            isPresented = false
        }
    }
}

private struct RightRoundedCornerShape: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [.topRight, .bottomRight],
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}
