import SwiftUI

/// 时间锚点详情内联视图（直接嵌入主页面内容区，共享主页面顶部唯一的「今日 +N」成长树胶囊与全局庆祝系统）
struct AnchorDetailSheet: View {
    let anchorId: String
    var onClose: () -> Void = {}

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var showPlanPicker: Bool = false
    @State private var showHabitPicker: Bool = false
    @State private var showEditSheet: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var showTimeEditor: Bool = false
    @State private var draftTime: Date = Date()

    private var anchor: AnchorItem? {
        appState.anchors.first(where: { $0.id == anchorId })
    }

    var body: some View {
        Group {
            if let anchor {
                let boundPlans = appState.ongoingPlans.filter { anchor.planIds.contains($0.id) }
                let boundHabits = appState.activeHabits.filter { anchor.habitIds.contains($0.id) }
                let scheduledBoundHabits = boundHabits.filter {
                    let st = $0.dailyState()
                    return st == .availableToday || st == .checkedToday
                }
                let boundUncheckedHabits = scheduledBoundHabits.filter { $0.dailyState() == .availableToday }
                let pendingTotal = boundPlans.count + boundUncheckedHabits.count
                let totalBoundCount = boundPlans.count + scheduledBoundHabits.count
                let doneBoundCount = scheduledBoundHabits.count - boundUncheckedHabits.count
                let progressRatio: Double = totalBoundCount > 0 ? Double(doneBoundCount) / Double(totalBoundCount) : 0.0

                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        // 1. 顶部暖杏森系精装节拍 Hero 大卡
                        VStack(spacing: 14) {
                            HStack(alignment: .center, spacing: 12) {
                                VStack(alignment: .leading, spacing: 8) {
                                    // 大号可点击暖琥珀时钟 + 重复周期胶囊
                                    HStack(spacing: 8) {
                                        Button {
                                            SensoryFeedbackService.shared.selection()
                                            if let hm = anchor.hourAndMinute,
                                               let date = Calendar.current.date(bySettingHour: hm.hour, minute: hm.minute, second: 0, of: Date()) {
                                                draftTime = date
                                            }
                                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                                showTimeEditor.toggle()
                                            }
                                        } label: {
                                            HStack(spacing: 5) {
                                                Image(systemName: "clock.fill")
                                                    .font(.system(size: 13, weight: .bold))
                                                Text(anchor.triggerTime)
                                                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                                                Image(systemName: "chevron.down")
                                                    .font(.system(size: 10, weight: .bold))
                                                    .rotationEffect(.degrees(showTimeEditor ? 180 : 0))
                                                    .opacity(0.65)
                                            }
                                            .foregroundColor(BotanicalTheme.warmInk)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(BotanicalTheme.signalSoft)
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(BotanicalTheme.warmBorder, lineWidth: 0.9)
                                            )
                                        }
                                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))

                                        Text(anchor.scheduleLabel)
                                            .font(.system(size: 11.5, weight: .bold))
                                            .foregroundColor(BotanicalTheme.warmInk)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 4.5)
                                            .background(BotanicalTheme.surface.opacity(0.86))
                                            .clipShape(Capsule())
                                    }

                                    Text(anchor.name)
                                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                                        .foregroundColor(BotanicalTheme.textPrimary)
                                        .lineLimit(2)
                                }

                                Spacer(minLength: 4)

                                // 右侧今日节拍进度环 + 更多操作菜单
                                HStack(spacing: 8) {
                                    if totalBoundCount > 0 {
                                        ZStack {
                                            Circle()
                                                .stroke(BotanicalTheme.borderStrong, lineWidth: 4.5)
                                            Circle()
                                                .trim(from: 0, to: CGFloat(progressRatio))
                                                .stroke(
                                                    pendingTotal == 0 ? BotanicalTheme.primary : BotanicalTheme.anchorAccent,
                                                    style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                                                )
                                                .rotationEffect(.degrees(-90))
                                                .animation(.spring(response: 0.45, dampingFraction: 0.82), value: progressRatio)

                                            if pendingTotal == 0 {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 14, weight: .heavy))
                                                    .foregroundColor(BotanicalTheme.primary)
                                            } else {
                                                Text("\(doneBoundCount)/\(totalBoundCount)")
                                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                                    .foregroundColor(BotanicalTheme.warmInk)
                                            }
                                        }
                                        .frame(width: 44, height: 44)
                                    }

                                    Menu {
                                        Button {
                                            SensoryFeedbackService.shared.selection()
                                            showEditSheet = true
                                        } label: {
                                            Label("编辑锚点", systemImage: "pencil")
                                        }
                                        Button(role: .destructive) {
                                            showDeleteConfirm = true
                                        } label: {
                                            Label("删除锚点", systemImage: "trash")
                                        }
                                    } label: {
                                        Image(systemName: "ellipsis")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(BotanicalTheme.textSecondary)
                                            .frame(width: 30, height: 30)
                                            .background(BotanicalTheme.surface.opacity(0.86))
                                            .clipShape(Circle())
                                    }
                                }
                            }

                                if showTimeEditor {
                                    HStack(spacing: 12) {
                                        DatePicker("提醒时间", selection: $draftTime, displayedComponents: .hourAndMinute)
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .tint(BotanicalTheme.primary)

                                        Button("保存") {
                                            SensoryFeedbackService.shared.lightTap()
                                            var updated = anchor
                                            updated.triggerTime = BotanicalTheme.timeHHmmFormatter.string(from: draftTime)
                                            appState.updateAnchor(updated)
                                            withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                                                showTimeEditor = false
                                            }
                                        }
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(BotanicalTheme.onPrimary)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 7)
                                        .background(BotanicalTheme.primaryGradient)
                                        .clipShape(Capsule())
                                    }
                                    .padding(11)
                                    .background(BotanicalTheme.surface.opacity(0.92))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                                }

                                Divider()
                                    .overlay(BotanicalTheme.divider)

                                // 融入 Hero 卡底部的附加闹钟强提醒轻量行
                                Toggle(isOn: Binding(
                                    get: { anchor.alarmEnabled },
                                    set: { _ in
                                        appState.toggleAnchorAlarm(id: anchor.id)
                                    }
                                )) {
                                    HStack(spacing: 9) {
                                        Image(systemName: anchor.alarmEnabled ? "alarm.fill" : "alarm")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(BotanicalTheme.anchorAccent)
                                            .frame(width: 28, height: 28)
                                            .background(BotanicalTheme.signalSoft)
                                            .clipShape(Circle())
                                        VStack(alignment: .leading, spacing: 1.5) {
                                            Text("附加闹钟温柔连响")
                                                .font(.system(size: 13.5, weight: .bold))
                                                .foregroundColor(BotanicalTheme.textPrimary)
                                            Text(anchor.alarmEnabled ? "到点轻响 3 次，通知可随时点「今天先歇歇」" : "开启后到点温柔连响，仍可随时歇歇")
                                                .font(.system(size: 11))
                                                .foregroundColor(BotanicalTheme.textSecondary)
                                        }
                                    }
                                }
                                .tint(BotanicalTheme.anchorAccent)
                            }
                            .padding(18)
                            .background(BotanicalTheme.anchorCardGradient)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .stroke(BotanicalTheme.warmBorder, lineWidth: 1.0)
                            )
                            .shadow(color: BotanicalTheme.shadowLight, radius: 14, y: 6)

                            if pendingTotal > 0 {
                                Button {
                                    SensoryFeedbackService.shared.lightTap()
                                    Task {
                                        await appState.completeAllForAnchor(anchorId: anchor.id, isPro: proStore.isPro)
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 16, weight: .bold))
                                        Text("一键完成本节拍全部事项 (\(pendingTotal) 项)")
                                            .font(.system(size: 14.5, weight: .bold))
                                    }
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(BotanicalTheme.primaryGradient)
                                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                    .shadow(color: BotanicalTheme.primary.opacity(0.22), radius: 10, y: 4)
                                }
                                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                            }

                            // 2. 关联愿望区块
                            sectionHeader(title: "关联愿望") {
                                showPlanPicker = true
                            }

                            if boundPlans.isEmpty {
                                Button {
                                    SensoryFeedbackService.shared.selection()
                                    showPlanPicker = true
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "plus.circle")
                                            .font(.system(size: 13.5, weight: .semibold))
                                        Text("关联一个愿望，到点顺手推进")
                                            .font(.system(size: 13, weight: .medium))
                                    }
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(BotanicalTheme.surface.opacity(0.65))
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(BotanicalTheme.border.opacity(0.85), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                    )
                                }
                                .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                            } else {
                                LazyVStack(spacing: 8) {
                                    ForEach(boundPlans) { plan in
                                        SwipeActionCardWrapper(
                                            enabled: true,
                                            actionTitle: "解绑",
                                            actionIcon: "link.badge.minus",
                                            actionTint: BotanicalTheme.danger,
                                            onTriggerAction: {
                                                appState.unbindPlanFromAnchor(anchorId: anchor.id, planId: plan.id)
                                            }
                                        ) {
                                            HStack(spacing: 12) {
                                                Circle()
                                                    .fill(BotanicalTheme.primary.opacity(0.20))
                                                    .frame(width: 9, height: 9)
                                                Text(plan.name)
                                                    .font(.system(size: 15, weight: .semibold))
                                                    .foregroundColor(BotanicalTheme.textPrimary)
                                                    .lineLimit(2)
                                                Spacer()
                                                Button("完成") {
                                                    SensoryFeedbackService.shared.lightTap()
                                                    Task {
                                                        await appState.togglePlanStatus(id: plan.id, isPro: proStore.isPro)
                                                    }
                                                }
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 7)
                                                .background(BotanicalTheme.primaryGradient)
                                                .clipShape(Capsule())
                                            }
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 12)
                                            .lightweightListCard(cornerRadius: 18, tint: BotanicalTheme.primary)
                                        }
                                    }
                                }
                            }

                            // 3. 关联习惯区块
                            sectionHeader(title: "关联习惯") {
                                showHabitPicker = true
                            }

                            if boundHabits.isEmpty {
                                Button {
                                    SensoryFeedbackService.shared.selection()
                                    showHabitPicker = true
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "plus.circle")
                                            .font(.system(size: 13.5, weight: .semibold))
                                        Text("关联一个微习惯，建立自然条件反射")
                                            .font(.system(size: 13, weight: .medium))
                                    }
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(BotanicalTheme.surface.opacity(0.65))
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(BotanicalTheme.border.opacity(0.85), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                    )
                                }
                                .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                            } else {
                                LazyVStack(spacing: 8) {
                                    ForEach(boundHabits) { habit in
                                        let todayCount = habit.todayCheckCount()
                                        let dState = habit.dailyState()
                                        let dotColor: Color = {
                                            switch dState {
                                            case .checkedToday: return BotanicalTheme.primary
                                            case .cycleSatisfied: return BotanicalTheme.primary.opacity(0.45)
                                            case .restingToday, .offSchedule, .dormant: return BotanicalTheme.textHint.opacity(0.45)
                                            case .availableToday: return BotanicalTheme.anchorAccent.opacity(0.55)
                                            }
                                        }()
                                        let habitSubtitle: String = {
                                            switch dState {
                                            case .checkedToday: return "今日已打卡 \(todayCount) 次 · 累计 \(habit.totalDays) 次"
                                            case .restingToday: return "今日安心留白 · 累计 \(habit.totalDays) 次"
                                            case .cycleSatisfied: return "本周已达 \(habit.rhythmDisplayLabel) · 累计 \(habit.totalDays) 次"
                                            case .offSchedule: return "\(habit.rhythmDisplayLabel) · 今日非计划"
                                            case .dormant: return "林间休眠中"
                                            case .availableToday: return "今日可照看 · 累计 \(habit.totalDays) 次"
                                            }
                                        }()
                                        SwipeActionCardWrapper(
                                            enabled: true,
                                            actionTitle: "解绑",
                                            actionIcon: "link.badge.minus",
                                            actionTint: BotanicalTheme.danger,
                                            onTriggerAction: {
                                                appState.unbindHabitFromAnchor(anchorId: anchor.id, habitId: habit.id)
                                            }
                                        ) {
                                            HStack(spacing: 12) {
                                                Circle()
                                                    .fill(dotColor)
                                                    .frame(width: 9, height: 9)

                                                VStack(alignment: .leading, spacing: 3) {
                                                    Text(habit.name)
                                                        .font(.system(size: 15, weight: .bold))
                                                        .foregroundColor(BotanicalTheme.textPrimary)
                                                    Text(habitSubtitle)
                                                        .font(.system(size: 12))
                                                        .foregroundColor(BotanicalTheme.textSecondary)
                                                }
                                                Spacer()
                                                Button {
                                                    SensoryFeedbackService.shared.lightTap()
                                                    Task {
                                                        await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
                                                    }
                                                } label: {
                                                    HStack(spacing: 4) {
                                                        if todayCount > 0 || dState == .cycleSatisfied {
                                                            Image(systemName: "checkmark")
                                                                .font(.system(size: 10.5, weight: .heavy))
                                                        } else if dState == .restingToday {
                                                            Image(systemName: "moon.zzz")
                                                                .font(.system(size: 10.5, weight: .semibold))
                                                        }
                                                        Text(
                                                            todayCount > 0
                                                                ? "已打卡 (\(todayCount))"
                                                                : (dState == .restingToday ? "留白中" : (dState == .cycleSatisfied ? "已达标" : (dState == .offSchedule ? "顺手打卡" : "打卡")))
                                                        )
                                                        .font(.system(size: 12.5, weight: .bold))
                                                    }
                                                    .foregroundColor(
                                                        (todayCount > 0 || dState == .cycleSatisfied)
                                                            ? BotanicalTheme.primaryDark
                                                            : (dState == .restingToday || dState == .offSchedule ? BotanicalTheme.textSecondary : .white)
                                                    )
                                                    .padding(.horizontal, 13)
                                                    .padding(.vertical, 8)
                                                    .background(
                                                        (todayCount > 0 || dState == .cycleSatisfied)
                                                            ? BotanicalTheme.primarySoft
                                                            : (dState == .restingToday || dState == .offSchedule ? BotanicalTheme.surfaceMuted : BotanicalTheme.primary)
                                                    )
                                                    .clipShape(Capsule())
                                                }
                                                .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                                            }
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 12)
                                            .lightweightListCard(cornerRadius: 18, tint: BotanicalTheme.primary)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 36)
                    }
                    .alert("确认删除该时间锚点？", isPresented: $showDeleteConfirm) {
                        Button("取消", role: .cancel) {}
                        Button("删除", role: .destructive) {
                            appState.deleteAnchor(id: anchor.id)
                            onClose()
                        }
                    } message: {
                        Text("确定删除「\(anchor.name)」吗？关联的愿望与习惯不会被删除。")
                    }
                    .sheet(isPresented: $showPlanPicker) {
                        AnchorPlanBindSheet(anchorId: anchor.id)
                            .presentationDetents([.medium, .large])
                            .presentationDragIndicator(.visible)
                    }
                    .sheet(isPresented: $showHabitPicker) {
                        AnchorHabitBindSheet(anchorId: anchor.id)
                            .presentationDetents([.medium, .large])
                            .presentationDragIndicator(.visible)
                    }
                    .sheet(isPresented: $showEditSheet) {
                        AddAnchorSheet(editingAnchor: anchor)
                    }
            }
        }
    }

    private func sectionHeader(title: String, onAdd: @escaping () -> Void) -> some View {
        HStack {
            RoundedRectangle(cornerRadius: 2)
                .fill(BotanicalTheme.primary)
                .frame(width: 4, height: 16)
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            Spacer()
            Button(action: onAdd) {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                    Text("关联管理")
                        .font(.system(size: 12.5, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft.opacity(0.75))
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
        }
    }
}

/// 锚点关联弹窗顶部搜索栏（绝不自动弹出键盘，支持一键清空）
private struct AnchorBindSearchBar: View {
    let placeholder: String
    @Binding var query: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)

            TextField(placeholder, text: $query)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textPrimary)
                .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    SensoryFeedbackService.shared.selection()
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(BotanicalTheme.textSecondary.opacity(0.65))
                }
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .liquidGlassCard(cornerRadius: 15, tint: BotanicalTheme.primaryLight, interactive: true, shadowRadius: 6)
    }
}

/// 现代 Liquid Glass 风格「关联微行动愿望」多选弹窗
private struct AnchorPlanBindSheet: View {
    let anchorId: String
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var searchQuery: String = ""

    private var anchor: AnchorItem? {
        appState.anchors.first(where: { $0.id == anchorId })
    }

    private var filteredPlans: [PlanItem] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return appState.ongoingPlans }
        return appState.ongoingPlans.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    if appState.ongoingPlans.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "tray")
                                .font(.system(size: 32, weight: .light))
                                .foregroundColor(BotanicalTheme.textHint)
                            Text("暂无进行中的微行动愿望")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textSecondary)
                            Text("先去“愿望”页新建一个微行动愿望，再回来绑定时间锚点吧")
                                .font(.system(size: 12.5))
                                .foregroundColor(BotanicalTheme.textHint)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 44)
                        .padding(.horizontal, 20)
                        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 10)
                    } else {
                        AnchorBindSearchBar(placeholder: "搜索愿望名称...", query: $searchQuery)
                            .padding(.bottom, 2)

                        let boundCount = appState.ongoingPlans.filter { anchor?.planIds.contains($0.id) == true }.count
                        HStack {
                            Text("轻点卡片即可即时绑定或取消")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(BotanicalTheme.textSecondary)
                            Spacer()
                            Text("已关联 \(boundCount) 项")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(BotanicalTheme.primarySoft.opacity(0.75))
                                .clipShape(Capsule())
                        }
                        .padding(.bottom, 4)

                        if filteredPlans.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 26, weight: .light))
                                    .foregroundColor(BotanicalTheme.textHint)
                                Text("没有找到匹配的愿望")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                Button("清空搜索") {
                                    SensoryFeedbackService.shared.selection()
                                    searchQuery = ""
                                }
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(BotanicalTheme.primarySoft.opacity(0.8))
                                .clipShape(Capsule())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 32)
                        } else {
                            ForEach(filteredPlans) { plan in
                                let isBound = anchor?.planIds.contains(plan.id) == true
                                Button {
                                    SensoryFeedbackService.shared.selection()
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        if isBound {
                                            appState.unbindPlanFromAnchor(anchorId: anchorId, planId: plan.id)
                                        } else {
                                            appState.bindPlanToAnchor(anchorId: anchorId, planId: plan.id)
                                        }
                                    }
                                } label: {
                                    let subs = appState.directSubPlans(of: plan.id)
                                    let doneSubs = subs.filter { $0.status == .completed }.count
                                    HStack(spacing: 12) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(isBound ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                                                .frame(width: 38, height: 38)
                                            Image(systemName: isBound ? "checkmark" : "list.bullet.clipboard")
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundColor(isBound ? .white : BotanicalTheme.textSecondary)
                                        }

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(plan.name)
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundColor(BotanicalTheme.textPrimary)
                                                .lineLimit(1)
                                            Text(subs.isEmpty ? "微行动愿望" : "含 \(subs.count) 个微步骤 · 已完成 \(doneSubs)/\(subs.count)")
                                                .font(.system(size: 12))
                                                .foregroundColor(BotanicalTheme.textSecondary)
                                        }

                                        Spacer()

                                        Text(isBound ? "已关联" : "关联")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(isBound ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(isBound ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                                            .clipShape(Capsule())
                                    }
                                    .padding(12)
                                    .liquidGlassCard(cornerRadius: 16, tint: isBound ? BotanicalTheme.primaryLight : BotanicalTheme.surface, interactive: false, shadowRadius: isBound ? 12 : 6)
                                }
                                .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(BotanicalTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("关联微行动愿望")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }
}

/// 现代 Liquid Glass 风格「关联微习惯」多选弹窗
private struct AnchorHabitBindSheet: View {
    let anchorId: String
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var searchQuery: String = ""

    private var anchor: AnchorItem? {
        appState.anchors.first(where: { $0.id == anchorId })
    }

    private var filteredHabits: [HabitItem] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return appState.activeHabits }
        return appState.activeHabits.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 10) {
                    if appState.activeHabits.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "leaf")
                                .font(.system(size: 32, weight: .light))
                                .foregroundColor(BotanicalTheme.textHint)
                            Text("暂无进行中的微习惯")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textSecondary)
                            Text("先去“习惯”页创建一个微习惯，再回来绑定时间锚点吧")
                                .font(.system(size: 12.5))
                                .foregroundColor(BotanicalTheme.textHint)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 44)
                        .padding(.horizontal, 20)
                        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 10)
                    } else {
                        AnchorBindSearchBar(placeholder: "搜索习惯名称...", query: $searchQuery)
                            .padding(.bottom, 2)

                        let boundCount = appState.activeHabits.filter { anchor?.habitIds.contains($0.id) == true }.count
                        HStack {
                            Text("轻点卡片即可即时绑定或取消")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(BotanicalTheme.textSecondary)
                            Spacer()
                            Text("已关联 \(boundCount) 项")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(BotanicalTheme.primarySoft.opacity(0.75))
                                .clipShape(Capsule())
                        }
                        .padding(.bottom, 4)

                        if filteredHabits.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 26, weight: .light))
                                    .foregroundColor(BotanicalTheme.textHint)
                                Text("没有找到匹配的微习惯")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                Button("清空搜索") {
                                    SensoryFeedbackService.shared.selection()
                                    searchQuery = ""
                                }
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(BotanicalTheme.primarySoft.opacity(0.8))
                                .clipShape(Capsule())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 32)
                        } else {
                            ForEach(filteredHabits) { habit in
                                let isBound = anchor?.habitIds.contains(habit.id) == true
                                Button {
                                    SensoryFeedbackService.shared.selection()
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        if isBound {
                                            appState.unbindHabitFromAnchor(anchorId: anchorId, habitId: habit.id)
                                        } else {
                                            appState.bindHabitToAnchor(anchorId: anchorId, habitId: habit.id)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(isBound ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                                                .frame(width: 38, height: 38)
                                            Image(systemName: isBound ? "checkmark" : "leaf.fill")
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundColor(isBound ? .white : BotanicalTheme.primary)
                                        }

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(habit.name)
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundColor(BotanicalTheme.textPrimary)
                                                .lineLimit(1)
                                            Text("已累计打卡 \(habit.totalDays) 次")
                                                .font(.system(size: 12))
                                                .foregroundColor(BotanicalTheme.textSecondary)
                                        }

                                        Spacer()

                                        Text(isBound ? "已关联" : "关联")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundColor(isBound ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(isBound ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                                            .clipShape(Capsule())
                                    }
                                    .padding(12)
                                    .liquidGlassCard(cornerRadius: 16, tint: isBound ? BotanicalTheme.primaryLight : BotanicalTheme.surface, interactive: false, shadowRadius: isBound ? 12 : 6)
                                }
                                .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(BotanicalTheme.backgroundTop.ignoresSafeArea())
            .navigationTitle("关联微习惯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }
}
