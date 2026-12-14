import SwiftUI
import UniformTypeIdentifiers

/// 愿望专注管理与阻力剖析详情页（支持顶部置顶连录、长按拖拽排序、行内改名、3 档本地拆步、AI 深度剖析与左边缘右滑返回）
struct PlanDetailSheet: View {
    let plan: PlanItem
    var onClose: (() -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.dismiss) private var dismiss

    @State private var selectedLevel: MicroBreakdownLevel = .thirtySecond
    @State private var isLoading: Bool = false
    @State private var diagnosis: SinglePlanDiagnosis? = nil
    @State private var errorMessage: String? = nil
    @State private var addedSteps: Set<String> = []
    @State private var showApiConfigAlert: Bool = false
    @State private var showSettingsSheet: Bool = false
    @State private var showProPaywall: Bool = false

    @State private var subDraft: String = ""
    @FocusState private var isSubInputFocused: Bool
    @State private var editingSubId: String? = nil
    @State private var editingSubName: String = ""
    @FocusState private var isEditingSubFocused: Bool
    @State private var draggingSubId: String? = nil

    // 待办完整属性编辑状态
    @State private var titleDraft: String = ""
    @State private var notesDraft: String = ""
    @State private var hasDueDate: Bool = false
    @State private var dueDateDraft: Date = Date()
    @State private var categoryTagDraft: String = ""
    @State private var priorityLevelDraft: Int = 0
    @State private var isMainContradictionDraft: Bool = false
    @State private var isEasyToHandleDraft: Bool = false
    @State private var hasReminderDraft: Bool = false
    @State private var reminderTimeDraft: Date = Date().addingTimeInterval(3600)
    @State private var hasLoadedDrafts: Bool = false
    @FocusState private var isDetailFieldFocused: Bool

    // 微专注倒计时（2 分钟起手 / 25 分钟深度）
    @State private var focusTotalSeconds: Int = 120
    @State private var focusRemainingSeconds: Int = 120
    @State private var focusTimerRunning: Bool = false
    @State private var focusCompletedOnce: Bool = false

    private var livePlan: PlanItem {
        appState.plans.first(where: { $0.id == plan.id }) ?? plan
    }

    private var directSubs: [PlanItem] {
        appState.directSubPlans(of: plan.id)
    }

    private var localFriction: CompanionPlanFriction {
        GentleCompanionEngine.evaluatePlanFriction(
            plan: livePlan,
            directSubs: directSubs
        )
    }

    private var localSuggestedSteps: [String] {
        GentleCompanionEngine.generateMicroBreakdownSteps(planName: livePlan.name, level: selectedLevel)
    }

    var body: some View {
        Group {
            if let onClose {
                VStack(spacing: 0) {
                    inlineTopBar(onClose: onClose)
                    detailScrollBody
                }
                .background(BotanicalTheme.canvas.ignoresSafeArea())
                .edgeSwipeToDismiss {
                    onClose()
                }
            } else {
                NavigationStack {
                    detailScrollBody
                        .background(BotanicalTheme.canvas.ignoresSafeArea())
                        .navigationTitle("拆小一步 · 专注详情")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("完成") { dismiss() }
                                    .foregroundColor(BotanicalTheme.primary)
                            }
                        }
                }
            }
        }
        .alert("尚未配置 AI 接口", isPresented: $showApiConfigAlert) {
            Button("去配置 API") { showSettingsSheet = true }
            Button("稍后再说", role: .cancel) {}
        } message: {
            Text("AI 深度剖析需要配置个人 API Key，请前往「设置 → AI 与温柔陪伴」填写后再使用。")
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsSheet(initialSection: .customAi)
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
        .sheet(isPresented: $showProPaywall) {
            ProPaywallSheet(context: .aiPlanAnalysis)
        }
        .onAppear {
            loadDraftsFromPlan()
        }
        .onDisappear {
            focusTimerRunning = false
            appState.isInlineKeyboardEditing = false
        }
        .onChange(of: isSubInputFocused) { focused in
            syncKeyboardState()
        }
        .onChange(of: isEditingSubFocused) { focused in
            syncKeyboardState()
        }
        .onChange(of: isDetailFieldFocused) { focused in
            syncKeyboardState()
            if !focused { commitPlanDetails() }
        }
        .task(id: focusTimerRunning) {
            while focusTimerRunning && focusRemainingSeconds > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, focusTimerRunning else { break }
                if focusRemainingSeconds > 1 {
                    focusRemainingSeconds -= 1
                } else {
                    focusRemainingSeconds = 0
                    focusTimerRunning = false
                    focusCompletedOnce = true
                    SensoryFeedbackService.shared.microStepComplete()
                }
            }
        }
        .toolbar {
            if isSubInputFocused || isEditingSubFocused || isDetailFieldFocused {
                ToolbarItemGroup(placement: .keyboard) {
                    Button("关闭") {
                        dismissAllKeyboards()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)

                    Spacer()

                    Button("完成") {
                        if isSubInputFocused && !subDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            submitSubDraft()
                        } else if let eid = editingSubId, isEditingSubFocused {
                            commitSubEdit(subId: eid)
                        } else {
                            commitPlanDetails()
                            dismissAllKeyboards()
                        }
                    }
                    .fontWeight(.bold)
                    .foregroundColor(BotanicalTheme.primaryDark)
                }
            }
        }
    }

    private func inlineTopBar(onClose: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                onClose()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .bold))
                    Text("返回愿望")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            Text("拆小一步 · 专注详情")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            Spacer()

            Button {
                SensoryFeedbackService.shared.lightTap()
                Task {
                    await appState.togglePlanStatus(id: livePlan.id, isPro: proStore.isPro)
                }
            } label: {
                Text(livePlan.status == .completed ? "已点亮" : "完成此步")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(BotanicalTheme.canvas.opacity(0.95))
        .overlay(alignment: .bottom) {
            Divider().overlay(BotanicalTheme.divider)
        }
    }

    private var detailScrollBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 1. 目标事项编辑 + 待办属性 + 起步阻力评估卡
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("愿望详情")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        Text("起步阻力 \(localFriction.score)/10")
                            .font(.system(size: 12, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(localFriction.score >= 7 ? BotanicalTheme.signal : BotanicalTheme.primary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3.5)
                            .background(localFriction.score >= 7 ? BotanicalTheme.signalSoft : BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }

                    TextField("愿望名称", text: $titleDraft)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .focused($isDetailFieldFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            commitPlanDetails()
                            isDetailFieldFocused = false
                        }

                    TextField("补充细节或备忘…", text: $notesDraft, axis: .vertical)
                        .font(.system(size: 13))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(2...5)
                        .focused($isDetailFieldFocused)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.surfaceMuted.opacity(0.72))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    // 排期快捷胶囊 + 日期选择
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                            Text("排期")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textSecondary)
                            Spacer()
                            dueQuickPill("无", isSelected: !hasDueDate) {
                                hasDueDate = false
                                commitPlanDetails()
                            }
                            dueQuickPill("今天", isSelected: hasDueDate && Calendar.current.isDateInToday(dueDateDraft)) {
                                dueDateDraft = Date()
                                hasDueDate = true
                                commitPlanDetails()
                            }
                            dueQuickPill("明天", isSelected: hasDueDate && Calendar.current.isDateInTomorrow(dueDateDraft)) {
                                dueDateDraft = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
                                hasDueDate = true
                                commitPlanDetails()
                            }
                            dueQuickPill("本周", isSelected: hasDueDate && !Calendar.current.isDateInToday(dueDateDraft) && !Calendar.current.isDateInTomorrow(dueDateDraft)) {
                                dueDateDraft = Calendar.current.date(byAdding: .day, value: 3, to: Date()) ?? Date()
                                hasDueDate = true
                                commitPlanDetails()
                            }
                        }

                        if hasDueDate {
                            DatePicker(
                                "截止日期",
                                selection: $dueDateDraft,
                                displayedComponents: [.date]
                            )
                            .font(.system(size: 12.5, weight: .medium))
                            .tint(BotanicalTheme.primary)
                            .onChange(of: dueDateDraft) { _ in
                                commitPlanDetails()
                            }
                        }
                    }

                    // 优先级 4 档 + 关键标识
                    HStack(spacing: 6) {
                        Text("优先级")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        ForEach(PlanPriority.allCases, id: \.rawValue) { level in
                            let selected = priorityLevelDraft == level.rawValue
                            Button {
                                SensoryFeedbackService.shared.selection()
                                priorityLevelDraft = level.rawValue
                                commitPlanDetails()
                            } label: {
                                Text(level.shortBadge ?? level.label)
                                    .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                                    .foregroundColor(selected ? Color(hex: level.accentHex) : BotanicalTheme.textSecondary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(selected ? Color(hex: level.accentHex).opacity(0.14) : BotanicalTheme.surfaceMuted)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // 清单标签输入 + 快捷标签
                    HStack(spacing: 6) {
                        Image(systemName: "tag")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                        TextField("清单标签（如 工作/生活）", text: $categoryTagDraft)
                            .font(.system(size: 12.5))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .focused($isDetailFieldFocused)
                            .submitLabel(.done)
                            .onSubmit {
                                commitPlanDetails()
                                isDetailFieldFocused = false
                            }
                        ForEach(["生活", "工作", "学习"], id: \.self) { tag in
                            Button("#\(tag)") {
                                SensoryFeedbackService.shared.selection()
                                categoryTagDraft = categoryTagDraft == tag ? "" : tag
                                commitPlanDetails()
                            }
                            .font(.system(size: 11, weight: categoryTagDraft == tag ? .bold : .medium))
                            .foregroundColor(categoryTagDraft == tag ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(categoryTagDraft == tag ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                            .buttonStyle(.plain)
                        }
                    }

                    // 免费本地定时提醒开关
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(isOn: $hasReminderDraft) {
                            HStack(spacing: 6) {
                                Image(systemName: hasReminderDraft ? "bell.badge.fill" : "bell")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(hasReminderDraft ? BotanicalTheme.accentWarm : BotanicalTheme.textSecondary)
                                Text("本地定时提醒")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                            }
                        }
                        .tint(BotanicalTheme.primary)
                        .onChange(of: hasReminderDraft) { _ in
                            commitPlanDetails()
                        }

                        if hasReminderDraft {
                            DatePicker(
                                "提醒时间",
                                selection: $reminderTimeDraft,
                                displayedComponents: [.date, .hourAndMinute]
                            )
                            .font(.system(size: 12.5))
                            .tint(BotanicalTheme.primary)
                            .onChange(of: reminderTimeDraft) { _ in
                                commitPlanDetails()
                            }
                        }
                    }

                    Text(localFriction.reason)
                        .font(.system(size: 12.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineSpacing(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))

                // 1.5 微专注倒计时卡（2 分钟起手 / 25 分钟专注）
                focusTimerCard

                // 2. 子步骤置顶连录与长按拖拽排序清单
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("子步骤（\(directSubs.count) 步）")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Spacer()
                        if directSubs.count > 1 {
                            Text("长按排序")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(BotanicalTheme.textHint)
                        }
                    }

                    // 置顶连录输入条
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)

                        TextField("加一步小动作...", text: $subDraft)
                            .font(.system(size: 13.5))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .focused($isSubInputFocused)
                            .submitLabel(.done)
                            .onSubmit { submitSubDraft() }

                        if !subDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button {
                                submitSubDraft()
                            } label: {
                                Text("添入")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(BotanicalTheme.onPrimary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(BotanicalTheme.primary)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(BotanicalTheme.primary.opacity(0.22), lineWidth: 0.9)
                    )

                    if directSubs.isEmpty {
                        Text("点上方添加第一步")
                            .font(.system(size: 12.5))
                            .foregroundColor(BotanicalTheme.textHint)
                            .padding(.vertical, 4)
                    } else {
                        VStack(spacing: 6) {
                            ForEach(directSubs) { sub in
                                detailSubRow(sub)
                                    .onDrag {
                                        draggingSubId = sub.id
                                        SensoryFeedbackService.shared.selection()
                                        return NSItemProvider(object: sub.id as NSString)
                                    }
                                    .onDrop(
                                        of: [UTType.text],
                                        delegate: SubPlanReorderDropDelegate(
                                            targetId: sub.id,
                                            parentId: livePlan.id,
                                            directSubs: directSubs,
                                            draggingSubId: $draggingSubId,
                                            onReorder: { orderedIds in
                                                withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                                    appState.reorderSubPlans(parentId: livePlan.id, orderedSubIds: orderedIds)
                                                }
                                            }
                                        )
                                    )
                            }
                        }
                    }
                }
                .padding(16)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))

                // 3. 本地拆小步
                VStack(alignment: .leading, spacing: 12) {
                    Text("拆小一步")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)

                    Picker("拆解颗粒度", selection: $selectedLevel) {
                        ForEach(MicroBreakdownLevel.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(selectedLevel.subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.textSecondary)

                    ForEach(localSuggestedSteps, id: \.self) { step in
                        stepRow(step: step)
                    }
                }
                .padding(16)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))

                // 4. Pro AI 深度剖析卡片
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("AI 深度剖析与定制微步骤")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Spacer()
                        Button {
                            loadDiagnosis()
                        } label: {
                            Text(diagnosis == nil ? "开始剖析" : "重新剖析")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(BotanicalTheme.onPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(BotanicalTheme.primaryGradient)
                                .clipShape(Capsule())
                        }
                        .disabled(isLoading)
                    }

                    if isLoading {
                        HStack(spacing: 10) {
                            ProgressView().tint(BotanicalTheme.primary)
                            Text("AI 行动教练正在拆解阻力...")
                                .font(.system(size: 13))
                                .foregroundColor(BotanicalTheme.textSecondary)
                        }
                        .padding(.vertical, 12)
                    } else if let err = errorMessage {
                        Text(err)
                            .font(.system(size: 12.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    } else if let d = diagnosis {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("可能卡点：\(d.likelyBlocker)")
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundColor(BotanicalTheme.textPrimary)

                            Text("推荐绑定锚点：\(d.suggestedAnchor)")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(BotanicalTheme.primarySoft)
                                .clipShape(RoundedRectangle(cornerRadius: 10))

                            ForEach(d.microSteps, id: \.self) { step in
                                stepRow(step: step)
                            }
                        }
                    } else {
                        Text("按需用个人 AI 接口剖析卡点")
                            .font(.system(size: 12.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }
                .padding(16)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))

                // 5. 归档与删除愿望
                HStack(spacing: 12) {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        if livePlan.status == .archived {
                            appState.restoreArchivedPlan(id: livePlan.id)
                        } else {
                            appState.archivePlan(id: livePlan.id)
                        }
                        closeDetail()
                    } label: {
                        Label(livePlan.status == .archived ? "恢复愿望" : "先归档", systemImage: "archivebox")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(BotanicalTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.9))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                    Button(role: .destructive) {
                        SensoryFeedbackService.shared.lightTap()
                        appState.deletePlanWithUndo(id: livePlan.id)
                        closeDetail()
                    } label: {
                        Label("删除愿望", systemImage: "trash")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(Color(hex: 0xC85A4A))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Color(hex: 0xC85A4A).opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: 0xC85A4A).opacity(0.24), lineWidth: 0.9))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
            }
            .padding(18)
            .padding(.bottom, 30)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func detailSubRow(_ sub: PlanItem) -> some View {
        let done = sub.status == .completed
        let isEditing = editingSubId == sub.id
        return HStack(spacing: 8) {
            ArtisanCheckControl(
                shape: .squircle(cornerRadius: 6),
                size: 18,
                state: done ? .checked : .unchecked,
                tone: .emerald,
                hitSize: 34,
                showsTapRipple: false,
                accessibilityLabel: done ? "取消完成 \(sub.name)" : "完成 \(sub.name)"
            ) {
                SensoryFeedbackService.shared.lightTap()
                Task {
                    await appState.togglePlanStatus(id: sub.id, isPro: proStore.isPro)
                }
            }

            if isEditing {
                TextField("修改子步骤名称", text: $editingSubName)
                    .font(.system(size: 13.5))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .focused($isEditingSubFocused)
                    .submitLabel(.done)
                    .onSubmit { commitSubEdit(subId: sub.id) }
                    .onChange(of: isEditingSubFocused) { focused in
                        if !focused && editingSubId == sub.id {
                            commitSubEdit(subId: sub.id)
                        }
                    }
            } else {
                Text(sub.name)
                    .font(.system(size: 13.5))
                    .foregroundColor(done ? BotanicalTheme.textHint : BotanicalTheme.textPrimary)
                    .strikethrough(done, color: BotanicalTheme.textHint)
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
                appState.deletePlanWithUndo(id: sub.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)

            Image(systemName: "line.3.horizontal")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint.opacity(0.65))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(BotanicalTheme.surfaceMuted.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .opacity(draggingSubId == sub.id ? 0.55 : 1.0)
    }

    private func submitSubDraft() {
        let trimmed = subDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            isSubInputFocused = false
            return
        }
        SensoryFeedbackService.shared.selection()
        appState.addSubPlan(parentId: livePlan.id, name: trimmed)
        subDraft = ""
        isSubInputFocused = true
        DispatchQueue.main.async {
            isSubInputFocused = true
        }
    }

    private func syncKeyboardState() {
        appState.isInlineKeyboardEditing = isSubInputFocused || isEditingSubFocused || isDetailFieldFocused
    }

    private func dismissAllKeyboards() {
        isSubInputFocused = false
        isEditingSubFocused = false
        isDetailFieldFocused = false
        editingSubId = nil
        appState.isInlineKeyboardEditing = false
    }

    private func closeDetail() {
        dismissAllKeyboards()
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    private func loadDraftsFromPlan() {
        guard !hasLoadedDrafts else { return }
        hasLoadedDrafts = true
        let src = livePlan
        titleDraft = src.name
        notesDraft = src.notes ?? ""
        if let due = src.dueDateMs {
            hasDueDate = true
            dueDateDraft = Date(timeIntervalSince1970: TimeInterval(due) / 1000.0)
        } else {
            hasDueDate = false
        }
        categoryTagDraft = src.categoryTag ?? ""
        priorityLevelDraft = src.priorityLevel
        isMainContradictionDraft = src.isMainContradiction
        isEasyToHandleDraft = src.isEasyToHandle
        if let rem = src.reminderTimeMs {
            hasReminderDraft = true
            reminderTimeDraft = Date(timeIntervalSince1970: TimeInterval(rem) / 1000.0)
        } else {
            hasReminderDraft = false
        }
    }

    private func commitPlanDetails() {
        let dueMs: Int64? = hasDueDate ? Int64(dueDateDraft.timeIntervalSince1970 * 1000) : nil
        let remMs: Int64? = hasReminderDraft ? Int64(reminderTimeDraft.timeIntervalSince1970 * 1000) : nil
        appState.updatePlanFullDetails(
            id: livePlan.id,
            name: titleDraft,
            notes: notesDraft,
            dueDateMs: dueMs,
            categoryTag: categoryTagDraft,
            priorityLevel: priorityLevelDraft,
            isMainContradiction: isMainContradictionDraft,
            isEasyToHandle: isEasyToHandleDraft,
            reminderTimeMs: remMs
        )
    }

    private func dueQuickPill(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            action()
        } label: {
            Text(title)
                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                .foregroundColor(isSelected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(isSelected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var focusTimerCard: some View {
        let mins = focusRemainingSeconds / 60
        let secs = focusRemainingSeconds % 60
        let timeStr = String(format: "%02d:%02d", mins, secs)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("微专注计时", systemImage: "timer")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                HStack(spacing: 6) {
                    focusPresetButton("2 分钟起手", seconds: 120)
                    focusPresetButton("25 分钟", seconds: 1500)
                }
            }

            HStack(spacing: 12) {
                Text(timeStr)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(focusCompletedOnce ? BotanicalTheme.primaryDark : BotanicalTheme.textPrimary)

                if focusCompletedOnce {
                    Text("已专注完成一轮")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }

                Spacer()

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    if focusRemainingSeconds == 0 {
                        focusRemainingSeconds = focusTotalSeconds
                        focusCompletedOnce = false
                    }
                    focusTimerRunning.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: focusTimerRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(focusTimerRunning ? "暂停" : "开始")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                if focusRemainingSeconds != focusTotalSeconds || focusTimerRunning {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        focusTimerRunning = false
                        focusRemainingSeconds = focusTotalSeconds
                        focusCompletedOnce = false
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .frame(width: 32, height: 32)
                            .background(BotanicalTheme.surfaceMuted)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))
    }

    private func focusPresetButton(_ label: String, seconds: Int) -> some View {
        let selected = focusTotalSeconds == seconds
        return Button {
            SensoryFeedbackService.shared.selection()
            focusTimerRunning = false
            focusTotalSeconds = seconds
            focusRemainingSeconds = seconds
            focusCompletedOnce = false
        } label: {
            Text(label)
                .font(.system(size: 11, weight: selected ? .bold : .medium))
                .foregroundColor(selected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(selected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func commitSubEdit(subId: String) {
        let trimmed = editingSubName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            appState.updatePlanName(id: subId, newName: trimmed)
            SensoryFeedbackService.shared.lightTap()
        }
        editingSubId = nil
        isEditingSubFocused = false
    }

    private func stepRow(step: String) -> some View {
        let normalized = step.trimmingCharacters(in: .whitespacesAndNewlines)
        let alreadyExistsInPlan = directSubs.contains {
            $0.name.trimmingCharacters(in: .whitespacesAndNewlines) == normalized
        }
        let added = addedSteps.contains(step) || alreadyExistsInPlan
        return HStack(spacing: 10) {
            Text(step)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            Button {
                guard !added else { return }
                appState.addSubPlan(parentId: livePlan.id, name: step)
                addedSteps.insert(step)
                SensoryFeedbackService.shared.lightTap()
            } label: {
                Text(added ? "已添加" : "+ 添加")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(added ? BotanicalTheme.textHint : BotanicalTheme.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(added ? BotanicalTheme.surfaceMuted : BotanicalTheme.primary)
                    .clipShape(Capsule())
            }
            .disabled(added)
        }
        .padding(11)
        .background(BotanicalTheme.surfaceMuted.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    private func loadDiagnosis() {
        guard proStore.isPro else {
            isLoading = false
            errorMessage = "AI 深度剖析为微步 Pro 会员专属，升级后配合「设置 → 自定义 AI 接口」即可使用"
            showProPaywall = true
            return
        }
        guard appState.isAiApiConfigured else {
            isLoading = false
            errorMessage = "尚未配置 AI 接口，请前往「设置 → AI 与温柔陪伴」填入 API Key"
            showApiConfigAlert = true
            return
        }
        isLoading = true
        errorMessage = nil
        Task {
            do {
                let res = try await appState.analyzeSinglePlan(planId: livePlan.id)
                await MainActor.run {
                    diagnosis = res
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isLoading = false
                }
            }
        }
    }
}
