import SwiftUI

/// 小圆雀「和同伴聊两句」极简陪伴对话页
/// - 顶部轻量问候 + 7 枚短感受胶囊（点即直发，不抄进输入框）
/// - 中屏轻量多轮对话流（像微信一样接续聊，每条回话各自独立维护「添进愿望 / 只看一步」）
/// - 底部贴底极简输入栏 + 圆形发送键，界面彻底不出现任何技术模式与工程标签
struct BirdVentingSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var onOpenSettingsAi: () -> Void = {}
    var onFocusSingleStep: () -> Void = {}

    @State private var userInput: String = ""
    @State private var isThinking: Bool = false
    @State private var messages: [BirdChatEntry] = []
    @State private var hasInitialized: Bool = false
    @State private var addedMessageIds: Set<UUID> = []
    @State private var shieldedMessageId: UUID? = nil
    @FocusState private var isInputFocused: Bool

    private static let quickMoodChips: [String] = [
        "有点难过",
        "累到不想动",
        "事情太多",
        "有点自责",
        "电量见底",
        "脑子很乱",
        "总觉得不够好"
    ]

    private enum BirdChatEntry: Identifiable {
        case user(id: UUID = UUID(), text: String)
        case bird(id: UUID = UUID(), outcome: AppState.BirdVentingOutcome, retryUserText: String?)

        var id: UUID {
            switch self {
            case .user(let id, _): return id
            case .bird(let id, _, _): return id
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                compactCompanionHeader
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 6)

                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 14) {
                            quickMoodSection

                            ForEach(messages) { entry in
                                chatEntryView(entry)
                            }

                            if isThinking {
                                thinkingBubble
                            }

                            Color.clear
                                .frame(height: 6)
                                .id("bird_chat_bottom")
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 6)
                        .padding(.bottom, 14)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: messages.count) { _ in
                        scrollToBottom(proxy)
                    }
                    .onChange(of: isThinking) { _ in
                        scrollToBottom(proxy)
                    }
                }
            }
            .background(BotanicalTheme.canvas.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomInputBar
            }
            .navigationTitle("和同伴聊两句")
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ui_snapshot_ready_bird_companion")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("收起") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
            .onAppear {
                guard !hasInitialized else { return }
                hasInitialized = true
                if let draft = appState.pendingBirdVentingDraft?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !draft.isEmpty {
                    appState.pendingBirdVentingDraft = nil
                    sendMessage(draft)
                } else {
                    messages = [.bird(outcome: defaultPreviewOutcome, retryUserText: nil)]
                }
            }
        }
    }

    // MARK: - 顶部紧凑陪伴条

    private var compactCompanionHeader: some View {
        HStack(spacing: 10) {
            LivingCanopyBirdView(
                performance: isThinking ? .jokeThinking : .welcomeWave,
                size: 46,
                isStaticExport: false,
                enableTickleEgg: true,
                showGroundShadow: false
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("小圆雀")
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Text("我在听，不用硬撑，说说哪里觉得沉。")
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(BotanicalTheme.surface.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.9)
        )
    }

    // MARK: - 轻点直发短感受胶囊

    private var quickMoodSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("点一下直接聊聊")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)

            FlowLayoutCompat(spacing: 7) {
                ForEach(Self.quickMoodChips, id: \.self) { chip in
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        isInputFocused = false
                        sendMessage(chip)
                    } label: {
                        Text(chip)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(BotanicalTheme.surface)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 0.85))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    .disabled(isThinking)
                    .opacity(isThinking ? 0.55 : 1)
                }
            }
        }
    }

    // MARK: - 对话气泡流

    @ViewBuilder
    private func chatEntryView(_ entry: BirdChatEntry) -> some View {
        switch entry {
        case .user(_, let text):
            HStack {
                Spacer(minLength: 48)
                Text(text)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(BotanicalTheme.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

        case .bird(let msgId, let res, let retryUserText):
            birdReplyCard(msgId: msgId, res: res, retryUserText: retryUserText)
        }
    }

    private func birdReplyCard(
        msgId: UUID,
        res: AppState.BirdVentingOutcome,
        retryUserText: String?
    ) -> some View {
        let isAdded = addedMessageIds.contains(msgId)
        let isShielded = (shieldedMessageId == msgId)

        return VStack(alignment: .leading, spacing: 11) {
            if let hint = res.aiErrorHint, !hint.isEmpty {
                Text(hint)
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.danger)
                    .fixedSize(horizontal: false, vertical: true)

                if let retryText = retryUserText, !retryText.isEmpty {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        retryMessage(failedEntryId: msgId, text: retryText)
                    } label: {
                        Text("再试一次")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isThinking)
                }
            } else {
                Text(res.empathy)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(4.5)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 5) {
                    Text("现在可以试试的小小一步")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)

                    Text(res.tinyStep)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.primarySoft.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                HStack(spacing: 10) {
                    if !res.isFromAi, let matchedId = res.matchedPlanId {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            appState.pendingLocatePlanId = matchedId
                            dismiss()
                        } label: {
                            Text("定位到这件小事")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(BotanicalTheme.primarySoft)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            if let matchedId = res.matchedPlanId {
                                _ = appState.addSubPlan(parentId: matchedId, name: res.tinyStep)
                                appState.pendingLocatePlanId = matchedId
                            } else {
                                _ = appState.addPlan(name: res.tinyStep, isEasyToHandle: true)
                            }
                            addedMessageIds.insert(msgId)
                        } label: {
                            Text(isAdded ? "已收进愿望" : "+ 添进愿望")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundColor(isAdded ? BotanicalTheme.textHint : BotanicalTheme.primaryDark)
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(BotanicalTheme.primarySoft)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(isAdded)
                    }

                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        appState.activateLowEnergyFocusShield()
                        shieldedMessageId = msgId
                        onFocusSingleStep()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                            dismiss()
                        }
                    } label: {
                        Text(isShielded ? "已只看一步" : "先只看这一步")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(BotanicalTheme.primaryGradient)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isShielded)
                }

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    let emotion = resolvedWeatherEmotion(for: retryUserText)
                    let store = appState
                    dismiss()
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 180_000_000)
                        store.presentEmotionWeatherCelebration(for: emotion)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "seal.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("为愿意说出口的自己盖枚章")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(BotanicalTheme.warmBg)
                    .overlay(
                        Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.85)
                    )
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.22), lineWidth: 0.9)
        )
    }

    private var thinkingBubble: some View {
        HStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.82)
                .tint(BotanicalTheme.primary)
            Text("小圆雀正在认真听…")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(BotanicalTheme.surface)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.8), lineWidth: 0.85))
    }

    // MARK: - 底部微信式贴底输入栏

    private var bottomInputBar: some View {
        let trimmed = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let canSend = !trimmed.isEmpty && !isThinking

        return HStack(alignment: .bottom, spacing: 10) {
            TextField("说说现在哪里觉得沉…", text: $userInput, axis: .vertical)
                .lineLimit(1...3)
                .font(.system(size: 14.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($isInputFocused)
                .submitLabel(.send)
                .onSubmit {
                    submitCurrentInput()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.9)
                )

            Button {
                submitCurrentInput()
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(canSend ? BotanicalTheme.onPrimary : BotanicalTheme.textHint)
                    .frame(width: 38, height: 38)
                    .background(canSend ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                    .clipShape(Circle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
            .disabled(!canSend)
            .accessibilityLabel("发送")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            BotanicalTheme.canvas
                .opacity(0.96)
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            Divider().opacity(0.45)
        }
    }

    // MARK: - 对话状态与发送逻辑

    private var defaultPreviewOutcome: AppState.BirdVentingOutcome {
        if let lightest = appState.lowEnergyLeafCandidates.first {
            return AppState.BirdVentingOutcome(
                empathy: "不用一下子把整张表走完。今天的你哪怕只走两分钟、或者停下来喘口气，也都在稳稳地往前长根。",
                tinyStep: "先看一眼「\(lightest.name)」，只试 2 分钟水温",
                matchedPlanId: appState.topLevelPlanId(for: lightest.id),
                isFromAi: false,
                aiErrorHint: nil
            )
        }
        return AppState.BirdVentingOutcome(
            empathy: "没有必须立刻交付的答卷，先把肩膀慢慢放下来吧。",
            tinyStep: "慢喝一口温水，允许自己今天只做最轻松的事",
            matchedPlanId: nil,
            isFromAi: false,
            aiErrorHint: nil
        )
    }

    private func submitCurrentInput() {
        let trimmed = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isThinking else { return }
        userInput = ""
        isInputFocused = false
        sendMessage(trimmed)
    }

    private func recentTurnContext() -> [String] {
        messages.compactMap { entry -> String? in
            switch entry {
            case .user(_, let text):
                return "我：\(text)"
            case .bird(_, let res, _):
                if let err = res.aiErrorHint, !err.isEmpty { return nil }
                return "雀：\(res.empathy)（\(res.tinyStep)）"
            }
        }
        .suffix(4)
        .map { $0 }
    }

    private func sendMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isThinking else { return }
        let contextSnapshot = recentTurnContext()
        SensoryFeedbackService.shared.lightTap()
        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
            messages.append(.user(text: trimmed))
            isThinking = true
        }
        requestReply(for: trimmed, recentTurns: contextSnapshot)
    }

    private func retryMessage(failedEntryId: UUID, text: String) {
        guard !isThinking else { return }
        let contextSnapshot = recentTurnContext()
        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
            messages.removeAll { $0.id == failedEntryId }
            isThinking = true
        }
        requestReply(for: text, recentTurns: contextSnapshot)
    }

    private func requestReply(for text: String, recentTurns: [String]) {
        Task {
            let res = await appState.requestBirdVentingSupport(
                userText: text,
                recentTurns: recentTurns
            )
            await MainActor.run {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    messages.append(.bird(outcome: res, retryUserText: text))
                    isThinking = false
                }
            }
        }
    }

    private func resolvedWeatherEmotion(for userText: String?) -> SmartEmotionCheckIn {
        let raw = (userText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.contains("难过") || raw.contains("想哭") || raw.contains("委屈") || raw.contains("低落") || raw.contains("伤心") {
            return .sad
        }
        if raw.contains("累") || raw.contains("困") || raw.contains("电量") || raw.contains("不想动") || raw.contains("疲惫") {
            return .tired
        }
        if raw.contains("乱") || raw.contains("多") || raw.contains("慌") || raw.contains("焦虑") {
            return .anxious
        }
        if raw.contains("自责") || raw.contains("不够好") || raw.contains("紧绷") {
            return .tense
        }
        return appState.activeManualSmartCheckIn ?? .sad
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            withAnimation(.easeOut(duration: 0.24)) {
                proxy.scrollTo("bird_chat_bottom", anchor: .bottom)
            }
        }
    }
}

/// iOS 16 兼容自动折行胶囊流式布局
private struct FlowLayoutCompat: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? 320
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let s = subview.sizeThatFits(.unspecified)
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
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let s = subview.sizeThatFits(.unspecified)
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
