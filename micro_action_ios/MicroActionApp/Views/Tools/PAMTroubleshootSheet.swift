import SwiftUI

enum PAMTroubleshootTarget {
    case anchor(anchorId: String)
    case habit(habitId: String)
    case plan(planId: String)
    case general
}

/// 第二批：15 秒 P→A→M 排障树（含福格能力链 5 要素诊断、次建议切换、多关联项选择与零兜底原地修复）
struct PAMTroubleshootSheet: View {
    let target: PAMTroubleshootTarget

    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    private enum AnchorBoundSelection: Hashable {
        case habit(String)
        case plan(String)
    }

    private struct AnchorBoundOption: Identifiable, Hashable {
        let selection: AnchorBoundSelection
        let title: String
        let kindLabel: String

        var id: String {
            switch selection {
            case .habit(let id): return "h_\(id)"
            case .plan(let id): return "p_\(id)"
            }
        }
    }

    @State private var selectedStage: PAMPrimaryStage = .prompt
    @State private var selectedFactor: AbilityChainFactor = .time
    @State private var promptHasCue: Bool = false
    @State private var promptHasPhysical: Bool = false
    @State private var isHiddenFear: Bool = true
    @State private var useSecondarySuggestion: Bool = false
    @State private var selectedAnchorBoundItem: AnchorBoundSelection? = nil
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

    private var activeSuggestion: PAMActionSuggestion {
        if useSecondarySuggestion, let secondary = resolution.secondarySuggestion {
            return secondary
        }
        return resolution.primarySuggestion
    }

    private var activeActionTitle: String {
        if useSecondarySuggestion, let secondaryTitle = resolution.secondaryActionTitle {
            return secondaryTitle
        }
        return resolution.primaryActionTitle
    }

    private var anchorBoundOptions: [AnchorBoundOption] {
        guard case .anchor(let anchorId) = target,
              let anchor = appState.anchors.first(where: { $0.id == anchorId }) else {
            return []
        }
        let habitOpts = appState.activeHabits
            .filter { anchor.habitIds.contains($0.id) }
            .map { AnchorBoundOption(selection: .habit($0.id), title: $0.name, kindLabel: "习惯") }
        let planOpts = appState.ongoingPlans
            .filter { anchor.planIds.contains($0.id) }
            .map { AnchorBoundOption(selection: .plan($0.id), title: $0.name, kindLabel: "愿望") }
        return habitOpts + planOpts
    }

    private var suggestionRequiresBoundItem: Bool {
        guard case .anchor = target else { return false }
        switch activeSuggestion {
        case .shrinkStarterStep, .gentleDowngrade, .releaseOrCapsule:
            return true
        case .switchAnchorCue, .addPhysicalCue:
            return false
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(targetTitle)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    stageSelectorBar
                    stageDetailInputCard
                    diagnosisResultCard
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("卡住了？找原因")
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

    private var stageSelectorBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("主要是哪一步卡住了？")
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
                            useSecondarySuggestion = false
                            fixInputText = ""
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
            Toggle("已接在固定日常动作后面（如刷牙后）", isOn: $promptHasCue)
                .font(.system(size: 12.5))
                .tint(BotanicalTheme.primary)
                .onChange(of: promptHasCue) { _ in
                    useSecondarySuggestion = false
                    fixInputText = ""
                    appliedMessage = nil
                }
            Toggle("在顺眼的位置放了提醒物品（如桌上放书）", isOn: $promptHasPhysical)
                .font(.system(size: 12.5))
                .tint(BotanicalTheme.primary)
                .onChange(of: promptHasPhysical) { _ in
                    useSecondarySuggestion = false
                    fixInputText = ""
                    appliedMessage = nil
                }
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
                useSecondarySuggestion = false
                fixInputText = ""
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

            Button("太大了有点发怵") {
                SensoryFeedbackService.shared.selection()
                isHiddenFear = true
                useSecondarySuggestion = false
                fixInputText = ""
                appliedMessage = nil
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(fearFg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(fearBg)
            .clipShape(Capsule())
            .buttonStyle(.plain)

            Button("真不需要了") {
                SensoryFeedbackService.shared.selection()
                isHiddenFear = false
                useSecondarySuggestion = false
                fixInputText = ""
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
        let options = anchorBoundOptions
        let missingBoundItem = suggestionRequiresBoundItem && options.isEmpty

        return VStack(alignment: .leading, spacing: 10) {
            Text("建议：\(card.diagnosisTitle)")
                .font(.system(size: 14, weight: .heavy))
                .foregroundColor(BotanicalTheme.warmInk)

            Text(card.diagnosisDetail)
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3.5)

            // 渲染引擎次建议切换
            if let secondaryTitle = card.secondaryActionTitle, card.secondarySuggestion != nil {
                VStack(alignment: .leading, spacing: 6) {
                    Text("调整方向")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.textSecondary)

                    HStack(spacing: 8) {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            useSecondarySuggestion = false
                            fixInputText = ""
                            appliedMessage = nil
                        } label: {
                            Text("首选 · \(card.primaryActionTitle)")
                                .font(.system(size: 11.5, weight: !useSecondarySuggestion ? .bold : .medium))
                                .foregroundColor(!useSecondarySuggestion ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(!useSecondarySuggestion ? BotanicalTheme.primary : BotanicalTheme.surface)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            SensoryFeedbackService.shared.selection()
                            useSecondarySuggestion = true
                            fixInputText = ""
                            appliedMessage = nil
                        } label: {
                            Text("备选 · \(secondaryTitle)")
                                .font(.system(size: 11.5, weight: useSecondarySuggestion ? .bold : .medium))
                                .foregroundColor(useSecondarySuggestion ? BotanicalTheme.onPrimary : BotanicalTheme.warmInk)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(useSecondarySuggestion ? BotanicalTheme.anchorAccent : BotanicalTheme.surface)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // 多关联项选择器 & 无关联项明确提示
            if suggestionRequiresBoundItem {
                if options.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(BotanicalTheme.signal)
                        Text("该锚点尚未关联任何进行中的愿望或习惯，请先在锚点详情页底部关联 1 项后再调整")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.signal)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .background(BotanicalTheme.signalSoft.opacity(0.7))
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(options.count > 1 ? "选择要调整的关联行动（共 \(options.count) 项）" : "将调整关联行动")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textSecondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(options) { opt in
                                    let isPicked = resolvedAnchorBoundSelection(in: options) == opt.selection
                                    Button {
                                        SensoryFeedbackService.shared.selection()
                                        selectedAnchorBoundItem = opt.selection
                                        appliedMessage = nil
                                    } label: {
                                        HStack(spacing: 4) {
                                            Text(opt.kindLabel)
                                                .font(.system(size: 10, weight: .bold))
                                                .opacity(0.8)
                                            Text(opt.title)
                                                .font(.system(size: 12, weight: isPicked ? .bold : .medium))
                                                .lineLimit(1)
                                        }
                                        .foregroundColor(isPicked ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(isPicked ? BotanicalTheme.primary : BotanicalTheme.surface)
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }

            if activeSuggestion != .releaseOrCapsule && !missingBoundItem {
                TextField(placeholderForSuggestion(activeSuggestion), text: $fixInputText)
                    .font(.system(size: 13))
                    .padding(11)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.8))

                if activeSuggestion == .switchAnchorCue {
                    let validation = AnchorCueValidation.validate(fixInputText)
                    if let message = validation.hintMessage, !validation.isEmpty {
                        let iconName = validation.isSpecificTrailingAction ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                        let tintColor: Color = validation.isSpecificTrailingAction ? BotanicalTheme.primary : BotanicalTheme.signal
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: iconName)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(tintColor)
                                .padding(.top, 2)
                            Text(message)
                                .font(.system(size: 11))
                                .foregroundColor(tintColor)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(8)
                        .background(tintColor.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }

            if let appliedMessage {
                Text(appliedMessage)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }

            Button {
                applySuggestion(activeSuggestion)
            } label: {
                Text(activeActionTitle)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(missingBoundItem ? BotanicalTheme.textHint.opacity(0.45) : BotanicalTheme.primary)
                    .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .disabled(missingBoundItem)
        }
        .padding(15)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
    }

    private func resolvedAnchorBoundSelection(in options: [AnchorBoundOption]) -> AnchorBoundSelection? {
        if let selectedAnchorBoundItem,
           options.contains(where: { $0.selection == selectedAnchorBoundItem }) {
            return selectedAnchorBoundItem
        }
        return options.first?.selection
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
            selectedAnchorBoundItem = anchorBoundOptions.first?.selection
        } else if case .habit(let hid) = target {
            let anchors = appState.boundAnchors(forHabitId: hid)
            promptHasCue = anchors.contains { $0.trimmedLifeCueAction != nil }
            promptHasPhysical = anchors.contains { $0.trimmedPhysicalCue != nil }
        } else if case .plan(let pid) = target {
            let anchors = appState.boundAnchors(forPlanId: pid)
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
            // 修复写回轨道死锁：补写生活尾动作时，有有效定时则升级为 .dualTrack，无定时则走 .lifeCue，绝不锁死 .timedClock
            let resolvedTrack = a.resolvedTrackForUpdatedCue(draft)
            appState.updateAnchorCueDetails(
                anchorId: a.id,
                triggerTrack: resolvedTrack,
                lifeCueAction: draft,
                roughWindow: a.roughWindow,
                physicalCue: a.trimmedPhysicalCue
            )
            promptHasCue = true
            appliedMessage = "已改好锚点尾动作「\(draft)」"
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
            promptHasPhysical = true
            appliedMessage = "已加上视线提示物「\(draft)」"
        case .shrinkStarterStep:
            guard let picked = resolvedAnchorBoundSelection(in: anchorBoundOptions) else {
                appliedMessage = "该锚点暂未绑定进行中的愿望或习惯，请先关联后再调整"
                return
            }
            guard !draft.isEmpty else {
                appliedMessage = "请输入具体的 30 秒微步后点击应用"
                return
            }
            switch picked {
            case .habit(let hid):
                appState.updateHabitStarterStep(id: hid, starterStep: draft, markReviewed: true)
                appState.updateHabitAbilityTiny(id: hid, isTiny: true)
                appliedMessage = "已把所选习惯的起手步缩为「\(draft)」"
            case .plan(let pid):
                _ = appState.addSubPlan(parentId: pid, name: draft)
                appState.updatePlanAbilityTiny(id: pid, isTiny: true)
                appliedMessage = "已为所选愿望拆出起手微步「\(draft)」"
            }
        case .gentleDowngrade:
            guard let picked = resolvedAnchorBoundSelection(in: anchorBoundOptions) else {
                appliedMessage = "该锚点暂未绑定进行中的愿望或习惯，请先关联后再调整"
                return
            }
            guard !draft.isEmpty else {
                appliedMessage = "请先输入更温柔的新名字"
                return
            }
            switch picked {
            case .habit(let hid):
                appState.applyHabitWarmthDowngrade(habitId: hid, newMiniName: draft)
                appliedMessage = "已将所选习惯温柔改小为「\(draft)」"
            case .plan(let pid):
                appState.applyWarmthDowngrade(planId: pid, newMiniName: draft)
                appliedMessage = "已将所选愿望温柔改小为「\(draft)」"
            }
        case .releaseOrCapsule:
            guard let picked = resolvedAnchorBoundSelection(in: anchorBoundOptions) else {
                appliedMessage = "该锚点暂未绑定进行中的愿望或习惯"
                return
            }
            switch picked {
            case .habit(let hid):
                appState.hibernateHabitFromDeclutter(id: hid)
                appliedMessage = "已让所选习惯先去林间休眠"
            case .plan(let pid):
                appState.updatePlanMotivation(id: pid, level: .low)
                appliedMessage = "已将所选愿望设为 14 天安静冷却"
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
                let resolvedTrack = existing.resolvedTrackForUpdatedCue(draft)
                appState.updateAnchorCueDetails(
                    anchorId: existing.id,
                    triggerTrack: resolvedTrack,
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
                roughWindow: nil
            ) {
                appState.toggleHabitAnchorBinding(anchorId: created.id, habitId: habitId)
            }
            promptHasCue = true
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
                promptHasPhysical = true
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
                let nextTrack = anchor.resolvedTrackForUpdatedCue(nextCue)
                appState.updateAnchorCueDetails(
                    anchorId: anchor.id,
                    triggerTrack: nextTrack,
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
                roughWindow: nil,
                physicalCue: suggestion == .addPhysicalCue ? draft : nil
            ) {
                appState.togglePlanAnchorBinding(anchorId: created.id, planId: planId)
                appliedMessage = "已新建生活提示锚点并绑定此愿望"
            }
        }
    }
}
