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
                // 1. 目标事项 + 起步阻力评估卡
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("目标事项")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        Text("起步阻力 \(localFriction.score) / 10")
                            .font(.system(size: 12.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(localFriction.score >= 7 ? BotanicalTheme.signal : BotanicalTheme.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(localFriction.score >= 7 ? BotanicalTheme.signalSoft : BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }

                    Text(livePlan.name)
                        .font(.system(size: 19, weight: .heavy))
                        .foregroundColor(BotanicalTheme.textPrimary)

                    Text(localFriction.reason)
                        .font(.system(size: 13))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineSpacing(3.5)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))

                // 2. 子步骤置顶连录与长按拖拽排序清单
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("子步骤清单（\(directSubs.count) 步）")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Spacer()
                        if directSubs.count > 1 {
                            Text("长按行可拖拽调序")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(BotanicalTheme.textHint)
                        }
                    }

                    // 置顶连录输入条
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primary)

                        TextField("加一个小到 30 秒能开始的微步，回车置顶", text: $subDraft)
                            .font(.system(size: 13.5))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .focused($isSubInputFocused)
                            .submitLabel(.return)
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
                        Text("还没有拆出微步，可以从上方输入或用下方「30 秒起手」一键拆解。")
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

                // 3. 3 档无压力本地拆小步
                VStack(alignment: .leading, spacing: 12) {
                    Text("把这一步再拆小一点（3 档无压力起手）")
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
                        Text("如需更贴合你个人语境的拆解建议，可按需调用已配置的个人 AI 接口深度剖析。")
                            .font(.system(size: 12.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }
                .padding(16)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))
            }
            .padding(18)
            .padding(.bottom, 30)
        }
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
                appState.deletePlan(id: sub.id)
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
