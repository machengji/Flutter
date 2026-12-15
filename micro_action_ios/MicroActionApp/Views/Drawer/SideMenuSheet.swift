import SwiftUI
import UIKit

/// 侧边栏目标功能页路由枚举
enum SideMenuDestination: Identifiable {
    case search, settings, declutter, archive, help, legal
    var id: Int { hashValue }
}

/// 1B+ 莫兰迪森林双模左侧滑出抽屉（双模林间头图 + 新版 AppIcon + 纯净中文品牌文案）
struct SideDrawerOverlay: View {
    @Binding var isPresented: Bool
    var topInset: CGFloat = 0
    var bottomInset: CGFloat = 0
    let onSelectDestination: (SideMenuDestination) -> Void

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.colorScheme) private var colorScheme

    @State private var dragOffset: CGFloat = 0

    private var isDark: Bool { colorScheme == .dark }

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
                            ZStack {
                                Rectangle().fill(.ultraThinMaterial)
                                BotanicalTheme.surface.opacity(0.92)
                            }
                        )
                        .clipShape(RightRoundedCornerShape(radius: 28))
                        .overlay(
                            RightRoundedCornerShape(radius: 28)
                                .stroke(isDark ? BotanicalTheme.borderStrong : Color.white.opacity(0.85), lineWidth: 1)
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
        let headerHeight = max(topInset, 24) + 178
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
                        .init(color: BotanicalTheme.surface.opacity(0.24), location: 0.58),
                        .init(color: BotanicalTheme.surface.opacity(0.94), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                HStack(spacing: 12) {
                    Image("BrandAppIcon1B")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke(Color.white.opacity(isDark ? 0.24 : 0.72), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.16), radius: 8, y: 4)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("微步")
                            .font(.system(size: 25, weight: .heavy, design: .serif))
                            .foregroundColor(BotanicalTheme.textPrimary)

                        Text("每一小步，都温柔算数")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primary)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 18)
            }
            .frame(width: drawerWidth, height: headerHeight)
            .clipped()
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(BotanicalTheme.border)
                    .frame(height: 0.8)
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        closeDrawer()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                            appState.presentProPaywall(context: .general)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "crown.fill")
                                .font(.system(size: 18))
                                .foregroundColor(Color(hex: 0xFFE08A))
                                .frame(width: 40, height: 40)
                                .background(Color.white.opacity(0.16))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(proStore.isPro ? "已尊享微步 Pro" : "升级微步 Pro")
                                    .font(.system(size: 15, weight: .heavy))
                                    .foregroundColor(BotanicalTheme.onPrimary)
                                Text(proStore.isPro
                                     ? "提醒日历同步 · AI 拆解与导出已解锁"
                                     : "解锁提醒日历同步、AI 拆解与数据导出")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(BotanicalTheme.onPrimary.opacity(0.86))
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(BotanicalTheme.onPrimary.opacity(0.85))
                        }
                        .padding(14)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: BotanicalTheme.primary.opacity(0.22), radius: 10, y: 4)
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                    drawerItem(icon: "magnifyingglass", label: "全局搜索", subtitle: "检索愿望、习惯、锚点与微步足迹", color: BotanicalTheme.primary) {
                        navigate(to: .search)
                    }

                    drawerItem(icon: "gearshape.fill", label: "设置中心", subtitle: "外观双模、庆祝节奏、感官与备份", color: BotanicalTheme.secondary) {
                        navigate(to: .settings)
                    }

                    drawerItem(icon: "wind", label: "轻装整理台", subtitle: "标记愿望与习惯的福格三要素、缩减行动量", color: BotanicalTheme.primaryDark) {
                        navigate(to: .declutter)
                    }

                    drawerItem(icon: "bolt.fill", label: "3 分钟闪光闪电战", subtitle: "限时连扫几件顺手微步 · 带中场小庆祝", color: BotanicalTheme.gold) {
                        openFoggTool(.flashBlitz)
                    }

                    drawerItem(icon: "compass.drawing", label: "焦点地图找黄金行为", subtitle: "双轴挑出高影响又愿意做的黄金微行动", color: BotanicalTheme.primary) {
                        openFoggTool(.focusMap)
                    }

                    drawerItem(icon: "scissors", label: "轻解旧结", subtitle: "移除提示、加摩擦或替换行为，温和松绑毛线团", color: BotanicalTheme.anchorAccent) {
                        openFoggTool(.oldKnot)
                    }

                    drawerItem(icon: "seal.fill", label: "5 大改变技能与身份印记", subtitle: "基于真实足迹点亮能力阶梯与自我认同印章", color: BotanicalTheme.secondaryDark) {
                        openFoggTool(.skillsIdentity)
                    }

                    drawerItem(icon: "archivebox", label: "冬眠留白匣", subtitle: "暂缓或已主动放下的留白空间", color: BotanicalTheme.textSecondary, badgeCount: appState.archivedPlans.filter { $0.parentId == nil }.count) {
                        navigate(to: .archive)
                    }

                    drawerItem(icon: "book.pages", label: "使用帮助", subtitle: "9 页活态指南与福格行为模型", color: BotanicalTheme.primary) {
                        navigate(to: .help)
                    }

                    Divider()
                        .background(BotanicalTheme.divider)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 6)

                    drawerItem(icon: "hand.raised.fill", label: "隐私与协议", subtitle: "数据本地存储与权限说明", color: BotanicalTheme.primary) {
                        navigate(to: .legal)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
            }

            HStack {
                Spacer()
                Text("微步 · v2.0.0")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                Spacer()
            }
            .padding(.top, 8)
            .padding(.bottom, max(bottomInset, 16) + 8)
        }
    }

    private func drawerItem(
        icon: String,
        label: String,
        subtitle: String,
        color: Color,
        badgeCount: Int? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            action()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(color)
                    .frame(width: 40, height: 40)
                    .background(color.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if let count = badgeCount, count > 0 {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(color.opacity(0.16))
                        .clipShape(Capsule())
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(14)
            .background(BotanicalTheme.surfaceMuted.opacity(isDark ? 0.65 : 0.72))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(BotanicalTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
    }

    private func navigate(to destination: SideMenuDestination) {
        closeDrawer()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
            onSelectDestination(destination)
        }
    }

    private func openFoggTool(_ route: FoggToolSheetRoute) {
        closeDrawer()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
            appState.activeFoggToolSheet = route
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
