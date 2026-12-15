import SwiftUI

/// 第二批：习惯温和生长（保留老保底版） & 同锚点串联繁殖弹窗
struct HabitGentleGrowthSheet: View {
    let habit: HabitItem

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var modeIndex: Int = 0
    @State private var grownTitle: String = ""
    @State private var grownStarter: String = ""
    @State private var chainedTitle: String = ""
    @State private var chainedStarter: String = ""
    @State private var chainedCelebration: String = ""
    @State private var feedbackText: String? = nil

    private var liveHabit: HabitItem {
        appState.habits.first(where: { $0.id == habit.id }) ?? habit
    }

    private var suggestion: HabitGrowthSuggestion? {
        appState.habitGrowthSuggestion(for: liveHabit.id)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    introBanner
                    modePicker

                    if modeIndex == 0 {
                        gentleGrowthSection
                    } else {
                        chainSproutSection
                    }

                    if let feedbackText {
                        Text(feedbackText)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                    }
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("温和生长与繁殖")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("收起") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear {
                grownTitle = liveHabit.name
                grownStarter = liveHabit.trimmedStarterStep ?? ""
            }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }

    private var introBanner: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("「\(liveHabit.name)」已真实陪伴你 \(liveHabit.totalDays) 次啦")
                .font(.system(size: 15.5, weight: .heavy))
                .foregroundColor(BotanicalTheme.primaryDark)
            Text(suggestion?.suggestedNextTierExample ?? "先留住最初的 30 秒保底版，状态好时才顺势多长出一点点。")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var modePicker: some View {
        Picker("进化方式", selection: $modeIndex) {
            Text("温和加一点（留保底）").tag(0)
            Text("同锚点串联繁殖").tag(1)
        }
        .pickerStyle(.segmented)
    }

    private var gentleGrowthSection: some View {
        let baselineLabel = liveHabit.trimmedGentleBaselineStep ?? liveHabit.trimmedStarterStep ?? liveHabit.name
        return VStack(alignment: .leading, spacing: 11) {
            Text("保底微步「\(baselineLabel)」会被永久存为「累时保底版」，低电量那几天照旧算圆满。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)

            TextField("略微生长一点的新名字（如：阅读 5 页）", text: $grownTitle)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            TextField("微进阶起手动作（如：翻开读完 2 页）", text: $grownStarter)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button("保存温和生长版本") {
                SensoryFeedbackService.shared.microStepComplete()
                if appState.growHabitGently(
                    habitId: habit.id,
                    grownTitle: grownTitle,
                    grownStarterStep: grownStarter
                ) {
                    feedbackText = "已完成温和生长，并留存了你的保底版本"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { dismiss() }
                }
            }
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(BotanicalTheme.onPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(BotanicalTheme.primary)
            .clipShape(Capsule())
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .disabled(grownTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 6)
    }

    private var chainSproutSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(suggestion?.suggestedChainExample ?? "在同一个稳固生活锚点之后，紧接着串一颗 30 秒新习惯。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)

            TextField("新串联微习惯名称（如：伸懒腰 10 秒）", text: $chainedTitle)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            TextField("30 秒起步微步（如：双臂举高深吸一口气）", text: $chainedStarter)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            TextField("做完瞬间庆祝动作 C（选填）", text: $chainedCelebration)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button("挂到同锚点 · 长出新芽") {
                SensoryFeedbackService.shared.microStepComplete()
                if appState.sproutChainedHabit(
                    afterHabitId: habit.id,
                    newName: chainedTitle,
                    starterStep: chainedStarter,
                    celebrationCue: chainedCelebration
                ) != nil {
                    feedbackText = "已在同锚点后长出新习惯「\(chainedTitle)」"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { dismiss() }
                }
            }
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(BotanicalTheme.onPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(BotanicalTheme.secondary)
            .clipShape(Capsule())
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .disabled(chainedTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.gold, interactive: false, shadowRadius: 6)
    }
}
