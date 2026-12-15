import SwiftUI

/// 福格时间锚点列表视图（Tiimo 风格治愈系空状态引导 + 轻呼吸列表页头 + 快捷编辑删除）
struct AnchorListView: View {
    var onQuickAdd: () -> Void = {}
    var onOpenShineJar: () -> Void = {}

    @EnvironmentObject private var appState: AppState

    @State private var editingAnchor: AnchorItem? = nil
    @State private var deletingAnchor: AnchorItem? = nil
    @State private var highlightedAnchorId: String? = nil
    @State private var highlightClearWorkItem: DispatchWorkItem? = nil

    private func locateAnchor(_ anchorId: String, proxy: ScrollViewProxy) {
        highlightClearWorkItem?.cancel()
        SensoryFeedbackService.shared.glassSwitchSnap()
        withAnimation(.spring(response: 0.44, dampingFraction: 0.84)) {
            proxy.scrollTo(anchorId, anchor: .center)
            highlightedAnchorId = anchorId
        }
        let work = DispatchWorkItem {
            withAnimation(.easeOut(duration: 0.35)) {
                if highlightedAnchorId == anchorId {
                    highlightedAnchorId = nil
                }
            }
        }
        highlightClearWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
    }

    private func consumeLastCreatedAnchor(proxy: ScrollViewProxy) {
        guard let createdId = appState.lastCreatedAnchorId else { return }
        appState.lastCreatedAnchorId = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            locateAnchor(createdId, proxy: proxy)
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 5) {
                    ScrollMotionPauseProbe()
                        .frame(width: 0, height: 0)

                    AnchorHeaderHeroCard(
                        anchors: appState.anchors,
                        highlightedAnchorId: highlightedAnchorId,
                        onLocateAnchor: { anchorId in
                            locateAnchor(anchorId, proxy: proxy)
                        },
                        onTapScene: onOpenShineJar
                    )

                    if appState.anchors.isEmpty {
                        emptyStateView
                    } else {
                        let nextAnchorId = appState.nextUpcomingAnchorIdCache ?? nextUpcomingAnchorId()
                        let activePlanIds = Set(appState.ongoingPlans.map(\.id))
                        let activeHabitIds = Set(appState.activeHabits.filter {
                            let st = $0.dailyState()
                            return st == .availableToday || st == .checkedToday
                        }.map(\.id))
                        EditorialSectionHeaderView(
                            title: "今日节拍",
                            count: appState.anchors.count,
                            accent: BotanicalTheme.signal
                        )

                        ForEach(appState.anchors) { anchor in
                            let isHighlighted = highlightedAnchorId == anchor.id
                            let isNext = anchor.id == nextAnchorId
                            let activeCount = anchor.planIds.filter { activePlanIds.contains($0) }.count
                                + anchor.habitIds.filter { activeHabitIds.contains($0) }.count
                            SwipeActionCardWrapper(
                                enabled: true,
                                actionTitle: "删除锚点",
                                actionIcon: "trash.fill",
                                actionTint: BotanicalTheme.danger,
                                onTriggerAction: {
                                    deletingAnchor = anchor
                                }
                            ) {
                                AnchorCardView(
                                    anchor: anchor,
                                    isNext: isNext,
                                    activeItemCount: activeCount,
                                    onTap: {
                                        SensoryFeedbackService.shared.selection()
                                        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                            appState.pendingOpenedAnchorId = anchor.id
                                        }
                                    },
                                    onEdit: {
                                        editingAnchor = anchor
                                    },
                                    onDelete: {
                                        deletingAnchor = anchor
                                    },
                                    onToggleReminder: {
                                        appState.toggleAnchorReminder(id: anchor.id)
                                    }
                                )
                                .equatable()
                                .overlay(
                                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                                        .stroke(
                                            BotanicalTheme.anchorAccent.opacity(isHighlighted ? 0.92 : 0.0),
                                            lineWidth: isHighlighted ? 2.2 : 0.0
                                        )
                                )
                            }
                            .id(anchor.id)
                        }
                    }

                    Color.clear
                        .frame(height: 112)
                }
                .padding(.horizontal, 16)
                .padding(.top, 2)
            }
            .scrollMotionPauseSupport()
            .onAppear {
                consumeLastCreatedAnchor(proxy: proxy)
            }
            .onChange(of: appState.lastCreatedAnchorId) { _ in
                consumeLastCreatedAnchor(proxy: proxy)
            }
        }
        .sheet(item: $editingAnchor) { anchor in
            AddAnchorSheet(editingAnchor: anchor)
        }
        .alert("确认删除时间锚点？", isPresented: Binding(
            get: { deletingAnchor != nil },
            set: { if !$0 { deletingAnchor = nil } }
        )) {
            Button("取消", role: .cancel) { deletingAnchor = nil }
            Button("删除", role: .destructive) {
                if let target = deletingAnchor {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        appState.deleteAnchor(id: target.id)
                    }
                    deletingAnchor = nil
                }
            }
        } message: {
            Text("确定要删除「\(deletingAnchor?.name ?? "")」时间锚点及定时提醒吗？关联的愿望与习惯不会被删除。")
        }
    }

    private func nextUpcomingAnchorId() -> String? {
        let timed = appState.anchors.compactMap { a -> (AnchorItem, Int)? in
            guard a.effectiveTriggerTrack != .lifeCue, let hm = a.hourAndMinute else { return nil }
            return (a, hm.hour * 60 + hm.minute)
        }
        .sorted { $0.1 < $1.1 }
        guard !timed.isEmpty else { return nil }
        let comps = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let nowMinutes = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        return timed.first(where: { $0.1 >= nowMinutes })?.0.id ?? timed.first?.0.id
    }

    private var emptyStateView: some View {
        BotanicalEmptyPostcardView(
            badgeIcon: "bell.badge.fill",
            badgeText: "时间锚点",
            accentColor: BotanicalTheme.anchorAccent,
            title: "挂在顺手会遇到的时刻",
            subtitle: "到点轻轻提醒，自然触发行动",
            primaryButtonIcon: "plus",
            primaryButtonTitle: "添加锚点",
            onPrimaryTap: { onQuickAdd() },
            inspirationChips: ["起床后", "午饭后", "睡前"],
            illustrationAsset: "CanopyBirdNap",
            onTapInspiration: { chip in
                let defaultTime: String
                switch chip {
                case "起床后": defaultTime = "08:00"
                case "午饭后": defaultTime = "12:30"
                default: defaultTime = "22:00"
                }
                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                    _ = appState.addAnchor(name: chip, triggerTime: defaultTime, repeatCycle: .daily)
                }
            }
        )
    }
}

/// 锚点页 1B+ 莫兰迪无界 Hero（1:1 复刻 Web `AnchorsTabView.tsx`）
private struct AnchorHeaderHeroCard: View {
    let anchors: [AnchorItem]
    let highlightedAnchorId: String?
    let onLocateAnchor: (String) -> Void
    var onTapScene: () -> Void = {}

    @EnvironmentObject private var appState: AppState

    @State private var cycleIndex: Int = 0

    private struct QuickAnchorTarget: Identifiable {
        let id: String
        let tag: String
        let icon: String
        let anchor: AnchorItem
    }

    private var enabledAnchors: [AnchorItem] {
        anchors.filter { $0.effectiveTriggerTrack == .lifeCue || $0.reminderEnabled }
            .sorted { $0.triggerTime < $1.triggerTime }
    }

    /// 全部有效时间锚点按当日分钟数升序排列（纯生活动作免打扰锚点不参与固定时钟排序）
    private var timedAnchors: [(anchor: AnchorItem, minutes: Int)] {
        anchors.compactMap { anchor in
            guard anchor.effectiveTriggerTrack != .lifeCue, let hm = anchor.hourAndMinute else { return nil }
            return (anchor, hm.hour * 60 + hm.minute)
        }
        .sorted { $0.minutes < $1.minutes }
    }

    /// 计算当前时间「即将到来的下 1 个」与「刚过去的最近 1 个」锚点（所有锚点均按 triggerTime 参与）
    private func nearestTargets(at now: Date) -> [QuickAnchorTarget] {
        let list = timedAnchors
        guard !list.isEmpty else { return [] }

        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        let nowMinutes = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)

        let nextAnchor = list.first(where: { $0.minutes > nowMinutes })?.anchor ?? list.first?.anchor
        let pastAnchor = list.last(where: { $0.minutes <= nowMinutes })?.anchor ?? list.last?.anchor

        var results: [QuickAnchorTarget] = []
        if let next = nextAnchor {
            results.append(QuickAnchorTarget(
                id: "next-\(next.id)",
                tag: "下一节拍",
                icon: "arrow.forward.circle.fill",
                anchor: next
            ))
        }
        if let past = pastAnchor, past.id != nextAnchor?.id {
            results.append(QuickAnchorTarget(
                id: "past-\(past.id)",
                tag: "刚过去",
                icon: "clock.arrow.circlepath",
                anchor: past
            ))
        }
        return results
    }

    private var linkedTotal: Int {
        let activePlanIds = Set(appState.ongoingPlans.map(\.id))
        let activeHabitIds = Set(appState.activeHabits.filter {
            let st = $0.dailyState()
            return st == .availableToday || st == .checkedToday
        }.map(\.id))
        return anchors.reduce(0) { sum, anchor in
            let pCount = anchor.planIds.filter { activePlanIds.contains($0) }.count
            let hCount = anchor.habitIds.filter { activeHabitIds.contains($0) }.count
            return sum + pCount + hCount
        }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let targets = nearestTargets(at: context.date)
            let primaryNext = targets.first?.anchor

            VStack(spacing: 10) {
                EditorialTabHeroView(
                    title: primaryNext?.name ?? "生活节拍锚点",
                    subtitle: anchors.isEmpty
                        ? "把微步挂在顺手会遇到的日常时刻"
                        : "已开启 \(enabledAnchors.count)/\(anchors.count) · 串联 \(linkedTotal) 项",
                    accessibilityHintLabel: "林间石质日晷，轻点查看即将到来的节拍",
                    onTapScene: {
                        if let next = primaryNext {
                            onLocateAnchor(next.id)
                        } else {
                            onTapScene()
                        }
                    }
                )

                // 最近两个锚点直达定位胶囊（点击任意一个直接滚动定位并高亮对应卡片）
                if !targets.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(targets) { item in
                            let isActive = highlightedAnchorId == item.anchor.id
                            let isNextItem = item.id.hasPrefix("next-")
                            Button {
                                onLocateAnchor(item.anchor.id)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: item.icon)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(
                                            isActive
                                                ? BotanicalTheme.onPrimary
                                                : (isNextItem ? BotanicalTheme.signal : BotanicalTheme.textSecondary)
                                        )

                                    Text(item.tag)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(
                                            isActive
                                                ? BotanicalTheme.onPrimary
                                                : (isNextItem ? BotanicalTheme.signal : BotanicalTheme.textSecondary)
                                        )

                                    Text(item.anchor.displayTriggerBadge)
                                        .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(
                                            isActive
                                                ? BotanicalTheme.onPrimary
                                                : (isNextItem ? BotanicalTheme.signal : BotanicalTheme.textSecondary)
                                        )

                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7.5)
                                .frame(maxWidth: .infinity)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(
                                            isActive
                                                ? BotanicalTheme.signal
                                                : (isNextItem ? BotanicalTheme.warmBg : BotanicalTheme.surface)
                                        )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(
                                            isActive
                                                ? BotanicalTheme.signal
                                                : (isNextItem ? BotanicalTheme.warmBorder : BotanicalTheme.border),
                                            lineWidth: 1.0
                                        )
                                )
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                        }
                    }
                }
            }
        }
    }
}
