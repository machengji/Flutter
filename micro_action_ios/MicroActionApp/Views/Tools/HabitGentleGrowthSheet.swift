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
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .navigationTitle("习惯加一点")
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
            Text("「\(liveHabit.name)」已打卡 \(liveHabit.totalDays) 次")
                .font(.system(size: 15.5, weight: .heavy))
                .foregroundColor(BotanicalTheme.primaryDark)
            Text("原小步会保留，累了做保底版就行")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var modePicker: some View {
        Picker("方式", selection: $modeIndex) {
            Text("加一点点").tag(0)
            Text("再串一个").tag(1)
        }
        .pickerStyle(.segmented)
    }

    private var gentleGrowthSection: some View {
        let baselineLabel = liveHabit.trimmedGentleBaselineStep ?? liveHabit.trimmedStarterStep ?? liveHabit.name
        return VStack(alignment: .leading, spacing: 11) {
            Text("原「\(baselineLabel)」会保留，累的时候做它就行。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)

            TextField("新版本名字（如：阅读 5 页）", text: $grownTitle)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            TextField("起步动作（如：翻开读 2 页）", text: $grownStarter)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button("保存新版本") {
                SensoryFeedbackService.shared.microStepComplete()
                if appState.growHabitGently(
                    habitId: habit.id,
                    grownTitle: grownTitle,
                    grownStarterStep: grownStarter
                ) {
                    feedbackText = "已保存新版本，原小步已保留"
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
            Text("在同个日常时刻后，顺手再串 1 个小习惯")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)

            TextField("新习惯名称（如：伸懒腰 10 秒）", text: $chainedTitle)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            TextField("30 秒起步动作（如：举手深吸一口气）", text: $chainedStarter)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            TextField("做完夸自己一句（选填）", text: $chainedCelebration)
                .font(.system(size: 13.5))
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button("串联新习惯") {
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
