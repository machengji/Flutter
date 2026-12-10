import SwiftUI

/// 计划列表视图（Tiimo 风格治愈系空状态引导 + 轻呼吸卡片列表 + 已完成折叠区 + iOS 提醒事项面板）
struct PlanListView: View {
    var onQuickAdd: () -> Void = {}
    var onOpenShineJar: () -> Void = {}
    var onSwitchTab: (MainTabView.ActiveTab) -> Void = { _ in }

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var expandedPlanId: String? = nil
    @State private var showCompleted: Bool = true
    @State private var editingPlan: PlanItem? = nil
    @State private var detailPlan: PlanItem? = nil
    @State private var reminderTargetPlan: PlanItem? = nil
    @State private var toastText: String? = nil
    @State private var filterEasyOnly: Bool = false
    @State private var keyboardHeight: CGFloat = 0
    @State private var focusedPlanIdForScroll: String? = nil

    private var easyOngoingPlans: [PlanItem] {
        appState.ongoingPlans.filter { $0.isEasyToHandle }
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 7) {
                    HeaderHeroBannerCard(
                        todayShineCount: appState.todayShineCount,
                        mainContradictionCount: appState.mainContradictionPlans.count,
                        ongoingCount: appState.ongoingPlans.count,
                        onTapScene: onOpenShineJar
                    )
                    .padding(.bottom, 2)

                    if !appState.ongoingPlans.isEmpty {
                        // 「全部 / ⚡ 很好处理」快速筛选胶囊条（1:1 对齐 Web .filter-pill）
                        HStack(spacing: 8) {
                            Button {
                                SensoryFeedbackService.shared.selection()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                    filterEasyOnly = false
                                }
                            } label: {
                                Text("全部 \(appState.ongoingPlans.count)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(!filterEasyOnly ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 6.5)
                                    .background(!filterEasyOnly ? BotanicalTheme.primary : BotanicalTheme.surface)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule().stroke(!filterEasyOnly ? Color.clear : BotanicalTheme.border, lineWidth: 1)
                                    )
                                    .shadow(color: BotanicalTheme.shadowLight, radius: !filterEasyOnly ? 6 : 3, y: 2)
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))

                            Button {
                                SensoryFeedbackService.shared.selection()
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                    filterEasyOnly = true
                                }
                            } label: {
                                HStack(spacing: 4.5) {
                                    Image(systemName: "bolt.fill")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("只看很好处理 \(easyOngoingPlans.count)")
                                        .font(.system(size: 12, weight: .bold))
                                }
                                .foregroundColor(filterEasyOnly ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 6.5)
                                .background(filterEasyOnly ? BotanicalTheme.primary : BotanicalTheme.surface)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule().stroke(filterEasyOnly ? Color.clear : BotanicalTheme.border, lineWidth: 1)
                                )
                                .shadow(color: BotanicalTheme.shadowLight, radius: filterEasyOnly ? 6 : 3, y: 2)
                            }
                            .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))

                            Spacer()
                        }
                        .padding(.horizontal, 2)
                        .padding(.bottom, 4)
                    }

                    if appState.ongoingPlans.isEmpty {
                        emptyStateView
                    } else if filterEasyOnly {
                        if easyOngoingPlans.isEmpty {
                            HStack(spacing: 8) {
                                Image(systemName: "bolt.circle")
                                    .font(.system(size: 16))
                                    .foregroundColor(Color(hex: 0x15803D))
                                Text("暂无标为「很好处理」的愿望，展开卡片或长按点 ⚡ 即可标记")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(BotanicalTheme.surface.opacity(0.9))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else {
                            ForEach(easyOngoingPlans) { plan in
                                planRowCard(plan, allowSwipeContradiction: true)
                                    .id(plan.id)
                            }
                        }
                    } else {
                        if !appState.mainContradictionPlans.isEmpty {
                            mainContradictionHeader(count: appState.mainContradictionPlans.count)
                                .padding(.horizontal, 2)

                            ForEach(appState.mainContradictionPlans) { plan in
                                planRowCard(plan, allowSwipeContradiction: true)
                                    .id(plan.id)
                            }
                        }

                        if !appState.normalOngoingPlans.isEmpty {
                            if !appState.mainContradictionPlans.isEmpty {
                                EditorialSectionHeaderView(
                                    title: "其他愿望",
                                    count: appState.normalOngoingPlans.count,
                                    accent: BotanicalTheme.primary
                                )
                            }

                            ForEach(appState.normalOngoingPlans) { plan in
                                planRowCard(plan, allowSwipeContradiction: true)
                                    .id(plan.id)
                            }
                        }
                    }

                    if !appState.completedPlans.isEmpty {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.easeInOut(duration: 0.24)) {
                                showCompleted.toggle()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text("已完成")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)

                                Text("\(appState.completedPlans.count)")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3.5)
                                    .background(BotanicalTheme.primarySoft)
                                    .clipShape(Capsule())

                                Spacer()

                                Image(systemName: showCompleted ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textHint)
                            }
                            .padding(.top, 12)
                            .padding(.bottom, 2)
                        }
                        .buttonStyle(.plain)

                        if showCompleted {
                            ForEach(appState.completedPlans) { plan in
                                planRowCard(plan, allowSwipeContradiction: false)
                                    .id(plan.id)
                            }
                        }
                    }

                    Color.clear
                        .frame(height: keyboardHeight > 0 ? (keyboardHeight + 120) : 112)
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
            }
            .onAppear {
                consumePendingLocatePlan(proxy: scrollProxy)
            }
            .onChange(of: appState.pendingLocatePlanId) { _ in
                consumePendingLocatePlan(proxy: scrollProxy)
            }
            .onChange(of: focusedPlanIdForScroll) { targetId in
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
                    if let targetId = focusedPlanIdForScroll ?? expandedPlanId {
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
                focusedPlanIdForScroll = nil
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
        .sheet(item: $editingPlan) { plan in
            AddPlanSheet(editingPlan: plan)
        }
        .sheet(item: $detailPlan) { plan in
            PlanDetailSheet(plan: plan)
        }
        .sheet(item: $reminderTargetPlan) { plan in
            PlanReminderOptionSheet(plan: plan) { message in
                expandedPlanId = nil
                showToast(message)
            }
        }
    }

    private func consumePendingLocatePlan(proxy: ScrollViewProxy) {
        guard let targetId = appState.pendingLocatePlanId else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                expandedPlanId = targetId
                proxy.scrollTo(targetId, anchor: .center)
            }
            appState.pendingLocatePlanId = nil
        }
    }

    private func mainContradictionHeader(count: Int) -> some View {
        EditorialSectionHeaderView(
            title: "主要矛盾 · 优先解决",
            count: count,
            accent: BotanicalTheme.signal,
            isWarmBadge: true
        )
    }

    @ViewBuilder
    private func planRowCard(_ plan: PlanItem, allowSwipeContradiction: Bool) -> some View {
        SwipeActionCardWrapper(
            enabled: allowSwipeContradiction,
            actionTitle: plan.isMainContradiction ? "取消主要" : "主要矛盾",
            actionIcon: plan.isMainContradiction ? "flame.slash" : "flame.fill",
            actionTint: plan.isMainContradiction ? BotanicalTheme.textSecondary : Color(hex: 0xD96B27),
            onTriggerAction: {
                let nextState = !plan.isMainContradiction
                withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                    appState.toggleMainContradiction(id: plan.id)
                }
                showToast(nextState ? "已设为主要矛盾，优先解决" : "已移出主要矛盾")
            }
        ) {
            PlanCardView(
                plan: plan,
                isExpanded: expandedPlanId == plan.id,
                onTap: {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                        expandedPlanId = expandedPlanId == plan.id ? nil : plan.id
                    }
                },
                onTapSubPlan: { subId in
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.90)) {
                        expandedPlanId = subId
                    }
                },
                onEdit: { editingPlan = plan },
                onDetail: { detailPlan = plan },
                onRequestReminder: {
                    if !allowSwipeContradiction { return }
                    if !proStore.isPro {
                        appState.presentProPaywall(context: .appleReminders)
                    } else {
                        reminderTargetPlan = plan
                    }
                },
                onFeedback: { msg in showToast(msg) },
                onSubInputFocused: {
                    focusedPlanIdForScroll = plan.id
                }
            )
            .contextMenu {
                if plan.status == .ongoing {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        let nextState = !plan.isEasyToHandle
                        appState.toggleEasyToHandle(id: plan.id)
                        showToast(nextState ? "已标记为很好处理，碎片时间优先搞定" : "已取消很好处理标记")
                    } label: {
                        Label(
                            plan.isEasyToHandle ? "取消很好处理" : "标记为很好处理",
                            systemImage: plan.isEasyToHandle ? "bolt.slash" : "bolt.fill"
                        )
                    }

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        let nextState = !plan.isMainContradiction
                        appState.toggleMainContradiction(id: plan.id)
                        showToast(nextState ? "已设为主要矛盾，优先解决" : "已移出主要矛盾")
                    } label: {
                        Label(
                            plan.isMainContradiction ? "取消主要矛盾" : "设为主要矛盾",
                            systemImage: plan.isMainContradiction ? "flame.slash" : "flame.fill"
                        )
                    }
                }
            }
        }
    }

    private func sectionHeader(title: String, count: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(title)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            Text("\(count)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())

            Spacer()
        }
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    private var emptyStateView: some View {
        BotanicalEmptyPostcardView(
            badgeIcon: "pencil.line",
            badgeText: "轻启愿望",
            accentColor: BotanicalTheme.primary,
            title: "先写下一件想做的小事",
            subtitle: "不必很大，完成即刻记下暖意",
            primaryButtonIcon: "plus",
            primaryButtonTitle: "写下愿望",
            onPrimaryTap: { onQuickAdd() },
            inspirationChips: ["喝杯温水", "理下桌面", "回条消息"],
            illustrationAsset: "CanopyEmptyPlan",
            onTapInspiration: { chip in
                withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                    _ = appState.addPlan(name: chip)
                }
                showToast("已种下愿望「\(chip)」")
            }
        )
    }

    private func showToast(_ msg: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            toastText = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if toastText == msg {
                withAnimation(.easeIn(duration: 0.2)) {
                    toastText = nil
                }
            }
        }
    }
}

/// 原版风格：加入 iOS 系统提醒事项底部选项面板（直接加入 / 设置提醒时间后加入）
private struct PlanReminderOptionSheet: View {
    let plan: PlanItem
    let onComplete: (String) -> Void

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var showTimePicker: Bool = false
    @State private var chosenTime: Date = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
    @State private var isSubmitting: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(BotanicalTheme.info)
                    .frame(width: 42, height: 42)
                    .background(BotanicalTheme.info.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("加入 iOS 提醒事项")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("自动归入专属「微行动」提醒列表")
                        .font(.system(size: 12.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer()
            }

            Button {
                submitReminder(dueDate: nil)
            } label: {
                optionCard(
                    icon: "checkmark.circle.fill",
                    iconColor: BotanicalTheme.primaryDark,
                    borderColor: BotanicalTheme.primary.opacity(0.18),
                    title: "直接加入「微行动」提醒列表",
                    subtitle: "不设特定闹钟，随时在系统提醒事项中查看勾选"
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
            .disabled(isSubmitting)

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    showTimePicker.toggle()
                }
            } label: {
                optionCard(
                    icon: "clock.badge.checkmark",
                    iconColor: BotanicalTheme.info,
                    borderColor: BotanicalTheme.info.opacity(0.20),
                    title: "设置提醒时间后加入",
                    subtitle: "到点触发 iOS 系统级提醒事项推送"
                )
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
            .disabled(isSubmitting)

            if showTimePicker {
                VStack(spacing: 12) {
                    DatePicker("选择提醒时间", selection: $chosenTime, displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.compact)
                        .tint(BotanicalTheme.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    Button {
                        submitReminder(dueDate: chosenTime)
                    } label: {
                        Text(isSubmitting ? "正在写入..." : "确认时间并加入提醒事项")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(BotanicalTheme.primaryGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(isSubmitting)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 24)
        .padding(.bottom, 20)
        .background(Color.white.ignoresSafeArea())
        .presentationDetents([showTimePicker ? .medium : .height(300)])
        .presentationDragIndicator(.visible)
    }

    private func optionCard(
        icon: String,
        iconColor: Color,
        borderColor: Color,
        title: String,
        subtitle: String
    ) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(iconColor)
                .frame(width: 40, height: 40)
                .background(iconColor.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(BotanicalTheme.surfaceMuted)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        )
    }

    private func submitReminder(dueDate: Date?) {
        isSubmitting = true
        SensoryFeedbackService.shared.lightTap()
        Task {
            let ok = await appState.pushPlanToAppleReminders(planId: plan.id, dueDate: dueDate)
            await MainActor.run {
                isSubmitting = false
                dismiss()
                onComplete(ok ? "已将「\(plan.name)」加入 iOS 提醒事项『微行动』列表" : "写入提醒事项失败，请检查系统权限")
            }
        }
    }
}

/// 愿望页 1B+ 莫兰迪无界 Hero（1:1 复刻 Web `PlansTabView.tsx` EditorialTabHero）
private struct HeaderHeroBannerCard: View {
    let todayShineCount: Int
    let mainContradictionCount: Int
    let ongoingCount: Int
    var onTapScene: () -> Void = {}

    @State private var quoteIndex: Int = 0

    private static let gentleQuotes: [String] = [
        "2 分钟起手，小事也算数",
        "把自己当小孩，迈出一步就夸夸自己",
        "允许很小，只要走在路上就行",
        "觉得难，就再拆小一步"
    ]

    private var timeGreeting: String {
        "\(DayPeriodEngine.greetingPrefix())，先迈一小步"
    }

    var body: some View {
        EditorialTabHeroView(
            title: timeGreeting,
            subtitle: Self.gentleQuotes[quoteIndex % Self.gentleQuotes.count],
            accessibilityHintLabel: "莫兰迪林隙风景，轻点打开微步成长树",
            onSubtitleCycle: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    quoteIndex += 1
                }
            },
            onTapScene: onTapScene
        )
    }
}

