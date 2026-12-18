import SwiftUI

/// 「行动」舞台右下角的 3 个极简半屏抽屉
enum FusedNowDrawerKind: String, Identifiable {
    case mood
    case tweak
    case toolbox

    var id: String { rawValue }
}

/// ① 今日心情半屏抽屉：5 态情绪天气胶囊 + 自动低电量护盾 + 自我关怀 + 小圆雀倾诉 + 近期心情天气带
struct FusedNowMoodDrawer: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let onSelectFeeling: (SmartEmotionCheckIn) -> Void
    let onOpenRulesAndRecords: () -> Void
    let onOpenSelfCompassion: () -> Void
    let onOpenBirdVenting: () -> Void
    var onOpenMoodRelief: ((SmartEmotionCheckIn?) -> Void)? = nil
    var onOpenMoodJournalHistory: (() -> Void)? = nil

    private var activeFeeling: SmartEmotionCheckIn? {
        appState.activeManualSmartCheckIn
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    checkInSection
                    autoShieldSection
                    supportButtonsSection
                    recentWeatherStripSection
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("今日心情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func tintColor(for feeling: SmartEmotionCheckIn) -> Color {
        switch feeling {
        case .calm: return BotanicalTheme.primary
        case .tense, .anxious: return BotanicalTheme.warmInk
        case .sad: return Color(hex: 0x5C849B)
        case .tired: return BotanicalTheme.info
        }
    }

    private var checkInSection: some View {
        let allFeelings = SmartEmotionCheckIn.allCases
        let firstRow = Array(allFeelings.prefix(3))
        let secondRow = Array(allFeelings.dropFirst(3))

        return VStack(alignment: .leading, spacing: 10) {
            Text("今天心里是什么天气？")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(firstRow) { feeling in
                        emotionWeatherPill(feeling)
                    }
                }
                if !secondRow.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(secondRow) { feeling in
                            emotionWeatherPill(feeling)
                        }
                    }
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
    }

    private func emotionWeatherPill(_ feeling: SmartEmotionCheckIn) -> some View {
        let isSelected = (activeFeeling == feeling)
        let tint = tintColor(for: feeling)
        return Button {
            onSelectFeeling(feeling)
            if feeling == .sad || feeling == .tired || feeling == .tense || feeling == .anxious {
                dismiss()
            }
        } label: {
            VStack(spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: feeling.weatherSymbol)
                        .font(.system(size: 12, weight: .bold))
                    Text(feeling.title)
                        .font(.system(size: 12.5, weight: isSelected ? .bold : .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                Text(feeling.weatherLabel)
                    .font(.system(size: 10, weight: .medium))
                    .opacity(isSelected ? 0.90 : 0.72)
                    .lineLimit(1)
            }
            .foregroundColor(isSelected ? .white : BotanicalTheme.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .padding(.horizontal, 6)
            .background(isSelected ? tint : BotanicalTheme.surfaceMuted.opacity(0.88))
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(isSelected ? tint.opacity(0.5) : BotanicalTheme.border.opacity(0.65), lineWidth: 0.75)
            )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
    }

    private var autoShieldSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(
                get: { appState.autoLowEnergyEnabled },
                set: { newValue in
                    SensoryFeedbackService.shared.selection()
                    appState.setSmartAutoLowEnergyEnabled(newValue)
                }
            )) {
                Text("太累时自动切到极简模式")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
            }
            .tint(BotanicalTheme.primary)

            if appState.autoLowEnergyActivated && appState.dailyEnergyLevel == .low {
                HStack(spacing: 8) {
                    Text("当前为极简模式")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.info)
                    Spacer()
                    Button("恢复常规") {
                        SensoryFeedbackService.shared.selection()
                        appState.setDailyEnergyLevel(.light)
                    }
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                onOpenRulesAndRecords()
            } label: {
                HStack {
                    Text("更多设置")
                        .font(.system(size: 12.5, weight: .semibold))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(BotanicalTheme.surfaceMuted.opacity(0.8))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.info, interactive: false, shadowRadius: 8)
    }

    private var supportButtonsSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    onOpenSelfCompassion()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "heart.circle.fill")
                            .font(.system(size: 12.5, weight: .bold))
                        Text("歇 1 分钟")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    onOpenBirdVenting()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "bird.fill")
                            .font(.system(size: 12.5, weight: .bold))
                        Text("找小圆雀聊聊")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.85))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            }

            HStack(spacing: 10) {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    triggerOpenMoodRelief()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 12, weight: .bold))
                        Text("记下原因 · 用福格解")
                            .font(.system(size: 12.5, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(Color(hex: 0x5C849B).opacity(0.14))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color(hex: 0x5C849B).opacity(0.30), lineWidth: 0.85))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                if !appState.moodJournalEntries.isEmpty {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        triggerOpenMoodJournalHistory()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 11.5, weight: .bold))
                            Text("私密心情手记")
                                .font(.system(size: 12.5, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(BotanicalTheme.surfaceMuted.opacity(0.92))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.8), lineWidth: 0.85))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
            }
        }
    }

    private func triggerOpenMoodRelief() {
        let target = activeFeeling
        if let onOpenMoodRelief {
            onOpenMoodRelief(target)
        } else {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                appState.openMoodReliefSheet(for: target)
            }
        }
    }

    private func triggerOpenMoodJournalHistory() {
        if let onOpenMoodJournalHistory {
            onOpenMoodJournalHistory()
        } else {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                appState.openMoodJournalHistory()
            }
        }
    }

    private var recentWeatherStripSection: some View {
        let summary = appState.recentMoodWeatherSummary()
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "cloud.sun.fill")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(Color(hex: 0x5C849B))
                Text("近期心情天气带")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                if !appState.moodJournalEntries.isEmpty {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        triggerOpenMoodJournalHistory()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("手记 (\(appState.moodJournalEntries.count))")
                                .font(.system(size: 11, weight: .bold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color(hex: 0x5C849B).opacity(0.14))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                } else if !summary.entries.isEmpty {
                    Text("近 14 天 \(summary.entries.count) 天有记")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }

            if summary.entries.isEmpty {
                Text("近 14 天还没有记录心情天气 · 想记的时候点上方胶囊就好，空白也完全没关系。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(summary.entries) { entry in
                            let tint = tintColor(for: entry.checkIn)
                            VStack(spacing: 4) {
                                Text(shortDayLabel(entry.dayKey))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundColor(BotanicalTheme.textSecondary)

                                Image(systemName: entry.checkIn.weatherSymbol)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(tint)

                                Text(entry.checkIn.weatherLabel)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(tint.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(tint.opacity(0.22), lineWidth: 0.7)
                            )
                        }
                    }
                }

                if summary.hasRainToSunTransition {
                    Text("这阵子经历过阵雨或薄雾，后来又慢慢放晴了。情绪就像天气一样会自己流动。")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .lineSpacing(3)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20, tint: Color(hex: 0x5C849B), interactive: false, shadowRadius: 8)
    }

    private func shortDayLabel(_ dayKey: String) -> String {
        if let date = BotanicalTheme.isoDayFormatter.date(from: dayKey) {
            return BotanicalTheme.shortMonthDayFormatter.string(from: date)
        }
        return String(dayKey.suffix(5))
    }
}

/// ② 当前微调半屏抽屉：针对当前停留卡一键「切小一步 / 15 秒 P→A→M 排障 / 暂放回温室或习惯今日留白」
struct FusedNowTweakDrawer: View {
    let action: SmartNextAction
    let onOpenPAM: (PAMTroubleshootTarget) -> Void
    let onActionApplied: (String) -> Void

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var shrinkDraft: String = ""
    @FocusState private var isShrinkFocused: Bool

    private var rootPlanId: String? {
        guard action.kind == .plan, let tid = action.targetId else { return nil }
        return appState.topLevelPlanId(for: tid)
    }

    private var pamTarget: PAMTroubleshootTarget {
        switch action.kind {
        case .habit:
            if let id = action.targetId { return .habit(habitId: id) }
            return .general
        case .plan:
            if let rid = rootPlanId { return .plan(planId: rid) }
            return .general
        case .breathe:
            return .general
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    currentCardHeader
                    if action.kind != .breathe {
                        shrinkStepSection
                    }
                    pamSection
                    if action.kind != .breathe {
                        releaseTodaySection
                    }
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("调整这件小事")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private var currentCardHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(action.kind.actionLabel)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
            Text(action.title)
                .font(.system(size: 16.5, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            if let step = action.tinyStep, !step.isEmpty, step != action.title {
                Text("当前起手：\(step)")
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var shrinkStepSection: some View {
        let trimmed = shrinkDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: 9) {
            Text("切小一步")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            HStack(spacing: 8) {
                TextField(
                    "写个 30 秒就能开始的小动作…",
                    text: $shrinkDraft
                )
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($isShrinkFocused)
                .submitLabel(.done)
                .onSubmit { commitShrinkStep() }

                Button("保存") {
                    commitShrinkStep()
                }
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(trimmed.isEmpty ? BotanicalTheme.textHint : BotanicalTheme.onPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(trimmed.isEmpty ? BotanicalTheme.surfaceMuted : BotanicalTheme.primary)
                .clipShape(Capsule())
                .disabled(trimmed.isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(BotanicalTheme.surfaceMuted)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 6)
    }

    private var pamSection: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            onOpenPAM(pamTarget)
        } label: {
            HStack(spacing: 11) {
                Image(systemName: "wrench.and.screwdriver")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(width: 34, height: 34)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("卡住了？找找原因")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("忘了 / 太难 / 不想做")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(14)
            .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.warmInk, interactive: false, shadowRadius: 6)
        }
        .buttonStyle(.plain)
    }

    private var releaseTodaySection: some View {
        let isHabit = action.kind == .habit
        return Button {
            SensoryFeedbackService.shared.selection()
            applyReleaseToday()
        } label: {
            HStack(spacing: 11) {
                Image(systemName: isHabit ? "moon.zzz" : "leaf")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .frame(width: 34, height: 34)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("今天先不做")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                    Text(isHabit ? "今天休息不打卡" : "放回温室，不记录失败")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                Spacer()
            }
            .padding(14)
            .background(BotanicalTheme.warmBg.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(BotanicalTheme.warmBorder, lineWidth: 0.9)
            )
        }
        .buttonStyle(.plain)
    }

    private func commitShrinkStep() {
        let trimmed = shrinkDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        isShrinkFocused = false
        if action.kind == .habit, let id = action.targetId {
            appState.updateHabitStarterStep(id: id, starterStep: trimmed, markReviewed: true)
            onActionApplied("已更新起步微步「\(trimmed)」")
        } else if action.kind == .plan, let rid = rootPlanId {
            _ = appState.addSubPlan(parentId: rid, name: trimmed)
            onActionApplied("已拆出起手小步「\(trimmed)」")
        }
        dismiss()
    }

    private func applyReleaseToday() {
        if action.kind == .habit, let id = action.targetId {
            _ = appState.toggleHabitRestToday(id: id)
            onActionApplied("已设为今日留白，安心歇会儿")
        } else if action.kind == .plan, let rid = rootPlanId {
            appState.returnPlanToGreenhouse(id: rid)
            onActionApplied("已放回愿望池")
        }
        dismiss()
    }
}

/// ③ 工具箱 `⋯` 半屏抽屉：完整收齐 6 大福格行为工具与明日小木盘
struct FusedNowToolboxDrawer: View {
    let readyHabit: HabitItem?
    let onOpenRootTool: (FoggToolSheetRoute) -> Void
    let onOpenGrowth: (HabitItem) -> Void
    let onOpenTomorrowDesk: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    toolCardRow(
                        icon: "bolt.fill",
                        tint: BotanicalTheme.warmInk,
                        title: "3 分钟连做几件",
                        subtitle: "趁有空顺手扫掉几件小事"
                    ) { onOpenRootTool(.flashBlitz) }

                    toolCardRow(
                        icon: "compass.drawing",
                        tint: BotanicalTheme.primary,
                        title: "挑最值得做的事",
                        subtitle: "对比重要度和容易度"
                    ) { onOpenRootTool(.focusMap) }

                    toolCardRow(
                        icon: "scissors",
                        tint: BotanicalTheme.secondary,
                        title: "改掉老习惯",
                        subtitle: "换个做法松开旧惯性"
                    ) { onOpenRootTool(.oldKnot) }

                    toolCardRow(
                        icon: "seal.fill",
                        tint: BotanicalTheme.gold,
                        title: "我的成长记录",
                        subtitle: "看看自己做到的改变"
                    ) { onOpenRootTool(.skillsIdentity) }

                    if let habit = readyHabit {
                        toolCardRow(
                            icon: "arrow.triangle.branch",
                            tint: BotanicalTheme.primaryDark,
                            title: "习惯加一点点",
                            subtitle: "「\(habit.name)」已打卡满 7 次，可微进阶"
                        ) { onOpenGrowth(habit) }
                    } else {
                        toolCardRow(
                            icon: "arrow.triangle.branch",
                            tint: BotanicalTheme.textHint,
                            title: "习惯加一点点",
                            subtitle: "任意习惯打卡满 7 次后解锁",
                            disabled: true
                        ) {}
                    }

                    toolCardRow(
                        icon: "sunrise.fill",
                        tint: BotanicalTheme.primaryDark,
                        title: "安排明天做什么",
                        subtitle: "一键推荐或单槽速换 1–3 件"
                    ) { onOpenTomorrowDesk() }
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("更多工具")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func toolCardRow(
        icon: String,
        tint: Color,
        title: String,
        subtitle: String,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(tint)
                    .frame(width: 34, height: 34)
                    .background(tint.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(disabled ? BotanicalTheme.textSecondary : BotanicalTheme.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if !disabled {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textHint)
                }
            }
            .padding(13)
            .liquidGlassCard(cornerRadius: 16, tint: tint, interactive: false, shadowRadius: 5)
            .opacity(disabled ? 0.65 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}
