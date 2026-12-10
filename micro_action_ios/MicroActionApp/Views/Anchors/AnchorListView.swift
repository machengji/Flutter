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
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 7) {
                    AnchorHeaderHeroCard(
                        anchors: appState.anchors,
                        highlightedAnchorId: highlightedAnchorId,
                        onLocateAnchor: { anchorId in
                            locateAnchor(anchorId, proxy: proxy)
                        }
                    )
                    .padding(.bottom, 3)

                    if appState.anchors.isEmpty {
                        emptyStateView
                    } else {
                        ForEach(appState.anchors) { anchor in
                            let isHighlighted = highlightedAnchorId == anchor.id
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
                                .overlay(
                                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                                        .stroke(
                                            BotanicalTheme.anchorAccent.opacity(isHighlighted ? 0.92 : 0.0),
                                            lineWidth: isHighlighted ? 2.2 : 0.0
                                        )
                                )
                                .shadow(
                                    color: BotanicalTheme.anchorAccent.opacity(isHighlighted ? 0.28 : 0.0),
                                    radius: isHighlighted ? 12 : 0,
                                    y: isHighlighted ? 3 : 0
                                )
                                .scaleEffect(isHighlighted ? 1.016 : 1.0)
                                .animation(.spring(response: 0.32, dampingFraction: 0.78), value: isHighlighted)
                            }
                            .id(anchor.id)
                        }
                    }

                    Color.clear
                        .frame(height: 112)
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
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

    private var emptyStateView: some View {
        BotanicalEmptyPostcardView(
            badgeIcon: "bell.badge.fill",
            badgeText: "时间锚点",
            accentColor: BotanicalTheme.anchorAccent,
            title: "挂在每天必做的时刻",
            subtitle: "到点轻轻提醒，自然触发行动",
            primaryButtonIcon: "plus",
            primaryButtonTitle: "添加锚点",
            onPrimaryTap: { onQuickAdd() },
            inspirationChips: ["起床后", "午饭后", "睡前"],
            illustrationAsset: "CanopyEmptyAnchor",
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

/// 锚点页顶部暖杏弯月星轨横幅（专属「下一生活节拍」时间预告结构 + 一键定位最近两个锚点）
private struct AnchorHeaderHeroCard: View {
    let anchors: [AnchorItem]
    let highlightedAnchorId: String?
    let onLocateAnchor: (String) -> Void

    @State private var cycleIndex: Int = 0

    private struct QuickAnchorTarget: Identifiable {
        let id: String
        let tag: String
        let icon: String
        let anchor: AnchorItem
    }

    private var enabledAnchors: [AnchorItem] {
        anchors.filter { $0.reminderEnabled }.sorted { $0.triggerTime < $1.triggerTime }
    }

    /// 全部有效时间锚点按当日分钟数升序排列
    private var timedAnchors: [(anchor: AnchorItem, minutes: Int)] {
        anchors.compactMap { anchor in
            guard let hm = anchor.hourAndMinute else { return nil }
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
        anchors.reduce(0) { $0 + $1.planIds.count + $1.habitIds.count }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let targets = nearestTargets(at: context.date)
            let primaryNext = targets.first?.anchor

            VStack(spacing: 6) {
                EditorialHeaderBannerShell(
                    backgroundImageName: "HeroSpatialAnchor",
                    theme: .anchor,
                    borderColor: Color.white.opacity(0.92),
                    shadowColor: Color(hex: 0xD97706).opacity(0.08),
                    leftContent: { entered in
                        VStack(alignment: .leading, spacing: 4) {
                            if let next = primaryNext {
                                HStack(alignment: .firstTextBaseline, spacing: 7) {
                                    Text(next.triggerTime)
                                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                                        .foregroundColor(BotanicalTheme.anchorAccent)
                                        .monospacedDigit()
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 2)
                                        .background(BotanicalTheme.surface.opacity(0.88))
                                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                                    Text("下一节拍")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                }
                                .opacity(entered ? 1.0 : 0.0)
                                .offset(x: entered ? 0 : -8)
                                .animation(.spring(response: 0.40, dampingFraction: 0.80).delay(0.04), value: entered)

                                Text(next.name)
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                                    .opacity(entered ? 1.0 : 0.0)
                                    .offset(x: entered ? 0 : -6)
                                    .animation(.spring(response: 0.40, dampingFraction: 0.82).delay(0.10), value: entered)
                            } else {
                                Text("已建立 \(anchors.count) 个生活锚点")
                                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                            }

                            HStack(spacing: 8) {
                                Label("已开启 \(enabledAnchors.count)/\(anchors.count)", systemImage: "bell.badge.fill")
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .foregroundColor(BotanicalTheme.anchorAccent)
                                    .monospacedDigit()
                                Text("·")
                                    .foregroundColor(BotanicalTheme.textHint)
                                Text("串联 \(linkedTotal) 项行动")
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .monospacedDigit()
                            }
                            .padding(.top, 1)
                            .opacity(entered ? 1.0 : 0.0)
                            .offset(y: entered ? 0 : 6)
                            .animation(.spring(response: 0.42, dampingFraction: 0.80).delay(0.15), value: entered)
                        }
                    },
                    artwork: { pulseTick, entered in
                        AnchorOrbitClockArtwork(pulseTick: pulseTick, entered: entered)
                    },
                    onTapBanner: {
                        guard !targets.isEmpty else { return }
                        let picked = targets[cycleIndex % targets.count]
                        cycleIndex += 1
                        onLocateAnchor(picked.anchor.id)
                    }
                )

                // 最近两个锚点直达定位胶囊（点击任意一个直接滚动定位并高亮对应卡片）
                if !targets.isEmpty {
                    HStack(spacing: 7) {
                        ForEach(targets) { item in
                            let isActive = highlightedAnchorId == item.anchor.id
                            Button {
                                onLocateAnchor(item.anchor.id)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: item.icon)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(isActive ? .white : BotanicalTheme.anchorAccent)

                                    Text(item.tag)
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundColor(isActive ? BotanicalTheme.onPrimary.opacity(0.92) : BotanicalTheme.warmInk)

                                    Text(item.anchor.triggerTime)
                                        .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                        .foregroundColor(isActive ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)

                                    Text(item.anchor.name)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(isActive ? BotanicalTheme.onPrimary.opacity(0.92) : BotanicalTheme.textSecondary)
                                        .lineLimit(1)

                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .frame(maxWidth: .infinity)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(isActive ? BotanicalTheme.anchorAccent : BotanicalTheme.surfaceElevated.opacity(0.88))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(
                                            isActive ? BotanicalTheme.anchorAccent : BotanicalTheme.anchorAccent.opacity(0.24),
                                            lineWidth: 0.9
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
