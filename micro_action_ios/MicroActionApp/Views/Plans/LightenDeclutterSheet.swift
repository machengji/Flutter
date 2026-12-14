import SwiftUI

/// 轻装整理台：单卡聚焦、福格三要素（动机 / 行动量缩减 / 锚点绑定）评估与实时综合评分、
/// 自动对接次日小木盘，底部大白话 3 选 1（先放着 / 改天再看 / 不做了）
struct LightenDeclutterSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var activePlanId: String? = nil
    @State private var skippedIds: Set<String> = []
    @State private var showSnoozePicker: Bool = false
    @State private var showReleaseNoteField: Bool = false
    @State private var releaseNote: String = ""
    @State private var isEditingMiniTitle: Bool = false
    @State private var miniTitleDraft: String = ""
    @State private var starterSubDraft: String = ""
    @State private var feedbackBanner: String? = nil
    @State private var showTomorrowPreview: Bool = false
    @State private var tomorrowSelectedIds: Set<String> = []
    @State private var hasInitializedTomorrowSelection: Bool = false
    @State private var tomorrowInlineHint: String? = nil

    @FocusState private var isMiniTitleFocused: Bool
    @FocusState private var isStarterSubFocused: Bool

    private var tomorrowCapacity: Int {
        appState.dailyEnergyLevel.deskCapacity
    }

    private var tomorrowCandidates: [(plan: PlanItem, score: PlanFoggScoreBreakdown)] {
        appState.tomorrowDeskRecommendedCandidates()
    }

    private var validTomorrowSelectedIds: [String] {
        tomorrowCandidates.map(\.plan.id).filter { tomorrowSelectedIds.contains($0) }
    }

    private var candidates: [PlanItem] {
        appState.greenhousePlans
            .filter { !skippedIds.contains($0.id) }
            .sorted { a, b in
                let aReviewed = a.foggReviewedAtMs != nil
                let bReviewed = b.foggReviewedAtMs != nil
                if aReviewed != bReviewed { return !aReviewed }
                if a.createTime != b.createTime { return a.createTime < b.createTime }
                return a.id < b.id
            }
    }

    /// 锁定当前正在整理的愿望 ID：用户原地标动机、改小标题、写起手小步或绑锚点时卡片保持不动，直到显式选择去向再切下一张
    private var currentPlan: PlanItem? {
        if let activeId = activePlanId,
           !skippedIds.contains(activeId),
           let live = appState.greenhousePlans.first(where: { $0.id == activeId }) {
            return live
        }
        return candidates.first
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 14) {
                    if let feedbackBanner {
                        HStack(spacing: 7) {
                            Image(systemName: "leaf.circle.fill")
                                .font(.system(size: 13))
                                .foregroundColor(BotanicalTheme.primary)
                            Text(feedbackBanner)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .transition(.opacity)
                    }

                    if showTomorrowPreview {
                        tomorrowDeskPreviewCard(isStandalone: true)
                    } else if let plan = currentPlan {
                        declutterCard(for: plan)
                        openTomorrowPreviewEntryButton
                    } else {
                        emptyDeclutterState
                    }
                }
                .padding(18)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .navigationTitle(showTomorrowPreview ? "明日小木盘推荐" : "轻装整理台")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if activePlanId == nil {
                    activePlanId = candidates.first?.id
                }
                if currentPlan == nil {
                    prepareTomorrowSelection(resetToDefault: !hasInitializedTomorrowSelection)
                }
            }
            .onChange(of: currentPlan?.id) { newId in
                if newId == nil {
                    prepareTomorrowSelection(resetToDefault: true)
                }
            }
            .onChange(of: appState.dailyEnergyLevel) { _ in
                reconcileTomorrowSelectionForCurrentCapacity()
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if showTomorrowPreview, currentPlan != nil {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                showTomorrowPreview = false
                                tomorrowInlineHint = nil
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 11, weight: .bold))
                                Text("继续整理")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundColor(BotanicalTheme.primaryDark)
                        }
                    } else if !showTomorrowPreview, currentPlan != nil {
                        Button {
                            openTomorrowPreview()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "sunrise.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("明日推荐")
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundColor(BotanicalTheme.primaryDark)
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }

    private func declutterCard(for plan: PlanItem) -> some View {
        let staleDays = appState.staleDays(for: plan)
        let directSubs = appState.directSubPlans(of: plan.id)
        let boundAnchors = appState.boundAnchors(forPlanId: plan.id)
        let breakdown = appState.foggScoreBreakdown(for: plan)
        let isScheduledTomorrow = appState.isPlanScheduledForTomorrowDesk(plan)

        return VStack(alignment: .leading, spacing: 14) {
            cardHeaderRow(plan: plan, staleDays: staleDays)
            titleAndShrinkSection(plan: plan, directSubs: directSubs)

            Divider().opacity(0.42)

            motivationSection(plan: plan)

            Divider().opacity(0.42)

            anchorBindingSection(plan: plan, boundAnchors: boundAnchors)

            if breakdown.hasAnyFoggSignal {
                foggScoreSummaryCard(
                    plan: plan,
                    breakdown: breakdown,
                    isScheduledTomorrow: isScheduledTomorrow
                )
            }

            Divider().opacity(0.42)

            bottomThreeWayDecisionBar(plan: plan)
        }
        .padding(18)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
        )
        .id(plan.id)
        .transition(.asymmetric(
            insertion: .opacity.combined(with: .move(edge: .trailing)),
            removal: .opacity.combined(with: .move(edge: .leading))
        ))
    }

    // MARK: - 1. 顶部元信息与标题/行动量缩减（福格 A）

    private func cardHeaderRow(plan: PlanItem, staleDays: Int) -> some View {
        HStack(spacing: 6) {
            Text(staleDays == 0 ? "今天添加" : "已放了 \(staleDays) 天")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())

            if let tag = plan.categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines), !tag.isEmpty {
                Text("#\(tag)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
            }

            Spacer()

            if candidates.count > 1 {
                Text("余 \(candidates.count) 条")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
                    .monospacedDigit()
            }
        }
    }

    private func titleAndShrinkSection(plan: PlanItem, directSubs: [PlanItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if isEditingMiniTitle {
                HStack(spacing: 8) {
                    TextField("把标题改成一个更轻的小版本…", text: $miniTitleDraft)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .focused($isMiniTitleFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            commitMiniTitle(planId: plan.id)
                        }

                    Button("保存") {
                        commitMiniTitle(planId: plan.id)
                    }
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(BotanicalTheme.primary)
                    .clipShape(Capsule())
                    .buttonStyle(.plain)

                    Button("取消") {
                        isEditingMiniTitle = false
                        isMiniTitleFocused = false
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(BotanicalTheme.primary.opacity(0.32), lineWidth: 1)
                )
            } else {
                HStack(alignment: .top, spacing: 8) {
                    Text(plan.name)
                        .font(.system(size: 19.5, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        SensoryFeedbackService.shared.selection()
                        miniTitleDraft = plan.name
                        isEditingMiniTitle = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                            isMiniTitleFocused = true
                        }
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: "scissors")
                                .font(.system(size: 10.5, weight: .bold))
                            Text("改小标题")
                                .font(.system(size: 11.5, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5.5)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            if let original = plan.originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !original.isEmpty,
               original != plan.name {
                Text("原愿望：\(original)")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            if let spark = plan.originSpark?.trimmingCharacters(in: .whitespacesAndNewlines),
               !spark.isEmpty {
                Text("当初想做：\(spark)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            // 行动量缩减 · 写 1 个起手小步（一行回车即存）
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text("行动量 · 能不能再缩减一点？")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer()
                }

                HStack(spacing: 8) {
                    abilityChip(
                        title: "已经很小了",
                        selected: plan.actionAbilityTiny == true
                    ) {
                        activePlanId = plan.id
                        let next: Bool? = (plan.actionAbilityTiny == true) ? nil : true
                        appState.updatePlanAbilityTiny(id: plan.id, isTiny: next)
                    }

                    abilityChip(
                        title: "还偏大",
                        selected: plan.actionAbilityTiny == false
                    ) {
                        activePlanId = plan.id
                        let next: Bool? = (plan.actionAbilityTiny == false) ? nil : false
                        appState.updatePlanAbilityTiny(id: plan.id, isTiny: next)
                    }
                }

                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)

                    TextField("写 1 个起手小步，回车即存…", text: $starterSubDraft)
                        .font(.system(size: 13))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .focused($isStarterSubFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            commitStarterSub(planId: plan.id)
                        }

                    if !starterSubDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button("存入") {
                            commitStarterSub(planId: plan.id)
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 11)
                .frame(height: 38)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                if !directSubs.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(directSubs.prefix(3)) { sub in
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(BotanicalTheme.primary.opacity(0.65))
                                    .frame(width: 5, height: 5)
                                Text(sub.name)
                                    .font(.system(size: 12))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                        if directSubs.count > 3 {
                            Text("共 \(directSubs.count) 个起手小步")
                                .font(.system(size: 11))
                                .foregroundColor(BotanicalTheme.textHint)
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    private func abilityChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            action()
        } label: {
            Text(title)
                .font(.system(size: 12, weight: selected ? .bold : .semibold))
                .foregroundColor(selected ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2. 福格 M（动机：3 档直觉点击，未选留空不瞎猜）

    private func motivationSection(plan: PlanItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("动机 · 现在想做吗？")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                if plan.motivationLevel == nil {
                    Text("未标记")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textHint)
                }
            }

            HStack(spacing: 8) {
                ForEach(PlanMotivationLevel.allCases) { level in
                    let isSelected = plan.motivationLevel == level
                    Button {
                        SensoryFeedbackService.shared.selection()
                        activePlanId = plan.id
                        let next: PlanMotivationLevel? = isSelected ? nil : level
                        appState.updatePlanMotivation(id: plan.id, level: next)
                    } label: {
                        Text(level.label)
                            .font(.system(size: 12.5, weight: isSelected ? .bold : .semibold))
                            .foregroundColor(
                                isSelected
                                    ? BotanicalTheme.onPrimary
                                    : (level == .strong ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                            )
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(
                                isSelected
                                    ? (level == .low ? BotanicalTheme.textSecondary : BotanicalTheme.primary)
                                    : BotanicalTheme.surfaceMuted
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 3. 福格 P（绑定真实生活锚点）

    private func anchorBindingSection(plan: PlanItem, boundAnchors: [AnchorItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("提示 · 绑定一个生活锚点")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                if boundAnchors.isEmpty {
                    Text("未绑定")
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textHint)
                }
            }

            if appState.anchors.isEmpty {
                Text("还没有生活锚点，可先在「锚点」页添加一个日常时刻后再回来绑定。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(appState.anchors) { anchor in
                            let isBound = anchor.planIds.contains(plan.id)
                            Button {
                                SensoryFeedbackService.shared.selection()
                                activePlanId = plan.id
                                appState.togglePlanAnchorBinding(anchorId: anchor.id, planId: plan.id)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: isBound ? "checkmark.circle.fill" : "clock")
                                        .font(.system(size: 11, weight: .semibold))
                                    Text("\(anchor.triggerTime) \(anchor.name)")
                                        .font(.system(size: 12, weight: isBound ? .bold : .medium))
                                        .lineLimit(1)
                                }
                                .foregroundColor(isBound ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(isBound ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 4. 实时综合评分与次日小木盘预约

    private func foggScoreSummaryCard(
        plan: PlanItem,
        breakdown: PlanFoggScoreBreakdown,
        isScheduledTomorrow: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text("综合评分")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Spacer()
                Text("\(breakdown.totalScore)")
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .monospacedDigit()
                Text("/ 100")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            HStack(spacing: 6) {
                scorePill("动机 \(breakdown.motivationScore)")
                scorePill("行动量 \(breakdown.abilityScore)")
                scorePill("锚点 \(breakdown.promptScore)")
                scorePill("顺序 \(breakdown.timeOrderScore)")
            }

            Text(
                plan.motivationLevel == .low
                    ? "标记为「暂时无感」，不会自动排入明天小木盘。"
                    : "明天打开时，系统会按综合评分与添加顺序自动排入小木盘。"
            )
            .font(.system(size: 11.5))
            .foregroundColor(BotanicalTheme.textSecondary)

            if plan.motivationLevel != .low {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    if isScheduledTomorrow {
                        appState.unschedulePlanFromTomorrowDesk(id: plan.id)
                        feedbackBanner = "已取消「\(plan.name)」的明日小木盘预约"
                    } else {
                        let result = appState.schedulePlanForTomorrowDesk(id: plan.id)
                        switch result {
                        case .scheduled, .alreadyScheduled:
                            advanceAfterAction(planId: plan.id, banner: "已将「\(plan.name)」排入明天小木盘")
                        case .deskFull(let cap):
                            withAnimation(.easeOut(duration: 0.2)) {
                                feedbackBanner = "明天小木盘已排满 \(cap) 件，点下方「查看明日小木盘推荐」可微调替换"
                            }
                        case .ineligible:
                            withAnimation(.easeOut(duration: 0.2)) {
                                feedbackBanner = "请先标记福格要素（非「暂时无感」）后再排入明天小木盘"
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isScheduledTomorrow ? "checkmark.circle.fill" : "sunrise.fill")
                            .font(.system(size: 12.5, weight: .bold))
                        Text(isScheduledTomorrow ? "已排入明天小木盘（点此取消）" : "直接排入明天小木盘")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundColor(isScheduledTomorrow ? BotanicalTheme.primaryDark : BotanicalTheme.onPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(isScheduledTomorrow ? BotanicalTheme.primarySoft : BotanicalTheme.primary)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            }
        }
        .padding(12)
        .background(BotanicalTheme.primarySoft.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.22), lineWidth: 0.8)
        )
    }

    private func scorePill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(BotanicalTheme.primaryDark)
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(BotanicalTheme.surface.opacity(0.88))
            .clipShape(Capsule())
    }

    // MARK: - 5. 底部大白话 3 选 1（先放着 / 改天再看 / 不做了）

    private func bottomThreeWayDecisionBar(plan: PlanItem) -> some View {
        VStack(spacing: 10) {
            if showSnoozePicker {
                HStack(spacing: 8) {
                    snoozeOptionButton("下周末", days: nextWeekendDaysOffset(), plan: plan)
                    snoozeOptionButton("两周后", days: 14, plan: plan)
                    snoozeOptionButton("下个月", days: 30, plan: plan)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if showReleaseNoteField {
                VStack(spacing: 8) {
                    TextField("留一句告别的话（选填）…", text: $releaseNote)
                        .font(.system(size: 13))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                    Button {
                        confirmDropPlan(plan)
                    } label: {
                        Text("确认不做了 · 归档并盖章")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.warmInk)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(BotanicalTheme.warmBg)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 1))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
                .transition(.opacity)
            }

            HStack(spacing: 8) {
                Button {
                    SensoryFeedbackService.shared.selection()
                    advanceAfterAction(planId: plan.id, banner: "「\(plan.name)」先放着")
                } label: {
                    Text("先放着")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        showSnoozePicker.toggle()
                        showReleaseNoteField = false
                    }
                } label: {
                    Text("改天再看")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    if showReleaseNoteField {
                        confirmDropPlan(plan)
                    } else {
                        withAnimation(.easeOut(duration: 0.2)) {
                            showReleaseNoteField = true
                            showSnoozePicker = false
                        }
                    }
                } label: {
                    Text("不做了")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 交互动作

    private func commitMiniTitle(planId: String) {
        activePlanId = planId
        let trimmed = miniTitleDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            appState.applyWarmthDowngrade(planId: planId, newMiniName: trimmed)
            SensoryFeedbackService.shared.lightTap()
            feedbackBanner = "已改小为「\(trimmed)」"
        }
        isEditingMiniTitle = false
        isMiniTitleFocused = false
    }

    private func commitStarterSub(planId: String) {
        activePlanId = planId
        let trimmed = starterSubDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        _ = appState.addSubPlan(parentId: planId, name: trimmed)
        appState.updatePlanAbilityTiny(id: planId, isTiny: true)
        starterSubDraft = ""
        SensoryFeedbackService.shared.lightTap()
        feedbackBanner = "已写下起手小步「\(trimmed)」"
    }

    private func confirmDropPlan(_ plan: PlanItem) {
        let note = releaseNote
        let planId = plan.id
        let store = appState
        resetCardTransientState()
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            await store.releasePlanMindfully(id: planId, note: note, celebrate: true)
        }
    }

    private func advanceAfterAction(planId: String, banner: String) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            skippedIds.insert(planId)
            activePlanId = candidates.first?.id
            resetCardTransientState()
            feedbackBanner = banner
        }
    }

    private func resetCardTransientState() {
        showSnoozePicker = false
        showReleaseNoteField = false
        releaseNote = ""
        isEditingMiniTitle = false
        miniTitleDraft = ""
        starterSubDraft = ""
        isMiniTitleFocused = false
        isStarterSubFocused = false
    }

    private func snoozeOptionButton(_ label: String, days: Int, plan: PlanItem) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            let targetDate = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
            let targetMs = Int64(Calendar.current.startOfDay(for: targetDate).timeIntervalSince1970 * 1000) + 9 * 3_600_000
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                appState.snoozePlanResurface(planId: plan.id, resurfaceAtMs: targetMs)
                activePlanId = candidates.first?.id
                resetCardTransientState()
                feedbackBanner = "「\(plan.name)」改为\(label)再看"
            }
        } label: {
            Text(label)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.primary.opacity(0.26), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private func nextWeekendDaysOffset() -> Int {
        let cal = Calendar.current
        let wd = cal.component(.weekday, from: Date())
        let daysToSat = (7 - wd + 7) % 7
        return daysToSat == 0 ? 7 : daysToSat
    }

    private var openTomorrowPreviewEntryButton: some View {
        let scoredCount = tomorrowCandidates.count
        let scheduledCount = appState.tomorrowScheduledDeskPlans.count
        return Button {
            openTomorrowPreview()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "sunrise.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(width: 34, height: 34)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("查看明日小木盘推荐")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(
                        scoredCount == 0
                            ? "标好动机、缩减行动量或绑锚点后，按评分与顺序排入"
                            : (scheduledCount > 0
                               ? "已有 \(scoredCount) 条评分候选 · 已预约 \(scheduledCount)/\(tomorrowCapacity) 件"
                               : "已排好 \(scoredCount) 条评分候选 · 可预览并勾选前 \(tomorrowCapacity) 条")
                    )
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(BotanicalTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(BotanicalTheme.primary.opacity(0.24), lineWidth: 0.9)
            )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
    }

    private func openTomorrowPreview() {
        SensoryFeedbackService.shared.lightTap()
        isMiniTitleFocused = false
        isStarterSubFocused = false
        prepareTomorrowSelection(resetToDefault: true)
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            showTomorrowPreview = true
        }
    }

    private func prepareTomorrowSelection(resetToDefault: Bool) {
        let rankedIds = Set(tomorrowCandidates.map(\.plan.id))
        if resetToDefault || !hasInitializedTomorrowSelection {
            tomorrowSelectedIds = Set(appState.defaultTomorrowDeskRecommendedIds())
            hasInitializedTomorrowSelection = true
        } else {
            let trimmed = tomorrowCandidates
                .map(\.plan.id)
                .filter { tomorrowSelectedIds.contains($0) && rankedIds.contains($0) }
                .prefix(tomorrowCapacity)
            tomorrowSelectedIds = Set(trimmed)
        }
        tomorrowInlineHint = nil
    }

    private func reconcileTomorrowSelectionForCurrentCapacity() {
        guard hasInitializedTomorrowSelection || showTomorrowPreview || currentPlan == nil else { return }
        let orderedValid = validTomorrowSelectedIds
        if orderedValid.count > tomorrowCapacity {
            tomorrowSelectedIds = Set(orderedValid.prefix(tomorrowCapacity))
        } else {
            tomorrowSelectedIds = Set(orderedValid)
        }
        tomorrowInlineHint = nil
    }

    private func toggleTomorrowCandidateSelection(_ planId: String) {
        SensoryFeedbackService.shared.selection()
        let currentValid = Set(validTomorrowSelectedIds)
        if currentValid.contains(planId) {
            var next = currentValid
            next.remove(planId)
            tomorrowSelectedIds = next
            tomorrowInlineHint = nil
        } else if tomorrowCapacity <= 1 {
            tomorrowSelectedIds = [planId]
            tomorrowInlineHint = nil
        } else if currentValid.count < tomorrowCapacity {
            var next = currentValid
            next.insert(planId)
            tomorrowSelectedIds = next
            tomorrowInlineHint = nil
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                tomorrowInlineHint = "当前节奏最多放 \(tomorrowCapacity) 件进明天小木盘，可先取消 1 条再换选。"
            }
        }
    }

    private func commitTomorrowDeskSelection() {
        let orderedSelected = validTomorrowSelectedIds
        let written = appState.replaceTomorrowDeskPlans(selectedIds: orderedSelected)
        SensoryFeedbackService.shared.lightTap()
        tomorrowSelectedIds = Set(orderedSelected.prefix(tomorrowCapacity))
        tomorrowInlineHint = nil
        withAnimation(.easeOut(duration: 0.22)) {
            if written > 0 {
                feedbackBanner = "已将 \(written) 件愿望放进明天小木盘"
            } else {
                feedbackBanner = "已清空明天小木盘预约"
            }
        }
    }

    private struct TomorrowRankedRow: Identifiable {
        let rank: Int
        let plan: PlanItem
        let score: PlanFoggScoreBreakdown
        var id: String { plan.id }
    }

    private var tomorrowRankedRows: [TomorrowRankedRow] {
        tomorrowCandidates.enumerated().map { idx, item in
            TomorrowRankedRow(rank: idx + 1, plan: item.plan, score: item.score)
        }
    }

    private func tomorrowDeskPreviewCard(isStandalone: Bool) -> some View {
        let rows = tomorrowRankedRows
        let cap = tomorrowCapacity
        let validSelected = validTomorrowSelectedIds
        let topDefaultSet = Set(rows.prefix(cap).map(\.plan.id))
        let existingTomorrowCount = appState.tomorrowScheduledDeskPlans.count

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "sunrise.fill")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    Text("明日小木盘推荐")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                }

                Spacer()

                if !rows.isEmpty {
                    Text("已选 \(validSelected.count)/\(cap)")
                        .font(.system(size: 11.5, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
            }

            HStack(alignment: .top, spacing: 8) {
                Text("按综合评分 + 动机强烈度 + 添加时间顺序排好，默认勾选高分前 \(cap) 条，可手动微调。")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if !rows.isEmpty, Set(validSelected) != topDefaultSet {
                    Spacer(minLength: 4)
                    Button("按高分重勾") {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.easeOut(duration: 0.2)) {
                            tomorrowSelectedIds = topDefaultSet
                            tomorrowInlineHint = nil
                        }
                    }
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                    .fixedSize(horizontal: true, vertical: false)
                    .buttonStyle(.plain)
                }
            }

            if rows.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("暂时没有可排入明天的评分愿望")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("仅展示已标记福格要素且非「暂时无感」的愿望，绝不伪造分数。回到整理卡标一下动机、缩减行动量或绑定锚点即可自动生成推荐。")
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.surfaceMuted.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                VStack(spacing: 8) {
                    ForEach(rows) { row in
                        let plan = row.plan
                        let score = row.score
                        let isSelected = tomorrowSelectedIds.contains(plan.id)
                        let isAlreadyScheduled = appState.isPlanScheduledForTomorrowDesk(plan)

                        Button {
                            toggleTomorrowCandidateSelection(plan.id)
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 19, weight: .semibold))
                                    .foregroundColor(isSelected ? BotanicalTheme.primary : BotanicalTheme.textHint)
                                    .padding(.top, 1)

                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        Text("#\(row.rank)")
                                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundColor(row.rank <= cap ? BotanicalTheme.primaryDark : BotanicalTheme.textHint)

                                        Text(plan.name)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.textPrimary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        Spacer(minLength: 4)

                                        if isAlreadyScheduled {
                                            Text("已预约")
                                                .font(.system(size: 10.5, weight: .bold))
                                                .foregroundColor(BotanicalTheme.warmInk)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(BotanicalTheme.warmBg)
                                                .clipShape(Capsule())
                                                .fixedSize(horizontal: true, vertical: false)
                                        }
                                    }

                                    HStack(spacing: 6) {
                                        Text("\(score.totalScore)分")
                                            .font(.system(size: 10.5, weight: .bold))
                                            .monospacedDigit()
                                            .foregroundColor(BotanicalTheme.primaryDark)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2.5)
                                            .background(BotanicalTheme.primarySoft)
                                            .clipShape(Capsule())
                                            .lineLimit(1)

                                        if let mot = plan.motivationLevel {
                                            Text(mot.label)
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundColor(BotanicalTheme.textSecondary)
                                                .lineLimit(1)
                                        }

                                        if score.abilityScore > 0 {
                                            Text("已缩量")
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundColor(BotanicalTheme.textSecondary)
                                                .lineLimit(1)
                                        }

                                        if score.promptScore > 0 {
                                            Text("已绑锚点")
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundColor(BotanicalTheme.primaryDark)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(isSelected ? BotanicalTheme.primarySoft.opacity(0.62) : BotanicalTheme.surfaceMuted.opacity(0.58))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(isSelected ? BotanicalTheme.primary.opacity(0.38) : BotanicalTheme.border, lineWidth: 0.85)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let tomorrowInlineHint {
                    Text(tomorrowInlineHint)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.warmInk)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .transition(.opacity)
                }

                let canClearExisting = validSelected.isEmpty && existingTomorrowCount > 0
                let isButtonDisabled = validSelected.isEmpty && !canClearExisting

                Button {
                    commitTomorrowDeskSelection()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: canClearExisting ? "arrow.uturn.backward" : "sunrise.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(
                            validSelected.isEmpty
                                ? (canClearExisting ? "清空明天小木盘预约" : "请至少勾选 1 件愿望")
                                : "放进明天小木盘（\(validSelected.count)/\(cap)）"
                        )
                        .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundColor(isButtonDisabled ? BotanicalTheme.textHint : BotanicalTheme.onPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background {
                        if isButtonDisabled {
                            BotanicalTheme.surfaceMuted
                        } else {
                            BotanicalTheme.primaryGradient
                        }
                    }
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                .disabled(isButtonDisabled)
                .padding(.top, 2)
            }

            if isStandalone, currentPlan != nil {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        showTomorrowPreview = false
                        tomorrowInlineHint = nil
                    }
                } label: {
                    Text("返回继续整理剩余愿望")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
        )
    }

    private var emptyDeclutterState: some View {
        VStack(spacing: 14) {
            VStack(spacing: 10) {
                Image("CanopyEmptyArchive")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 78, height: 78)

                Text("这一轮已经整理完啦")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Text(
                    tomorrowCandidates.isEmpty
                        ? "给愿望标好福格要素后，明天会按综合评分与添加顺序自动排进小木盘。"
                        : "已按综合评分、动机强烈度与添加顺序为你排好明日推荐，可直接确认放入。"
                )
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .padding(.horizontal, 14)
            .background(BotanicalTheme.surface.opacity(0.86))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            tomorrowDeskPreviewCard(isStandalone: false)

            if !skippedIds.isEmpty {
                Button("再看一遍刚才留下的") {
                    withAnimation {
                        skippedIds.removeAll()
                        activePlanId = candidates.first?.id
                        feedbackBanner = nil
                    }
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(BotanicalTheme.primary)
                .padding(.top, 2)
            }
        }
    }
}
