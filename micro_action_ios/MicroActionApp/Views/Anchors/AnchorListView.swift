import SwiftUI

/// 福格生活锚点列表视图（按自然时段与情境分组 + 生活节拍 Hero + 空态零假时钟引导）
struct AnchorListView: View {
    var onQuickAdd: () -> Void = {}
    var onOpenShineJar: () -> Void = {}

    @EnvironmentObject private var appState: AppState

    @State private var editingAnchor: AnchorItem? = nil
    @State private var deletingAnchor: AnchorItem? = nil
    @State private var highlightedAnchorId: String? = nil
    @State private var highlightClearWorkItem: DispatchWorkItem? = nil
    @State private var lowEnergyGroupExpansionOverrides: [String: Bool] = [:]

    private struct AnchorWindowGroup: Identifiable {
        let id: String
        let title: String
        let window: AnchorRoughWindow?
        let accent: Color
        let anchors: [AnchorItem]
    }

    private func isGroupExpandedInLowEnergy(_ group: AnchorWindowGroup, currentWindow: AnchorRoughWindow) -> Bool {
        lowEnergyGroupExpansionOverrides[group.id] ?? (group.window == currentWindow)
    }

    private func locateAnchor(_ anchorId: String, proxy: ScrollViewProxy) {
        highlightClearWorkItem?.cancel()
        SensoryFeedbackService.shared.glassSwitchSnap()
        let now = Date()
        let currentWindow = AnchorRoughWindow.current(for: now)
        let needDelayForExpand: Bool = {
            guard appState.dailyEnergyLevel == .low,
                  let targetGroup = groupedAnchors(at: now).first(where: { $0.anchors.contains(where: { $0.id == anchorId }) }),
                  !isGroupExpandedInLowEnergy(targetGroup, currentWindow: currentWindow) else {
                return false
            }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                lowEnergyGroupExpansionOverrides[targetGroup.id] = true
            }
            return true
        }()
        let scrollBlock = {
            withAnimation(.spring(response: 0.44, dampingFraction: 0.84)) {
                proxy.scrollTo(anchorId, anchor: .center)
                highlightedAnchorId = anchorId
            }
        }
        if needDelayForExpand {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: scrollBlock)
        } else {
            scrollBlock()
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

    private func groupedAnchors(at now: Date) -> [AnchorWindowGroup] {
        let buckets: [(id: String, title: String, window: AnchorRoughWindow?, accent: Color)] = [
            ("morning", "晨起时段", .morning, BotanicalTheme.anchorAccent),
            ("noon", "午间时段", .noon, BotanicalTheme.gold),
            ("evening", "傍晚时段", .evening, BotanicalTheme.signal),
            ("night", "睡前时段", .night, BotanicalTheme.primaryDark),
            ("anytime", "随时与情绪触发", nil, BotanicalTheme.info)
        ]

        return buckets.compactMap { bucket in
            let matched = appState.anchors.filter { $0.inferredRoughWindow == bucket.window }
            guard !matched.isEmpty else { return nil }
            // 今日匹配周期在前，非今日周期温和后置
            let ordered = matched.sorted { lhs, rhs in
                let lToday = lhs.matchesCycle(on: now)
                let rToday = rhs.matchesCycle(on: now)
                if lToday != rToday { return lToday }
                return false
            }
            return AnchorWindowGroup(
                id: bucket.id,
                title: bucket.title,
                window: bucket.window,
                accent: bucket.accent,
                anchors: ordered
            )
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
                        TimelineView(.periodic(from: .now, by: 30)) { context in
                            let now = context.date
                            let nextAnchorId = AnchorItem.resolveUpcomingTimedAnchorId(from: appState.anchors, at: now)
                            let activePlanIds = Set(appState.ongoingPlans.map(\.id))
                            let activeHabitIds = Set(appState.activeHabits.filter {
                                let st = $0.dailyState()
                                return st == .availableToday || st == .checkedToday
                            }.map(\.id))
                            let groups = groupedAnchors(at: now)
                            let isLowEnergy = (appState.dailyEnergyLevel == .low)
                            let currentWindow = AnchorRoughWindow.current(for: now)

                            ForEach(groups) { group in
                                let isExpanded = !isLowEnergy || isGroupExpandedInLowEnergy(group, currentWindow: currentWindow)
                                let isCurrentGroup = (group.window == currentWindow)

                                if isLowEnergy {
                                    lowEnergyGroupToggleRow(
                                        group: group,
                                        isCurrentWindow: isCurrentGroup,
                                        isExpanded: isExpanded
                                    )
                                    .padding(.top, 4)
                                } else {
                                    EditorialSectionHeaderView(
                                        title: group.title,
                                        count: group.anchors.count,
                                        accent: group.accent
                                    )
                                    .padding(.top, 4)
                                }

                                if isExpanded {
                                    ForEach(group.anchors) { anchor in
                                        let isHighlighted = highlightedAnchorId == anchor.id
                                        let isNext = anchor.id == nextAnchorId
                                        let isOffCycle = !anchor.matchesCycle(on: now)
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
                                                isOffCycleToday: isOffCycle,
                                                activeItemCount: activeCount,
                                                onTap: {
                                                    SensoryFeedbackService.shared.selection()
                                                    appState.smartMarkUserInteraction()
                                                    withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                                        appState.pendingOpenedAnchorId = anchor.id
                                                    }
                                                },
                                                onEdit: {
                                                    appState.smartMarkUserInteraction()
                                                    editingAnchor = anchor
                                                },
                                                onDelete: {
                                                    appState.smartMarkUserInteraction()
                                                    deletingAnchor = anchor
                                                },
                                                onToggleReminder: {
                                                    appState.smartMarkUserInteraction()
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
                            }
                        }
                    }

                    Color.clear
                        .frame(height: 112)
                }
                .padding(.horizontal, 16)
                .padding(.top, 2)
            }
            .scrollMotionPauseSupport()
            .simultaneousGesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { _ in
                        appState.smartMarkUserInteraction()
                    }
            )
            .onAppear {
                consumeLastCreatedAnchor(proxy: proxy)
            }
            .onChange(of: appState.lastCreatedAnchorId) { _ in
                consumeLastCreatedAnchor(proxy: proxy)
            }
            .onChange(of: appState.dailyEnergyLevel) { _ in
                lowEnergyGroupExpansionOverrides = [:]
            }
        }
        .sheet(item: $editingAnchor) { anchor in
            AddAnchorSheet(editingAnchor: anchor)
        }
        .alert("确认删除生活锚点？", isPresented: Binding(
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
            Text("确定要删除「\(deletingAnchor?.name ?? "")」吗？关联的愿望与习惯不会被删除。")
        }
    }

    private func lowEnergyGroupToggleRow(
        group: AnchorWindowGroup,
        isCurrentWindow: Bool,
        isExpanded: Bool
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            appState.smartMarkUserInteraction()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                lowEnergyGroupExpansionOverrides[group.id] = !isExpanded
            }
        } label: {
            HStack(spacing: 7) {
                Circle()
                    .fill(group.accent)
                    .frame(width: 6, height: 6)

                Text(group.title)
                    .font(.system(size: 12.5, weight: .bold))
                    .tracking(0.3)
                    .foregroundColor(isCurrentWindow ? BotanicalTheme.textPrimary : BotanicalTheme.textSecondary)

                if isCurrentWindow {
                    Text("当前时段")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 1.5)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }

                Spacer()

                Text(isExpanded ? "收起" : "展开")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)

                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                BotanicalTheme.surface.opacity(isExpanded ? 0.56 : 0.72)
            )
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(BotanicalTheme.border.opacity(isExpanded ? 0.55 : 0.75), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
    }

    private var emptyStateView: some View {
        BotanicalEmptyPostcardView(
            badgeIcon: "leaf.fill",
            badgeText: "生活触发锚点",
            accentColor: BotanicalTheme.anchorAccent,
            title: "挂在顺手会遇到的生活动作后",
            subtitle: "无需看表也能自然想起，需要时再开启辅助提醒",
            primaryButtonIcon: "plus",
            primaryButtonTitle: "添加锚点",
            onPrimaryTap: { onQuickAdd() },
            inspirationChips: ["晨起洗漱后", "午饭起身时", "睡前落枕边"],
            illustrationAsset: "CanopyBirdNap",
            onTapInspiration: { chip in
                let preset: (name: String, cue: String, physical: String, window: AnchorRoughWindow)
                switch chip {
                case "晨起洗漱后":
                    preset = ("晨起洗漱后", "早上刷完牙放回牙杯后", "牙杯旁放维生素或水杯", .morning)
                case "午饭起身时":
                    preset = ("午饭起身时", "中午吃完饭站起身放下碗筷后", "餐桌边放温水杯", .noon)
                default:
                    preset = ("睡前落枕边", "晚上关掉主灯坐到床边时", "枕边放一本翻开的纸质书", .night)
                }
                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                    _ = appState.addAnchor(
                        name: preset.name,
                        triggerTime: "",
                        repeatCycle: .daily,
                        alarmEnabled: false,
                        reminderEnabled: false,
                        triggerTrack: .lifeCue,
                        lifeCueAction: preset.cue,
                        roughWindow: preset.window,
                        physicalCue: preset.physical
                    )
                }
            }
        )
    }
}

/// 锚点页 Hero（聚焦当前生活时段 + 动作/物景配方完善度 + 兼容纯动作与定时锚点的直达定位）
private struct AnchorHeaderHeroCard: View {
    let anchors: [AnchorItem]
    let highlightedAnchorId: String?
    let onLocateAnchor: (String) -> Void
    var onTapScene: () -> Void = {}

    @EnvironmentObject private var appState: AppState

    private struct QuickAnchorTarget: Identifiable {
        let id: String
        let tag: String
        let icon: String
        let badge: String
        let anchor: AnchorItem
        let isPrimary: Bool
    }

    private func buildQuickTargets(at now: Date) -> [QuickAnchorTarget] {
        let currentWindow = AnchorRoughWindow.current(for: now)
        let timedTargets = AnchorItem.resolveTimedTargets(from: anchors, at: now)

        var results: [QuickAnchorTarget] = []
        if let upcoming = timedTargets.upcoming {
            results.append(QuickAnchorTarget(
                id: "next-\(upcoming.id)",
                tag: "下一节拍",
                icon: "clock.fill",
                badge: upcoming.triggerTime,
                anchor: upcoming,
                isPrimary: true
            ))
        }

        // 兼容纯生活动作锚点：优先推荐当下生活时段且今日匹配的纯动作锚点
        let currentWindowLifeAnchor = anchors.first { anchor in
            anchor.effectiveTriggerTrack == .lifeCue &&
            anchor.matchesCycle(on: now) &&
            anchor.inferredRoughWindow == currentWindow &&
            anchor.id != timedTargets.upcoming?.id
        } ?? anchors.first { anchor in
            anchor.effectiveTriggerTrack == .lifeCue &&
            anchor.matchesCycle(on: now) &&
            anchor.id != timedTargets.upcoming?.id
        }

        if let lifeTarget = currentWindowLifeAnchor {
            results.append(QuickAnchorTarget(
                id: "life-\(lifeTarget.id)",
                tag: lifeTarget.inferredRoughWindow == currentWindow ? "当前\(currentWindow.shortLabel)" : "生活动作",
                icon: lifeTarget.inferredRoughWindow?.iconName ?? "leaf.fill",
                badge: lifeTarget.name,
                anchor: lifeTarget,
                isPrimary: results.isEmpty
            ))
        } else if let past = timedTargets.past, past.id != timedTargets.upcoming?.id {
            results.append(QuickAnchorTarget(
                id: "past-\(past.id)",
                tag: "刚过去",
                icon: "clock.arrow.circlepath",
                badge: past.triggerTime,
                anchor: past,
                isPrimary: false
            ))
        }

        return Array(results.prefix(2))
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
            let currentWindow = AnchorRoughWindow.current(for: context.date)
            let targets = buildQuickTargets(at: context.date)
            let primaryTarget = targets.first?.anchor
            let cueCount = anchors.filter { $0.trimmedLifeCueAction != nil }.count
            let physicalCount = anchors.filter { $0.trimmedPhysicalCue != nil }.count

            VStack(spacing: 10) {
                EditorialTabHeroView(
                    title: anchors.isEmpty ? "生活节拍锚点" : "\(currentWindow.shortLabel) · 生活触发场",
                    subtitle: anchors.isEmpty
                        ? "把微步挂在顺手会遇到的日常动作后"
                        : "已配动作 \(cueCount)/\(anchors.count) · 物景 \(physicalCount) · 串联 \(linkedTotal) 项",
                    accessibilityHintLabel: "当前生活时段节拍总览，轻点定位推荐锚点",
                    onTapScene: {
                        if let primary = primaryTarget {
                            onLocateAnchor(primary.id)
                        } else {
                            onTapScene()
                        }
                    }
                )

                // 快捷直达定位胶囊（同时兼容定时节拍与纯生活动作锚点）
                if !targets.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(targets) { item in
                            let isActive = highlightedAnchorId == item.anchor.id
                            Button {
                                appState.smartMarkUserInteraction()
                                onLocateAnchor(item.anchor.id)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: item.icon)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(
                                            isActive
                                                ? BotanicalTheme.onPrimary
                                                : (item.isPrimary ? BotanicalTheme.signal : BotanicalTheme.primaryDark)
                                        )

                                    Text(item.tag)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(
                                            isActive
                                                ? BotanicalTheme.onPrimary
                                                : (item.isPrimary ? BotanicalTheme.signal : BotanicalTheme.textSecondary)
                                        )

                                    Text(item.badge)
                                        .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                        .monospacedDigit()
                                        .lineLimit(1)
                                        .foregroundColor(
                                            isActive
                                                ? BotanicalTheme.onPrimary
                                                : (item.isPrimary ? BotanicalTheme.signal : BotanicalTheme.textPrimary)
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
                                                : (item.isPrimary ? BotanicalTheme.warmBg : BotanicalTheme.surface)
                                        )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(
                                            isActive
                                                ? BotanicalTheme.signal
                                                : (item.isPrimary ? BotanicalTheme.warmBorder : BotanicalTheme.border),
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
