import SwiftUI

/// 首屏「此刻顺手」锚点场景卡片：
/// 将日常触发动作与关键物景提升为醒目场景卡头，卡内仅呈 1~N 条极简顺手习惯子行，彻底去噪。
struct HabitAnchorSceneCard: View {
    let group: HabitAnchorSceneGroup
    @Binding var expandedHabitId: String?
    var useScopedRowIds: Bool = false
    let onEditHabit: (HabitItem) -> Void
    let onEditAnchorRecipe: (AnchorItem) -> Void
    let onManageAnchorHabits: (AnchorItem) -> Void
    let onOpenAnchorDetail: (AnchorItem) -> Void
    let onCheckAllInGroup: (HabitAnchorSceneGroup) -> Void

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var troubleshootHabitId: String? = nil

    private var anchor: AnchorItem { group.anchor }

    private var hasTimedSchedule: Bool {
        anchor.effectiveTriggerTrack != .lifeCue && anchor.hourAndMinute != nil
    }

    private var isUpcomingHighlight: Bool {
        group.tier == .upcomingTimed || group.isNextUpcoming
    }

    private var sceneIconName: String {
        if anchor.effectiveIsPearlAnchor {
            return "drop.fill"
        }
        return anchor.inferredRoughWindow?.iconName ?? "leaf.fill"
    }

    private var sceneTintColor: Color {
        if anchor.effectiveIsPearlAnchor {
            return BotanicalTheme.info
        }
        if isUpcomingHighlight {
            return BotanicalTheme.signal
        }
        return anchor.inferredRoughWindow != nil ? BotanicalTheme.warmInk : BotanicalTheme.primaryDark
    }

    private var sceneBadgeBg: Color {
        if anchor.effectiveIsPearlAnchor {
            return BotanicalTheme.info.opacity(0.14)
        }
        if isUpcomingHighlight {
            return BotanicalTheme.signalSoft
        }
        return anchor.inferredRoughWindow != nil ? BotanicalTheme.warmBg : BotanicalTheme.primarySoft
    }

    private var headerBackdropColor: Color {
        if anchor.effectiveIsPearlAnchor {
            return BotanicalTheme.info.opacity(0.07)
        }
        if isUpcomingHighlight {
            return BotanicalTheme.warmBg.opacity(0.82)
        }
        return BotanicalTheme.surfaceMuted.opacity(0.46)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            sceneHeader

            Rectangle()
                .fill(BotanicalTheme.divider)
                .frame(height: 0.7)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(group.pendingHabits.enumerated()), id: \.element.id) { idx, habit in
                    sceneHabitRow(habit)
                        .id(useScopedRowIds ? "\(group.anchor.id)_\(habit.id)" : habit.id)

                    if idx < group.pendingHabits.count - 1 {
                        Rectangle()
                            .fill(BotanicalTheme.divider)
                            .frame(height: 0.6)
                            .padding(.leading, 56)
                            .padding(.trailing, 14)
                    }
                }
            }
        }
        .background(BotanicalTheme.surface.opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(
                    isUpcomingHighlight ? BotanicalTheme.warmBorder : BotanicalTheme.border.opacity(0.9),
                    lineWidth: isUpcomingHighlight ? 1.0 : 0.85
                )
        )
        .shadow(color: BotanicalTheme.shadowLight, radius: 7, y: 3)
        .sheet(
            isPresented: Binding(
                get: { troubleshootHabitId != nil },
                set: { if !$0 { troubleshootHabitId = nil } }
            )
        ) {
            if let hid = troubleshootHabitId {
                PAMTroubleshootSheet(target: .habit(habitId: hid))
                    .environmentObject(appState)
            }
        }
    }

    private var sceneHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            Button {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                onOpenAnchorDetail(anchor)
            } label: {
                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: sceneIconName)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(isUpcomingHighlight ? BotanicalTheme.onPrimary : sceneTintColor)
                        .frame(width: 32, height: 32)
                        .background(isUpcomingHighlight ? BotanicalTheme.signal : sceneBadgeBg)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(isUpcomingHighlight ? Color.clear : BotanicalTheme.warmBorder.opacity(0.65), lineWidth: 0.7)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            if let cue = anchor.trimmedLifeCueAction {
                                Text(cue)
                                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            } else {
                                Text(anchor.name)
                                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                        }

                        sceneMetaRow
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("查看锚点「\(anchor.trimmedLifeCueAction ?? anchor.name)」详情")

            Menu {
                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    onEditAnchorRecipe(anchor)
                } label: {
                    Label("微调触发动作与物景", systemImage: "pencil")
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    onManageAnchorHabits(anchor)
                } label: {
                    Label("往此锚点添加习惯", systemImage: "plus.circle")
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    onOpenAnchorDetail(anchor)
                } label: {
                    Label("进入锚点详情", systemImage: "link.circle.fill")
                }

                if group.pendingHabits.count >= 2 {
                    Divider()
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        appState.smartMarkUserInteraction()
                        onCheckAllInGroup(group)
                    } label: {
                        Label("顺手全打卡（\(group.pendingHabits.count) 项）", systemImage: "checkmark.circle.fill")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(BotanicalTheme.surface.opacity(0.86))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(BotanicalTheme.border.opacity(0.8), lineWidth: 0.75))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("锚点场景选项")
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 8)
        .background(headerBackdropColor)
    }

    @ViewBuilder
    private var sceneMetaRow: some View {
        let hasCue = anchor.trimmedLifeCueAction != nil
        let showAliasName = hasCue && anchor.name != anchor.trimmedLifeCueAction
        let hasPhysical = anchor.trimmedPhysicalCue != nil

        HStack(spacing: 6) {
            if hasTimedSchedule {
                HStack(spacing: 3) {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text(anchor.triggerTime)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundColor(isUpcomingHighlight ? BotanicalTheme.signal : BotanicalTheme.textSecondary)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2)
                .background(isUpcomingHighlight ? BotanicalTheme.signalSoft : BotanicalTheme.surface.opacity(0.85))
                .clipShape(Capsule())
            }

            if let physical = anchor.trimmedPhysicalCue {
                HStack(spacing: 3) {
                    Image(systemName: "eye")
                        .font(.system(size: 11, weight: .semibold))
                    Text(physical)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2)
                .background(BotanicalTheme.primarySoft.opacity(0.75))
                .clipShape(Capsule())
            } else if !hasCue {
                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    onEditAnchorRecipe(anchor)
                } label: {
                    Text("补写触发动作 ›")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.anchorAccent)
                }
                .buttonStyle(.plain)
            }

            if showAliasName && !hasPhysical {
                Text(anchor.name)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private func sceneHabitRow(_ habit: HabitItem) -> some View {
        let isExpanded = expandedHabitId == habit.id
        VStack(alignment: .leading, spacing: 0) {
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

                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 5) {
                        Text(habit.name)
                            .font(BotanicalTypography.cardTitle)
                            .fontWeight(habit.isCoreHabit ? .semibold : .medium)
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(isExpanded ? nil : 2)
                            .fixedSize(horizontal: false, vertical: isExpanded)

                        if habit.isBuiltinLocked {
                            Text("基石")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(BotanicalTheme.warning)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(BotanicalTheme.gold.opacity(0.18))
                                .clipShape(Capsule())
                        }
                    }

                    if let starter = habit.trimmedStarterStep {
                        Text(starter)
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(BotanicalTheme.textSecondary.opacity(0.9))
                            .lineLimit(isExpanded ? nil : 1)
                            .truncationMode(.tail)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .padding(.trailing, 4)
            }
            .padding(.leading, 6)
            .padding(.trailing, 10)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .onTapGesture {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.88)) {
                    expandedHabitId = isExpanded ? nil : habit.id
                }
            }
            .accessibilityAddTraits(.isButton)

            if isExpanded {
                VStack(alignment: .leading, spacing: 7) {
                    if let baseline = habit.trimmedGentleBaselineStep {
                        Text("累时保底：\(baseline)")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .padding(.horizontal, 4)
                    }

                    HStack(spacing: 7) {
                        compactRowActionButton(
                            title: "今天休息",
                            icon: "moon.zzz",
                            foreground: BotanicalTheme.textSecondary,
                            background: BotanicalTheme.surfaceMuted.opacity(0.92),
                            border: BotanicalTheme.border
                        ) {
                            _ = appState.toggleHabitRestToday(id: habit.id)
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                                expandedHabitId = nil
                            }
                        }

                        compactRowActionButton(
                            title: "编辑微步",
                            icon: "pencil",
                            foreground: BotanicalTheme.textPrimary,
                            background: BotanicalTheme.surfaceMuted.opacity(0.92),
                            border: BotanicalTheme.border
                        ) {
                            onEditHabit(habit)
                        }

                        compactRowActionButton(
                            title: "卡住了？",
                            icon: "wrench.and.screwdriver",
                            foreground: BotanicalTheme.warmInk,
                            background: BotanicalTheme.warmBg.opacity(0.85),
                            border: BotanicalTheme.warmBorder
                        ) {
                            troubleshootHabitId = habit.id
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                .transition(.opacity)
            }
        }
    }

    private func compactRowActionButton(
        title: String,
        icon: String,
        foreground: Color,
        background: Color,
        border: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            appState.smartMarkUserInteraction()
            action()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundColor(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(border, lineWidth: 0.85)
            )
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
    }
}

/// 轻量快捷挂锚点底部弹窗：供未绑锚习惯一键挂接到已有生活锚点或新建锚点
struct QuickBindAnchorSheet: View {
    let habit: HabitItem
    let onBound: (AnchorItem) -> Void

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var showCreateAnchor: Bool = false
    @State private var knownAnchorIdsBeforeCreate: Set<String> = []

    private struct WindowBucket: Identifiable {
        let id: String
        let title: String
        let icon: String
        let anchors: [AnchorItem]
    }

    private var groupedAnchors: [WindowBucket] {
        let specs: [(id: String, title: String, icon: String, window: AnchorRoughWindow?)] = [
            ("morning", "晨起时段", "sunrise.fill", .morning),
            ("noon", "午间时段", "sun.max.fill", .noon),
            ("evening", "傍晚时段", "sunset.fill", .evening),
            ("night", "睡前时段", "moon.stars.fill", .night),
            ("anytime", "随时与情绪触发", "leaf.fill", nil)
        ]
        return specs.compactMap { spec in
            let list = appState.anchors.filter { $0.inferredRoughWindow == spec.window }
            guard !list.isEmpty else { return nil }
            return WindowBucket(id: spec.id, title: spec.title, icon: spec.icon, anchors: list)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("为「\(habit.name)」挑一个顺手日常动作")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("挂上后，到对应生活时段就会出现在「此刻顺手」里，不必再在几十条清单里找。")
                            .font(.system(size: 12))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineSpacing(3)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.surface.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .stroke(BotanicalTheme.border, lineWidth: 0.8)
                    )

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        knownAnchorIdsBeforeCreate = Set(appState.anchors.map(\.id))
                        showCreateAnchor = true
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 14, weight: .bold))
                            Text("新建日常锚点并直接挂上")
                                .font(.system(size: 13.5, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.primary.opacity(0.25), lineWidth: 0.9))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                    if groupedAnchors.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "link.circle")
                                .font(.system(size: 26))
                                .foregroundColor(BotanicalTheme.textHint)
                            Text("还没有建立生活锚点")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                            Text("点击上方按钮，挑一个每天本来就会做的动作（如刷完牙后、坐上地铁时）就能轻松挂钩。")
                                .font(.system(size: 12))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .multilineTextAlignment(.center)
                                .lineSpacing(3)
                        }
                        .padding(22)
                        .frame(maxWidth: .infinity)
                        .background(BotanicalTheme.surface.opacity(0.85))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    } else {
                        ForEach(groupedAnchors) { bucket in
                            VStack(alignment: .leading, spacing: 7) {
                                HStack(spacing: 5) {
                                    Image(systemName: bucket.icon)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(BotanicalTheme.anchorAccent)
                                    Text(bucket.title)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                }
                                .padding(.horizontal, 2)

                                ForEach(bucket.anchors) { anchor in
                                    let isBound = anchor.habitIds.contains(habit.id)
                                    Button {
                                        SensoryFeedbackService.shared.lightTap()
                                        appState.toggleHabitAnchorBinding(anchorId: anchor.id, habitId: habit.id)
                                        if !isBound {
                                            onBound(anchor)
                                            dismiss()
                                        }
                                    } label: {
                                        HStack(spacing: 10) {
                                            VStack(alignment: .leading, spacing: 2.5) {
                                                Text(anchor.trimmedLifeCueAction ?? anchor.name)
                                                    .font(.system(size: 14, weight: .semibold))
                                                    .foregroundColor(BotanicalTheme.textPrimary)
                                                    .lineLimit(2)
                                                    .multilineTextAlignment(.leading)

                                                HStack(spacing: 6) {
                                                    if anchor.trimmedLifeCueAction != nil && anchor.name != anchor.trimmedLifeCueAction {
                                                        Text(anchor.name)
                                                            .font(.system(size: 11))
                                                            .foregroundColor(BotanicalTheme.textHint)
                                                            .lineLimit(1)
                                                    }
                                                    if anchor.effectiveTriggerTrack != .lifeCue, !anchor.triggerTime.isEmpty {
                                                        Text(anchor.triggerTime)
                                                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                                                            .monospacedDigit()
                                                            .foregroundColor(BotanicalTheme.anchorAccent)
                                                    }
                                                    if let physical = anchor.trimmedPhysicalCue {
                                                        Text("物景：\(physical)")
                                                            .font(.system(size: 11))
                                                            .foregroundColor(BotanicalTheme.primaryDark)
                                                            .lineLimit(1)
                                                    }
                                                }
                                            }

                                            Spacer(minLength: 6)

                                            Text(isBound ? "已挂上" : "挂这里")
                                                .font(.system(size: 11.5, weight: .bold))
                                                .foregroundColor(isBound ? BotanicalTheme.textSecondary : BotanicalTheme.onPrimary)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(isBound ? BotanicalTheme.surfaceMuted : BotanicalTheme.primary)
                                                .clipShape(Capsule())
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 10)
                                        .frame(minHeight: 50)
                                        .background(BotanicalTheme.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .stroke(isBound ? BotanicalTheme.primary.opacity(0.35) : BotanicalTheme.border, lineWidth: 0.85)
                                        )
                                    }
                                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                                }
                            }
                        }
                    }
                }
                .padding(18)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("挂到日常锚点")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(BotanicalTheme.primaryDark)
                }
            }
        }
        .sheet(isPresented: $showCreateAnchor, onDismiss: {
            if let newlyCreated = appState.anchors.first(where: { !knownAnchorIdsBeforeCreate.contains($0.id) }) {
                if !newlyCreated.habitIds.contains(habit.id) {
                    appState.toggleHabitAnchorBinding(anchorId: newlyCreated.id, habitId: habit.id)
                }
                onBound(newlyCreated)
                dismiss()
            }
            knownAnchorIdsBeforeCreate = []
        }) {
            AddAnchorSheet()
        }
    }
}
