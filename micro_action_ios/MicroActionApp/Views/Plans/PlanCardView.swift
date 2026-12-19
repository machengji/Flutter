import SwiftUI
import UniformTypeIdentifiers

/// 列表 Cell 纯值快照（隔离 AppState 无关属性变更，保障 120fps 列表滚动）
struct PlanRowRenderModel: Equatable {
    let plan: PlanItem
    let parentName: String?
    let subCompleted: Int
    let subTotal: Int
    let directSubs: [PlanItem]
    let staleDays: Int
    let isOnTodayDesk: Bool
    let isExpanded: Bool
    let isSubCapturing: Bool
}

/// 单条计划卡片（120fps 值快照隔离 / 防误触安全热区 / 收起2行展开全文+备注 / 零无AI模板拆步 / 零逾期红字）
struct PlanCardView: View {
    let plan: PlanItem
    let isExpanded: Bool
    var isSubCapturing: Bool = false
    var isOnTodayDesk: Bool = false
    var isReorderingMode: Bool = false
    let onTap: () -> Void
    let onTapSubPlan: (String) -> Void
    let onEdit: () -> Void
    let onDetail: () -> Void
    let onRequestReminder: () -> Void
    let onFeedback: (String) -> Void
    var onStartSubCapture: (() -> Void)? = nil
    var onDeleteSubPlan: ((String) -> Void)? = nil
    var onToggleDeskPool: (() -> Void)? = nil
    var onMoveToTomorrow: (() -> Void)? = nil
    var onMindfulRelease: (() -> Void)? = nil
    var deskSourceLabel: String? = nil
    var onOpenParentPlan: (() -> Void)? = nil
    var isHeroDeskCard: Bool = false
    var activeDeskSubPlan: PlanItem? = nil
    var onFocusSubPlan: ((String) -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService

    @State private var isAiBreaking: Bool = false
    @State private var aiSuggestions: [String] = []
    @State private var selectedSuggestionSteps: Set<String> = []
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
    private var ongoingDirectSubs: [PlanItem] {
        directSubs.filter { $0.status == .ongoing }
    }
    private var focusedOngoingSubId: String? {
        if let activeDeskSubPlan, activeDeskSubPlan.status == .ongoing {
            return activeDeskSubPlan.id
        }
        return ongoingDirectSubs.first?.id
    }
    private var pendingSubCount: Int {
        max(0, subProgress.total - subProgress.completed)
    }
    private var showsHeroSubStepStrip: Bool {
        isHeroDeskCard && !isExpanded && !isCompleted && !isArchived && activeDeskSubPlan != nil
    }
    private var showsHeroReadyToCloseStrip: Bool {
        isHeroDeskCard && !isExpanded && !isCompleted && !isArchived && activeDeskSubPlan == nil && allSubsDone
    }
    private var showsSubProgressRingInsteadOfCheck: Bool {
        isHeroDeskCard && !isCompleted && !isArchived && activeDeskSubPlan != nil
    }

    private var checkAccessibilityLabel: String {
        if isArchived { return "\(plan.name)（已归档）" }
        if isCompleted { return "取消完成 \(plan.name)" }
        return "标记完成 \(plan.name)"
    }

    private var dueDateInfo: (text: String, isPast: Bool)? {
        guard !isCompleted, let dueMs = plan.dueDateMs else { return nil }
        return BotanicalTheme.formatDueDateLabel(epochMs: dueMs)
    }

    private var lifeElement: LifeSixElement? {
        guard let tag = plan.categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines), !tag.isEmpty else { return nil }
        return LifeSixElement(rawValue: tag)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let showActiveSignals = !isCompleted && !isArchived
            let foggInfo = showActiveSignals ? appState.foggScoreBreakdown(for: plan) : nil
            PlanCollapsedRowHeader(
                plan: plan,
                parentName: parent?.name,
                deskSourceLabel: deskSourceLabel,
                isHeroDeskCard: isHeroDeskCard,
                showsSubProgressRingInsteadOfCheck: showsSubProgressRingInsteadOfCheck,
                hasBottomAttachment: showsHeroSubStepStrip || showsHeroReadyToCloseStrip,
                subCompleted: subProgress.completed,
                subTotal: subProgress.total,
                staleDays: showActiveSignals ? staleDays : 0,
                isOnTodayDesk: isOnTodayDesk,
                isExpanded: isExpanded,
                foggBreakdown: (foggInfo?.hasAnyFoggSignal == true) ? foggInfo : nil,
                isScheduledTomorrow: showActiveSignals ? appState.isPlanScheduledForTomorrowDesk(plan) : false,
                onToggleCheck: {
                    SensoryFeedbackService.shared.lightTap()
                    Task {
                        await appState.togglePlanStatus(id: plan.id, isPro: proStore.isPro)
                    }
                },
                onTap: onTap
            )
            .equatable()

            // 今日 3 件折叠态：大任务下方紧贴「当前一步」快捷行动条或「子步已全完」收官提示
            if showsHeroSubStepStrip, let activeSub = activeDeskSubPlan {
                heroActiveSubStepStrip(activeSub)
            } else if showsHeroReadyToCloseStrip {
                heroReadyToCloseStrip
            }

            // 展开态三段式：① 备注全文/初心便签 → ② 已有子步骤（仅非空显示）→ ③ 显式操作胶囊栏（绝不自动出添加子步条）
            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    Rectangle()
                        .fill(BotanicalTheme.primary.opacity(0.08))
                        .frame(height: 0.6)

                    // 1a. 初心火种（如有）
                    if let spark = plan.originSpark?.trimmingCharacters(in: .whitespacesAndNewlines), !spark.isEmpty {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "flame")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(BotanicalTheme.warmInk)
                                .padding(.top, 2)
                            Text("为什么想做：\(spark)")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(BotanicalTheme.warmInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(BotanicalTheme.warmBg.opacity(0.85))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    // 1b. 常温降档留痕（如有）
                    if let orig = plan.originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !orig.isEmpty, orig != plan.name {
                        Text("原版：\(orig)")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textHint)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // 1c. 备注全文手帐浅底便签条（轻点进详情编辑）
                    if let notes = plan.notes?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !notes.isEmpty {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            onDetail()
                        } label: {
                            HStack(alignment: .top, spacing: 7) {
                                Image(systemName: "note.text")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .padding(.top, 2)
                                Text(notes)
                                    .font(.system(size: 12.5))
                                    .foregroundColor(BotanicalTheme.textPrimary.opacity(0.88))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 4)
                                Image(systemName: "pencil")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(BotanicalTheme.textHint)
                                    .padding(.top, 2)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(BotanicalTheme.surfaceMuted.opacity(0.75))
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(BotanicalTheme.border, lineWidth: 0.7)
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // 2. 已有子步骤列表（仅非空显示）
                    if !directSubs.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(Array(directSubs.enumerated()), id: \.element.id) { idx, sub in
                                if idx > 0 {
                                    Rectangle()
                                        .fill(BotanicalTheme.primary.opacity(0.07))
                                        .frame(height: 0.6)
                                        .padding(.leading, 32)
                                }
                                if isReorderingMode {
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
                                } else {
                                    subPlanRow(sub)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    // AI 拆微步骤预览勾选区（仅已配 AI 触发后显示）
                    if !aiSuggestions.isEmpty {
                        aiSuggestionPickerSection
                    }

                    // 3. 轻量操作胶囊栏（左侧已有勾选完成小按钮，此处精简为子步 / 加入今天或放回愿望池 / 更多）
                    HStack(spacing: 6) {
                        if !isCompleted {
                            compactActionPill(
                                title: isSubCapturing ? "输入中" : "子步",
                                icon: isSubCapturing ? "keyboard" : "plus",
                                color: BotanicalTheme.primaryDark,
                                isHighlighted: isSubCapturing
                            ) {
                                onStartSubCapture?()
                            }

                            if let onToggleDeskPool {
                                compactActionPill(
                                    title: isOnTodayDesk ? "放回愿望池" : "加入今天",
                                    icon: isOnTodayDesk ? "leaf" : "tray.and.arrow.down",
                                    color: isOnTodayDesk ? BotanicalTheme.textSecondary : BotanicalTheme.accentWarm,
                                    isHighlighted: isOnTodayDesk
                                ) {
                                    onToggleDeskPool()
                                }
                            }

                            if let onOpenParentPlan {
                                compactActionPill(
                                    title: "大愿望",
                                    icon: "arrow.up.forward.square",
                                    color: BotanicalTheme.primaryDark,
                                    isHighlighted: false
                                ) {
                                    onOpenParentPlan()
                                }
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
                                Label("详情与笔记", systemImage: "doc.text")
                            }

                            Button {
                                onEdit()
                            } label: {
                                Label("改名", systemImage: "pencil")
                            }

                            if !isCompleted {
                                if let onMoveToTomorrow {
                                    Button {
                                        onMoveToTomorrow()
                                    } label: {
                                        Label("改到明天做", systemImage: "sunrise")
                                    }
                                }

                                if proStore.isPro && appState.isAiApiConfigured {
                                    Button {
                                        triggerAiBreakdown()
                                    } label: {
                                        Label(isAiBreaking ? "拆解中..." : "AI 拆小步", systemImage: "lightbulb")
                                    }
                                    .disabled(isAiBreaking)
                                }

                                Button {
                                    let nextState = !plan.isEasyToHandle
                                    appState.toggleEasyToHandle(id: plan.id)
                                    onFeedback(nextState ? "已标为好做" : "已取消好做标记")
                                } label: {
                                    Label(plan.isEasyToHandle ? "取消好做" : "标为好做", systemImage: plan.isEasyToHandle ? "bolt.fill" : "bolt")
                                }

                                Button {
                                    let nextState = !plan.isMainContradiction
                                    appState.toggleMainContradiction(id: plan.id)
                                    onFeedback(nextState ? "已设为重点" : "已移出重点")
                                } label: {
                                    Label(plan.isMainContradiction ? "取消重点" : "设为重点", systemImage: plan.isMainContradiction ? "sun.max.fill" : "sun.max")
                                }

                                Button {
                                    appState.togglePinPlan(id: plan.id)
                                } label: {
                                    Label(plan.isPinned ? "取消置顶" : "置顶", systemImage: plan.isPinned ? "pin.slash" : "pin")
                                }

                                Button {
                                    let next = !plan.skipStaleHint
                                    appState.toggleSkipStaleHint(id: plan.id)
                                    onFeedback(next ? "已设为不催办" : "已恢复正常")
                                } label: {
                                    Label(plan.skipStaleHint ? "取消不催办" : "暂存愿望池不催", systemImage: "hourglass")
                                }

                                Button {
                                    onRequestReminder()
                                } label: {
                                    Label("加入系统提醒事项", systemImage: "bell.badge")
                                }

                                Divider()

                                if let onMindfulRelease {
                                    Button {
                                        onMindfulRelease()
                                    } label: {
                                        Label("不做了 · 告别", systemImage: "seal")
                                    }
                                }
                            }

                            Button {
                                if isArchived {
                                    appState.restoreArchivedPlan(id: plan.id)
                                } else {
                                    appState.archivePlan(id: plan.id)
                                }
                            } label: {
                                Label(isArchived ? "恢复" : "暂时归档", systemImage: "archivebox")
                            }

                            Divider()

                            Button(role: .destructive) {
                                showDeleteConfirm = true
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "ellipsis")
                                    .font(.system(size: 11, weight: .bold))
                                Text("更多")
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
                .padding(.bottom, 10)
                .transition(
                    .asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.16)),
                        removal: .opacity.animation(.easeOut(duration: 0.08))
                    )
                )
            }
        }
        .focusIslandCard(
            plan.isMainContradiction && !isCompleted,
            cornerRadius: isHeroDeskCard ? 20 : 19,
            tint: BotanicalTheme.primaryLight
        )
        .shadow(
            color: isHeroDeskCard ? Color.black.opacity(0.035) : .clear,
            radius: 8,
            x: 0,
            y: 3
        )
        .contextMenu {
            Button {
                SensoryFeedbackService.shared.selection()
                onEdit()
            } label: {
                Label("编辑", systemImage: "pencil")
            }

            Button {
                SensoryFeedbackService.shared.selection()
                onDetail()
            } label: {
                Label("详情与笔记", systemImage: "doc.text")
            }

            if !isCompleted && !isArchived {
                if let onToggleDeskPool {
                    Button {
                        SensoryFeedbackService.shared.microStepComplete()
                        onToggleDeskPool()
                    } label: {
                        Label(isOnTodayDesk ? "放回愿望池" : "加入今天", systemImage: isOnTodayDesk ? "leaf" : "tray.and.arrow.down")
                    }
                }

                if let onMoveToTomorrow {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        onMoveToTomorrow()
                    } label: {
                        Label("改到明天做", systemImage: "sunrise")
                    }
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    let nextState = !plan.isMainContradiction
                    appState.toggleMainContradiction(id: plan.id)
                    onFeedback(nextState ? "已设为重点" : "已移出重点")
                } label: {
                    Label(plan.isMainContradiction ? "取消重点" : "设为重点", systemImage: plan.isMainContradiction ? "sun.max.fill" : "sun.max")
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.togglePinPlan(id: plan.id)
                } label: {
                    Label(plan.isPinned ? "取消置顶" : "置顶", systemImage: plan.isPinned ? "pin.slash" : "pin")
                }

                Button {
                    SensoryFeedbackService.shared.selection()
                    onRequestReminder()
                } label: {
                    Label("加入系统提醒事项", systemImage: "bell.badge")
                }
            }

            if !isArchived {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    Task {
                        await appState.togglePlanStatus(id: plan.id, isPro: proStore.isPro)
                    }
                } label: {
                    Label(isCompleted ? "恢复待办" : "标记完成", systemImage: isCompleted ? "arrow.counterclockwise" : "checkmark.circle")
                }
            }

            Divider()

            if !isCompleted && !isArchived, let onMindfulRelease {
                Button {
                    SensoryFeedbackService.shared.selection()
                    onMindfulRelease()
                } label: {
                    Label("不做了 · 告别", systemImage: "seal")
                }
            }

            Button {
                SensoryFeedbackService.shared.selection()
                if isArchived {
                    appState.restoreArchivedPlan(id: plan.id)
                } else {
                    appState.archivePlan(id: plan.id)
                }
            } label: {
                Label(isArchived ? "恢复" : "暂时归档", systemImage: "archivebox")
            }

            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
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

    private func heroActiveSubStepStrip(_ activeSub: PlanItem) -> some View {
        let morePendingCount = max(0, pendingSubCount - 1)
        return HStack(spacing: 8) {
            ArtisanCheckControl(
                shape: .squircle(cornerRadius: 6),
                size: 19,
                state: activeSub.status == .completed ? .checked : .unchecked,
                tone: .emerald,
                hitSize: 40,
                showsTapRipple: false,
                guardAgainstScrollTap: true,
                accessibilityLabel: "完成当前一步 \(activeSub.name)"
            ) {
                SensoryFeedbackService.shared.lightTap()
                Task {
                    await appState.togglePlanStatus(id: activeSub.id, isPro: proStore.isPro)
                }
            }

            VStack(alignment: .leading, spacing: 1.5) {
                Text("当前一步")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark.opacity(0.85))

                Text(activeSub.name)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)

            if morePendingCount > 0 {
                Button {
                    onTap()
                } label: {
                    HStack(spacing: 3) {
                        Text("还有 \(morePendingCount) 步")
                            .font(.system(size: 11, weight: .semibold))
                            .monospacedDigit()
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 8.5)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.surface.opacity(0.92))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(BotanicalTheme.primary.opacity(0.20), lineWidth: 0.75)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("展开查看其余 \(morePendingCount) 个步骤")
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .padding(.vertical, 7)
        .background(BotanicalTheme.primarySoft.opacity(0.42))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.16), lineWidth: 0.75)
        )
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
    }

    private var heroReadyToCloseStrip: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)
            Text("子步已全完 · 勾选收官")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.primaryDark)
            Spacer(minLength: 4)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(BotanicalTheme.primarySoft.opacity(0.50))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
    }

    private func subPlanRow(_ sub: PlanItem) -> some View {
        let subDone = sub.status == .completed
        let isEditingThis = editingSubId == sub.id
        let isFocusedOngoing = (!subDone && sub.id == focusedOngoingSubId)
        let canSwitchFocus = (!subDone && !isFocusedOngoing && !isEditingThis && !isReorderingMode && onFocusSubPlan != nil)
        return HStack(spacing: 8) {
            ArtisanCheckControl(
                shape: .squircle(cornerRadius: 5.5),
                size: 17,
                state: subDone ? .checked : .unchecked,
                tone: .emerald,
                hitSize: 40,
                showsTapRipple: false,
                guardAgainstScrollTap: true,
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
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .center, spacing: 6) {
                    Text(sub.name)
                        .font(.system(size: 13, weight: isFocusedOngoing ? .semibold : .regular))
                        .foregroundColor(subDone ? BotanicalTheme.textHint : BotanicalTheme.textPrimary)
                        .strikethrough(subDone, color: BotanicalTheme.textHint)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    if isFocusedOngoing && ongoingDirectSubs.count > 1 && onFocusSubPlan != nil {
                        Text("当前")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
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

            if canSwitchFocus, let onFocusSubPlan {
                Button {
                    onFocusSubPlan(sub.id)
                } label: {
                    Text("先做这步")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .background(BotanicalTheme.primarySoft.opacity(0.90))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(BotanicalTheme.primary.opacity(0.24), lineWidth: 0.7)
                        )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel("切换 \(sub.name) 为当前优先步骤")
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
                    .frame(minWidth: 34, minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("删除子步骤 \(sub.name)")

            if isReorderingMode {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .padding(.trailing, 4)
            }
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
            .padding(.horizontal, 8)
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
                        selectedSuggestionSteps = []
                    }
                }
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
            }

            ForEach(aiSuggestions, id: \.self) { step in
                let isSelected = selectedSuggestionSteps.contains(step)
                Button {
                    SensoryFeedbackService.shared.selection()
                    if isSelected {
                        selectedSuggestionSteps.remove(step)
                    } else {
                        selectedSuggestionSteps.insert(step)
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
                Text("添加选中的 \(selectedSuggestionSteps.count) 个微步骤")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(
                        selectedSuggestionSteps.isEmpty
                            ? AnyShapeStyle(BotanicalTheme.textHint.opacity(0.45))
                            : AnyShapeStyle(BotanicalTheme.primaryGradient)
                    )
                    .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .disabled(selectedSuggestionSteps.isEmpty)
        }
        .padding(10)
        .background(BotanicalTheme.primarySoft.opacity(0.32))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
    }

    private func confirmSelectedSuggestions() {
        let picked = aiSuggestions.filter { selectedSuggestionSteps.contains($0) }
        guard !picked.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        for step in picked {
            appState.addSubPlan(parentId: plan.id, name: step)
        }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            aiSuggestions = []
            selectedSuggestionSteps = []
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
                        selectedSuggestionSteps = Set(steps)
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
              let toIndex = ids.firstIndex(where: { $0 == targetId }) else { return }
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

/// 收起态纯值 Equatable 隔离头部（阻断 AppState 无关属性变更引发整屏 Cell 重算）
private struct PlanCollapsedRowHeader: View, Equatable {
    let plan: PlanItem
    let parentName: String?
    let deskSourceLabel: String?
    let isHeroDeskCard: Bool
    let showsSubProgressRingInsteadOfCheck: Bool
    let hasBottomAttachment: Bool
    let subCompleted: Int
    let subTotal: Int
    let staleDays: Int
    let isOnTodayDesk: Bool
    let isExpanded: Bool
    let foggBreakdown: PlanFoggScoreBreakdown?
    let isScheduledTomorrow: Bool
    let onToggleCheck: () -> Void
    let onTap: () -> Void

    static func == (lhs: PlanCollapsedRowHeader, rhs: PlanCollapsedRowHeader) -> Bool {
        lhs.plan == rhs.plan &&
        lhs.parentName == rhs.parentName &&
        lhs.deskSourceLabel == rhs.deskSourceLabel &&
        lhs.isHeroDeskCard == rhs.isHeroDeskCard &&
        lhs.showsSubProgressRingInsteadOfCheck == rhs.showsSubProgressRingInsteadOfCheck &&
        lhs.hasBottomAttachment == rhs.hasBottomAttachment &&
        lhs.subCompleted == rhs.subCompleted &&
        lhs.subTotal == rhs.subTotal &&
        lhs.staleDays == rhs.staleDays &&
        lhs.isOnTodayDesk == rhs.isOnTodayDesk &&
        lhs.isExpanded == rhs.isExpanded &&
        lhs.foggBreakdown == rhs.foggBreakdown &&
        lhs.isScheduledTomorrow == rhs.isScheduledTomorrow
    }

    private var isCompleted: Bool { plan.status == .completed }
    private var isArchived: Bool { plan.status == .archived }
    private var hasSubProgress: Bool { subTotal > 0 }
    private var allSubsDone: Bool { hasSubProgress && subCompleted >= subTotal }

    private var checkAccessibilityLabel: String {
        if isArchived { return "\(plan.name)（已归档）" }
        if isCompleted { return "取消完成 \(plan.name)" }
        return "标记完成 \(plan.name)"
    }

    private var dueDateInfo: (text: String, isPast: Bool)? {
        guard !isCompleted, let dueMs = plan.dueDateMs else { return nil }
        return BotanicalTheme.formatDueDateLabel(epochMs: dueMs)
    }

    private var lifeElement: LifeSixElement? {
        guard let tag = plan.categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines), !tag.isEmpty else { return nil }
        return LifeSixElement(rawValue: tag)
    }

    var body: some View {
        let trimmedTag = plan.categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let hasHeroMeta = (!isCompleted && deskSourceLabel != nil) || !trimmedTag.isEmpty || (dueDateInfo != nil)

        return HStack(alignment: isHeroDeskCard && !hasHeroMeta ? .center : .top, spacing: isHeroDeskCard ? 14 : 12) {
            if showsSubProgressRingInsteadOfCheck {
                let ratio = subTotal > 0 ? min(1.0, max(0.0, Double(subCompleted) / Double(subTotal))) : 0.0
                Button {
                    onTap()
                } label: {
                    ZStack {
                        Circle()
                            .stroke(BotanicalTheme.primary.opacity(0.18), lineWidth: 2.2)
                            .frame(width: 22, height: 22)
                        Circle()
                            .trim(from: 0, to: ratio)
                            .stroke(
                                plan.isMainContradiction ? BotanicalTheme.accentWarm : BotanicalTheme.primary,
                                style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .frame(width: 22, height: 22)
                        Circle()
                            .fill(plan.isMainContradiction ? BotanicalTheme.accentWarm : BotanicalTheme.primary)
                            .frame(width: 5.5, height: 5.5)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("展开大愿望 \(plan.name) 的子步骤（已完成 \(subCompleted) / \(subTotal)）")
                .padding(.top, isHeroDeskCard ? (hasHeroMeta ? 2 : 0) : 1)
            } else {
                ArtisanCheckControl(
                    shape: .squircle(cornerRadius: isHeroDeskCard ? 8.5 : 7.5),
                    size: isHeroDeskCard ? 24 : 21,
                    state: isCompleted ? .checked : (isArchived ? .archived : .unchecked),
                    tone: plan.isMainContradiction ? .terracotta : .emerald,
                    hitSize: 44,
                    showsTapRipple: false,
                    guardAgainstScrollTap: true,
                    accessibilityLabel: checkAccessibilityLabel,
                    action: onToggleCheck
                )
                .padding(.top, isHeroDeskCard ? (hasHeroMeta ? 2 : 0) : 1)
            }

            VStack(alignment: .leading, spacing: isHeroDeskCard ? 6 : 4) {
                HStack(alignment: .top, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        if plan.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.accentWarm)
                        }

                        if !isHeroDeskCard && !isCompleted && !isArchived, let badge = plan.priority.shortBadge {
                            Text(badge)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(Color(hex: plan.priority.accentHex))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Color(hex: plan.priority.accentHex).opacity(0.13))
                                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                        }

                        Text(plan.name)
                            .font(isHeroDeskCard ? .system(size: 16.5, weight: .semibold, design: .rounded) : BotanicalTypography.cardTitle)
                            .fontWeight(plan.isMainContradiction && !isCompleted ? .semibold : (isHeroDeskCard ? .semibold : .medium))
                            .foregroundColor(isCompleted || isArchived ? BotanicalTheme.textSecondary : BotanicalTheme.textPrimary)
                            .strikethrough(isCompleted, color: BotanicalTheme.textSecondary)
                            .lineSpacing(isHeroDeskCard ? 3 : 0)
                            .lineLimit(isExpanded ? nil : 2)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if hasSubProgress {
                        Text("\(subCompleted)/\(subTotal)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(allSubsDone ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                            .monospacedDigit()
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

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textHint)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .padding(.top, 3)
                }

                if isHeroDeskCard {
                    if hasHeroMeta {
                        HStack(spacing: 7) {
                            if let deskSourceLabel, !isCompleted {
                                Text(deskSourceLabel)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .lineLimit(1)
                            }

                            if !trimmedTag.isEmpty {
                                let tagColor = lifeElement.map { Color(hex: $0.accentHex) } ?? BotanicalTheme.primaryDark
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(tagColor.opacity(0.85))
                                        .frame(width: 5.5, height: 5.5)
                                    Text(lifeElement != nil ? trimmedTag : "#\(trimmedTag)")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(tagColor.opacity(0.92))
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(tagColor.opacity(0.09))
                                .clipShape(Capsule())
                                .lineLimit(1)
                            }

                            if let due = dueDateInfo {
                                HStack(spacing: 2.5) {
                                    Image(systemName: "calendar")
                                        .font(.system(size: 11, weight: .semibold))
                                    Text(due.text)
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundColor(due.isPast ? BotanicalTheme.textSecondary : BotanicalTheme.primaryDark)
                                .lineLimit(1)
                            }
                        }
                    }
                } else {
                    HStack(spacing: 5) {
                        if let due = dueDateInfo {
                            HStack(spacing: 2.5) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(due.text)
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .foregroundColor(due.isPast ? BotanicalTheme.textSecondary : BotanicalTheme.primaryDark)
                            .lineLimit(1)
                        } else if let deskSourceLabel, !isCompleted {
                            Text(deskSourceLabel)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .lineLimit(1)
                        } else {
                            Text(
                                isCompleted
                                    ? "完成于 \(BotanicalTheme.formatRelativeDate(epochMs: plan.completeTime ?? 0))"
                                    : (staleDays >= 4 && !isOnTodayDesk
                                        ? "静置 \(staleDays) 天"
                                        : BotanicalTheme.formatRelativeDate(epochMs: plan.effectiveLastTouchedMs))
                            )
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary.opacity(0.85))
                            .lineLimit(1)
                        }

                        if !trimmedTag.isEmpty {
                            let tagColor = lifeElement.map { Color(hex: $0.accentHex) } ?? BotanicalTheme.primaryDark
                            HStack(spacing: 2.5) {
                                if let elem = lifeElement {
                                    Image(systemName: elem.iconName)
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                Text(lifeElement != nil ? trimmedTag : "#\(trimmedTag)")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundColor(tagColor.opacity(0.92))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.5)
                            .background(tagColor.opacity(0.11))
                            .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                        }

                        if let dew = plan.dewdropSize, !isCompleted {
                            Text(dew.shortLabel)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(BotanicalTheme.primarySoft.opacity(0.75))
                                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                        }

                        if let notes = plan.notes?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !notes.isEmpty {
                            Image(systemName: "note.text")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(BotanicalTheme.textSecondary.opacity(0.8))
                        }

                        if !isCompleted, plan.reminderTimeMs != nil {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(BotanicalTheme.accentWarm)
                        }

                        if let parentName, deskSourceLabel == nil {
                            Text(parentName)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(BotanicalTheme.primary.opacity(0.10))
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }

                        if !isCompleted && isScheduledTomorrow {
                            Text("明天")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(BotanicalTheme.warmInk)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(BotanicalTheme.warmBg)
                                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                        }

                        if !isCompleted, let breakdown = foggBreakdown {
                            FoggTriadStatusPill(
                                breakdown: breakdown,
                                compact: true,
                                showWhenAllOff: false
                            )
                        }

                        if !isCompleted && plan.isEasyToHandle {
                            HStack(spacing: 3) {
                                Image(systemName: "bolt.fill")
                                    .font(.system(size: 11, weight: .bold))
                                Text("好做")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .lineLimit(1)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                        }
                    }
                    .frame(minHeight: 16, alignment: .leading)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .accessibilityAddTraits(.isButton)
        }
        .padding(.horizontal, isHeroDeskCard ? 14 : 10)
        .padding(.top, isHeroDeskCard ? (hasBottomAttachment ? 12 : 15) : 7)
        .padding(.bottom, isHeroDeskCard ? (hasBottomAttachment ? 8 : 15) : 7)
        .frame(minHeight: (isHeroDeskCard && !hasBottomAttachment) ? 74 : nil)
    }
}
