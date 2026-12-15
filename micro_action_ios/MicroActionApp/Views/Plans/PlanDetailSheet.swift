import SwiftUI
import UniformTypeIdentifiers

/// 愿望专注管理与详情页（生命六要素 / 初心火种 / 2分钟试水温闭环 / 常温降档器 / 时光胶囊 / 一键转微习惯 / AI深度剖析）
struct PlanDetailSheet: View {
    let plan: PlanItem
    var onClose: (() -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @Environment(\.dismiss) private var dismiss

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
    @State private var isSubReordering: Bool = false

    // 待办完整属性编辑状态
    @State private var titleDraft: String = ""
    @State private var notesDraft: String = ""
    @State private var originSparkDraft: String = ""
    @State private var dewdropSizeDraft: PlanDewdropSize? = nil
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

    // 微专注倒计时 & 2 分钟试水温闭环
    @State private var focusTotalSeconds: Int = 120
    @State private var focusRemainingSeconds: Int = 120
    @State private var focusTimerRunning: Bool = false
    @State private var focusCompletedOnce: Bool = false
    @State private var isWarmupTrialMode: Bool = false
    @State private var showWarmupSettleSheet: Bool = false
    @State private var showQuickGreenhouseInput: Bool = false
    @State private var quickGreenhouseDraft: String = ""
    @State private var quickGreenhouseTip: String? = nil

    // 常温降档器
    @State private var showWarmthDowngradeSheet: Bool = false
    @State private var downgradeDraft: String = ""
    @State private var isLoadingAiDowngrade: Bool = false
    @State private var aiDowngradeSuggestions: [String] = []
    @State private var aiDowngradeError: String? = nil

    // 时光胶囊回访
    @State private var showResurfaceCustomPicker: Bool = false
    @State private var customResurfaceDate: Date = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
    @State private var detailToast: String? = nil

    // 一键转为微习惯与排障
    @State private var showConvertHabitSheet: Bool = false
    @State private var habitStarterDraft: String = ""
    @State private var showPAMTroubleshoot: Bool = false

    private var livePlan: PlanItem {
        appState.plans.first(where: { $0.id == plan.id }) ?? plan
    }

    private var directSubs: [PlanItem] {
        appState.directSubPlans(of: plan.id)
    }

    private var staleDays: Int {
        appState.staleDays(for: livePlan)
    }

    private var localFriction: CompanionPlanFriction {
        GentleCompanionEngine.evaluatePlanFriction(
            plan: livePlan,
            directSubs: directSubs
        )
    }

    var body: some View {
        Group {
            if let onClose {
                VStack(spacing: 0) {
                    inlineTopBar {
                        closeDetail()
                    }
                    detailScrollBody
                }
                .background(BotanicalTheme.canvas.ignoresSafeArea())
                .edgeSwipeToDismiss {
                    closeDetail()
                }
            } else {
                NavigationStack {
                    detailScrollBody
                        .background(BotanicalTheme.canvas.ignoresSafeArea())
                        .navigationTitle("专注详情")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("完成") { closeDetail() }
                                    .foregroundColor(BotanicalTheme.primary)
                            }
                        }
                }
            }
        }
        .overlay(alignment: .top) {
            if let detailToast {
                Text(detailToast)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(BotanicalTheme.primaryDark.opacity(0.95))
                    .clipShape(Capsule())
                    .padding(.top, 56)
                    .transition(.opacity)
            }
        }
        .alert("尚未配置 AI 接口", isPresented: $showApiConfigAlert) {
            Button("去配置 API") { showSettingsSheet = true }
            Button("稍后再说", role: .cancel) {}
        } message: {
            Text("该功能需要调用 AI 模型，请前往「设置 → AI 与温柔陪伴」填入个人 API Key 后再使用。")
        }
        .sheet(isPresented: $showSettingsSheet) {
            SettingsSheet(initialSection: .customAi)
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
        .sheet(isPresented: $showProPaywall) {
            ProPaywallSheet(context: .aiPlanAnalysis)
        }
        .sheet(isPresented: $showWarmupSettleSheet) {
            warmupTrialSettleSheet
                .presentationDetents([.height(320)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showWarmthDowngradeSheet) {
            warmthDowngradeSheet
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showConvertHabitSheet) {
            convertToHabitSheet
                .presentationDetents([.height(320)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showPAMTroubleshoot) {
            PAMTroubleshootSheet(target: .plan(planId: livePlan.id))
        }
        .onAppear {
            loadDraftsFromPlan()
        }
        .onDisappear {
            focusTimerRunning = false
            appState.isInlineKeyboardEditing = false
        }
        .onChange(of: isSubInputFocused) { _ in
            syncKeyboardState()
        }
        .onChange(of: isEditingSubFocused) { _ in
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
                    if isWarmupTrialMode {
                        showWarmupSettleSheet = true
                    }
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

            Text("专注详情")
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
            LazyVStack(alignment: .leading, spacing: 16) {
                // 0. 初心火种温柔明信片（仅当静置 >= 5 天且用户填写过初心时展示，绝不伪造）
                if staleDays >= 5,
                   let spark = livePlan.originSpark?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !spark.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 12))
                                .foregroundColor(BotanicalTheme.warmInk)
                            Text("静置了 \(staleDays) 天 · 看看当初的火种")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(BotanicalTheme.warmInk)
                        }
                        Text("“\(spark)”")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 1))
                }

                // 1. 目标事项编辑 + 生命六要素 + 露珠体量 + 初心火种 + 排期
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

                    if let orig = livePlan.originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !orig.isEmpty, orig != livePlan.name {
                        Text("原热血版：\(orig)")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textHint)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    TextField("此刻为什么想做？（选填 1 句，没劲时看）", text: $originSparkDraft)
                        .font(.system(size: 13))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .focused($isDetailFieldFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            commitPlanDetails()
                            isDetailFieldFocused = false
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.warmBg.opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    TextField("补充细节或备忘…", text: $notesDraft, axis: .vertical)
                        .font(.system(size: 13))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(2...6)
                        .focused($isDetailFieldFocused)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.surfaceMuted.opacity(0.72))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    // 生命六要素专行
                    VStack(alignment: .leading, spacing: 7) {
                        Text("生命六要素")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)

                        HStack(spacing: 5) {
                            ForEach(LifeSixElement.allCases) { elem in
                                let selected = categoryTagDraft == elem.rawValue
                                let accent = Color(hex: elem.accentHex)
                                Button {
                                    SensoryFeedbackService.shared.selection()
                                    categoryTagDraft = selected ? "" : elem.rawValue
                                    commitPlanDetails()
                                } label: {
                                    HStack(spacing: 3) {
                                        Image(systemName: elem.iconName)
                                            .font(.system(size: 10, weight: .semibold))
                                        Text(elem.rawValue)
                                            .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                    }
                                    .foregroundColor(selected ? accent : BotanicalTheme.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(selected ? accent.opacity(0.15) : BotanicalTheme.surfaceMuted)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        HStack(spacing: 6) {
                            Image(systemName: "tag")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                            TextField("或输入自定义标签", text: $categoryTagDraft)
                                .font(.system(size: 12.5))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .focused($isDetailFieldFocused)
                                .submitLabel(.done)
                                .onSubmit {
                                    commitPlanDetails()
                                    isDetailFieldFocused = false
                                }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(BotanicalTheme.surfaceMuted.opacity(0.5))
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }

                    // 露珠体量（可选）
                    HStack(spacing: 6) {
                        Text("露珠体量")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        ForEach(PlanDewdropSize.allCases) { size in
                            let selected = dewdropSizeDraft == size
                            Button {
                                SensoryFeedbackService.shared.selection()
                                dewdropSizeDraft = selected ? nil : size
                                commitPlanDetails()
                            } label: {
                                Text(size.label)
                                    .font(.system(size: 11, weight: selected ? .bold : .medium))
                                    .foregroundColor(selected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(selected ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // 排期快捷胶囊 + 日期选择
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                            Text("外部死线")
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

                    // 优先级 4 档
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

                // 1.5 微专注倒计时 + 2 分钟试水温闭环 + 冒出新念头丢进温室
                focusTimerCard

                // 2. 动机保鲜转换卡（常温降档器 + 时光胶囊回访 + 转为微习惯）
                motivationPreservationCard

                // 3. 手写子步骤置顶连录与长按拖拽排序清单（无本地模板拆步）
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("子步骤（\(directSubs.count) 步）")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Spacer()
                        if directSubs.count > 1 {
                            Button {
                                SensoryFeedbackService.shared.selection()
                                withAnimation(.easeOut(duration: 0.2)) {
                                    isSubReordering.toggle()
                                }
                            } label: {
                                Text(isSubReordering ? "完成排序" : "调整排序")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)

                        TextField("手写加一步小动作...", text: $subDraft)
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
                        Text("点上方自己写下最轻的第一步")
                            .font(.system(size: 12.5))
                            .foregroundColor(BotanicalTheme.textHint)
                            .padding(.vertical, 4)
                    } else {
                        LazyVStack(spacing: 6) {
                            ForEach(directSubs) { sub in
                                if isSubReordering {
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
                                } else {
                                    detailSubRow(sub)
                                }
                            }
                        }
                    }
                }
                .padding(16)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))

                // 4. Pro AI 深度剖析卡片（严格按需，未配 Key 如实提示配置）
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
                        Text(appState.isAiApiConfigured ? "点击上方按需调用个人 AI 接口剖析卡点" : "未配置个人 AI Key 时可随时手写子步骤；配置后可按需深度剖析")
                            .font(.system(size: 12.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }
                .padding(16)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))

                // 5. 主动放下 / 冬眠留白 / 删除愿望
                VStack(spacing: 10) {
                    if livePlan.status == .ongoing {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            Task { @MainActor in
                                await appState.releasePlanMindfully(id: livePlan.id, celebrate: true)
                                closeDetail()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "seal.fill")
                                    .font(.system(size: 13))
                                Text("主动放下 · 盖章告别")
                                    .font(.system(size: 13.5, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.warmInk)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(BotanicalTheme.warmBg)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                    }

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
                            Label(livePlan.status == .archived ? "唤醒回温室" : "收进冬眠留白匣", systemImage: "archivebox")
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
            }
            .padding(18)
            .padding(.bottom, 30)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - 动机保鲜 6 套机制交互卡片（常温降档 / 时光胶囊 / 一键转微习惯）

    private var motivationPreservationCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("给它换个更舒服的相处方式")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            // 1. 常温降档器
            Button {
                SensoryFeedbackService.shared.lightTap()
                downgradeDraft = livePlan.name
                aiDowngradeSuggestions = []
                aiDowngradeError = nil
                showWarmthDowngradeSheet = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "thermometer.medium")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .frame(width: 32, height: 32)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("换成常温迷你版")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("把当初热血时写太重的愿望，改成 35°C 也能轻松完成的版本")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .padding(10)
                .background(BotanicalTheme.surfaceMuted.opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)

            // 1.5 15 秒 P→A→M 排障树
            Button {
                SensoryFeedbackService.shared.lightTap()
                showPAMTroubleshoot = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "wrench.and.screwdriver")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(BotanicalTheme.anchorAccent)
                        .frame(width: 32, height: 32)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("15 秒 P→A→M 排障诊断")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("顺着提示、能力链 5 要素和意愿查清卡点，不怪自己")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .padding(10)
                .background(BotanicalTheme.surfaceMuted.opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)

            // 2. 时光胶囊回访日
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    Text("时光胶囊：先睡一会儿，改天再敲我")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                }

                HStack(spacing: 7) {
                    resurfacePill("下周末", days: nextWeekendDaysOffset())
                    resurfacePill("两周后", days: 14)
                    resurfacePill("下个月", days: 30)
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) {
                            showResurfaceCustomPicker.toggle()
                        }
                    } label: {
                        Text("自定义")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if showResurfaceCustomPicker {
                    HStack {
                        DatePicker("回访日期", selection: $customResurfaceDate, in: Date()..., displayedComponents: .date)
                            .font(.system(size: 12))
                        Button("沉睡") {
                            let ms = Int64(Calendar.current.startOfDay(for: customResurfaceDate).timeIntervalSince1970 * 1000) + 9 * 3_600_000
                            appState.snoozePlanResurface(planId: livePlan.id, resurfaceAtMs: ms)
                            showResurfaceCustomPicker = false
                            showDetailToast("已放入时光胶囊，到点会轻轻敲你")
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(BotanicalTheme.primary)
                        .clipShape(Capsule())
                    }
                    .padding(.top, 4)
                }
            }
            .padding(10)
            .background(BotanicalTheme.surfaceMuted.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            // 3. 一键转为微习惯
            if livePlan.status == .ongoing {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    habitStarterDraft = ""
                    showConvertHabitSheet = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.triangle.2.circlepath.circle")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(BotanicalTheme.secondaryDark)
                            .frame(width: 32, height: 32)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("转为微习惯（1 分钟也能打卡）")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                            Text("适合长期想保持的小事，不再积压在愿望清单")
                                .font(.system(size: 11.5))
                                .foregroundColor(BotanicalTheme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textHint)
                    }
                    .padding(10)
                    .background(BotanicalTheme.surfaceMuted.opacity(0.7))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))
    }

    private func resurfacePill(_ label: String, days: Int) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            let targetDate = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
            let ms = Int64(Calendar.current.startOfDay(for: targetDate).timeIntervalSince1970 * 1000) + 9 * 3_600_000
            appState.snoozePlanResurface(planId: livePlan.id, resurfaceAtMs: ms)
            showDetailToast("已放入时光胶囊，\(label)再轻轻敲你")
        } label: {
            Text(label)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func nextWeekendDaysOffset() -> Int {
        let wd = Calendar.current.component(.weekday, from: Date())
        let diff = (7 - wd + 7) % 7
        return diff == 0 ? 7 : diff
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
                guardAgainstScrollTap: true,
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
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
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

            if isSubReordering {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint.opacity(0.65))
            }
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
        commitPlanDetails()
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
        originSparkDraft = src.originSpark ?? ""
        dewdropSizeDraft = src.dewdropSize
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
            reminderTimeMs: remMs,
            dewdropSize: dewdropSizeDraft,
            originSpark: originSparkDraft,
            updateOptionalBuild7Fields: true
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

    // MARK: - 微专注倒计时 & 2 分钟试水温闭环 & 专注丢温室

    private var focusTimerCard: some View {
        let mins = focusRemainingSeconds / 60
        let secs = focusRemainingSeconds % 60
        let timeStr = String(format: "%02d:%02d", mins, secs)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(isWarmupTrialMode ? "2 分钟试水温" : "微专注计时", systemImage: "timer")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                HStack(spacing: 6) {
                    focusPresetButton("2 分钟起手", seconds: 120, warmup: false)
                    focusPresetButton("25 分钟", seconds: 1500, warmup: false)
                }
            }

            if isWarmupTrialMode {
                Text("只试 2 分钟水温 · 倒计时结束立刻可以停，绝不强迫继续")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }

            HStack(spacing: 12) {
                Text(timeStr)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(focusCompletedOnce ? BotanicalTheme.primaryDark : BotanicalTheme.textPrimary)

                if focusCompletedOnce {
                    Text(isWarmupTrialMode ? "试完水温啦" : "已专注完成一轮")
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

            // 没劲？只试 2 分钟水温入口 / 结算入口
            HStack(spacing: 8) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    isWarmupTrialMode = true
                    focusTotalSeconds = 120
                    focusRemainingSeconds = 120
                    focusCompletedOnce = false
                    focusTimerRunning = true
                } label: {
                    Label("没劲？只试 2 分钟水温", systemImage: "drop.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.7))
                }
                .buttonStyle(.plain)

                if isWarmupTrialMode {
                    Button {
                        focusTimerRunning = false
                        showWarmupSettleSheet = true
                    } label: {
                        Text("试完结算")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                Spacer()
            }

            // 专注态丢温室入口（0 打断倒计时、0 切屏）
            Divider().opacity(0.45)

            if showQuickGreenhouseInput {
                HStack(spacing: 8) {
                    TextField("冒出的新念头，回车丢进灵感温室…", text: $quickGreenhouseDraft)
                        .font(.system(size: 12.5))
                        .submitLabel(.done)
                        .onSubmit {
                            commitQuickGreenhouse()
                        }
                    Button("丢入") {
                        commitQuickGreenhouse()
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showQuickGreenhouseInput = true
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "leaf.circle")
                            .font(.system(size: 12))
                        Text(quickGreenhouseTip ?? "冒出新念头？丢进温室（不打断当前计时）")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))
    }

    private func commitQuickGreenhouse() {
        let trimmed = quickGreenhouseDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showQuickGreenhouseInput = false
            return
        }
        _ = appState.addPlan(name: trimmed, deskDateKey: nil)
        quickGreenhouseDraft = ""
        showQuickGreenhouseInput = false
        quickGreenhouseTip = "已安心丢进温室「\(trimmed)」"
        SensoryFeedbackService.shared.lightTap()
    }

    private func focusPresetButton(_ label: String, seconds: Int, warmup: Bool) -> some View {
        let selected = focusTotalSeconds == seconds && isWarmupTrialMode == warmup
        return Button {
            SensoryFeedbackService.shared.selection()
            isWarmupTrialMode = warmup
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

    // MARK: - 2 分钟试水温二选一结算 Sheet

    private var warmupTrialSettleSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("2 分钟试水温结束啦")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)

            Text("无论动起来了还是确认此刻真没劲，这两分钟都值得给自己盖一枚印章。")
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)

            Button {
                SensoryFeedbackService.shared.lightTap()
                showWarmupSettleSheet = false
                isWarmupTrialMode = false
                Task { @MainActor in
                    await appState.recordWarmupTrialResult(planId: livePlan.id, keptGoing: true)
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                    Text("动手后其实还行 · 盖破冰启动章")
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(BotanicalTheme.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button {
                SensoryFeedbackService.shared.lightTap()
                showWarmupSettleSheet = false
                isWarmupTrialMode = false
                Task { @MainActor in
                    await appState.recordWarmupTrialResult(planId: livePlan.id, keptGoing: false)
                    closeDetail()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "seal.fill")
                    Text("试完确实提不起劲 · 盖清醒试错章并收进冬眠匣")
                }
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(BotanicalTheme.warmBg)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
        .padding(20)
        .liquidSheetCanvasBackground()
    }

    // MARK: - 常温降档器 Sheet

    private var warmthDowngradeSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("保留当初的初心，把当前版本降到今天常温（35°C）也能顺手完成的体量。")
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textSecondary)

                TextField("写一个更轻的常温迷你版…", text: $downgradeDraft)
                    .font(.system(size: 15, weight: .medium))
                    .padding(12)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                if appState.isAiApiConfigured {
                    Button {
                        isLoadingAiDowngrade = true
                        aiDowngradeError = nil
                        Task {
                            do {
                                let res = try await appState.requestAiWarmthDowngrade(planId: livePlan.id)
                                await MainActor.run {
                                    aiDowngradeSuggestions = res
                                    isLoadingAiDowngrade = false
                                }
                            } catch {
                                await MainActor.run {
                                    aiDowngradeError = error.localizedDescription
                                    isLoadingAiDowngrade = false
                                }
                            }
                        }
                    } label: {
                        Label(isLoadingAiDowngrade ? "AI 构思中…" : "让个人 AI 帮我想 3 个常温迷你版", systemImage: "lightbulb")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoadingAiDowngrade)
                }

                if let err = aiDowngradeError {
                    Text(err)
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.danger)
                }

                ForEach(aiDowngradeSuggestions, id: \.self) { option in
                    Button {
                        downgradeDraft = option
                    } label: {
                        HStack {
                            Text(option)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundColor(BotanicalTheme.textPrimary)
                            Spacer()
                            Text("填入")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.primary)
                        }
                        .padding(11)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    let clean = downgradeDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !clean.isEmpty else { return }
                    appState.applyWarmthDowngrade(planId: livePlan.id, newMiniName: clean)
                    titleDraft = clean
                    showWarmthDowngradeSheet = false
                    showDetailToast("已换成常温迷你版")
                } label: {
                    Text("确认换成常温迷你版")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }
                .disabled(downgradeDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()
            }
            .padding(18)
            .liquidSheetCanvasBackground()
            .navigationTitle("常温降档器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { showWarmthDowngradeSheet = false }
                }
            }
        }
    }

    // MARK: - 一键转为微习惯 Sheet

    private var convertToHabitSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("将「\(livePlan.name)」转为日常微习惯，并把原愿望温柔收纳归档。")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textSecondary)

                TextField("1 分钟轻松起手动作（选填）…", text: $habitStarterDraft)
                    .font(.system(size: 14))
                    .padding(12)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button {
                    if let created = appState.convertPlanToHabit(planId: livePlan.id, starterStep: habitStarterDraft) {
                        appState.pendingLocateHabitId = created.id
                        showConvertHabitSheet = false
                        closeDetail()
                    }
                } label: {
                    Text("确认转为微习惯")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }

                Spacer()
            }
            .padding(18)
            .liquidSheetCanvasBackground()
            .navigationTitle("转为微习惯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { showConvertHabitSheet = false }
                }
            }
        }
    }

    private func showDetailToast(_ msg: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            detailToast = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if detailToast == msg {
                withAnimation(.easeIn(duration: 0.2)) {
                    detailToast = nil
                }
            }
        }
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
