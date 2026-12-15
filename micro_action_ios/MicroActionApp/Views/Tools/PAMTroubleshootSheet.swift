import SwiftUI

enum PAMTroubleshootTarget {
    case anchor(anchorId: String)
    case habit(habitId: String)
    case plan(planId: String)
    case general
}

/// 第二批：15 秒 P→A→M 排障树（含福格能力链 5 要素诊断与零兜底原地修复）
struct PAMTroubleshootSheet: View {
    let target: PAMTroubleshootTarget

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedStage: PAMPrimaryStage = .prompt
    @State private var selectedFactor: AbilityChainFactor = .time
    @State private var promptHasCue: Bool = false
    @State private var promptHasPhysical: Bool = false
    @State private var isHiddenFear: Bool = true
    @State private var fixInputText: String = ""
    @State private var appliedMessage: String? = nil

    private var targetTitle: String {
        switch target {
        case .anchor(let id):
            return appState.anchors.first(where: { $0.id == id })?.name ?? "当前锚点"
        case .habit(let id):
            return appState.habits.first(where: { $0.id == id })?.name ?? "当前微习惯"
        case .plan(let id):
            return appState.plans.first(where: { $0.id == id })?.name ?? "当前愿望"
        case .general:
            return "卡住的那件事"
        }
    }

    private var resolution: PAMResolutionCard {
        switch selectedStage {
        case .prompt:
            return PAMTroubleshootEngine.resolveForPrompt(
                hasCue: promptHasCue,
                hasPhysicalCue: promptHasPhysical
            )
        case .ability:
            return PAMTroubleshootEngine.resolveForAbility(factor: selectedFactor)
        case .motivation:
            return PAMTroubleshootEngine.resolveForMotivation(isHiddenFear: isHiddenFear)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBanner
                    stageSelectorBar
                    stageDetailInputCard
                    diagnosisResultCard
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("15 秒 P→A→M 排障")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear { syncInitialTargetFlags() }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }

    private var headerBanner: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("针对「\(targetTitle)」做一次 15 秒温和诊断")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            Text("顺着 P（提示）→ A（能力链 5 要素）→ M（真实动机）摸清卡点，只改小一步，绝不怪自己。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var stageSelectorBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("你觉得主要是哪一环卡住了？")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textSecondary)

            HStack(spacing: 8) {
                ForEach(PAMPrimaryStage.allCases) { stage in
                    let active = selectedStage == stage
                    let fg: Color = active ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary
                    let bg: Color = active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                            selectedStage = stage
                            appliedMessage = nil
                        }
                    } label: {
                        Text(stage.stepIndexLabel)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(fg)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(bg)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var stageDetailInputCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(selectedStage.questionTitle)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            Text(selectedStage.hintSummary)
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)

            if selectedStage == .prompt {
                promptCheckToggles
            } else if selectedStage == .ability {
                abilityFactorGrid
            } else {
                motivationForkButtons
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 6)
    }

    private var promptCheckToggles: some View {
        VStack(spacing: 8) {
            Toggle("已经绑好了具体生活尾动作（如：放回牙刷后）", isOn: $promptHasCue)
                .font(.system(size: 12.5))
                .tint(BotanicalTheme.primary)
            Toggle("在必经视线上放了实物提示（如：水杯旁放书）", isOn: $promptHasPhysical)
                .font(.system(size: 12.5))
                .tint(BotanicalTheme.primary)
        }
    }

    private var abilityFactorGrid: some View {
        VStack(spacing: 7) {
            ForEach(AbilityChainFactor.allCases) { factor in
                abilityFactorRow(factor)
            }
        }
    }

    private func abilityFactorRow(_ factor: AbilityChainFactor) -> some View {
        let active = selectedFactor == factor
        let fg: Color = active ? BotanicalTheme.primaryDark : BotanicalTheme.textPrimary
        let bg: Color = active ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted
        return Button {
            SensoryFeedbackService.shared.selection()
            withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                selectedFactor = factor
                appliedMessage = nil
            }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: factor.symbolName)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(active ? BotanicalTheme.primary : BotanicalTheme.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(factor.title)
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(fg)
                    Text(factor.symptomQuestion)
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
            }
            .padding(10)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var motivationForkButtons: some View {
        HStack(spacing: 8) {
            let fearFg: Color = isHiddenFear ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary
            let fearBg: Color = isHiddenFear ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
            let dropFg: Color = !isHiddenFear ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary
            let dropBg: Color = !isHiddenFear ? BotanicalTheme.textSecondary : BotanicalTheme.surfaceMuted

            Button("其实是偏大有点怵") {
                SensoryFeedbackService.shared.selection()
                isHiddenFear = true
                appliedMessage = nil
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(fearFg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(fearBg)
            .clipShape(Capsule())
            .buttonStyle(.plain)

            Button("真不需要了 · 放手") {
                SensoryFeedbackService.shared.selection()
                isHiddenFear = false
                appliedMessage = nil
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(dropFg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(dropBg)
            .clipShape(Capsule())
            .buttonStyle(.plain)
        }
    }

    private var diagnosisResultCard: some View {
        let card = resolution
        return VStack(alignment: .leading, spacing: 10) {
            Text("诊断处方：\(card.diagnosisTitle)")
                .font(.system(size: 14, weight: .heavy))
                .foregroundColor(BotanicalTheme.warmInk)

            Text(card.diagnosisDetail)
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3.5)

            if card.primarySuggestion != .releaseOrCapsule {
                TextField(placeholderForSuggestion(card.primarySuggestion), text: $fixInputText)
                    .font(.system(size: 13))
                    .padding(11)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.8))
            }

            if let appliedMessage {
                Text(appliedMessage)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }

            Button {
                applySuggestion(card.primarySuggestion)
            } label: {
                Text(card.primaryActionTitle)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(BotanicalTheme.primary)
                    .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        }
        .padding(15)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
    }

    private func placeholderForSuggestion(_ suggestion: PAMActionSuggestion) -> String {
        switch suggestion {
        case .switchAnchorCue: return "填写更顺手的生活尾动作（如：倒完水放下杯后）"
        case .addPhysicalCue: return "填写放在必经视线上的提示物（如：桌面放书）"
        case .shrinkStarterStep: return "写出 30 秒以内能完成的极微步..."
        case .gentleDowngrade: return "写一个更温柔降档的新名字..."
        case .releaseOrCapsule: return ""
        }
    }

    private func syncInitialTargetFlags() {
        if case .anchor(let aid) = target,
           let a = appState.anchors.first(where: { $0.id == aid }) {
            promptHasCue = a.trimmedLifeCueAction != nil
            promptHasPhysical = a.trimmedPhysicalCue != nil
        } else if case .habit(let hid) = target {
            let anchors = appState.boundAnchors(forHabitId: hid)
            promptHasCue = anchors.contains { $0.trimmedLifeCueAction != nil }
            promptHasPhysical = anchors.contains { $0.trimmedPhysicalCue != nil }
        }
    }

    private func applySuggestion(_ suggestion: PAMActionSuggestion) {
        SensoryFeedbackService.shared.microStepComplete()
        let draft = fixInputText.trimmingCharacters(in: .whitespacesAndNewlines)

        switch target {
        case .anchor(let anchorId):
            applyToAnchor(anchorId: anchorId, suggestion: suggestion, draft: draft)
        case .habit(let habitId):
            applyToHabit(habitId: habitId, suggestion: suggestion, draft: draft)
        case .plan(let planId):
            applyToPlan(planId: planId, suggestion: suggestion, draft: draft)
        case .general:
            appliedMessage = "已记下排障方向，可在对应习惯或锚点卡片直接修改！"
        }
    }

    private func applyToAnchor(anchorId: String, suggestion: PAMActionSuggestion, draft: String) {
        guard let a = appState.anchors.first(where: { $0.id == anchorId }) else { return }
        switch suggestion {
        case .switchAnchorCue:
            guard !draft.isEmpty else {
                appliedMessage = "请先在上方填写新的顺手尾动作后再应用"
                return
            }
            appState.updateAnchorCueDetails(
                anchorId: a.id,
                triggerTrack: a.effectiveTriggerTrack,
                lifeCueAction: draft,
                roughWindow: a.roughWindow,
                physicalCue: a.trimmedPhysicalCue
            )
            appliedMessage = "已无痛改好锚点尾动作「\(draft)」"
        case .addPhysicalCue:
            guard !draft.isEmpty else {
                appliedMessage = "请先写一件放眼就能看见的小物件"
                return
            }
            appState.updateAnchorCueDetails(
                anchorId: a.id,
                triggerTrack: a.effectiveTriggerTrack,
                lifeCueAction: a.trimmedLifeCueAction,
                roughWindow: a.roughWindow,
                physicalCue: draft
            )
            appliedMessage = "已加上视线提示物「\(draft)」"
        case .shrinkStarterStep, .gentleDowngrade:
            if let hid = a.habitIds.first, !draft.isEmpty {
                appState.updateHabitStarterStep(id: hid, starterStep: draft, markReviewed: true)
                appliedMessage = "已把关联习惯的起手步缩为「\(draft)」"
            } else if let pid = a.planIds.first, !draft.isEmpty {
                _ = appState.addSubPlan(parentId: pid, name: draft)
                appliedMessage = "已为关联愿望拆出起手微步「\(draft)」"
            } else {
                appliedMessage = "请输入具体的 30 秒微步后点击应用"
            }
        case .releaseOrCapsule:
            if let hid = a.habitIds.first {
                appState.hibernateHabitFromDeclutter(id: hid)
                appliedMessage = "已让关联习惯先去林间休眠"
            } else {
                appliedMessage = "已为你确认放下无感项，随时可到锚点页解绑"
            }
        }
    }

    private func applyToHabit(habitId: String, suggestion: PAMActionSuggestion, draft: String) {
        switch suggestion {
        case .switchAnchorCue:
            guard !draft.isEmpty else {
                appliedMessage = "请先填写想绑定的生活尾动作"
                return
            }
            if let existing = appState.boundAnchors(forHabitId: habitId).first {
                appState.updateAnchorCueDetails(
                    anchorId: existing.id,
                    triggerTrack: existing.effectiveTriggerTrack,
                    lifeCueAction: draft,
                    roughWindow: existing.roughWindow,
                    physicalCue: existing.trimmedPhysicalCue
                )
            } else if let created = appState.addAnchor(
                name: draft,
                triggerTime: "",
                repeatCycle: .daily,
                alarmEnabled: false,
                reminderEnabled: false,
                triggerTrack: .lifeCue,
                lifeCueAction: draft,
                roughWindow: AnchorRoughWindow.current()
            ) {
                appState.toggleHabitAnchorBinding(anchorId: created.id, habitId: habitId)
            }
            appliedMessage = "已绑到生活尾动作「\(draft)」"
        case .addPhysicalCue:
            guard !draft.isEmpty else {
                appliedMessage = "请先写一件眼前可见的实物"
                return
            }
            if let existing = appState.boundAnchors(forHabitId: habitId).first {
                appState.updateAnchorCueDetails(
                    anchorId: existing.id,
                    triggerTrack: existing.effectiveTriggerTrack,
                    lifeCueAction: existing.trimmedLifeCueAction,
                    roughWindow: existing.roughWindow,
                    physicalCue: draft
                )
                appliedMessage = "已更新锚点视线提示物「\(draft)」"
            } else {
                appliedMessage = "请先给这个习惯绑定一个生活锚点"
            }
        case .shrinkStarterStep:
            guard !draft.isEmpty else {
                appliedMessage = "请先写出 30 秒以内能做到的极微步"
                return
            }
            appState.updateHabitStarterStep(id: habitId, starterStep: draft, markReviewed: true)
            appState.updateHabitAbilityTiny(id: habitId, isTiny: true)
            appliedMessage = "已将起手微步改小为「\(draft)」"
        case .gentleDowngrade:
            guard !draft.isEmpty else {
                appliedMessage = "请先输入更温柔的新名字"
                return
            }
            appState.applyHabitWarmthDowngrade(habitId: habitId, newMiniName: draft)
            appliedMessage = "已温情降档为「\(draft)」"
        case .releaseOrCapsule:
            appState.hibernateHabitFromDeclutter(id: habitId)
            appliedMessage = "已将此习惯送去林间休眠养根，随时可唤醒"
        }
    }

    private func applyToPlan(planId: String, suggestion: PAMActionSuggestion, draft: String) {
        switch suggestion {
        case .shrinkStarterStep:
            guard !draft.isEmpty else {
                appliedMessage = "请先输入一个 30 秒起手小步"
                return
            }
            _ = appState.addSubPlan(parentId: planId, name: draft)
            appState.updatePlanAbilityTiny(id: planId, isTiny: true)
            appliedMessage = "已拆分出起手子步「\(draft)」"
        case .gentleDowngrade:
            guard !draft.isEmpty else {
                appliedMessage = "请先输入改小后的愿望标题"
                return
            }
            appState.applyWarmthDowngrade(planId: planId, newMiniName: draft)
            appliedMessage = "已将愿望温情改小为「\(draft)」"
        case .releaseOrCapsule:
            appState.updatePlanMotivation(id: planId, level: .low)
            appliedMessage = "已标为暂时无感，进入 14 天安静冷却"
        case .switchAnchorCue, .addPhysicalCue:
            guard !draft.isEmpty else {
                appliedMessage = "请先填写具体提示线索"
                return
            }
            if let anchor = appState.boundAnchors(forPlanId: planId).first {
                let nextCue = (suggestion == .switchAnchorCue) ? draft : anchor.trimmedLifeCueAction
                let nextPhy = (suggestion == .addPhysicalCue) ? draft : anchor.trimmedPhysicalCue
                appState.updateAnchorCueDetails(
                    anchorId: anchor.id,
                    triggerTrack: anchor.effectiveTriggerTrack,
                    lifeCueAction: nextCue,
                    roughWindow: anchor.roughWindow,
                    physicalCue: nextPhy
                )
                appliedMessage = "已更新关联锚点提示"
            } else if let created = appState.addAnchor(
                name: draft,
                triggerTime: "",
                repeatCycle: .daily,
                alarmEnabled: false,
                reminderEnabled: false,
                triggerTrack: .lifeCue,
                lifeCueAction: suggestion == .switchAnchorCue ? draft : nil,
                roughWindow: AnchorRoughWindow.current(),
                physicalCue: suggestion == .addPhysicalCue ? draft : nil
            ) {
                appState.togglePlanAnchorBinding(anchorId: created.id, planId: planId)
                appliedMessage = "已新建生活提示锚点并绑定此愿望"
            }
        }
    }
}
