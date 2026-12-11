import SwiftUI

/// 愿望拆小步与阻力剖析视图（内置 3 档无压力本地即时拆小步 + 真实起步阻力分评估 + Pro AI 深度剖析）
struct PlanDetailSheet: View {
    let plan: PlanItem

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

    private var localFriction: CompanionPlanFriction {
        GentleCompanionEngine.evaluatePlanFriction(
            plan: plan,
            directSubs: appState.directSubPlans(of: plan.id)
        )
    }

    private var localSuggestedSteps: [String] {
        GentleCompanionEngine.generateMicroBreakdownSteps(planName: plan.name, level: selectedLevel)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 目标事项 + 真实起步阻力评估卡（纯本地确定性计算，零等待）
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
                                .background((localFriction.score >= 7 ? BotanicalTheme.signalSoft : BotanicalTheme.primarySoft))
                                .clipShape(Capsule())
                        }

                        Text(plan.name)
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

                    // 3 档无压力本地拆小步（无需联网，立刻降门槛）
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

                    // Pro AI 深度剖析卡片（按需触发，不阻断本地拆步）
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
                .padding(20)
            }
            .background(BotanicalTheme.canvas.ignoresSafeArea())
            .navigationTitle("拆小一步 · 阻力剖析")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
            .alert("尚未配置 AI 接口", isPresented: $showApiConfigAlert) {
                Button("去配置 API") { showSettingsSheet = true }
                Button("稍后再说", role: .cancel) {}
            } message: {
                Text("AI 深度剖析需要配置个人 API Key，请前往「设置 → 自定义 AI 接口」填写后再使用。")
            }
            .sheet(isPresented: $showSettingsSheet) {
                SettingsSheet()
                    .liquidGlassSheet(detents: [.large], cornerRadius: 34)
            }
            .sheet(isPresented: $showProPaywall) {
                ProPaywallSheet(context: .aiPlanAnalysis)
            }
        }
    }

    private func stepRow(step: String) -> some View {
        let normalized = step.trimmingCharacters(in: .whitespacesAndNewlines)
        let alreadyExistsInPlan = appState.directSubPlans(of: plan.id).contains {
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
                appState.addSubPlan(parentId: plan.id, name: step)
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
            errorMessage = "尚未配置 AI 接口，请前往「设置 → 自定义 AI 接口」填入 API Key"
            showApiConfigAlert = true
            return
        }
        isLoading = true
        errorMessage = nil
        Task {
            do {
                let res = try await appState.analyzeSinglePlan(planId: plan.id)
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
