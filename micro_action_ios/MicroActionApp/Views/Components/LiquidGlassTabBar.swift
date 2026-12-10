import SwiftUI

/// 1B+ 双段式悬浮液态玻璃底部导航栏（左侧 4 Tab 流体胶囊 + 右侧纯净翡翠液态玻璃 + 球，彻底移除豆眼宠物）
struct LiquidGlassTabBar: View {
    @Binding var currentTab: MainTabView.ActiveTab
    var replayToken: Int = 0
    let onSelectTab: (MainTabView.ActiveTab) -> Void
    let onTapAdd: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var isDraggingDock: Bool = false
    @State private var dragLocationX: CGFloat? = nil
    @State private var dragStretch: CGFloat = 1.0
    @State private var dockWidth: CGFloat = 280

    private let dockHeight: CGFloat = 60
    private let dockInnerPad: CGFloat = 4

    var body: some View {
        HStack(spacing: 10) {
            floatingIconDock
            emeraldAddOrbButton
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var floatingIconDock: some View {
        let tabs = MainTabView.ActiveTab.allCases
        let activeIdx = tabs.firstIndex(of: currentTab) ?? 0
        let innerWidth = max(1, dockWidth - dockInnerPad * 2)
        let cellWidth = innerWidth / CGFloat(max(1, tabs.count))
        let pillHeight = dockHeight - dockInnerPad * 2
        let minCenterX = dockInnerPad + cellWidth * 0.5
        let maxCenterX = dockWidth - dockInnerPad - cellWidth * 0.5
        let targetCenterX = dockInnerPad + (CGFloat(activeIdx) + 0.5) * cellWidth
        let pillCenterX: CGFloat = {
            if let dragX = dragLocationX {
                return min(maxCenterX, max(minCenterX, dragX))
            }
            return targetCenterX
        }()

        let dockRow = ZStack(alignment: .leading) {
            activeTabLens(width: cellWidth, height: pillHeight)
                .position(x: pillCenterX, y: dockHeight * 0.5)
                .allowsHitTesting(false)

            HStack(spacing: 0) {
                ForEach(tabs, id: \.self) { tab in
                    let isActive = currentTab == tab
                    Button {
                        guard tab != currentTab, !isDraggingDock else { return }
                        SensoryFeedbackService.shared.mechanicalDialTick()
                        withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch) {
                            onSelectTab(tab)
                        }
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: isActive ? tab.activeIconName : tab.iconName)
                                .font(.system(size: 18.5, weight: isActive ? .semibold : .regular))
                                .foregroundColor(isActive ? BotanicalTheme.primary : BotanicalTheme.textSecondary)

                            Text(tab.rawValue)
                                .font(.system(size: 11, weight: isActive ? .bold : .medium))
                                .foregroundColor(isActive ? BotanicalTheme.primary : BotanicalTheme.textSecondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                    .accessibilityLabel(tab.rawValue)
                    .accessibilityAddTraits(isActive ? .isSelected : [])
                }
            }
            .padding(.horizontal, dockInnerPad)
        }
        .frame(height: dockHeight)
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { dockWidth = max(1, geo.size.width) }
                    .onChange(of: geo.size.width) { newW in
                        dockWidth = max(1, newW)
                    }
            }
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 6, coordinateSpace: .local)
                .onChanged { value in
                    if !isDraggingDock {
                        withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.pressSpring) {
                            isDraggingDock = true
                        }
                    }
                    dragLocationX = value.location.x
                    if reduceMotion {
                        dragStretch = 1.0
                    } else {
                        let speed = min(1.0, abs(value.velocity.width) / 900.0)
                        dragStretch = 1.0 + 0.04 + speed * 0.08
                    }
                    let clampedX = min(innerWidth - 1, max(0, value.location.x - dockInnerPad))
                    let idx = min(tabs.count - 1, max(0, Int(clampedX / max(1, cellWidth))))
                    let targetTab = tabs[idx]
                    if targetTab != currentTab {
                        SensoryFeedbackService.shared.mechanicalDialTick()
                        withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch) {
                            onSelectTab(targetTab)
                        }
                    }
                }
                .onEnded { _ in
                    withAnimation(reduceMotion ? BotanicalMotion.gentleFade : BotanicalMotion.fluidSwitch) {
                        dragLocationX = nil
                        isDraggingDock = false
                        dragStretch = 1.0
                    }
                }
        )

        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 6) {
                dockRow
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
        } else {
            dockRow
                .liquidGlassCapsule(tint: .white, interactive: true, shadowRadius: 18)
        }
        #else
        dockRow
            .liquidGlassCapsule(tint: .white, interactive: true, shadowRadius: 18)
        #endif
    }

    private func activeTabLens(width: CGFloat, height: CGFloat) -> some View {
        let scaleX = isDraggingDock ? dragStretch : 1.0
        let scaleY = isDraggingDock ? max(0.92, 1.0 - (dragStretch - 1.0) * 0.35) : 1.0
        let isDark = (colorScheme == .dark)
        let pillTop = isDark ? BotanicalTheme.surfaceMuted.opacity(0.94) : Color.white.opacity(0.92)
        let pillBot = isDark ? BotanicalTheme.surface.opacity(0.84) : Color.white.opacity(0.66)
        let rimTop = isDark ? BotanicalTheme.borderStrong : Color.white.opacity(0.96)
        let rimBot = isDark ? BotanicalTheme.border : Color.white.opacity(0.32)

        return Capsule()
            .fill(LinearGradient(colors: [pillTop, pillBot], startPoint: .top, endPoint: .bottom))
            .overlay(
                Capsule()
                    .stroke(LinearGradient(colors: [rimTop, rimBot], startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
            )
            .shadow(color: BotanicalTheme.shadowLight, radius: isDraggingDock ? 8 : 5, y: 2)
            .frame(width: width, height: height)
            .scaleEffect(x: scaleX, y: scaleY)
    }

    /// 1B+ 翡翠液态玻璃新建球（优雅克制，零豆眼、零贴纸）
    @ViewBuilder
    private var emeraldAddOrbButton: some View {
        let isDark = (colorScheme == .dark)
        let orbContent = ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: isDark
                            ? [Color(hex: 0x6ECC9E), Color(hex: 0x3D9E72)]
                            : [Color(hex: 0x2B7A57), Color(hex: 0x164E36)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 58, height: 58)
                .overlay(
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(isDark ? 0.44 : 0.65), Color.white.opacity(0.10)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.1
                        )
                )
                .shadow(
                    color: (isDark ? Color(hex: 0x6ECC9E) : Color(hex: 0x1B5E42)).opacity(isDark ? 0.32 : 0.28),
                    radius: 12,
                    y: 5
                )

            Image(systemName: "plus")
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(isDark ? Color(hex: 0x091710) : .white)
        }
        .frame(width: 60, height: 60)

        Button {
            SensoryFeedbackService.shared.lightTap()
            onTapAdd()
        } label: {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                orbContent
                    .glassEffect(.regular.interactive(), in: .circle)
            } else {
                orbContent
            }
            #else
            orbContent
            #endif
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.90))
        .accessibilityLabel("新建微行动")
    }
}
