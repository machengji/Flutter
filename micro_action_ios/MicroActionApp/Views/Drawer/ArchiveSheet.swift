import SwiftUI

/// 已归档任务收纳与恢复视图（接入 1B+ 空态棉布静物图 CanopyEmptyArchive）
struct ArchiveSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if appState.archivedPlans.isEmpty {
                    VStack(spacing: 14) {
                        Image("CanopyEmptyArchive")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 96, height: 96)
                        Text("暂无已归档任务")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("暂时不想推进的愿望可以先收纳在这里，留给状态轻盈的时候。")
                            .font(.system(size: 13))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(BotanicalTheme.canvas.ignoresSafeArea())
                } else {
                    List {
                        ForEach(appState.archivedPlans) { plan in
                            HStack {
                                Text(plan.name)
                                    .font(.system(size: 15))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                Spacer()
                                Button("恢复") {
                                    appState.restoreArchivedPlan(id: plan.id)
                                }
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(BotanicalTheme.primary)
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    appState.deletePlan(id: plan.id)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("已归档任务")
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
