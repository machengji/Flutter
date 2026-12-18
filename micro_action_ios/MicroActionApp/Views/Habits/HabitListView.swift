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
    @State private var showOffScheduleHabits: Bool = false
    @State private var showStoppedHabitsInLowEnergy: Bool = false

    private func sortHabits(_ items: [HabitItem]) -> [HabitItem] {
        switch appState.habitSortMode {
        case .defaultOrder:
            return items
        case .foggScore:
            return items.sorted { a, b in
                let sa = appState.habitFoggScoreBreakdown(for: a)
                let sb = appState.habitFoggScoreBreakdown(for: b)
                let aHas = sa.hasAnyFoggSignal
                let bHas = sb.hasAnyFoggSignal
                if aHas != bHas { return aHas }
                if aHas {
                    if sa.totalScore != sb.totalScore { return sa.totalScore > sb.totalScore }
                    if sa.motivationScore != sb.motivationScore { return sa.motivationScore > sb.motivationScore }
                    if a.createTime != b.createTime { return a.createTime < b.createTime }
                } else {
                    if a.createTime != b.createTime { return a.createTime > b.createTime }
                }
                return a.id < b.id
            }
        }
    }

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

                    if appState.dailyEnergyLevel != .low {
                        NowDeclutterBreathBar(declutterScope: .habits)

                        compactHabitControlBar
                            .padding(.bottom, 2)
                    }

                    let hasCustomHabits = appState.activeHabits.contains { !$0.isBuiltinLocked }
                    let scheduledCoreHabits = sortHabits(appState.coreHabits.filter { $0.dailyState() != .offSchedule })
                    let scheduledNormalHabits = sortHabits(appState.normalActiveHabits.filter { $0.dailyState() != .offSchedule })
                    let offScheduleHabits = sortHabits(appState.activeHabits.filter { $0.dailyState() == .offSchedule })

                    if appState.activeHabits.isEmpty {
                        emptyStateView(compact: false)
                    } else {
                        if appState.dailyEnergyLevel == .low {
                            // 低电量护盾：默认仅聚焦展示首项核心（无核心时首项普通），其余温和折叠
                            let primaryHabit = scheduledCoreHabits.first ?? scheduledNormalHabits.first
                            let remainingScheduled: [HabitItem] = {
                                if let primary = primaryHabit {
                                    return (scheduledCoreHabits + scheduledNormalHabits).filter { $0.id != primary.id }
                                }
                                return []
                            }()

                            if let primary = primaryHabit {
                                if primary.isCoreHabit {
                                    coreHabitsHeader(count: scheduledCoreHabits.count)
                                        .padding(.horizontal, 2)
                                }
                                habitRowCard(primary, allowSwipeCore: true)
                                    .id(primary.id)
                            }

                            if !remainingScheduled.isEmpty {
                                Button {
                                    SensoryFeedbackService.shared.selection()
                                    appState.smartMarkUserInteraction()
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                        showFoldedNormalHabits.toggle()
                                    }
                                } label: {
                                    HStack(spacing: 7) {
                                        Image(systemName: showFoldedNormalHabits ? "chevron.down" : "chevron.right")
                                            .font(.system(size: 11, weight: .bold))
                                        Text("其余习惯先帮你收好了，累了不用看")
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
                                    ForEach(remainingScheduled) { habit in
                                        habitRowCard(habit, allowSwipeCore: true)
                                            .id(habit.id)
                                    }
                                }
                            }
                        } else {
                            if !scheduledCoreHabits.isEmpty {
                                coreHabitsHeader(count: scheduledCoreHabits.count)
                                    .padding(.horizontal, 2)

                                ForEach(scheduledCoreHabits) { habit in
                                    habitRowCard(habit, allowSwipeCore: true)
                                        .id(habit.id)
                                }
                            }

                            if !scheduledNormalHabits.isEmpty {
                                if !scheduledCoreHabits.isEmpty {
                                    EditorialSectionHeaderView(
                                        title: "其他习惯",
                                        count: scheduledNormalHabits.count,
                                        accent: BotanicalTheme.primary
                                    )
                                }

                                ForEach(scheduledNormalHabits) { habit in
                                    habitRowCard(habit, allowSwipeCore: true)
                                        .id(habit.id)
                                }
                            }
                        }

                        if !offScheduleHabits.isEmpty {
                            Button {
                                SensoryFeedbackService.shared.selection()
                                appState.smartMarkUserInteraction()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                    showOffScheduleHabits.toggle()
                                }
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: showOffScheduleHabits ? "chevron.down" : "chevron.right")
                                        .font(.system(size: 11, weight: .bold))
                                    Text(appState.dailyEnergyLevel == .low ? "今天不用做的先收起来" : "今天不用做（\(offScheduleHabits.count)）")
                                        .font(.system(size: 12, weight: .semibold))
                                    Spacer()
                                    Text(showOffScheduleHabits ? "收起" : "看看")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(BotanicalTheme.primaryDark)
                                }
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(BotanicalTheme.surface.opacity(0.66))
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 6)

                            if showOffScheduleHabits {
                                ForEach(offScheduleHabits) { habit in
                                    habitRowCard(habit, allowSwipeCore: true)
                                        .id(habit.id)
                                }
                            }
                        }

                        if !hasCustomHabits {
                            emptyStateView(compact: true)
                        }
                    }

                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.presentSelfCompassionBreak(step: 0)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "cup.and.saucer")
                                .font(.system(size: 12, weight: .semibold))
                            Text("累了？歇 1 分钟")
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10.5, weight: .semibold))
                                .opacity(0.6)
                        }
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(BotanicalTheme.surface.opacity(0.68))
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)

                    if !appState.stoppedHabits.isEmpty {
                        if appState.dailyEnergyLevel == .low {
                            Button {
                                SensoryFeedbackService.shared.selection()
                                appState.smartMarkUserInteraction()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                    showStoppedHabitsInLowEnergy.toggle()
                                }
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: showStoppedHabitsInLowEnergy ? "chevron.down" : "chevron.right")
                                        .font(.system(size: 11, weight: .bold))
                                    Text("已停用习惯")
                                        .font(.system(size: 12, weight: .semibold))
                                    Spacer()
                                    Text(showStoppedHabitsInLowEnergy ? "收起" : "查看")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(BotanicalTheme.primaryDark)
                                }
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(BotanicalTheme.surface.opacity(0.66))
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 10)

                            if showStoppedHabitsInLowEnergy {
                                ForEach(appState.stoppedHabits) { habit in
                                    habitRowCard(habit, allowSwipeCore: false)
                                        .id(habit.id)
                                }
                            }
                        } else {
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
                    }

                    Color.clear
                        .frame(height: keyboardHeight > 0 ? (keyboardHeight + 120) : 112)
                }
                .padding(.horizontal, 16)
                .padding(.top, 2)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollMotionPauseSupport()
            .simultaneousGesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { _ in
                        appState.smartMarkUserInteraction()
                    }
            )
            .onAppear {
                consumePendingLocateHabit(proxy: scrollProxy)
            }
            .onChange(of: appState.pendingLocateHabitId) { _ in
                consumePendingLocateHabit(proxy: scrollProxy)
            }
            .onChange(of: appState.dailyEnergyLevel) { newLevel in
                if newLevel == .low {
                    showFoldedNormalHabits = false
                    showOffScheduleHabits = false
                    showStoppedHabitsInLowEnergy = false
                }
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

    private var compactHabitControlBar: some View {
        HStack(spacing: 6) {
            Text(
                appState.activeHabits.isEmpty
                    ? "30 秒轻松起步"
                    : "共 \(appState.activeHabits.count) 项 · \(appState.habitSortMode.rawValue)"
            )
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(BotanicalTheme.textSecondary)
            .lineLimit(1)

            Spacer(minLength: 4)

            Menu {
                ForEach(HabitSortMode.allCases) { mode in
                    Button {
                        appState.smartMarkUserInteraction()
                        appState.setHabitSortMode(mode)
                    } label: {
                        Label(mode.rawValue, systemImage: appState.habitSortMode == mode ? "checkmark" : "arrow.up.arrow.down")
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(appState.habitSortMode == .defaultOrder ? BotanicalTheme.textSecondary : BotanicalTheme.primaryDark)
                    .frame(width: 30, height: 30)
                    .background(BotanicalTheme.surface.opacity(0.88))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(BotanicalTheme.border, lineWidth: 0.8))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("切换习惯排序")
        }
    }

    private func consumePendingLocateHabit(proxy: ScrollViewProxy) {
        guard let targetId = appState.pendingLocateHabitId else { return }
        if appState.dailyEnergyLevel == .low {
            if appState.stoppedHabits.contains(where: { $0.id == targetId }) {
                showStoppedHabitsInLowEnergy = true
            } else if appState.activeHabits.first(where: { $0.id == targetId })?.dailyState() == .offSchedule {
                showOffScheduleHabits = true
            } else {
                let scheduledCoreHabits = sortHabits(appState.coreHabits.filter { $0.dailyState() != .offSchedule })
                let scheduledNormalHabits = sortHabits(appState.normalActiveHabits.filter { $0.dailyState() != .offSchedule })
                let primaryHabit = scheduledCoreHabits.first ?? scheduledNormalHabits.first
                if primaryHabit?.id != targetId {
                    showFoldedNormalHabits = true
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                expandedHabitId = targetId
                proxy.scrollTo(targetId, anchor: .center)
            }
            appState.pendingLocateHabitId = nil
        }
    }

    @ViewBuilder
    private func coreHabitsHeader(count: Int) -> some View {
        if appState.dailyEnergyLevel == .low {
            HStack(spacing: 7) {
                Circle()
                    .fill(BotanicalTheme.signal)
                    .frame(width: 6, height: 6)
                Text("核心习惯")
                    .font(.system(size: 12.5, weight: .bold))
                    .tracking(0.3)
                    .foregroundColor(BotanicalTheme.signal)
                Spacer()
            }
            .padding(.horizontal, 2)
            .padding(.top, 2)
            .padding(.bottom, 1)
        } else {
            EditorialSectionHeaderView(
                title: "核心习惯",
                count: count,
                accent: BotanicalTheme.signal,
                isWarmBadge: true
            )
        }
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
            },
            managesContextMenu: false
        ) {
            HabitCardView(
                habit: habit,
                isExpanded: expandedHabitId == habit.id,
                onTap: {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                        expandedHabitId = expandedHabitId == habit.id ? nil : habit.id
                    }
                },
                onEdit: {
                    appState.smartMarkUserInteraction()
                    editingHabit = habit
                },
                onStarterInputFocused: {
                    appState.smartMarkUserInteraction()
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
            subtitle: "挑 1 个 30 秒就能开始的小动作",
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
            return "今天已完成 \(checkedTodayCount) 项"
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
