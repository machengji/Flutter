import SwiftUI

enum PAMTroubleshootTarget: Equatable {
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
    @State private var aiResult: AiTroubleshootStepsResult? = nil
    @State private var isLoadingAiSteps: Bool = false
    @State private var aiErrorMessage: String? = nil
    @State private var aiRequestToken: String = ""
    @State private var aiFetchTask: Task<Void, Never>? = nil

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

    private let quickCuePresets = ["刷完牙后", "倒完水后", "合电脑后"]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(targetTitle)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(BotanicalTheme.warmBg)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    stageSelectorBar
                    stageDetailInputCard
                    diagnosisResultCard
                }
                .padding(18)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .navigationTitle("卡住了？")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear {
                syncInitialTargetFlags()
                triggerAiTroubleshootFetchIfNeeded()
            }
            .onDisappear {
                aiFetchTask?.cancel()
                aiFetchTask = nil
            }
            .onChange(of: target) { _ in
                selectedStage = .prompt
                useSecondarySuggestion = false
                fixInputText = ""
                appliedMessage = nil
                syncInitialTargetFlags()
                triggerAiTroubleshootFetchIfNeeded()
            }
            .onChange(of: selectedStage) { _ in
                triggerAiTroubleshootFetchIfNeeded()
            }
            .onChange(of: selectedFactor) { _ in
                if selectedStage == .ability {
                    triggerAiTroubleshootFetchIfNeeded()
                }
            }
            .onChange(of: isHiddenFear) { _ in
                if selectedStage == .motivation {
                    triggerAiTroubleshootFetchIfNeeded()
                }
            }
            .onChange(of: useSecondarySuggestion) { _ in
                triggerAiTroubleshootFetchIfNeeded()
            }
            .onChange(of: appState.isAiSmartEnhancementActive) { _ in
                triggerAiTroubleshootFetchIfNeeded()
            }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }

    private var stageSelectorBar: some View {
        HStack(spacing: 8) {
            ForEach(PAMPrimaryStage.allCases) { stage in
                let active = selectedStage == stage
                let fg: Color = active ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary
                let bg: Color = active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.smartMarkUserInteraction()
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.85)) {
                        selectedStage = stage
                        useSecondarySuggestion = false
                        fixInputText = ""
                        appliedMessage = nil
                    }
                } label: {
                    Text(stage.stepIndexLabel)
                        .font(.system(size: 12.5, weight: .bold))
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

    @ViewBuilder
    private var stageDetailInputCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if selectedStage == .prompt {
                promptCheckToggles
            } else if selectedStage == .ability {
                abilityFactorGrid
            } else {
                motivationForkButtons
            }
        }
        .padding(13)
        .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 6)
    }

    private var promptCheckToggles: some View {
        VStack(spacing: 6) {
            Toggle("接在日常动作后", isOn: $promptHasCue)
                .font(.system(size: 13))
                .tint(BotanicalTheme.primary)
                .onChange(of: promptHasCue) { _ in
                    appState.smartMarkUserInteraction()
                    useSecondarySuggestion = false
                    fixInputText = ""
                    appliedMessage = nil
                }
            Toggle("眼前放了提醒物", isOn: $promptHasPhysical)
                .font(.system(size: 13))
                .tint(BotanicalTheme.primary)
                .onChange(of: promptHasPhysical) { _ in
                    appState.smartMarkUserInteraction()
                    useSecondarySuggestion = false
                    fixInputText = ""
                    appliedMessage = nil
                }
        }
    }

    private var abilityFactorGrid: some View {
        let columns = [
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8)
        ]
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(AbilityChainFactor.allCases) { factor in
                abilityFactorChip(factor)
            }
        }
    }

    private func abilityFactorChip(_ factor: AbilityChainFactor) -> some View {
        let active = selectedFactor == factor
        let fg: Color = active ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary
        let bg: Color = active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
        return Button {
            SensoryFeedbackService.shared.selection()
            appState.smartMarkUserInteraction()
            withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                selectedFactor = factor
                useSecondarySuggestion = false
                fixInputText = ""
                appliedMessage = nil
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: factor.symbolName)
                    .font(.system(size: 11.5, weight: .bold))
                Text(factor.title)
                    .font(.system(size: 12, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundColor(fg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .padding(.horizontal, 6)
            .background(bg)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var motivationForkButtons: some View {
        HStack(spacing: 8) {
            let fearFg: Color = isHiddenFear ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary
            let fearBg: Color = isHiddenFear ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
            let dropFg: Color = !isHiddenFear ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary
            let dropBg: Color = !isHiddenFear ? BotanicalTheme.textSecondary : BotanicalTheme.surfaceMuted

            Button("太大发怵") {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                isHiddenFear = true
                useSecondarySuggestion = false
                fixInputText = ""
                appliedMessage = nil
            }
            .font(.system(size: 12.5, weight: .bold))
            .foregroundColor(fearFg)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(fearBg)
            .clipShape(Capsule())
            .buttonStyle(.plain)

            Button("真不需要了") {
                SensoryFeedbackService.shared.selection()
                appState.smartMarkUserInteraction()
                isHiddenFear = false
                useSecondarySuggestion = false
                fixInputText = ""
                appliedMessage = nil
            }
            .font(.system(size: 12.5, weight: .bold))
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
            if let secondaryTitle = card.secondaryActionTitle, card.secondarySuggestion != nil {
                HStack(spacing: 8) {
                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.smartMarkUserInteraction()
                        useSecondarySuggestion = false
                        fixInputText = ""
                        appliedMessage = nil
                    } label: {
                        Text(card.primaryActionTitle)
                            .font(.system(size: 12, weight: !useSecondarySuggestion ? .bold : .medium))
                            .foregroundColor(!useSecondarySuggestion ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(!useSecondarySuggestion ? BotanicalTheme.primary : BotanicalTheme.surface)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        SensoryFeedbackService.shared.selection()
                        appState.smartMarkUserInteraction()
                        useSecondarySuggestion = true
                        fixInputText = ""
                        appliedMessage = nil
                    } label: {
                        Text(secondaryTitle)
                            .font(.system(size: 12, weight: useSecondarySuggestion ? .bold : .medium))
                            .foregroundColor(useSecondarySuggestion ? BotanicalTheme.onPrimary : BotanicalTheme.warmInk)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(useSecondarySuggestion ? BotanicalTheme.anchorAccent : BotanicalTheme.surface)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(hintLineForSuggestion(activeSuggestion, fallback: card.diagnosisDetail))
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)

            if appState.isAiSmartEnhancementActive && activeSuggestion != .releaseOrCapsule {
                aiTroubleshootCard
            }

            if activeSuggestion == .switchAnchorCue {
                HStack(spacing: 6) {
                    ForEach(quickCuePresets, id: \.self) { preset in
                        Button(preset) {
                            SensoryFeedbackService.shared.selection()
                            appState.smartMarkUserInteraction()
                            fixInputText = preset
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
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
                        Text("请先在锚点页绑定 1 个行动")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.signal)
                    }
                    .padding(10)
                    .background(BotanicalTheme.signalSoft.opacity(0.7))
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        if options.count > 1 {
                            Text("调整哪一项")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.textSecondary)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 7) {
                                ForEach(options) { opt in
                                    let isPicked = resolvedAnchorBoundSelection(in: options) == opt.selection
                                    Button {
                                        SensoryFeedbackService.shared.selection()
                                        appState.smartMarkUserInteraction()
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
                        HStack(alignment: .center, spacing: 6) {
                            Image(systemName: iconName)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(tintColor)
                            Text(message)
                                .font(.system(size: 11))
                                .foregroundColor(tintColor)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(tintColor.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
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
                Text(submitButtonTitle(for: activeSuggestion))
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
        .padding(14)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
    }

    private func hintLineForSuggestion(_ suggestion: PAMActionSuggestion, fallback: String) -> String {
        if selectedStage == .prompt {
            switch suggestion {
            case .switchAnchorCue: return "钉在每天常做的动作后，如刷完牙"
            case .addPhysicalCue: return "把提醒物放在必经视线处"
            case .shrinkStarterStep: return "先改小到 30 秒以内"
            case .gentleDowngrade: return "换个更轻松的叫法"
            case .releaseOrCapsule: return "先放一边，不记失败"
            }
        }
        return fallback
    }

    private func submitButtonTitle(for suggestion: PAMActionSuggestion) -> String {
        switch suggestion {
        case .switchAnchorCue: return "保存动作"
        case .addPhysicalCue: return "保存提醒物"
        case .shrinkStarterStep, .gentleDowngrade: return "保存"
        case .releaseOrCapsule: return "先放一放"
        }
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
        case .switchAnchorCue: return "写个日常动作后（如：倒完水后）"
        case .addPhysicalCue: return "写个眼前提醒物（如：桌面放书）"
        case .shrinkStarterStep: return "写 30 秒内能做完的一步"
        case .gentleDowngrade: return "写一个更轻的新名字"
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

    // MARK: - Build 20：任务定制 AI 30 秒微步

    private var aiTargetDescriptor: (targetKey: String, kind: String, subs: [String]) {
        switch target {
        case .anchor(let id):
            let subs = anchorBoundOptions.map(\.title)
            return ("anchor_\(id)", "锚点", subs)
        case .habit(let id):
            let starter = appState.habits.first(where: { $0.id == id })?.trimmedStarterStep
            return ("habit_\(id)", "习惯", starter.map { [$0] } ?? [])
        case .plan(let id):
            let subs = appState.directSubPlans(of: id).map(\.name)
            return ("plan_\(id)", "愿望", subs)
        case .general:
            return ("general", "通用卡点", [])
        }
    }

    private var currentAiRequestToken: String {
        let desc = aiTargetDescriptor
        let factorKey = selectedStage == .ability ? selectedFactor.rawValue : "none"
        return "\(desc.targetKey)|\(targetTitle)|\(selectedStage.rawValue)|\(factorKey)"
    }

    private func triggerAiTroubleshootFetchIfNeeded() {
        aiFetchTask?.cancel()
        aiFetchTask = nil

        guard appState.isAiSmartEnhancementActive, activeSuggestion != .releaseOrCapsule else {
            aiRequestToken = ""
            isLoadingAiSteps = false
            aiResult = nil
            aiErrorMessage = nil
            return
        }

        let desc = aiTargetDescriptor
        let stageLabel = selectedStage.stepIndexLabel
        let factorLabel = selectedStage == .ability ? selectedFactor.title : nil
        let nameSnapshot = targetTitle
        let token = currentAiRequestToken

        aiRequestToken = token
        isLoadingAiSteps = true
        aiErrorMessage = nil
        aiResult = nil

        aiFetchTask = Task {
            let res = await appState.requestAiTroubleshootSteps(
                targetKey: desc.targetKey,
                kind: desc.kind,
                name: nameSnapshot,
                subs: desc.subs,
                stage: stageLabel,
                factor: factorLabel
            )
            await MainActor.run {
                guard !Task.isCancelled,
                      aiRequestToken == token,
                      appState.isAiSmartEnhancementActive else {
                    return
                }
                isLoadingAiSteps = false
                switch res {
                case .success(let value):
                    aiResult = value
                    aiErrorMessage = nil
                case .failure(let error):
                    if error is CancellationError { return }
                    aiResult = nil
                    aiErrorMessage = error.localizedDescription
                }
            }
        }
    }

    private var aiTroubleshootCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Text("AI 定制 30 秒微步")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Spacer(minLength: 0)
                if isLoadingAiSteps {
                    ProgressView()
                        .scaleEffect(0.7)
                        .tint(BotanicalTheme.primary)
                }
            }

            if isLoadingAiSteps {
                Text("正在结合「\(targetTitle)」生成 30 秒微步…")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            } else if let err = aiErrorMessage, !err.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(err)
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.danger)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        appState.smartMarkUserInteraction()
                        triggerAiTroubleshootFetchIfNeeded()
                    } label: {
                        Text("点重试")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4.5)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            } else if let ai = aiResult {
                if !ai.diagnosis.isEmpty {
                    Text(ai.diagnosis)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(ai.microSteps.prefix(3).enumerated()), id: \.offset) { _, step in
                        Button {
                            SensoryFeedbackService.shared.selection()
                            appState.smartMarkUserInteraction()
                            fixInputText = step
                            appliedMessage = nil
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.turn.down.left")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                Text(step)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6.5)
                            .background(BotanicalTheme.surface)
                            .overlay(
                                Capsule().stroke(BotanicalTheme.primary.opacity(0.24), lineWidth: 0.8)
                            )
                            .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                    }

                    let cleanDaily = ai.dailyAction.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !cleanDaily.isEmpty {
                        Button {
                            SensoryFeedbackService.shared.selection()
                            appState.smartMarkUserInteraction()
                            fixInputText = cleanDaily
                            appliedMessage = nil
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "link")
                                    .font(.system(size: 10, weight: .bold))
                                Text("建议日常动作：\(cleanDaily)")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundColor(BotanicalTheme.warmInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(BotanicalTheme.signalSoft)
                            .overlay(
                                Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.8)
                            )
                            .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.98))
                    }
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.primarySoft.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.20), lineWidth: 0.8)
        )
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
                appliedMessage = "请先填一个日常动作"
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
            appliedMessage = "已改好「\(draft)」"
        case .addPhysicalCue:
            guard !draft.isEmpty else {
                appliedMessage = "请先写一个眼前提醒物"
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
            appliedMessage = "已加上「\(draft)」"
        case .shrinkStarterStep:
            guard let picked = resolvedAnchorBoundSelection(in: anchorBoundOptions) else {
                appliedMessage = "请先在锚点页绑定 1 个行动"
                return
            }
            guard !draft.isEmpty else {
                appliedMessage = "请先写 30 秒小步"
                return
            }
            switch picked {
            case .habit(let hid):
                appState.updateHabitStarterStep(id: hid, starterStep: draft, markReviewed: true)
                appState.updateHabitAbilityTiny(id: hid, isTiny: true)
                appliedMessage = "已缩为「\(draft)」"
            case .plan(let pid):
                _ = appState.addSubPlan(parentId: pid, name: draft)
                appState.updatePlanAbilityTiny(id: pid, isTiny: true)
                appliedMessage = "已拆出小步「\(draft)」"
            }
        case .gentleDowngrade:
            guard let picked = resolvedAnchorBoundSelection(in: anchorBoundOptions) else {
                appliedMessage = "请先在锚点页绑定 1 个行动"
                return
            }
            guard !draft.isEmpty else {
                appliedMessage = "请先写新名字"
                return
            }
            switch picked {
            case .habit(let hid):
                appState.applyHabitWarmthDowngrade(habitId: hid, newMiniName: draft)
                appliedMessage = "已改为「\(draft)」"
            case .plan(let pid):
                appState.applyWarmthDowngrade(planId: pid, newMiniName: draft)
                appliedMessage = "已改为「\(draft)」"
            }
        case .releaseOrCapsule:
            guard let picked = resolvedAnchorBoundSelection(in: anchorBoundOptions) else {
                appliedMessage = "请先在锚点页绑定 1 个行动"
                return
            }
            switch picked {
            case .habit(let hid):
                appState.hibernateHabitFromDeclutter(id: hid)
                appliedMessage = "已先放一放"
            case .plan(let pid):
                appState.updatePlanMotivation(id: pid, level: .low)
                appliedMessage = "已先放一放"
            }
        }
    }

    private func applyToHabit(habitId: String, suggestion: PAMActionSuggestion, draft: String) {
        switch suggestion {
        case .switchAnchorCue:
            guard !draft.isEmpty else {
                appliedMessage = "请先填一个日常动作"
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
            appliedMessage = "已绑到「\(draft)」"
        case .addPhysicalCue:
            guard !draft.isEmpty else {
                appliedMessage = "请先写一个眼前提醒物"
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
                appliedMessage = "已更新「\(draft)」"
            } else {
                appliedMessage = "请先绑定一个生活锚点"
            }
        case .shrinkStarterStep:
            guard !draft.isEmpty else {
                appliedMessage = "请先写 30 秒小步"
                return
            }
            appState.updateHabitStarterStep(id: habitId, starterStep: draft, markReviewed: true)
            appState.updateHabitAbilityTiny(id: habitId, isTiny: true)
            appliedMessage = "已缩为「\(draft)」"
        case .gentleDowngrade:
            guard !draft.isEmpty else {
                appliedMessage = "请先写新名字"
                return
            }
            appState.applyHabitWarmthDowngrade(habitId: habitId, newMiniName: draft)
            appliedMessage = "已改为「\(draft)」"
        case .releaseOrCapsule:
            appState.hibernateHabitFromDeclutter(id: habitId)
            appliedMessage = "已先放一放，随时可恢复"
        }
    }

    private func applyToPlan(planId: String, suggestion: PAMActionSuggestion, draft: String) {
        switch suggestion {
        case .shrinkStarterStep:
            guard !draft.isEmpty else {
                appliedMessage = "请先写 30 秒小步"
                return
            }
            _ = appState.addSubPlan(parentId: planId, name: draft)
            appState.updatePlanAbilityTiny(id: planId, isTiny: true)
            appliedMessage = "已拆出小步「\(draft)」"
        case .gentleDowngrade:
            guard !draft.isEmpty else {
                appliedMessage = "请先写新名字"
                return
            }
            appState.applyWarmthDowngrade(planId: planId, newMiniName: draft)
            appliedMessage = "已改为「\(draft)」"
        case .releaseOrCapsule:
            appState.updatePlanMotivation(id: planId, level: .low)
            appliedMessage = "已先放一放，随时可恢复"
        case .switchAnchorCue, .addPhysicalCue:
            guard !draft.isEmpty else {
                appliedMessage = "请先填写具体提示"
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
                appliedMessage = "已更新锚点提示"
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
                appliedMessage = "已新建锚点并绑定"
            }
        }
    }
}
