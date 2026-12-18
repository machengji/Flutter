import SwiftUI

/// 微习惯双段视图（简单的地方「此刻顺手」按日常锚点聚合成 1~3 组场景卡 | 积累的地方「习惯库」全量筛选管理 + 低电量极简 1 步卡）
struct HabitListView: View {
    var onQuickAdd: () -> Void = {}
    var onOpenShineJar: () -> Void = {}
    var onOpenSearch: (() -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedPool: HabitPoolTab = .currentMoment
    @State private var selectedLibraryFilter: HabitLibraryFilter = .all
    @State private var expandedHabitId: String? = nil
    @State private var editingHabit: HabitItem? = nil
    @State private var editingRecipeAnchor: AnchorItem? = nil
    @State private var bindingHabitsAnchor: AnchorItem? = nil
    @State private var quickBindTargetHabit: HabitItem? = nil
    @State private var toastText: String? = nil

    @State private var keyboardHeight: CGFloat = 0
    @State private var focusedHabitIdForScroll: String? = nil
    @State private var showTodayDoneFold: Bool = false
    @State private var showOtherWindowAnchors: Bool = false
    @State private var showUnboundFoldInMoment: Bool = false
    @State private var showFoldedNormalHabits: Bool = false
    @State private var showOffScheduleHabits: Bool = false
    @State private var showStoppedHabits: Bool = false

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

    private func filteredLibraryHabits(
        from items: [HabitItem],
        boundIndex: [String: [AnchorItem]]
    ) -> [HabitItem] {
        switch selectedLibraryFilter {
        case .all, .byAnchor:
            return items
        case .core:
            return items.filter { $0.isCoreHabit }
        case .unbound:
            return items.filter { (boundIndex[$0.id]?.isEmpty ?? true) }
        case .window(let roughWindow):
            return items.filter { habit in
                guard let anchors = boundIndex[habit.id], !anchors.isEmpty else { return false }
                return anchors.contains { $0.inferredRoughWindow == roughWindow }
            }
        }
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ScrollMotionPauseProbe()
                        .frame(width: 0, height: 0)

                    HabitHeaderHeroCard(
                        checkedTodayCount: appState.todayCheckedHabitsCount,
                        totalActiveCount: appState.activeHabits.count,
                        coreCount: appState.coreHabits.count,
                        onTapScene: onOpenShineJar
                    )

                    TimelineView(.periodic(from: .now, by: 60)) { context in
                        let now = context.date
                        let snapshot = appState.habitMomentSnapshot(at: now)
                        let isLowEnergy = appState.dailyEnergyLevel == .low

                        if !isLowEnergy {
                            NowDeclutterBreathBar(declutterScope: .habits)

                            habitPoolSegmentedBar(snapshot: snapshot)
                        }

                        if appState.activeHabits.isEmpty {
                            emptyStateView(compact: false)
                        } else if isLowEnergy {
                            lowEnergyQuietSection(snapshot: snapshot)
                        } else {
                            switch selectedPool {
                            case .currentMoment:
                                currentMomentContent(snapshot: snapshot)
                            case .library:
                                libraryContent
                            }
                        }

                        if !isLowEnergy {
                            selfCompassionBreakRow
                                .padding(.top, 4)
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
                    showStoppedHabits = false
                }
            }
            .onChange(of: focusedHabitIdForScroll) { targetId in
                guard let targetId else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.28)) {
                        scrollProxy.scrollTo(targetId, anchor: .top)
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notif in
                if let frame = notif.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) {
                        keyboardHeight = frame.height
                    }
                    if let targetId = focusedHabitIdForScroll ?? expandedHabitId {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.26)) {
                                scrollProxy.scrollTo(targetId, anchor: .top)
                            }
                        }
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                    keyboardHeight = 0
                }
                focusedHabitIdForScroll = nil
            }
        }
        .overlay(alignment: .top) {
            if let toast = toastText {
                Text(toast)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(BotanicalTheme.primaryDark.opacity(0.95))
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.14), radius: 10, y: 4)
                    .padding(.top, 6)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .allowsHitTesting(false)
            }
        }
        .sheet(item: $editingHabit) { habit in
            AddHabitSheet(editingHabit: habit)
        }
        .sheet(item: $editingRecipeAnchor) { anchor in
            AnchorRecipeEditorSheet(anchor: anchor)
                .environmentObject(appState)
        }
        .sheet(item: $bindingHabitsAnchor) { anchor in
            AnchorHabitBindSheet(anchorId: anchor.id)
                .environmentObject(appState)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $quickBindTargetHabit) { targetHabit in
            QuickBindAnchorSheet(habit: targetHabit) { boundAnchor in
                let label = boundAnchor.trimmedLifeCueAction ?? boundAnchor.name
                showToast("已挂到「\(label)」，可在「此刻顺手」里看到")
            }
            .environmentObject(appState)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - 双段胶囊切换栏（对标愿望页「今天 | 愿望池」）

    private func habitPoolSegmentedBar(snapshot: HabitMomentSnapshot) -> some View {
        HStack(spacing: 4) {
            ForEach(HabitPoolTab.allCases) { pool in
                let isSelected = selectedPool == pool
                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                        selectedPool = pool
                    }
                } label: {
                    HStack(spacing: 4.5) {
                        Image(systemName: pool == .currentMoment ? snapshot.currentWindow.iconName : "leaf.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text(poolTabTitle(pool, snapshot: snapshot))
                            .font(.system(size: 12.5, weight: isSelected ? .bold : .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(isSelected ? BotanicalTheme.primary : Color.clear)
                    .clipShape(Capsule())
                    .frame(minHeight: 40)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .frame(height: 40)
        .background(BotanicalTheme.surface.opacity(0.72))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.9), lineWidth: 0.8))
    }

    private func poolTabTitle(_ pool: HabitPoolTab, snapshot: HabitMomentSnapshot) -> String {
        switch pool {
        case .currentMoment:
            let count = snapshot.totalFeaturedPendingCount
            return count > 0 ? "此刻顺手 \(count)" : "此刻顺手"
        case .library:
            return "习惯库"
        }
    }

    // MARK: - 分段一：简单的地方「此刻顺手」（1~3 组锚点场景卡 + 温柔折叠区）

    @ViewBuilder
    private func currentMomentContent(snapshot: HabitMomentSnapshot) -> some View {
        let hasCustomHabits = appState.activeHabits.contains { !$0.isBuiltinLocked }

        if !snapshot.featuredGroups.isEmpty {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 6) {
                    Image(systemName: snapshot.currentWindow.iconName)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.anchorAccent)
                    Text("\(snapshot.currentWindow.shortLabel) · \(snapshot.featuredGroups.count) 处顺手场景")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.textSecondary)
                    Spacer()
                }
                .padding(.horizontal, 2)

                ForEach(snapshot.featuredGroups) { group in
                    sceneCard(for: group)
                }
            }
            .padding(12)
            .background(BotanicalTheme.surfaceMuted.opacity(0.52))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.85)
            )
        } else if snapshot.hasAnyAnchorWithActiveHabits {
            currentWindowClearedCard(snapshot: snapshot)
        } else if !snapshot.coldStartPreviewHabits.isEmpty {
            noAnchorColdStartCard(previewHabits: snapshot.coldStartPreviewHabits)
        } else {
            currentWindowClearedCard(snapshot: snapshot)
        }

        if snapshot.totalDoneOrSettledCount > 0 {
            todayCompletedFoldSection(snapshot: snapshot)
        }

        if !snapshot.collapsedOtherGroups.isEmpty {
            otherWindowAnchorsFoldSection(groups: snapshot.collapsedOtherGroups)
        }

        if snapshot.hasAnyAnchorWithActiveHabits && !snapshot.unboundPendingHabits.isEmpty {
            unboundHabitsFoldSection(habits: snapshot.unboundPendingHabits)
        }

        if !hasCustomHabits {
            emptyStateView(compact: true)
        }
    }

    private func sceneCard(for group: HabitAnchorSceneGroup, useScopedRowIds: Bool = false) -> some View {
        HabitAnchorSceneCard(
            group: group,
            expandedHabitId: $expandedHabitId,
            useScopedRowIds: useScopedRowIds,
            onEditHabit: { habit in
                editingHabit = habit
            },
            onEditAnchorRecipe: { anchor in
                editingRecipeAnchor = anchor
            },
            onManageAnchorHabits: { anchor in
                bindingHabitsAnchor = anchor
            },
            onOpenAnchorDetail: { anchor in
                withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.86)) {
                    appState.pendingOpenedAnchorId = anchor.id
                }
            },
            onCheckAllInGroup: { targetGroup in
                let ids = targetGroup.pendingHabits.map(\.id)
                Task {
                    await appState.completeSelectedForAnchor(
                        anchorId: targetGroup.anchor.id,
                        planIds: [],
                        habitIds: ids,
                        isPro: proStore.isPro
                    )
                }
            }
        )
    }

    private func currentWindowClearedCard(snapshot: HabitMomentSnapshot) -> some View {
        let doneCount = snapshot.todayCompletedHabits.count
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: snapshot.currentWindow.iconName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(width: 30, height: 30)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(snapshot.currentWindow.shortLabel)的顺手场景都清空啦")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(
                        doneCount > 0
                            ? "今天已顺手完成 \(doneCount) 项，此刻可以安心留白"
                            : "当前时段没有待做锚点，需要时可去习惯库挑一件"
                    )
                    .font(.system(size: 12.5))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                if !snapshot.collapsedOtherGroups.isEmpty {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                            showOtherWindowAnchors = true
                        }
                    } label: {
                        Text("看看其他时段（\(snapshot.collapsedOtherGroups.count)）")
                            .font(.system(size: 12, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                        selectedPool = .library
                    }
                } label: {
                    Text("逛逛习惯库")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.24), lineWidth: 0.9)
        )
    }

    private func noAnchorColdStartCard(previewHabits: [HabitItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Image(systemName: "link.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.anchorAccent)
                    Text("尚未挂到日常锚点 · 先看最轻的 \(previewHabits.count) 项")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.textPrimary)
                }
                Text("把习惯挂到「刷完牙后」「坐上地铁时」等日常动作后，首屏会自动按时段呈现，不再翻几十条长清单。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
            }
            .padding(.horizontal, 2)

            VStack(spacing: 0) {
                ForEach(Array(previewHabits.enumerated()), id: \.element.id) { idx, habit in
                    HStack(alignment: .center, spacing: 8) {
                        ArtisanCheckControl(
                            shape: .circle,
                            size: 21,
                            state: .unchecked,
                            tone: habit.isCoreHabit ? .warmGold : .emerald,
                            hitSize: 44,
                            showsTapRipple: false,
                            guardAgainstScrollTap: true,
                            accessibilityLabel: "打卡 \(habit.name)",
                            action: {
                                SensoryFeedbackService.shared.lightTap()
                                Task {
                                    await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
                                }
                            }
                        )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(habit.name)
                                .font(BotanicalTypography.cardTitle)
                                .fontWeight(habit.isCoreHabit ? .semibold : .medium)
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .lineLimit(2)
                            if let starter = habit.trimmedStarterStep {
                                Text(starter)
                                    .font(.system(size: 11.5))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Button {
                            SensoryFeedbackService.shared.selection()
                            quickBindTargetHabit = habit
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .bold))
                                Text("挂锚点")
                                    .font(.system(size: 11.5, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.anchorAccent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(BotanicalTheme.warmBg)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.75))
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.leading, 6)
                    .padding(.trailing, 10)
                    .padding(.vertical, 6)
                    .id(habit.id)

                    if idx < previewHabits.count - 1 {
                        Rectangle()
                            .fill(BotanicalTheme.divider)
                            .frame(height: 0.6)
                            .padding(.leading, 56)
                            .padding(.trailing, 12)
                    }
                }
            }
            .background(BotanicalTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(BotanicalTheme.border, lineWidth: 0.8)
            )

            if appState.activeHabits.count > previewHabits.count {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                        selectedPool = .library
                        selectedLibraryFilter = .unbound
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("去习惯库查看其余 \(appState.activeHabits.count - previewHabits.count) 项并挂锚点")
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 38)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(BotanicalTheme.surfaceMuted.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.85)
        )
    }

    @ViewBuilder
    private func todayCompletedFoldSection(snapshot: HabitMomentSnapshot) -> some View {
        let doneCount = snapshot.todayCompletedHabits.count
        let settledTotal = snapshot.totalDoneOrSettledCount
        let headline: String = doneCount > 0
            ? "今天已顺手完成 \(doneCount) 项"
            : "今天已安顿 \(settledTotal) 项"

        Button {
            SensoryFeedbackService.shared.selection()
            appState.smartMarkUserInteraction()
            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                showTodayDoneFold.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "seal.fill")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.goldInk)

                Text(headline)
                    .font(.system(size: 12.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.warmInk)

                Spacer(minLength: 4)

                Text("每一步都算数")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)

                Image(systemName: showTodayDoneFold ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(.horizontal, 13)
            .frame(minHeight: 44)
            .background(BotanicalTheme.warmBg.opacity(0.78))
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(BotanicalTheme.warmBorder, lineWidth: 0.8)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)

        if showTodayDoneFold {
            VStack(spacing: 6) {
                ForEach(snapshot.allDoneOrSettledHabits) { habit in
                    habitRowCard(habit, allowSwipeCore: true, allowQuickBindAnchor: false)
                        .id(habit.id)
                }
            }
        }
    }

    @ViewBuilder
    private func otherWindowAnchorsFoldSection(groups: [HabitAnchorSceneGroup]) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            appState.smartMarkUserInteraction()
            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                showOtherWindowAnchors.toggle()
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "clock.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Text("今天其他时段锚点（\(groups.count) 处）")
                    .font(.system(size: 12.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textSecondary)
                Spacer()
                Text(showOtherWindowAnchors ? "收起" : "展开")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Image(systemName: showOtherWindowAnchors ? "chevron.up" : "chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(.horizontal, 13)
            .frame(minHeight: 44)
            .background(BotanicalTheme.surface.opacity(0.76))
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(BotanicalTheme.border.opacity(0.75), lineWidth: 0.75)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)

        if showOtherWindowAnchors {
            ForEach(groups) { group in
                sceneCard(for: group, useScopedRowIds: true)
            }
        }
    }

    @ViewBuilder
    private func unboundHabitsFoldSection(habits: [HabitItem]) -> some View {
        HStack(spacing: 8) {
            Button {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                    showUnboundFoldInMoment.toggle()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "leaf")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    Text("未绑锚点的随心习惯（\(habits.count)）")
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Image(systemName: showUnboundFoldInMoment ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                    selectedPool = .library
                    selectedLibraryFilter = .unbound
                }
            } label: {
                Text("去挂锚点 ›")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.anchorAccent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 13)
        .padding(.trailing, 6)
        .background(BotanicalTheme.surface.opacity(0.68))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.75), lineWidth: 0.75)
        )

        if showUnboundFoldInMoment {
            ForEach(habits.prefix(5)) { habit in
                habitRowCard(habit, allowSwipeCore: true, allowQuickBindAnchor: true)
                    .id(habit.id)
            }
            if habits.count > 5 {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                        selectedPool = .library
                        selectedLibraryFilter = .unbound
                    }
                } label: {
                    Text("在习惯库查看全部 \(habits.count) 项未绑锚点习惯 ›")
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 分段二：积累的地方「习惯库」（全量筛选、按锚点整理、未绑挂锚、停用默认折叠）

    @ViewBuilder
    private var libraryContent: some View {
        let boundIndex = appState.habitBoundAnchorsIndex()
        let boundActiveCount = appState.boundActiveHabitsCount()
        let scheduledActive = sortHabits(appState.activeHabits.filter { $0.dailyState() != .offSchedule })
        let offScheduleHabits = sortHabits(appState.activeHabits.filter { $0.dailyState() == .offSchedule })
        let filteredItems = filteredLibraryHabits(from: scheduledActive, boundIndex: boundIndex)

        compactLibraryControlBar(boundActiveCount: boundActiveCount)

        habitLibraryFilterBar(boundIndex: boundIndex, scheduledActive: scheduledActive)

        if selectedLibraryFilter == .unbound && !filteredItems.isEmpty {
            HStack(spacing: 8) {
                Image(systemName: "link.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.anchorAccent)
                Text("挑 1 个顺手的挂到日常动作后，就会自动出现在「此刻顺手」里")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(BotanicalTheme.warmBg.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.75))
        }

        if selectedLibraryFilter == .byAnchor {
            let grouped = appState.habitLibraryAnchorBuckets(from: scheduledActive)
            if grouped.buckets.isEmpty && grouped.unbound.isEmpty {
                libraryEmptyFilterPlaceholder
            } else {
                ForEach(grouped.buckets) { bucket in
                    HStack(spacing: 6) {
                        Image(systemName: bucket.anchor.inferredRoughWindow?.iconName ?? "leaf.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.anchorAccent)
                        Text(bucket.anchor.trimmedLifeCueAction ?? bucket.anchor.name)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(1)
                        Text("\(bucket.habits.count)")
                            .font(.system(size: 11, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.anchorAccent)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 1.5)
                            .background(BotanicalTheme.warmBg)
                            .clipShape(Capsule())
                        Spacer()
                        Button("微调") {
                            SensoryFeedbackService.shared.selection()
                            editingRecipeAnchor = bucket.anchor
                        }
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 2)
                    .padding(.top, 4)

                    ForEach(bucket.habits) { habit in
                        habitRowCard(habit, allowSwipeCore: true, allowQuickBindAnchor: false)
                            .id("\(bucket.anchor.id)_\(habit.id)")
                    }
                }

                if !grouped.unbound.isEmpty {
                    EditorialSectionHeaderView(
                        title: "未绑锚点",
                        count: grouped.unbound.count,
                        accent: BotanicalTheme.textSecondary
                    )
                    .padding(.top, 4)

                    ForEach(grouped.unbound) { habit in
                        habitRowCard(habit, allowSwipeCore: true, allowQuickBindAnchor: true)
                            .id(habit.id)
                    }
                }
            }
        } else if filteredItems.isEmpty {
            libraryEmptyFilterPlaceholder
        } else {
            let coreItems = filteredItems.filter { $0.isCoreHabit }
            let normalItems = filteredItems.filter { !$0.isCoreHabit }

            if !coreItems.isEmpty {
                EditorialSectionHeaderView(
                    title: "核心习惯",
                    count: coreItems.count,
                    accent: BotanicalTheme.signal,
                    isWarmBadge: true
                )
                ForEach(coreItems) { habit in
                    habitRowCard(
                        habit,
                        allowSwipeCore: true,
                        allowQuickBindAnchor: (boundIndex[habit.id]?.isEmpty ?? true)
                    )
                    .id(habit.id)
                }
            }

            if !normalItems.isEmpty {
                if !coreItems.isEmpty {
                    EditorialSectionHeaderView(
                        title: "其他习惯",
                        count: normalItems.count,
                        accent: BotanicalTheme.primary
                    )
                }
                ForEach(normalItems) { habit in
                    habitRowCard(
                        habit,
                        allowSwipeCore: true,
                        allowQuickBindAnchor: (boundIndex[habit.id]?.isEmpty ?? true)
                    )
                    .id(habit.id)
                }
            }
        }

        if !offScheduleHabits.isEmpty {
            Button {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                    showOffScheduleHabits.toggle()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: showOffScheduleHabits ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                    Text("今天不用做（\(offScheduleHabits.count)）")
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                    Spacer()
                    Text(showOffScheduleHabits ? "收起" : "看看")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }
                .foregroundColor(BotanicalTheme.textSecondary)
                .padding(.horizontal, 13)
                .frame(minHeight: 44)
                .background(BotanicalTheme.surface.opacity(0.68))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)

            if showOffScheduleHabits {
                ForEach(offScheduleHabits) { habit in
                    habitRowCard(habit, allowSwipeCore: true, allowQuickBindAnchor: false)
                        .id(habit.id)
                }
            }
        }

        if !appState.stoppedHabits.isEmpty {
            Button {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                    showStoppedHabits.toggle()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: showStoppedHabits ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                    Text("已停用习惯（\(appState.stoppedHabits.count)）")
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                    Spacer()
                    Text(showStoppedHabits ? "收起" : "查看")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }
                .foregroundColor(BotanicalTheme.textSecondary)
                .padding(.horizontal, 13)
                .frame(minHeight: 44)
                .background(BotanicalTheme.surface.opacity(0.68))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            if showStoppedHabits {
                ForEach(appState.stoppedHabits) { habit in
                    habitRowCard(habit, allowSwipeCore: false, allowQuickBindAnchor: false)
                        .id(habit.id)
                }
            }
        }
    }

    private func compactLibraryControlBar(boundActiveCount: Int) -> some View {
        HStack(spacing: 6) {
            Text("共 \(appState.activeHabits.count) 项 · 已绑锚点 \(boundActiveCount)")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if let onOpenSearch {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.smartMarkUserInteraction()
                    onOpenSearch()
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(BotanicalTheme.surface.opacity(0.88))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(BotanicalTheme.border, lineWidth: 0.8))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("全局搜索")
            }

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

    private func habitLibraryFilterBar(
        boundIndex: [String: [AnchorItem]],
        scheduledActive: [HabitItem]
    ) -> some View {
        let unboundCount = scheduledActive.filter { boundIndex[$0.id]?.isEmpty ?? true }.count
        let coreCount = scheduledActive.filter(\.isCoreHabit).count
        let baseFilters: [HabitLibraryFilter] = [.all, .core, .byAnchor, .unbound]
        let windowFilters: [HabitLibraryFilter] = AnchorRoughWindow.allCases.map { .window($0) }

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(baseFilters + windowFilters, id: \.self) { filter in
                    let isSelected = selectedLibraryFilter == filter
                    let chipLabel: String = {
                        switch filter {
                        case .core where coreCount > 0:
                            return "核心 \(coreCount)"
                        case .unbound where unboundCount > 0:
                            return "未绑锚点 \(unboundCount)"
                        default:
                            return filter.title
                        }
                    }()

                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.smartMarkUserInteraction()
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
                            selectedLibraryFilter = filter
                        }
                    } label: {
                        Text(chipLabel)
                            .font(.system(size: 11.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surface)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.85)
                            )
                            .frame(minHeight: 38)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private var libraryEmptyFilterPlaceholder: some View {
        HStack(spacing: 8) {
            Image(systemName: "leaf")
                .font(.system(size: 14))
                .foregroundColor(BotanicalTheme.primary)
            Text("当前筛选下暂无习惯")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
            Spacer()
            Button("看全部") {
                SensoryFeedbackService.shared.selection()
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    selectedLibraryFilter = .all
                }
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(BotanicalTheme.primaryDark)
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(BotanicalTheme.surface.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - 低电量模式：极简安静 1 步卡 + 单折叠条

    @ViewBuilder
    private func lowEnergyQuietSection(snapshot: HabitMomentSnapshot) -> some View {
        if let focus = snapshot.lowEnergyFocus {
            let habit = focus.habit
            let remaining = appState.activeHabits.filter {
                $0.id != habit.id && $0.dailyState() == .availableToday
            }

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(BotanicalTheme.primary)
                        .frame(width: 6, height: 6)
                    if let anchor = focus.anchor {
                        Text("在「\(anchor.trimmedLifeCueAction ?? anchor.name)」后")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .lineLimit(1)
                    } else {
                        Text("低电量 · 只照顾眼前这一小步")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                    }
                    Spacer()
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(habit.name)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let baseline = habit.trimmedGentleBaselineStep {
                        Text("累时保底：\(baseline)")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineSpacing(3)
                    } else if let starter = habit.trimmedStarterStep {
                        Text(starter)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineSpacing(3)
                    }
                }

                HStack(spacing: 9) {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        Task {
                            await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12.5, weight: .bold))
                            Text("顺手做完这一小步")
                                .font(.system(size: 13.5, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                    Button {
                        SensoryFeedbackService.shared.selection()
                        _ = appState.toggleHabitRestToday(id: habit.id)
                    } label: {
                        Text("先歇着")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .background(BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
            }
            .padding(18)
            .background(BotanicalTheme.surface.opacity(0.95))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(BotanicalTheme.border, lineWidth: 0.9)
            )
            .shadow(color: BotanicalTheme.shadowLight, radius: 8, y: 3)
            .id(habit.id)

            if !remaining.isEmpty {
                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)) {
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
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 13)
                    .frame(minHeight: 44)
                    .background(BotanicalTheme.surface.opacity(0.76))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                if showFoldedNormalHabits {
                    ForEach(remaining) { item in
                        habitRowCard(item, allowSwipeCore: true, allowQuickBindAnchor: false)
                            .id(item.id)
                    }
                }
            }
        } else {
            VStack(spacing: 8) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 20))
                    .foregroundColor(BotanicalTheme.primary)
                Text("今天已经温柔照顾自己啦")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Text("累了就安心歇一会儿，停下来同样算数。")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(BotanicalTheme.surface.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.85))
        }
    }

    private var selfCompassionBreakRow: some View {
        Button {
            SensoryFeedbackService.shared.selection()
            appState.presentSelfCompassionBreak(step: 0)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "cup.and.saucer")
                    .font(.system(size: 12, weight: .semibold))
                Text("累了？歇 1 分钟")
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .opacity(0.6)
            }
            .foregroundColor(BotanicalTheme.textSecondary)
            .padding(.horizontal, 13)
            .frame(minHeight: 44)
            .background(BotanicalTheme.surface.opacity(0.68))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 跨入口定位与通用辅助

    private func consumePendingLocateHabit(proxy: ScrollViewProxy) {
        guard let targetId = appState.pendingLocateHabitId else { return }
        let snapshot = appState.habitMomentSnapshot()

        if appState.dailyEnergyLevel == .low {
            if snapshot.lowEnergyFocus?.habit.id != targetId {
                showFoldedNormalHabits = true
            }
        } else {
            let inFeatured = snapshot.featuredGroups.contains { group in
                group.pendingHabits.contains { $0.id == targetId }
            }
            if inFeatured {
                selectedPool = .currentMoment
            } else {
                selectedPool = .library
                selectedLibraryFilter = .all
                if appState.stoppedHabits.contains(where: { $0.id == targetId }) {
                    showStoppedHabits = true
                } else if appState.activeHabits.first(where: { $0.id == targetId })?.dailyState() == .offSchedule {
                    showOffScheduleHabits = true
                }
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.90)) {
                expandedHabitId = targetId
                proxy.scrollTo(targetId, anchor: .center)
            }
            appState.pendingLocateHabitId = nil
        }
    }

    @ViewBuilder
    private func habitRowCard(
        _ habit: HabitItem,
        allowSwipeCore: Bool,
        allowQuickBindAnchor: Bool
    ) -> some View {
        SwipeActionCardWrapper(
            enabled: allowSwipeCore,
            actionTitle: habit.isCoreHabit ? "取消核心" : "核心习惯",
            actionIcon: habit.isCoreHabit ? "leaf" : "leaf.fill",
            actionTint: habit.isCoreHabit ? BotanicalTheme.textSecondary : BotanicalTheme.primary,
            onTriggerAction: {
                withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.90)) {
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
                    withAnimation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.90)) {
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
                },
                onQuickBindAnchor: allowQuickBindAnchor ? {
                    appState.smartMarkUserInteraction()
                    quickBindTargetHabit = habit
                } : nil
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
                withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.84)) {
                    _ = appState.addHabit(name: chip)
                }
            }
        )
    }

    private func showToast(_ msg: String) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            toastText = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if toastText == msg {
                withAnimation(reduceMotion ? nil : .easeIn(duration: 0.2)) {
                    toastText = nil
                }
            }
        }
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
