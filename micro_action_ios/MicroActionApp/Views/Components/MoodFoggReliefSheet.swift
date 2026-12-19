import SwiftUI

/// 坏心情情绪手记与福格 4 招轻量化解弹窗（严格零兜底、无违禁符号、兼容 Swift 5.9 / iOS 16.0）
struct MoodFoggReliefSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let initialEmotion: SmartEmotionCheckIn
    var onOpenSettingsAi: () -> Void = {}

    @State private var currentEmotion: SmartEmotionCheckIn
    @State private var currentStep: Int = 1

    // Step 1 状态
    @State private var selectedReasonTags: [MoodReasonTag] = []
    @State private var reasonText: String = ""
    @State private var showEmptyReasonHint: Bool = false
    @State private var celebratePositiveOnSave: Bool = true

    // Step 2 状态
    @State private var selectedStrategy: MoodFoggStrategy
    @State private var anchorCueInput: String = ""
    @State private var tinyActionInput: String = ""
    @State private var celebrationCueInput: String = ""
    @State private var selectedTargetPlanId: String? = nil
    @State private var switchToLowEnergy: Bool = false

    // 手动编辑护栏（避免 AI 回填覆盖用户手写内容）
    @State private var hasUserEditedAnchor: Bool = false
    @State private var hasUserEditedAction: Bool = false
    @State private var hasUserEditedCelebration: Bool = false
    @State private var lastAutoFilledAnchor: String? = nil
    @State private var lastAutoFilledAction: String? = nil
    @State private var lastAutoFilledCelebration: String? = nil

    // 独立 AI 槽位状态（绝不拿本地语料冒充 AI）
    @State private var hasTriggeredInitialAi: Bool = false
    @State private var hasManuallySwitchedStrategy: Bool = false
    @State private var isLoadingAi: Bool = false
    @State private var aiResult: AiMoodFoggReliefResult? = nil
    @State private var aiErrorMessage: String? = nil
    @State private var isAiDismissedToLocal: Bool = false
    @State private var aiTask: Task<Void, Never>? = nil

    @FocusState private var focusedField: FieldFocus?

    private enum FieldFocus: Hashable {
        case reason
        case anchorCue
        case tinyAction
        case celebrationCue
    }

    private static let maxReasonLength = 120

    init(
        initialEmotion: SmartEmotionCheckIn,
        onOpenSettingsAi: @escaping () -> Void = {}
    ) {
        self.initialEmotion = initialEmotion
        self.onOpenSettingsAi = onOpenSettingsAi
        _currentEmotion = State(initialValue: initialEmotion)
        _selectedStrategy = State(
            initialValue: MoodFoggLocalGuideEngine.recommendedStrategy(
                emotion: initialEmotion,
                reasonTags: []
            )
        )
    }

    private var isDark: Bool { colorScheme == .dark }

    private var trimmedReasonText: String {
        reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasReasonInput: Bool {
        !selectedReasonTags.isEmpty || !trimmedReasonText.isEmpty
    }

    private var trimmedAnchorCue: String {
        anchorCueInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedTinyAction: String {
        tinyActionInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedCelebrationCue: String {
        celebrationCueInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var birdPerformance: CanopyBirdPerformance {
        switch currentEmotion {
        case .joyful: return .cheerClap
        case .calm: return .welcomeWave
        case .tired: return .leafNap
        case .sad, .tense, .anxious: return .teaSip
        }
    }

    private var positiveGuide: (
        headline: String,
        notePlaceholder: String,
        celebrationPlaceholder: String,
        quickNoteChips: [String],
        quickCelebrationChips: [String]
    ) {
        MoodFoggLocalGuideEngine.positiveGuideCopy(for: currentEmotion)
    }

    private var localRecommendedStrategy: MoodFoggStrategy {
        MoodFoggLocalGuideEngine.recommendedStrategy(
            emotion: currentEmotion,
            reasonTags: selectedReasonTags
        )
    }

    private var deskPlanCandidates: [PlanItem] {
        Array(appState.todayDeskPlans.filter { $0.status == .ongoing }.prefix(3))
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    if currentStep == 1 {
                        stepOneContent
                    } else {
                        stepTwoContent
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(BotanicalTheme.surface.opacity(isDark ? 0.55 : 0.85))
                            .clipShape(Circle())
                            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭")
                }

                ToolbarItem(placement: .principal) {
                    dualStepProgressHeader
                }

                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") {
                        focusedField = nil
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
            .onDisappear {
                aiTask?.cancel()
                aiTask = nil
            }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: BotanicalRadius.sheet)
    }

    // MARK: - 顶栏双步进度指示器

    private var dualStepProgressHeader: some View {
        HStack(spacing: 6) {
            stepProgressPill(step: 1, title: currentEmotion.isPositive ? "1 记下小晴光" : "1 记下来")
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)
            stepProgressPill(step: 2, title: currentEmotion.isPositive ? "2 酿成小锚点" : "2 福格小办法")
        }
        .padding(3)
        .background(BotanicalTheme.surface.opacity(isDark ? 0.45 : 0.78))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 0.75))
    }

    private func stepProgressPill(step: Int, title: String) -> some View {
        let isActive = currentStep == step
        return Button {
            guard step != currentStep else { return }
            SensoryFeedbackService.shared.selection()
            focusedField = nil
            if step == 1 {
                withAnimation(BotanicalMotion.fluidSwitch) {
                    currentStep = 1
                }
            } else {
                enterStepTwo(triggerAiIfEligible: hasReasonInput)
            }
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: isActive ? .bold : .medium))
                .foregroundColor(isActive ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isActive ? BotanicalTheme.primary : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Step 1：接住情绪 · 10 秒记原因

    private var stepOneContent: some View {
        VStack(alignment: .leading, spacing: 15) {
            emotionHeroCard

            twoColumnReasonTagGrid

            reasonTextInputCard

            if showEmptyReasonHint {
                emptyReasonReminderBanner
            }

            stepOneActionsSection
        }
    }

    private var emotionHeroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(BotanicalTheme.primarySoft)
                        .frame(width: 68, height: 68)
                    LivingCanopyBirdView(
                        performance: birdPerformance,
                        size: 62,
                        isStaticExport: false,
                        enableTickleEgg: true,
                        showGroundShadow: false
                    )
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        BotanicalMoodIconView(emotion: currentEmotion, size: 22, showBackdrop: false)
                        Text(currentEmotion.weatherLabel)
                            .font(.system(size: 16.5, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                    }
                    Text(currentEmotion.isPositive ? positiveGuide.headline : "不用立刻打起精神，先停 10 秒把心头的事记一笔")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            // 6 态全谱天气统一矢量切换胶囊
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(SmartEmotionCheckIn.allCases) { item in
                        let isSelected = (item == currentEmotion)
                        Button {
                            guard item != currentEmotion else { return }
                            SensoryFeedbackService.shared.selection()
                            withAnimation(BotanicalMotion.gentleFade) {
                                let polarityChanged = (currentEmotion.isPositive != item.isPositive)
                                currentEmotion = item
                                if polarityChanged {
                                    selectedReasonTags.removeAll { $0.isPositive != item.isPositive }
                                    showEmptyReasonHint = false
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                BotanicalMoodIconView(emotion: item, size: 17, showBackdrop: false)
                                Text(item.shortTitle)
                                    .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                            }
                            .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? Color.clear : BotanicalTheme.border, lineWidth: 0.75)
                            )
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }
                }
            }

            // 0ms 共情 1 句
            Text(currentEmotion.validationWeightLine)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.primarySoft.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false)
    }

    private var twoColumnReasonTagGrid: some View {
        let visibleTags = MoodReasonTag.tags(for: currentEmotion)
        return VStack(alignment: .leading, spacing: 8) {
            Text(currentEmotion.isPositive ? "此刻是什么带来了这份小晴光？（可多选）" : "此刻是因为什么有点卡住了？（可多选）")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 8
            ) {
                ForEach(visibleTags) { tag in
                    let isSelected = selectedReasonTags.contains(tag)
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(BotanicalMotion.pressSpring) {
                            if let idx = selectedReasonTags.firstIndex(of: tag) {
                                selectedReasonTags.remove(at: idx)
                            } else {
                                selectedReasonTags.append(tag)
                            }
                            showEmptyReasonHint = false
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: tag.iconName)
                                .font(.system(size: 12.5, weight: .semibold))
                            Text(tag.title)
                                .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Spacer(minLength: 0)
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                            }
                        }
                        .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSelected ? BotanicalTheme.primary : BotanicalTheme.border, lineWidth: 0.9)
                        )
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
            }
        }
    }

    private var reasonTextInputCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            TextField(
                currentEmotion.isPositive ? positiveGuide.notePlaceholder : "想多写一句原因也可以（选填，不超过120字）",
                text: $reasonText
            )
            .font(.system(size: 13.5))
            .foregroundColor(BotanicalTheme.textPrimary)
            .focused($focusedField, equals: .reason)
            .submitLabel(.done)
            .onSubmit {
                focusedField = nil
            }
            .onChange(of: reasonText) { newValue in
                if newValue.count > Self.maxReasonLength {
                    reasonText = String(newValue.prefix(Self.maxReasonLength))
                }
                if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    showEmptyReasonHint = false
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(BotanicalTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(BotanicalTheme.border, lineWidth: 0.9)
            )

            if currentEmotion.isPositive {
                FlowChipsRow(spacing: 6) {
                    ForEach(positiveGuide.quickNoteChips, id: \.self) { chip in
                        Button {
                            SensoryFeedbackService.shared.selection()
                            reasonText = chip
                        } label: {
                            Text(chip)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(
                                    reasonText == chip ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary
                                )
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5.5)
                                .background(
                                    reasonText == chip ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
                                )
                                .clipShape(Capsule())
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    }
                }
            }

            HStack {
                Text("仅加密保存在本机，绝不上传或写入系统备份")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
                Spacer()
                Text("\(reasonText.count)/\(Self.maxReasonLength)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(
                        reasonText.count >= Self.maxReasonLength
                            ? BotanicalTheme.warning
                            : BotanicalTheme.textHint
                    )
            }
        }
    }

    private var emptyReasonReminderBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 7) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.top, 1)
                Text("点 1 个原因标签或写一句，AI 就能对症出招")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                focusedField = nil
                enterStepTwo(triggerAiIfEligible: false)
            } label: {
                HStack(spacing: 4) {
                    Text("先直接看本地福格引导")
                        .font(.system(size: 12, weight: .bold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(BotanicalTheme.surface)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.borderStrong, lineWidth: 0.8))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(BotanicalTheme.warmBorder, lineWidth: 0.9)
        )
    }

    private var stepOneActionsSection: some View {
        VStack(spacing: 10) {
            if currentEmotion.isPositive {
                Toggle(isOn: $celebratePositiveOnSave) {
                    Text("存下后顺手盖一枚晴光庆祝章")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                .tint(BotanicalTheme.primary)
                .padding(.horizontal, 4)

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    focusedField = nil
                    let validTags = selectedReasonTags.filter { $0.isPositive }
                    _ = appState.savePositiveMoodJournal(
                        emotion: currentEmotion,
                        reasonTags: validTags,
                        noteText: reasonText,
                        celebrationCue: trimmedCelebrationCue.isEmpty ? nil : trimmedCelebrationCue,
                        linkedAssetKind: celebratePositiveOnSave ? .celebrationOnly : .recordOnly
                    )
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("存下这份好心情")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    focusedField = nil
                    selectedStrategy = .pearlHabit
                    enterStepTwo(triggerAiIfEligible: hasReasonInput)
                } label: {
                    HStack(spacing: 5) {
                        Text("酿成复刻小锚点")
                            .font(.system(size: 13.5, weight: .semibold))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 11.5, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(BotanicalTheme.surface.opacity(isDark ? 0.55 : 0.85))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 0.8))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            } else {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    focusedField = nil
                    if !hasReasonInput {
                        withAnimation(BotanicalMotion.gentleFade) {
                            showEmptyReasonHint = true
                        }
                        return
                    }
                    enterStepTwo(triggerAiIfEligible: true)
                } label: {
                    Text("用福格帮我理一下")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    focusedField = nil
                    _ = appState.commitMoodFoggRelief(
                        emotion: currentEmotion,
                        reasonTags: selectedReasonTags,
                        reasonText: reasonText,
                        strategy: nil,
                        recordOnly: true
                    )
                    dismiss()
                } label: {
                    Text("只记下来，先歇会儿")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(BotanicalTheme.surface.opacity(isDark ? 0.55 : 0.85))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 0.8))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            }
        }
        .padding(.top, 2)
    }

    // MARK: - Step 2：福格 4 策略对症 + AI 定制办法 + 落地

    private var stepTwoContent: some View {
        VStack(alignment: .leading, spacing: 15) {
            strategyCarouselSection

            aiIndependentSlotSection

            foggActionEditorCard

            stepTwoCommitSection

            handoffToBirdButton
        }
    }

    private var strategyCarouselSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(currentEmotion.isPositive ? "选一种顺手的方式留住这份好状态" : "挑一招当下最不费力的化解思路")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(MoodFoggStrategy.allCases) { strategy in
                        let isSelected = (selectedStrategy == strategy)
                        let isRecommended = (aiResult?.recommendedStrategy == strategy)
                            || (aiResult == nil && localRecommendedStrategy == strategy)

                        Button {
                            guard strategy != selectedStrategy else { return }
                            SensoryFeedbackService.shared.selection()
                            focusedField = nil
                            withAnimation(BotanicalMotion.fluidSwitch) {
                                selectedStrategy = strategy
                                hasManuallySwitchedStrategy = true
                                clearUneditedAiAutofillIfSwitchingAway(to: strategy)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) {
                                    Image(systemName: strategy.iconName)
                                        .font(.system(size: 14, weight: .bold))
                                    Spacer(minLength: 4)
                                    if isRecommended {
                                        Text("顺手")
                                            .font(.system(size: 11, weight: .bold))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(
                                                isSelected
                                                    ? BotanicalTheme.onPrimary.opacity(0.22)
                                                    : BotanicalTheme.primarySoft
                                            )
                                            .foregroundColor(
                                                isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.primaryDark
                                            )
                                            .clipShape(Capsule())
                                    }
                                }

                                Text(strategy.title)
                                    .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                    .lineLimit(1)

                                Text(strategy.subtitle)
                                    .font(.system(size: 11, weight: .medium))
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                    .opacity(isSelected ? 0.90 : 0.78)
                            }
                            .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                            .padding(12)
                            .frame(width: 158, height: 104, alignment: .topLeading)
                            .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 17, style: .continuous)
                                    .stroke(isSelected ? BotanicalTheme.primary : BotanicalTheme.border, lineWidth: 0.9)
                            )
                        }
                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - 中部独立 AI 定制办法槽（零兜底）

    @ViewBuilder
    private var aiIndependentSlotSection: some View {
        if appState.isAiSmartEnhancementActive {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "bubble.left.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)
                    Text("AI 定制办法")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    Spacer()

                    if hasReasonInput && !isLoadingAi && !isAiDismissedToLocal {
                        Button("按此思路请 AI 定制") {
                            SensoryFeedbackService.shared.lightTap()
                            focusedField = nil
                            triggerAiRequest(preferredStrategy: selectedStrategy)
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }

                if !hasReasonInput {
                    HStack(spacing: 8) {
                        Text("先点个原因或写一句话，AI 就能按具体境况出招。")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Button("去补一句") {
                            SensoryFeedbackService.shared.lightTap()
                            withAnimation(BotanicalMotion.fluidSwitch) {
                                currentStep = 1
                            }
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                } else if isAiDismissedToLocal {
                    HStack(spacing: 8) {
                        Text("已切回纯本地福格引导")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer()
                        Button("请 AI 定制") {
                            SensoryFeedbackService.shared.lightTap()
                            isAiDismissedToLocal = false
                            triggerAiRequest(preferredStrategy: selectedStrategy)
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                } else if isLoadingAi {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(BotanicalTheme.primary)
                            .scaleEffect(0.8)
                        Text("正在结合你的近况轻声出招…")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                } else if let err = aiErrorMessage, !err.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(err)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(BotanicalTheme.danger)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 8) {
                            Button("重试") {
                                SensoryFeedbackService.shared.lightTap()
                                triggerAiRequest(
                                    preferredStrategy: hasManuallySwitchedStrategy ? selectedStrategy : nil
                                )
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.primary)
                            .clipShape(Capsule())
                            .buttonStyle(.plain)

                            Button("改用纯本地引导") {
                                SensoryFeedbackService.shared.lightTap()
                                withAnimation(BotanicalMotion.gentleFade) {
                                    aiErrorMessage = nil
                                    isAiDismissedToLocal = true
                                }
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                            .buttonStyle(.plain)
                        }
                    }
                } else if let result = aiResult {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(result.empathy)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineSpacing(3.5)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text("推荐：\(result.recommendedStrategy.title)")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                Spacer(minLength: 4)
                                Button("采用此建议") {
                                    SensoryFeedbackService.shared.selection()
                                    adoptAiSuggestion(result)
                                }
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(BotanicalTheme.surface)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(BotanicalTheme.borderStrong, lineWidth: 0.75))
                                .buttonStyle(.plain)
                            }
                            if let cue = result.anchorCue, !cue.isEmpty {
                                Text("触发：\(cue)")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Text("微步：\(result.tinyBehavior)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("肯定：\(result.celebrationCue)")
                                .font(.system(size: 11.5))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(BotanicalTheme.primarySoft.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                        if !result.alternativeSteps.isEmpty {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("备选小动作（点一下替换下方行动）")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textHint)

                                FlowChipsRow(spacing: 7) {
                                    ForEach(result.alternativeSteps, id: \.self) { alt in
                                        Button {
                                            SensoryFeedbackService.shared.selection()
                                            hasUserEditedAction = true
                                            tinyActionInput = alt
                                        } label: {
                                            Text(alt)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundColor(BotanicalTheme.primaryDark)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(BotanicalTheme.primarySoft)
                                                .clipShape(Capsule())
                                        }
                                        .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                                    }
                                }
                            }
                        }
                    }
                } else {
                    HStack(spacing: 8) {
                        Text("可请 AI 根据上面写下的原因定制 1 步最轻办法")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                        Spacer(minLength: 4)
                        Button("获取建议") {
                            SensoryFeedbackService.shared.lightTap()
                            triggerAiRequest(preferredStrategy: selectedStrategy)
                        }
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .stroke(BotanicalTheme.borderStrong, lineWidth: 0.85)
            )
        } else {
            // 未开启或未配置 Key：绝不显示假 AI 槽，仅在角落放极轻设置入口
            HStack {
                Spacer()
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
                        onOpenSettingsAi()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 11, weight: .semibold))
                        Text("需要 AI 对症建议？去设置开启")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundColor(BotanicalTheme.textHint)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 下方极简福格行动卡

    private var foggActionEditorCard: some View {
        let localCopy = MoodFoggLocalGuideEngine.localGuideCopy(
            for: selectedStrategy,
            emotion: currentEmotion
        )

        return VStack(alignment: .leading, spacing: 13) {
            Text(selectedStrategy.foggPrincipleHint)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if selectedStrategy == .pearlHabit || selectedStrategy == .untanglePrompt {
                anchorCueEditorBlock(localCopy: localCopy)
            }

            tinyActionEditorBlock(localCopy: localCopy)

            if selectedStrategy == .tinyMicroStep && !deskPlanCandidates.isEmpty {
                targetDeskPlanSelector
            }

            celebrationEditorBlock(localCopy: localCopy)

            if selectedStrategy == .gentleRest && appState.dailyEnergyLevel != .low {
                Toggle(isOn: $switchToLowEnergy) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("切到低电量极简模式")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Text("今天只留 1 件最重要的小事，其余先收进愿望池")
                            .font(.system(size: 11))
                            .foregroundColor(BotanicalTheme.textHint)
                    }
                }
                .tint(BotanicalTheme.primary)
                .padding(.top, 2)
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false)
    }

    private func anchorCueEditorBlock(
        localCopy: (
            anchorPlaceholder: String,
            actionPlaceholder: String,
            celebrationPlaceholder: String,
            quickActionChips: [String],
            quickCelebrationChips: [String]
        )
    ) -> some View {
        let title: String = {
            if currentEmotion.isPositive {
                return selectedStrategy == .pearlHabit
                    ? "复刻时机（什么时候想再唤起这份好心情）"
                    : "想留住的环境或细节（选填）"
            }
            return selectedStrategy == .pearlHabit
                ? "触发时机（什么时候出现这颗情绪沙粒）"
                : "烦心诱因（是什么在耗神，选填）"
        }()

        return VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            TextField(localCopy.anchorPlaceholder, text: $anchorCueInput)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($focusedField, equals: .anchorCue)
                .submitLabel(.next)
                .onSubmit {
                    focusedField = .tinyAction
                }
                .onChange(of: anchorCueInput) { newVal in
                    if newVal != lastAutoFilledAnchor {
                        hasUserEditedAnchor = true
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(BotanicalTheme.surfaceMuted.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.8)
                )
        }
    }

    private func tinyActionEditorBlock(
        localCopy: (
            anchorPlaceholder: String,
            actionPlaceholder: String,
            celebrationPlaceholder: String,
            quickActionChips: [String],
            quickCelebrationChips: [String]
        )
    ) -> some View {
        let title: String = {
            if currentEmotion.isPositive {
                switch selectedStrategy {
                case .pearlHabit: return "接上的 30 秒回味小动作"
                case .tinyMicroStep: return "趁着好状态顺手做的小步"
                case .untanglePrompt: return "留出好氛围的小动作"
                case .gentleRest: return "现在怎么好好回味这份舒展（选填）"
                }
            }
            switch selectedStrategy {
            case .pearlHabit: return "接上的 30 秒平静动作"
            case .tinyMicroStep: return "缩成 30 秒能跨出的微步"
            case .untanglePrompt: return "顺手隔开诱因的动作"
            case .gentleRest: return "现在怎么安顿一下自己（选填）"
            }
        }()

        return VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            TextField(localCopy.actionPlaceholder, text: $tinyActionInput)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($focusedField, equals: .tinyAction)
                .submitLabel(.next)
                .onSubmit {
                    focusedField = .celebrationCue
                }
                .onChange(of: tinyActionInput) { newVal in
                    if newVal != lastAutoFilledAction {
                        hasUserEditedAction = true
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(BotanicalTheme.surfaceMuted.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.8)
                )

            FlowChipsRow(spacing: 6) {
                ForEach(localCopy.quickActionChips, id: \.self) { chip in
                    Button {
                        SensoryFeedbackService.shared.selection()
                        hasUserEditedAction = true
                        tinyActionInput = chip
                    } label: {
                        Text(chip)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(
                                tinyActionInput == chip ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary
                            )
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(
                                tinyActionInput == chip ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
            }
        }
    }

    private var targetDeskPlanSelector: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("要放进哪件今日愿望里做子步吗？（不选则单建轻步）")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)

            FlowChipsRow(spacing: 7) {
                ForEach(deskPlanCandidates) { plan in
                    let isSelected = (selectedTargetPlanId == plan.id)
                    Button {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(BotanicalMotion.gentleFade) {
                            selectedTargetPlanId = isSelected ? nil : plan.id
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 11, weight: .semibold))
                            Text(plan.name)
                                .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                                .lineLimit(1)
                        }
                        .foregroundColor(isSelected ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(isSelected ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
            }
        }
    }

    private func celebrationEditorBlock(
        localCopy: (
            anchorPlaceholder: String,
            actionPlaceholder: String,
            celebrationPlaceholder: String,
            quickActionChips: [String],
            quickCelebrationChips: [String]
        )
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("做完后怎么即时肯定自己（选填）")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            TextField(localCopy.celebrationPlaceholder, text: $celebrationCueInput)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($focusedField, equals: .celebrationCue)
                .submitLabel(.done)
                .onSubmit {
                    focusedField = nil
                }
                .onChange(of: celebrationCueInput) { newVal in
                    if newVal != lastAutoFilledCelebration {
                        hasUserEditedCelebration = true
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(BotanicalTheme.surfaceMuted.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.8)
                )

            FlowChipsRow(spacing: 6) {
                ForEach(localCopy.quickCelebrationChips, id: \.self) { chip in
                    Button {
                        SensoryFeedbackService.shared.selection()
                        hasUserEditedCelebration = true
                        celebrationCueInput = chip
                    } label: {
                        Text(chip)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(
                                celebrationCueInput == chip ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary
                            )
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(
                                celebrationCueInput == chip ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
            }
        }
    }

    // MARK: - 底部落地主操作（绝无死胡同）

    @ViewBuilder
    private var stepTwoCommitSection: some View {
        switch selectedStrategy {
        case .tinyMicroStep:
            let hasAction = !trimmedTinyAction.isEmpty
            VStack(spacing: 9) {
                if !hasAction {
                    Text("写下或点选一个 30 秒微步后即可完成或保存")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textHint)
                } else if selectedTargetPlanId == nil && appState.todayDeskPlans.count >= appState.todayDeskCapacity {
                    Text("今日小木盘已满，存为轻步愿望将先收入愿望池")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textHint)
                }

                Button {
                    submitRelief(completeImmediately: true)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("我现在就做完这 30 秒，盖柔光章")
                            .font(.system(size: 14.5, weight: .bold))
                    }
                    .foregroundColor(hasAction ? BotanicalTheme.onPrimary : BotanicalTheme.textHint)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        hasAction
                            ? BotanicalTheme.primaryGradient
                            : LinearGradient(
                                colors: [BotanicalTheme.surfaceMuted, BotanicalTheme.surfaceMuted],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                    )
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(hasAction ? Color.clear : BotanicalTheme.border, lineWidth: 0.8)
                    )
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                .disabled(!hasAction)

                Button {
                    submitRelief(completeImmediately: false)
                } label: {
                    Text(selectedTargetPlanId == nil ? "存为轻步愿望" : "存为所选愿望的子步")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(hasAction ? BotanicalTheme.primaryDark : BotanicalTheme.textHint)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(BotanicalTheme.primarySoft.opacity(hasAction ? 1.0 : 0.45))
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                .disabled(!hasAction)
            }

        case .pearlHabit:
            let canCommit = !trimmedAnchorCue.isEmpty && !trimmedTinyAction.isEmpty
            VStack(spacing: 8) {
                if !canCommit {
                    Text("填上触发时机和 30 秒行动，就能酿成专属情绪珍珠")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                primaryCommitButton(
                    title: "酿成情绪珍珠，盖柔光章",
                    enabled: canCommit
                ) {
                    submitRelief(completeImmediately: false)
                }
            }

        case .untanglePrompt:
            let canCommit = !trimmedTinyAction.isEmpty
            VStack(spacing: 8) {
                if !canCommit {
                    Text("写下或点选一个隔开诱因的动作即可落盘")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                primaryCommitButton(
                    title: "隔开诱因，盖柔光章",
                    enabled: canCommit
                ) {
                    submitRelief(completeImmediately: false)
                }
            }

        case .gentleRest:
            primaryCommitButton(
                title: "安顿好自己，盖柔光章",
                enabled: true
            ) {
                submitRelief(completeImmediately: false)
            }
        }
    }

    private func primaryCommitButton(
        title: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "seal.fill")
                    .font(.system(size: 13, weight: .bold))
                Text(title)
                    .font(.system(size: 14.5, weight: .bold))
            }
            .foregroundColor(enabled ? BotanicalTheme.onPrimary : BotanicalTheme.textHint)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                enabled
                    ? BotanicalTheme.primaryGradient
                    : LinearGradient(
                        colors: [BotanicalTheme.surfaceMuted, BotanicalTheme.surfaceMuted],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
            )
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(enabled ? Color.clear : BotanicalTheme.border, lineWidth: 0.8)
            )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        .disabled(!enabled)
    }

    private var handoffToBirdButton: some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            focusedField = nil
            appState.handoffMoodReliefToBirdVenting(
                emotion: currentEmotion,
                reasonTags: selectedReasonTags,
                reasonText: reasonText
            )
            dismiss()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "bird.fill")
                    .font(.system(size: 12, weight: .semibold))
                Text("想找小圆雀多聊两句")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(BotanicalTheme.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 步进切换 / AI 请求 / 提交落盘

    private func enterStepTwo(triggerAiIfEligible: Bool) {
        if !hasManuallySwitchedStrategy {
            selectedStrategy = localRecommendedStrategy
        }
        withAnimation(BotanicalMotion.fluidSwitch) {
            currentStep = 2
        }
        if triggerAiIfEligible,
           !hasTriggeredInitialAi,
           hasReasonInput,
           appState.isAiSmartEnhancementActive {
            hasTriggeredInitialAi = true
            isAiDismissedToLocal = false
            triggerAiRequest(preferredStrategy: nil)
        }
    }

    private func triggerAiRequest(preferredStrategy: MoodFoggStrategy?) {
        guard hasReasonInput, appState.isAiSmartEnhancementActive else { return }

        aiTask?.cancel()
        isLoadingAi = true
        aiErrorMessage = nil
        isAiDismissedToLocal = false
        if preferredStrategy != nil {
            aiResult = nil
        }

        let emotionSnapshot = currentEmotion
        let tagsSnapshot = selectedReasonTags
        let reasonSnapshot = reasonText

        aiTask = Task { @MainActor in
            let outcome = await appState.requestAiMoodFoggRelief(
                emotion: emotionSnapshot,
                reasonTags: tagsSnapshot,
                reasonText: reasonSnapshot,
                preferredStrategy: preferredStrategy
            )
            guard !Task.isCancelled else { return }
            isLoadingAi = false

            switch outcome {
            case .success(let res):
                aiResult = res
                aiErrorMessage = nil
                if !isAiDismissedToLocal {
                    if let preferred = preferredStrategy {
                        selectedStrategy = preferred
                        applyAiSuggestionIfUnedited(res)
                    } else if !hasManuallySwitchedStrategy {
                        selectedStrategy = res.recommendedStrategy
                        applyAiSuggestionIfUnedited(res)
                    }
                }
            case .failure(let err):
                if err is CancellationError { return }
                aiErrorMessage = err.localizedDescription
            }
        }
    }

    private func clearUneditedAiAutofillIfSwitchingAway(to newStrategy: MoodFoggStrategy) {
        guard let result = aiResult, newStrategy != result.recommendedStrategy else { return }
        if !hasUserEditedAnchor, anchorCueInput == lastAutoFilledAnchor {
            lastAutoFilledAnchor = nil
            anchorCueInput = ""
        }
        if !hasUserEditedAction, tinyActionInput == lastAutoFilledAction {
            lastAutoFilledAction = nil
            tinyActionInput = ""
        }
        if !hasUserEditedCelebration, celebrationCueInput == lastAutoFilledCelebration {
            lastAutoFilledCelebration = nil
            celebrationCueInput = ""
        }
    }

    private func adoptAiSuggestion(_ res: AiMoodFoggReliefResult) {
        withAnimation(BotanicalMotion.fluidSwitch) {
            selectedStrategy = res.recommendedStrategy
        }
        if let cue = res.anchorCue, !cue.isEmpty {
            hasUserEditedAnchor = false
            lastAutoFilledAnchor = cue
            anchorCueInput = cue
        }
        if !res.tinyBehavior.isEmpty {
            hasUserEditedAction = false
            lastAutoFilledAction = res.tinyBehavior
            tinyActionInput = res.tinyBehavior
        }
        if !res.celebrationCue.isEmpty {
            hasUserEditedCelebration = false
            lastAutoFilledCelebration = res.celebrationCue
            celebrationCueInput = res.celebrationCue
        }
    }

    private func applyAiSuggestionIfUnedited(_ res: AiMoodFoggReliefResult) {
        if !hasUserEditedAnchor, let cue = res.anchorCue, !cue.isEmpty {
            lastAutoFilledAnchor = cue
            anchorCueInput = cue
        }
        if !hasUserEditedAction, !res.tinyBehavior.isEmpty {
            lastAutoFilledAction = res.tinyBehavior
            tinyActionInput = res.tinyBehavior
        }
        if !hasUserEditedCelebration, !res.celebrationCue.isEmpty {
            lastAutoFilledCelebration = res.celebrationCue
            celebrationCueInput = res.celebrationCue
        }
    }

    private func submitRelief(completeImmediately: Bool) {
        SensoryFeedbackService.shared.lightTap()
        focusedField = nil

        let anchorArg: String? = (selectedStrategy == .gentleRest || selectedStrategy == .tinyMicroStep)
            ? nil
            : anchorCueInput
        let targetIdArg: String? = (selectedStrategy == .tinyMicroStep && !completeImmediately)
            ? selectedTargetPlanId
            : nil
        let lowEnergyArg: Bool = (selectedStrategy == .gentleRest) ? switchToLowEnergy : false

        let outcome = appState.commitMoodFoggRelief(
            emotion: currentEmotion,
            reasonTags: selectedReasonTags,
            reasonText: reasonText,
            strategy: selectedStrategy,
            anchorCue: anchorArg,
            tinyAction: tinyActionInput,
            celebrationCue: celebrationCueInput,
            aiResult: aiResult,
            targetPlanId: targetIdArg,
            completeImmediately: completeImmediately,
            switchToLowEnergy: lowEnergyArg,
            recordOnly: false
        )

        if let hint = outcome.feedbackHint, !hint.isEmpty,
           let pending = appState.pendingMoodReliefCelebration,
           !pending.title.contains(hint) {
            appState.pendingMoodReliefCelebration = (
                emotion: pending.emotion,
                title: "\(pending.title)（\(hint)）"
            )
        }
        dismiss()
    }
}

/// iOS 16 兼容自动折行胶囊流式布局
private struct FlowChipsRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rawW = proposal.width ?? 320
        let maxW = rawW.isFinite ? rawW : 320
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let s = subview.sizeThatFits(ProposedViewSize(width: maxW, height: nil))
            if x + s.width > maxW && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
        }
        return CGSize(width: maxW, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxW = bounds.width.isFinite ? bounds.width : 320
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let s = subview.sizeThatFits(ProposedViewSize(width: maxW, height: nil))
            if x + s.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
        }
    }
}
