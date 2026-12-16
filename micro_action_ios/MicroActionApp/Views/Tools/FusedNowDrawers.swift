import SwiftUI

/// 「此刻」舞台右下角的 3 个极简半屏抽屉
enum FusedNowDrawerKind: String, Identifiable {
    case mood
    case tweak
    case toolbox

    var id: String { rawValue }
}

/// ① 心情/状态半屏抽屉：4 格状态自述（精确单选高亮）+ 自动低电量护盾（附规则与记录入口）+ 自我关怀 + 小圆雀倾诉
struct FusedNowMoodDrawer: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let onSelectFeeling: (SmartEmotionCheckIn) -> Void
    let onOpenRulesAndRecords: () -> Void
    let onOpenSelfCompassion: () -> Void
    let onOpenBirdVenting: () -> Void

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
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("此刻状态")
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

    private var checkInSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("现在感觉怎么样？")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            Text("点一下你的真实感受；系统会立即顺着你的选择调整。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                spacing: 8
            ) {
                ForEach(SmartEmotionCheckIn.allCases) { feeling in
                    let isSelected = (activeFeeling == feeling)
                    Button {
                        onSelectFeeling(feeling)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: feeling.symbolName)
                                .font(.system(size: 12.5, weight: .bold))
                            Text(feeling.title)
                                .font(.system(size: 13, weight: isSelected ? .bold : .semibold))
                        }
                        .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted.opacity(0.88))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
    }

    private var autoShieldSection: some View {
        let now = appState.smartNowAssessment
        return VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(
                get: { appState.autoLowEnergyEnabled },
                set: { newValue in
                    SensoryFeedbackService.shared.selection()
                    appState.setSmartAutoLowEnergyEnabled(newValue)
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自动切入低电量护盾")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("仅在本机观察节奏，可随时关闭")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .tint(BotanicalTheme.primary)

            if appState.autoLowEnergyActivated && appState.dailyEnergyLevel == .low {
                HStack(spacing: 8) {
                    Text("今天已由护盾自动收窄为低电量")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.info)
                    Spacer()
                    Button("切回轻盈") {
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
            } else if !now.reasons.isEmpty {
                Text(now.reasons.first ?? "")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                onOpenRulesAndRecords()
            } label: {
                HStack {
                    Text("规则与记录")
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
        HStack(spacing: 10) {
            Button {
                SensoryFeedbackService.shared.lightTap()
                onOpenSelfCompassion()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "heart.circle.fill")
                        .font(.system(size: 12.5, weight: .bold))
                    Text("三步自我关怀")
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
                    Text("和小圆雀说两句")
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
            .navigationTitle("微调当前这一件")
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
                    action.kind == .habit ? "写个 30 秒起步微步…" : "写个 30 秒就能碰一下的开头…",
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
                    Text("15 秒 P→A→M 排障")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("摸清卡在提示、能力还是意愿，只改小一步")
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
                    Text(isHabit ? "习惯今日留白" : "暂放回温室")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                    Text(isHabit ? "今天先不打卡，不记录任何失败" : "从今日小木盘收回温室，换下一件")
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
            onActionApplied("已放回灵感温室")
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
                        title: "3 分钟闪光闪电战",
                        subtitle: "想顺手连扫几件小事时再用"
                    ) { onOpenRootTool(.flashBlitz) }

                    toolCardRow(
                        icon: "compass.drawing",
                        tint: BotanicalTheme.primary,
                        title: "焦点地图",
                        subtitle: "筛选高影响又顺手的黄金行为"
                    ) { onOpenRootTool(.focusMap) }

                    toolCardRow(
                        icon: "scissors",
                        tint: BotanicalTheme.secondary,
                        title: "轻解旧结",
                        subtitle: "温柔松开一个反复出现的老习惯"
                    ) { onOpenRootTool(.oldKnot) }

                    toolCardRow(
                        icon: "seal.fill",
                        tint: BotanicalTheme.gold,
                        title: "5 大改变技能",
                        subtitle: "看看自己已经长出了哪些身份印记"
                    ) { onOpenRootTool(.skillsIdentity) }

                    if let habit = readyHabit {
                        toolCardRow(
                            icon: "arrow.triangle.branch",
                            tint: BotanicalTheme.primaryDark,
                            title: "习惯温和生长",
                            subtitle: "「\(habit.name)」已打卡满 7 次，可长高一档"
                        ) { onOpenGrowth(habit) }
                    } else {
                        toolCardRow(
                            icon: "arrow.triangle.branch",
                            tint: BotanicalTheme.textHint,
                            title: "习惯温和生长",
                            subtitle: "任意活跃习惯打卡满 7 次后自动解锁生长",
                            disabled: true
                        ) {}
                    }

                    toolCardRow(
                        icon: "sunrise.fill",
                        tint: BotanicalTheme.primaryDark,
                        title: "明日小木盘",
                        subtitle: "挑出明天想优先照顾的 1–3 件愿望"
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
