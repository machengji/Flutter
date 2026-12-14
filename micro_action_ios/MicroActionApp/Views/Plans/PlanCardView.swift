import SwiftUI
import UniformTypeIdentifiers

/// 单条计划卡片（完整复刻原版 PlanCard 森系新芽视觉、无跳动吸底连录触发与长按拖拽排序）
struct PlanCardView: View {
    let plan: PlanItem
    let isExpanded: Bool
    var isSubCapturing: Bool = false
    let onTap: () -> Void
    let onTapSubPlan: (String) -> Void
    let onEdit: () -> Void
    let onDetail: () -> Void
    let onRequestReminder: () -> Void
    let onFeedback: (String) -> Void
    var onStartSubCapture: (() -> Void)? = nil
    var onDeleteSubPlan: ((String) -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var isAiBreaking: Bool = false
    @State private var aiSuggestions: [String] = []
    @State private var selectedSuggestionIndices: Set<Int> = []
    @State private var showDeleteConfirm: Bool = false
    @State private var editingSubId: String? = nil
    @State private var editingSubName: String = ""
    @State private var draggingSubId: String? = nil
    @FocusState private var isEditingSubFocused: Bool

    private var isCompleted: Bool { plan.status == .completed }
    private var isArchived: Bool { plan.status == .archived }
    private var parent: PlanItem? { appState.parentPlan(of: plan) }
    private var subProgress: (completed: Int, total: Int) { appState.subProgress(of: plan.id) }
    private var directSubs: [PlanItem] { appState.directSubPlans(of: plan.id) }
    private var hasSubProgress: Bool { subProgress.total > 0 }
    private var allSubsDone: Bool { hasSubProgress && subProgress.completed >= subProgress.total }
    private var staleDays: Int { appState.staleDays(for: plan) }
    private var needsMicroBreakHint: Bool {
        !isCompleted && !isArchived && !plan.skipStaleHint && directSubs.isEmpty && staleDays >= 3
    }
    private var checkAccessibilityLabel: String {
        if isArchived { return "\(plan.name)（已归档）" }
        if isCompleted { return "取消完成 \(plan.name)" }
        return "标记完成 \(plan.name)"
    }
    private var dueDateInfo: (text: String, isOverdue: Bool)? {
        guard !isCompleted, let dueMs = plan.dueDateMs else { return nil }
        let dueDate = Date(timeIntervalSince1970: TimeInterval(dueMs) / 1000.0)
        let cal = Calendar.current
        if cal.isDateInToday(dueDate) {
            return ("今天", false)
        }
        if cal.isDateInTomorrow(dueDate) {
            return ("明天", false)
        }
        let todayStart = cal.startOfDay(for: Date())
        let dueStart = cal.startOfDay(for: dueDate)
        let isOverdue = dueStart < todayStart
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "M/d"
        return (fmt.string(from: dueDate), isOverdue)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 主体行
            HStack(alignment: .center, spacing: 6) {
                // 22x22 苹果超椭圆圆角完成框 + 44x44pt Apple HIG 标准触控热区（仅轻震，待海报盖章确认落库）
                ArtisanCheckControl(
                    shape: .squircle(cornerRadius: 7.5),
                    size: 20,
                    state: isCompleted ? .checked : (isArchived ? .archived : .unchecked),
                    tone: plan.isMainContradiction ? .terracotta : .emerald,
                    hitSize: 40,
                    showsTapRipple: false,
                    accessibilityLabel: checkAccessibilityLabel
                ) {
                    SensoryFeedbackService.shared.lightTap()
                    Task {
                        await appState.togglePlanStatus(id: plan.id, isPro: proStore.isPro)
                    }
                }

                // 紧凑单行标题与单行元信息
                VStack(alignment: .leading, spacing: 1.5) {
                    HStack(alignment: .center, spacing: 5) {
                        if plan.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.accentWarm)
                        }

                        if !isCompleted && !isArchived, let badge = plan.priority.shortBadge {
                            Text(badge)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(Color(hex: plan.priority.accentHex))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Color(hex: plan.priority.accentHex).opacity(0.13))
                                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                        }

                        Text(plan.name)
                            .font(BotanicalTypography.cardTitle)
                            .fontWeight(plan.isMainContradiction && !isCompleted ? .semibold : .medium)
                            .foregroundColor(isCompleted || isArchived ? BotanicalTheme.textSecondary : BotanicalTheme.textPrimary)
                            .strikethrough(isCompleted, color: BotanicalTheme.textSecondary)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        if hasSubProgress {
                            Text("\(subProgress.completed)/\(subProgress.total)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(allSubsDone ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2)
                                .background(allSubsDone ? BotanicalTheme.primary.opacity(0.14) : BotanicalTheme.surfaceMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .stroke(
                                            allSubsDone
                                                ? BotanicalTheme.primary.opacity(0.30)
                                                : BotanicalTheme.textHint.opacity(0.22),
                                            lineWidth: 0.8
                                        )
                                )
                        }
                    }

                    // 单行合并：排期/相对日期 + 清单标签 + 备注/提醒图标 + 拆解链 + 状态标签
                    HStack(spacing: 5) {
                        if let due = dueDateInfo {
                            HStack(spacing: 2.5) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(due.text)
                                    .font(.system(size: 11, weight: due.isOverdue ? .bold : .semibold))
                            }
                            .foregroundColor(due.isOverdue ? Color(hex: 0xC85A4A) : BotanicalTheme.primaryDark)
                            .lineLimit(1)
                        } else {
                            Text(
                                isCompleted
                                    ? "完成于 \(BotanicalTheme.formatRelativeDate(epochMs: plan.completeTime ?? 0))"
                                    : BotanicalTheme.formatRelativeDate(epochMs: plan.createTime)
                            )
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary.opacity(0.85))
                            .lineLimit(1)
                        }

                        if let tag = plan.categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !tag.isEmpty {
                            Text("#\(tag)")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(BotanicalTheme.primaryDark.opacity(0.88))
                                .lineLimit(1)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(BotanicalTheme.primarySoft.opacity(0.75))
                                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                        }

                        if let notes = plan.notes?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !notes.isEmpty {
                            Image(systemName: "note.text")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(BotanicalTheme.textSecondary.opacity(0.8))
                        }

                        if !isCompleted, plan.reminderTimeMs != nil {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.accentWarm)
                        }

                        if plan.groupColorIndex >= 0 && plan.decompositionLevel > 0 {
                            let dotCount = min(max(plan.decompositionLevel, 1), 5)
                            let baseColor = BotanicalTheme.groupColor(for: plan.groupColorIndex)
                            HStack(spacing: 3.5) {
                                ForEach(0..<dotCount, id: \.self) { idx in
                                    Circle()
                                        .fill(baseColor.opacity(max(0.35, 0.88 - Double(idx) * 0.1)))
                                        .frame(width: 5.5, height: 5.5)
                                }
                            }
                            .padding(.leading, 1)
                        }

                        if let parent {
                            Text(parent.name)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(BotanicalTheme.primary.opacity(0.10))
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }

                        if !isCompleted && plan.isEasyToHandle {
                            HStack(spacing: 3) {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text("很好处理")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .lineLimit(1)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                        }

                        if !isCompleted && !isArchived && plan.skipStaleHint {
                            HStack(spacing: 3) {
                                Image(systemName: "hourglass")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text("等待时机")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.info)
                            .lineLimit(1)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.info.opacity(0.14))
                            .overlay(
                                Capsule()
                                    .stroke(BotanicalTheme.info.opacity(0.35), lineWidth: 0.6)
                            )
                            .clipShape(Capsule())
                        }

                        if needsMicroBreakHint {
                            Button {
                                SensoryFeedbackService.shared.selection()
                                if !isExpanded {
                                    onTap()
                                }
                                onStartSubCapture?()
                            } label: {
                                Text("太难了？拆小一点")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(BotanicalTheme.warning)
                                    .lineLimit(1)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(BotanicalTheme.warning.opacity(0.16))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(minHeight: 16, alignment: .leading)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .animation(.easeOut(duration: 0.2), value: isExpanded)
            }
            .padding(.leading, 5)
            .padding(.trailing, 11)
            .padding(.vertical, 4.5)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)

            // 无框一体式扩展区（置顶连续子任务录入 + 轻分割子行 + 4 枚精简胶囊操作栏）
            if isExpanded {
                VStack(alignment: .leading, spacing: 7) {
                    Rectangle()
                        .fill(BotanicalTheme.primary.opacity(0.08))
                        .frame(height: 0.6)

                    // 置顶无跳动吸底连录触控条（点选直接在底部键盘上方连录，主列表绝不滚动跳动）
                    if !isCompleted {
                        subPlanCaptureTriggerBar
                    }

                    // 嵌套子任务列表（支持长按拖拽排序，新添加置顶在前）
                    if !directSubs.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(Array(directSubs.enumerated()), id: \.element.id) { idx, sub in
                                if idx > 0 {
                                    Rectangle()
                                        .fill(BotanicalTheme.primary.opacity(0.07))
                                        .frame(height: 0.6)
                                        .padding(.leading, 32)
                                }
                                subPlanRow(sub)
                                    .onDrag {
                                        draggingSubId = sub.id
                                        SensoryFeedbackService.shared.selection()
                                        return NSItemProvider(object: sub.id as NSString)
                                    }
                                    .onDrop(
                                        of: [UTType.text],
                                        delegate: SubPlanReorderDropDelegate(
                                            targetId: sub.id,
                                            parentId: plan.id,
                                            directSubs: directSubs,
                                            draggingSubId: $draggingSubId,
                                            onReorder: { orderedIds in
                                                withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                                    appState.reorderSubPlans(parentId: plan.id, orderedSubIds: orderedIds)
                                                }
                                            }
                                        )
                                    )
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    // 拆解预览与自由勾选确认区（本地 30 秒拆一步 / AI 拆微步骤共用）
                    if !aiSuggestions.isEmpty {
                        aiSuggestionPickerSection
                    }

                    // 4 枚带短字高定胶囊操作栏
                    HStack(spacing: 6) {
                        if !isCompleted {
                            compactActionPill(
                                title: "30秒拆一步",
                                icon: "scissors",
                                color: BotanicalTheme.primaryDark,
                                isHighlighted: !aiSuggestions.isEmpty
                            ) {
                                let steps = GentleCompanionEngine.generateMicroBreakdownSteps(
                                    planName: plan.name,
                                    level: .thirtySecond
                                )
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                    aiSuggestions = steps
                                    selectedSuggestionIndices = Set(steps.indices)
                                }
                            }

                            compactActionPill(
                                title: "很好处理",
                                icon: plan.isEasyToHandle ? "bolt.fill" : "bolt",
                                color: Color(hex: 0x15803D),
                                isHighlighted: plan.isEasyToHandle
                            ) {
                                let nextState = !plan.isEasyToHandle
                                appState.toggleEasyToHandle(id: plan.id)
                                onFeedback(nextState ? "已标记为很好处理，碎片时间优先搞定" : "已取消很好处理标记")
                            }

                            compactActionPill(
                                title: "主要矛盾",
                                icon: plan.isMainContradiction ? "sun.max.fill" : "sun.max",
                                color: BotanicalTheme.signal,
                                isHighlighted: plan.isMainContradiction
                            ) {
                                let nextState = !plan.isMainContradiction
                                appState.toggleMainContradiction(id: plan.id)
                                onFeedback(nextState ? "已设为主要矛盾，优先解决" : "已移出主要矛盾")
                            }
                        } else {
                            compactActionPill(
                                title: "恢复待办",
                                icon: "arrow.counterclockwise",
                                color: BotanicalTheme.primaryDark,
                                isHighlighted: false
                            ) {
                                Task {
                                    await appState.togglePlanStatus(id: plan.id, isPro: proStore.isPro)
                                }
                            }
                        }

                        Menu {
                            Button {
                                onDetail()
                            } label: {
                                Label("查看详情", systemImage: "doc.text")
                            }

                            Button {
                                onEdit()
                            } label: {
                                Label("编辑愿望名称", systemImage: "pencil")
                            }

                            if !isCompleted {
                                Button {
                                    triggerAiBreakdown()
                                } label: {
                                    Label(isAiBreaking ? "AI 拆解中..." : "AI 拆微步骤", systemImage: "wand.and.stars")
                                }
                                .disabled(isAiBreaking)

                                Button {
                                    appState.togglePinPlan(id: plan.id)
                                } label: {
                                    Label(plan.isPinned ? "取消置顶" : "置顶愿望", systemImage: plan.isPinned ? "pin.slash" : "pin")
                                }

                                Button {
                                    let willWait = !plan.skipStaleHint
                                    appState.toggleSkipStaleHint(id: plan.id)
                                    onFeedback(willWait ? "已设为等待特定时机，不再提示拆小" : "已恢复拆小引导提示")
                                } label: {
                                    Label(plan.skipStaleHint ? "恢复拆小提示" : "设为等待时机", systemImage: "hourglass")
                                }

                                Button {
                                    onRequestReminder()
                                } label: {
                                    Label("加入系统提醒事项", systemImage: "bell.badge")
                                }
                            }

                            Button {
                                if isArchived {
                                    appState.restoreArchivedPlan(id: plan.id)
                                } else {
                                    appState.archivePlan(id: plan.id)
                                }
                            } label: {
                                Label(isArchived ? "恢复至愿望列表" : "归档（以后再说）", systemImage: "archivebox")
                            }

                            Divider()

                            Button(role: .destructive) {
                                showDeleteConfirm = true
                            } label: {
                                Label("删除愿望", systemImage: "trash")
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "ellipsis")
                                    .font(.system(size: 11, weight: .bold))
                                Text("更多…")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(BotanicalTheme.surfaceMuted.opacity(0.90))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(BotanicalTheme.textHint.opacity(0.16), lineWidth: 0.75)
                            )
                        }
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 9)
                .transition(
                    .asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.18).delay(0.04)),
                        removal: .opacity.animation(.easeOut(duration: 0.09))
                    )
                )
            }
        }
        .clipped()
        .focusIslandCard(
            plan.isMainContradiction && !isCompleted,
            cornerRadius: 19,
            tint: BotanicalTheme.primaryLight
        )
        .alert("确认删除愿望？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                appState.deletePlanWithUndo(id: plan.id)
            }
        } message: {
            Text(hasSubProgress
                 ? "将移除愿望及其 \(subProgress.total) 个子步骤，删除后可从底部撤销。"
                 : "删除后可在 5 秒内从底部撤销。")
        }
    }

    private func subPlanRow(_ sub: PlanItem) -> some View {
        let subDone = sub.status == .completed
        let isEditingThis = editingSubId == sub.id
        return HStack(spacing: 4) {
            ArtisanCheckControl(
                shape: .squircle(cornerRadius: 5.5),
                size: 17,
                state: subDone ? .checked : .unchecked,
                tone: .emerald,
                hitSize: 32,
                showsTapRipple: false,
                accessibilityLabel: subDone ? "取消完成子步骤 \(sub.name)" : "完成子步骤 \(sub.name)"
            ) {
                SensoryFeedbackService.shared.lightTap()
                Task {
                    await appState.togglePlanStatus(id: sub.id, isPro: proStore.isPro)
                }
            }

            if isEditingThis {
                TextField("修改子步骤名称", text: $editingSubName)
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .focused($isEditingSubFocused)
                    .submitLabel(.done)
                    .onSubmit {
                        commitInlineSubEdit(subId: sub.id)
                    }
                    .onChange(of: isEditingSubFocused) { focused in
                        appState.isInlineKeyboardEditing = focused
                        if !focused && editingSubId == sub.id {
                            commitInlineSubEdit(subId: sub.id)
                        }
                    }
                    .toolbar {
                        if isEditingSubFocused {
                            ToolbarItemGroup(placement: .keyboard) {
                                Button("关闭") {
                                    appState.isInlineKeyboardEditing = false
                                    editingSubId = nil
                                    isEditingSubFocused = false
                                }
                                .foregroundColor(BotanicalTheme.textSecondary)
                                Spacer()
                                Button("完成") {
                                    commitInlineSubEdit(subId: sub.id)
                                }
                                .fontWeight(.bold)
                                .foregroundColor(BotanicalTheme.primaryDark)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(sub.name)
                    .font(.system(size: 13))
                    .foregroundColor(subDone ? BotanicalTheme.textHint : BotanicalTheme.textPrimary)
                    .strikethrough(subDone, color: BotanicalTheme.textHint)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        SensoryFeedbackService.shared.selection()
                        editingSubId = sub.id
                        editingSubName = sub.name
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                            isEditingSubFocused = true
                        }
                    }
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                if editingSubId == sub.id {
                    editingSubId = nil
                }
                if let onDeleteSubPlan {
                    onDeleteSubPlan(sub.id)
                } else {
                    appState.deletePlanWithUndo(id: sub.id)
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .frame(width: 30, height: 34)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("删除子步骤 \(sub.name)")

            Image(systemName: "line.3.horizontal")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint.opacity(0.55))
                .padding(.trailing, 4)
        }
        .frame(minHeight: 34)
        .padding(.leading, 2)
        .opacity(draggingSubId == sub.id ? 0.55 : 1.0)
    }

    private func commitInlineSubEdit(subId: String) {
        let trimmed = editingSubName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            appState.updatePlanName(id: subId, newName: trimmed)
            SensoryFeedbackService.shared.lightTap()
        }
        editingSubId = nil
        isEditingSubFocused = false
        appState.isInlineKeyboardEditing = false
    }

    private var subPlanCaptureTriggerBar: some View {
        HStack(spacing: 8) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                onStartSubCapture?()
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: isSubCapturing ? "keyboard.fill" : "plus.circle.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)

                    Text(isSubCapturing ? "正在输入子步骤..." : "添加子步骤...")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(isSubCapturing ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)
                }
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(isSubCapturing ? BotanicalTheme.primarySoft.opacity(0.8) : BotanicalTheme.surface.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(isSubCapturing ? BotanicalTheme.primary.opacity(0.45) : BotanicalTheme.primary.opacity(0.16), lineWidth: 0.9)
                )
            }
            .buttonStyle(.plain)

            if directSubs.count >= 2 {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    onDetail()
                } label: {
                    HStack(spacing: 3) {
                        Text("全页管理")
                            .font(.system(size: 11.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func compactActionPill(
        title: String,
        icon: String,
        color: Color,
        isHighlighted: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            action()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: isHighlighted ? .bold : .semibold))
                    .lineLimit(1)
            }
            .foregroundColor(isHighlighted ? color : BotanicalTheme.textSecondary)
            .padding(.horizontal, 9)
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(
                isHighlighted
                    ? color.opacity(0.14)
                    : BotanicalTheme.surfaceMuted.opacity(0.88)
            )
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isHighlighted ? color.opacity(0.32) : BotanicalTheme.textHint.opacity(0.15), lineWidth: 0.75)
            )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
    }

    private var aiSuggestionPickerSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("选择要添加的微步骤")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Spacer()
                Button("取消") {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        aiSuggestions = []
                        selectedSuggestionIndices = []
                    }
                }
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
            }

            ForEach(Array(aiSuggestions.enumerated()), id: \.offset) { idx, step in
                let isSelected = selectedSuggestionIndices.contains(idx)
                Button {
                    SensoryFeedbackService.shared.selection()
                    if isSelected {
                        selectedSuggestionIndices.remove(idx)
                    } else {
                        selectedSuggestionIndices.insert(idx)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(isSelected ? BotanicalTheme.primary : BotanicalTheme.textHint)

                        Text(step)
                            .font(.system(size: 13))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(isSelected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Button {
                confirmSelectedSuggestions()
            } label: {
                Text("添加选中的 \(selectedSuggestionIndices.count) 个微步骤")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(
                        selectedSuggestionIndices.isEmpty
                            ? AnyShapeStyle(BotanicalTheme.textHint.opacity(0.45))
                            : AnyShapeStyle(BotanicalTheme.primaryGradient)
                    )
                    .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .disabled(selectedSuggestionIndices.isEmpty)
        }
        .padding(10)
        .background(BotanicalTheme.primarySoft.opacity(0.32))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
    }

    private func confirmSelectedSuggestions() {
        let picked = aiSuggestions.enumerated()
            .filter { selectedSuggestionIndices.contains($0.offset) }
            .map(\.element)
        guard !picked.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        for step in picked {
            appState.addSubPlan(parentId: plan.id, name: step)
        }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            aiSuggestions = []
            selectedSuggestionIndices = []
        }
        onFeedback("已添入 \(picked.count) 个精选微步骤")
    }

    private func triggerAiBreakdown() {
        if !proStore.isPro {
            appState.presentProPaywall(context: .aiBreakdown)
            return
        }
        guard appState.requireAiApiConfigured() else { return }
        isAiBreaking = true
        Task {
            do {
                let steps = try await appState.previewAiBreakdownSteps(planId: plan.id)
                await MainActor.run {
                    isAiBreaking = false
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        aiSuggestions = steps
                        selectedSuggestionIndices = Set(steps.indices)
                    }
                }
            } catch {
                await MainActor.run {
                    isAiBreaking = false
                    onFeedback("AI 拆解失败：\(error.localizedDescription)")
                }
            }
        }
    }
}

/// 子任务卡片内跨行拖拽排序代理（顺滑跟手 + 立即持久化）
struct SubPlanReorderDropDelegate: DropDelegate {
    let targetId: String
    let parentId: String
    let directSubs: [PlanItem]
    @Binding var draggingSubId: String?
    let onReorder: ([String]) -> Void

    func dropEntered(info: DropInfo) {
        guard let draggedId = draggingSubId, draggedId != targetId else { return }
        var ids = directSubs.map(\.id)
        guard let fromIndex = ids.firstIndex(of: draggedId),
              let toIndex = ids.firstIndex(of: targetId) else { return }
        ids.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex)
        SensoryFeedbackService.shared.lightTap()
        onReorder(ids)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingSubId = nil
        return true
    }
}

