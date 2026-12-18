import SwiftUI

/// 冬眠留白匣：收纳主动放下的愿望与暂歇愿望（统一级联唤醒 / 摆上今日桌 / 彻底删除）
struct ArchiveSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var archiveToast: String? = nil
    @State private var gateTargetPlan: PlanItem? = nil
    @State private var pendingDeletePlan: PlanItem? = nil

    private var topLevelArchivedPlans: [PlanItem] {
        appState.archivedPlans.filter { $0.parentId == nil }
    }

    var body: some View {
        NavigationStack {
            Group {
                if topLevelArchivedPlans.isEmpty {
                    VStack(spacing: 14) {
                        Image("CanopyEmptyArchive")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 96, height: 96)
                        Text("冬眠留白匣空空的")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("暂时不想推进或主动选择放下的愿望，都会安安静静留在这里，不扣分也不催促。")
                            .font(.system(size: 13))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(BotanicalTheme.canvas.ignoresSafeArea())
                } else {
                    List {
                        ForEach(topLevelArchivedPlans) { plan in
                            let childCount = appState.allDescendantIds(of: plan.id, includeArchived: true).count
                            VStack(alignment: .leading, spacing: 7) {
                                HStack(alignment: .top, spacing: 8) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(plan.name)
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.textPrimary)
                                            .fixedSize(horizontal: false, vertical: true)

                                        HStack(spacing: 6) {
                                            Text(plan.droppedAtMs != nil ? "已主动放下" : "冬眠留白中")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(plan.droppedAtMs != nil ? BotanicalTheme.warmInk : BotanicalTheme.textSecondary)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(plan.droppedAtMs != nil ? BotanicalTheme.warmBg : BotanicalTheme.surfaceMuted)
                                                .clipShape(Capsule())

                                            if childCount > 0 {
                                                Text("含 \(childCount) 个子步")
                                                    .font(.system(size: 11))
                                                    .foregroundColor(BotanicalTheme.textHint)
                                            }
                                        }
                                    }
                                    Spacer()
                                }

                                if let dropNote = plan.dropNote?.trimmingCharacters(in: .whitespacesAndNewlines),
                                   !dropNote.isEmpty {
                                    Text("告别便签：\(dropNote)")
                                        .font(.system(size: 12))
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                }

                                HStack(spacing: 8) {
                                    Button("唤醒回温室") {
                                        SensoryFeedbackService.shared.lightTap()
                                        appState.restoreArchivedPlan(id: plan.id, putOnTodayDesk: false)
                                    }
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(BotanicalTheme.primarySoft)
                                    .clipShape(Capsule())
                                    .buttonStyle(CardPressButtonStyle())

                                    Button("摆今日桌") {
                                        SensoryFeedbackService.shared.lightTap()
                                        _ = appState.restoreArchivedPlan(id: plan.id, putOnTodayDesk: false)
                                        let res = appState.placePlanOnTodayDesk(id: plan.id)
                                        handleArchivePlacement(res, planName: plan.name)
                                    }
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(BotanicalTheme.warmInk)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(BotanicalTheme.warmBg)
                                    .clipShape(Capsule())
                                    .buttonStyle(CardPressButtonStyle())

                                    Spacer()

                                    Button(role: .destructive) {
                                        SensoryFeedbackService.shared.lightTap()
                                        pendingDeletePlan = plan
                                    } label: {
                                        Text("彻底删除")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.danger)
                                            .frame(minHeight: 32)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.top, 2)
                            }
                            .padding(.vertical, 4)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    SensoryFeedbackService.shared.lightTap()
                                    pendingDeletePlan = plan
                                } label: {
                                    Label("彻底删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("冬眠留白匣")
            .navigationBarTitleDisplayMode(.inline)
            .overlay(alignment: .top) {
                if let toast = archiveToast {
                    Text(toast)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.primaryDark.opacity(0.94))
                        .clipShape(Capsule())
                        .padding(.top, 10)
                        .transition(.opacity)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.primary)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
                }
            }
            .confirmationDialog(
                "确认彻底删除这条愿望？",
                isPresented: Binding(
                    get: { pendingDeletePlan != nil },
                    set: { if !$0 { pendingDeletePlan = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let plan = pendingDeletePlan {
                    Button("彻底删除", role: .destructive) {
                        SensoryFeedbackService.shared.lightTap()
                        appState.deletePlan(id: plan.id)
                        pendingDeletePlan = nil
                    }
                }
                Button("先留着", role: .cancel) {
                    pendingDeletePlan = nil
                }
            } message: {
                if let plan = pendingDeletePlan {
                    Text("「\(plan.name)」及其子步骤将被永久移除，无法恢复。")
                }
            }
            .sheet(item: $gateTargetPlan) { gatePlan in
                TodayDeskStarterGateSheet(
                    plan: gatePlan,
                    targetDeskLabel: "今日小木盘",
                    onSubmitStarterStep: { step in
                        let res = appState.prepareAndPlacePlanOnTodayDesk(parentId: gatePlan.id, starterStepName: step)
                        handleArchivePlacement(res, planName: gatePlan.name)
                    },
                    onMarkTinyDirect: {
                        let res = appState.markTinyAndPlacePlanOnTodayDesk(id: gatePlan.id)
                        handleArchivePlacement(res, planName: gatePlan.name)
                    },
                    onCancel: {
                        showArchiveToast("已唤醒「\(gatePlan.name)」回灵感温室")
                    }
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private func handleArchivePlacement(_ res: AppState.DeskPlacementResult, planName: String) {
        switch res {
        case .placed, .alreadyOnDesk:
            showArchiveToast("已唤醒并摆上今日小木盘")
        case .needsStarterStep(let target):
            gateTargetPlan = target
        case .deskFull(_, let cap):
            showArchiveToast("今日小木盘已满 \(cap) 槽位，已先唤醒「\(planName)」回灵感温室")
        }
    }

    private func showArchiveToast(_ msg: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            archiveToast = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if archiveToast == msg {
                withAnimation(.easeIn(duration: 0.2)) {
                    archiveToast = nil
                }
            }
        }
    }
}
