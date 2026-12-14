import SwiftUI

/// 微习惯列表视图（Tiimo 风格治愈系空状态引导 + 轻呼吸列表页头 + 已停用分区）
struct HabitListView: View {
    var onQuickAdd: () -> Void = {}
    var onOpenShineJar: () -> Void = {}

    @EnvironmentObject private var appState: AppState

    @State private var expandedHabitId: String? = nil
    @State private var editingHabit: HabitItem? = nil
    @State private var keyboardHeight: CGFloat = 0
    @State private var focusedHabitIdForScroll: String? = nil
    @State private var showFoldedNormalHabits: Bool = false

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 5) {
                    ScrollMotionPauseProbe()
                        .frame(width: 0, height: 0)

                    let checkedTodayCount = appState.todayCheckedHabitsCount
                    HabitHeaderHeroCard(
                        checkedTodayCount: checkedTodayCount,
                        totalActiveCount: appState.activeHabits.count,
                        coreCount: appState.coreHabits.count,
                        onTapScene: onOpenShineJar
                    )

                    let hasCustomHabits = appState.activeHabits.contains { !$0.isBuiltinLocked }

                    if appState.activeHabits.isEmpty {
                        emptyStateView(compact: false)
                    } else {
                        if !appState.coreHabits.isEmpty {
                            coreHabitsHeader(count: appState.coreHabits.count)
                                .padding(.horizontal, 2)

                            ForEach(appState.coreHabits) { habit in
                                habitRowCard(habit, allowSwipeCore: true)
                                    .id(habit.id)
                            }
                        }

                        if !appState.normalActiveHabits.isEmpty {
                            if appState.dailyEnergyLevel == .low {
                                Button {
                                    SensoryFeedbackService.shared.selection()
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                        showFoldedNormalHabits.toggle()
                                    }
                                } label: {
                                    HStack(spacing: 7) {
                                        Image(systemName: showFoldedNormalHabits ? "chevron.down" : "chevron.right")
                                            .font(.system(size: 11, weight: .bold))
                                        Text("低电量护盾 · 其余 \(appState.normalActiveHabits.count) 个日常习惯先缓一缓")
                                            .font(.system(size: 12, weight: .semibold))
                                        Spacer()
                                        Text(showFoldedNormalHabits ? "收起" : "查看")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(BotanicalTheme.primaryDark)
                                    }
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(BotanicalTheme.surface.opacity(0.76))
                                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .padding(.top, 4)

                                if showFoldedNormalHabits {
                                    ForEach(appState.normalActiveHabits) { habit in
                                        habitRowCard(habit, allowSwipeCore: true)
                                            .id(habit.id)
                                    }
                                }
                            } else {
                                if !appState.coreHabits.isEmpty {
                                    EditorialSectionHeaderView(
                                        title: "其他习惯",
                                        count: appState.normalActiveHabits.count,
                                        accent: BotanicalTheme.primary
                                    )
                                }
                                if appState.dailyEnergyLevel == .steady {
                                    Text("慢半拍日 · 先守住核心习惯就好，其余随缘")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                        .padding(.horizontal, 4)
                                        .padding(.bottom, 2)
                                }

                                ForEach(appState.normalActiveHabits) { habit in
                                    habitRowCard(habit, allowSwipeCore: true)
                                        .id(habit.id)
                                }
                            }
                        }

                        if !hasCustomHabits {
                            emptyStateView(compact: true)
                        }
                    }

                    if !appState.stoppedHabits.isEmpty {
                        Text("已停用")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .padding(.top, 10)
                            .padding(.horizontal, 2)

                        ForEach(appState.stoppedHabits) { habit in
                            habitRowCard(habit, allowSwipeCore: false)
                                .id(habit.id)
                        }
                    }

                    Color.clear
                        .frame(height: keyboardHeight > 0 ? (keyboardHeight + 120) : 112)
                }
                .padding(.horizontal, 16)
                .padding(.top, 2)
            }
            .scrollMotionPauseSupport()
            .onAppear {
                consumePendingLocateHabit(proxy: scrollProxy)
            }
            .onChange(of: appState.pendingLocateHabitId) { _ in
                consumePendingLocateHabit(proxy: scrollProxy)
            }
            .onChange(of: focusedHabitIdForScroll) { targetId in
                guard let targetId else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                    withAnimation(.easeOut(duration: 0.28)) {
                        scrollProxy.scrollTo(targetId, anchor: .top)
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notif in
                if let frame = notif.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
                    withAnimation(.easeOut(duration: 0.24)) {
                        keyboardHeight = frame.height
                    }
                    if let targetId = focusedHabitIdForScroll ?? expandedHabitId {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            withAnimation(.easeOut(duration: 0.26)) {
                                scrollProxy.scrollTo(targetId, anchor: .top)
                            }
                        }
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                withAnimation(.easeOut(duration: 0.22)) {
                    keyboardHeight = 0
                }
                focusedHabitIdForScroll = nil
            }
        }
        .sheet(item: $editingHabit) { habit in
            AddHabitSheet(editingHabit: habit)
        }
    }

    private func consumePendingLocateHabit(proxy: ScrollViewProxy) {
        guard let targetId = appState.pendingLocateHabitId else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                expandedHabitId = targetId
                proxy.scrollTo(targetId, anchor: .center)
            }
            appState.pendingLocateHabitId = nil
        }
    }

    private func coreHabitsHeader(count: Int) -> some View {
        EditorialSectionHeaderView(
            title: "核心习惯",
            count: count,
            accent: BotanicalTheme.signal,
            isWarmBadge: true
        )
    }

    @ViewBuilder
    private func habitRowCard(_ habit: HabitItem, allowSwipeCore: Bool) -> some View {
        SwipeActionCardWrapper(
            enabled: allowSwipeCore,
            actionTitle: habit.isCoreHabit ? "取消核心" : "核心习惯",
            actionIcon: habit.isCoreHabit ? "leaf" : "leaf.fill",
            actionTint: habit.isCoreHabit ? BotanicalTheme.textSecondary : BotanicalTheme.primary,
            onTriggerAction: {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                    appState.toggleCoreHabit(id: habit.id)
                }
            }
        ) {
            HabitCardView(
                habit: habit,
                isExpanded: expandedHabitId == habit.id,
                onTap: {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                        expandedHabitId = expandedHabitId == habit.id ? nil : habit.id
                    }
                },
                onEdit: { editingHabit = habit },
                onStarterInputFocused: {
                    focusedHabitIdForScroll = habit.id
                }
            )
        }
    }

    private func emptyStateView(compact: Bool) -> some View {
        BotanicalEmptyPostcardView(
            badgeIcon: "leaf.fill",
            badgeText: "微习惯",
            accentColor: BotanicalTheme.secondary,
            title: compact ? "种下属于你的微习惯" : "挑一个 30 秒小动作",
            subtitle: "小到不可能失败，每天做一次就算赢",
            primaryButtonIcon: "plus",
            primaryButtonTitle: "新建微习惯",
            onPrimaryTap: { onQuickAdd() },
            inspirationChips: ["深呼吸", "伸个懒腰", "喝口温水"],
            compact: compact,
            illustrationAsset: "CanopyBirdTea",
            onTapInspiration: { chip in
                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                    _ = appState.addHabit(name: chip)
                }
            }
        )
    }
}

/// 习惯页 1B+ 莫兰迪无界 Hero（1:1 复刻 Web `HabitsTabView.tsx`）
private struct HabitHeaderHeroCard: View {
    let checkedTodayCount: Int
    let totalActiveCount: Int
    let coreCount: Int
    var onTapScene: () -> Void = {}

    @State private var quoteIndex: Int = 0

    private static let habitQuotes: [String] = [
        "哪怕只做 30 秒，也是在温柔照顾今天的自己",
        "从小孩也能轻松开始的微步起手，不必等状态完美",
        "不批评没做到的部分，只为每一次迈步庆祝",
        "只要还走在路上，就已经比昨天更稳了一步"
    ]

    private var headlineText: String {
        if checkedTodayCount > 0 {
            return "今日已滋养 \(checkedTodayCount) 项"
        }
        return "选一个小习惯起步"
    }

    var body: some View {
        EditorialTabHeroView(
            title: headlineText,
            subtitle: Self.habitQuotes[quoteIndex % Self.habitQuotes.count],
            accessibilityHintLabel: "晨光细竹绘本，轻点打开微步成长树",
            onSubtitleCycle: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    quoteIndex += 1
                }
            },
            onTapScene: onTapScene
        )
    }
}
