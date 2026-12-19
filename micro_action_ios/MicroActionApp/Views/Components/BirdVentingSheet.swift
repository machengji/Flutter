import SwiftUI

/// 小圆雀「和同伴聊两句」多轮自由对话页
/// - 彻底去公式化：自然微信式多轮自由对话，无固定 4 件套按钮刷屏
/// - 覆盖开心分享、随口闲聊、倾诉烦恼与疲惫等全谱场景
/// - 仅当对话自然走到落地尝试时，在气泡下轻附一条可选小步卡；陪伴章与低电量专注收纳至顶栏轻菜单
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
    @FocusState private var isInputFocused: Bool

    private static let quickMoodChips: [String] = [
        "今天有点开心",
        "想随便聊聊",
        "事情太多",
        "累到不想动",
        "脑子很乱",
        "有点委屈"
    ]

    private enum BirdChatEntry: Identifiable {
        case user(id: UUID = UUID(), text: String)
        case bird(
            id: UUID = UUID(),
            outcome: AppState.BirdCompanionChatOutcome,
            retryUserText: String?,
            isGreeting: Bool = false
        )

        var id: UUID {
            switch self {
            case .user(let id, _): return id
            case .bird(let id, _, _, _): return id
            }
        }
    }

    private var hasUserSentMessage: Bool {
        messages.contains { entry in
            if case .user = entry { return true }
            return false
        }
    }

    private var latestUserMessageText: String? {
        for entry in messages.reversed() {
            if case .user(_, let text) = entry {
                return text
            }
        }
        return nil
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
                            if !hasUserSentMessage {
                                quickMoodSection
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                            }

                            ForEach(messages) { entry in
                                chatEntryView(entry)
                            }

                            if isThinking {
                                thinkingBubble
                            }

                            Color.clear
                                .frame(height: 8)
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
                ToolbarItemGroup(placement: .topBarTrailing) {
                    companionOverflowMenu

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
                    messages = [.bird(outcome: defaultGreetingOutcome, retryUserText: nil, isGreeting: true)]
                }
            }
        }
    }

    // MARK: - 顶栏低调轻菜单（按需手动触发陪伴章或低电量护盾，告别每条回复刷屏）

    private var companionOverflowMenu: some View {
        Menu {
            Button {
                SensoryFeedbackService.shared.lightTap()
                let emotion = resolvedWeatherEmotion(for: latestUserMessageText)
                let store = appState
                dismiss()
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 180_000_000)
                    store.presentEmotionWeatherCelebration(for: emotion)
                }
            } label: {
                Label("盖枚陪伴章", systemImage: "seal.fill")
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                appState.activateLowEnergyFocusShield()
                onFocusSingleStep()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) {
                    dismiss()
                }
            } label: {
                Label("切低电量只看一步", systemImage: "leaf")
            }

            if hasUserSentMessage {
                Divider()
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.easeInOut(duration: 0.22)) {
                        addedMessageIds.removeAll()
                        messages = [.bird(outcome: defaultGreetingOutcome, retryUserText: nil, isGreeting: true)]
                    }
                } label: {
                    Label("重新开一段对话", systemImage: "arrow.counterclockwise")
                }
            }

            if !appState.isAiApiConfigured {
                Divider()
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
                        onOpenSettingsAi()
                    }
                } label: {
                    Label("配置 AI 开启自由深聊", systemImage: "slider.horizontal.3")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("更多陪伴选项")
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

                Text("开心事、小烦恼、随便聊聊，我都在听。")
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.9)
        )
    }

    // MARK: - 轻点直发开场胶囊（覆盖开心、闲聊、过载、疲惫与委屈）

    private var quickMoodSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("点一下直接开聊")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)

            FlowLayoutCompat(spacing: 8) {
                ForEach(Self.quickMoodChips, id: \.self) { chip in
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        isInputFocused = false
                        sendMessage(chip)
                    } label: {
                        Text(chip)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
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

    // MARK: - 干净自然的多轮对话气泡流

    @ViewBuilder
    private func chatEntryView(_ entry: BirdChatEntry) -> some View {
        switch entry {
        case .user(_, let text):
            HStack {
                Spacer(minLength: 48)
                Text(text)
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .lineSpacing(4)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(BotanicalTheme.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

        case .bird(let msgId, let res, let retryUserText, _):
            birdReplyView(msgId: msgId, res: res, retryUserText: retryUserText)
        }
    }

    private func birdReplyView(
        msgId: UUID,
        res: AppState.BirdCompanionChatOutcome,
        retryUserText: String?
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let hint = res.aiErrorHint, !hint.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(hint)
                        .font(.system(size: 13.5))
                        .foregroundColor(BotanicalTheme.danger)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)

                    if let retryText = retryUserText, !retryText.isEmpty {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            retryMessage(failedEntryId: msgId, text: retryText)
                        } label: {
                            Text("再试一次")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 44)
                                .background(BotanicalTheme.primarySoft)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(isThinking)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(BotanicalTheme.danger.opacity(0.28), lineWidth: 0.9)
                )
            } else {
                // 干净自然的多段聊天气泡（绝不强挂固定按钮模具）
                Text(res.replyText)
                    .font(.system(size: 14.5, weight: .regular))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(5.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 12)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.85)
                    )
                    .frame(maxWidth: 318, alignment: .leading)

                // 仅当对话自然走到适合尝试一小步时，才附带一条轻巧的可选小步卡
                if let step = res.suggestedStep?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !step.isEmpty {
                    optionalStepCard(msgId: msgId, step: step, res: res)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func optionalStepCard(
        msgId: UUID,
        step: String,
        res: AppState.BirdCompanionChatOutcome
    ) -> some View {
        let isAdded = addedMessageIds.contains(msgId)

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("顺手可试的小步")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.primaryDark)

                Text(step)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !res.isFromAi, let matchedId = res.matchedPlanId {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.pendingLocatePlanId = matchedId
                    dismiss()
                } label: {
                    Text("去看看")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 13)
                        .frame(minHeight: 44)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
            } else {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    if let matchedId = res.matchedPlanId {
                        _ = appState.addSubPlan(parentId: matchedId, name: step)
                    } else {
                        _ = appState.addPlan(name: step, isEasyToHandle: true)
                    }
                    addedMessageIds.insert(msgId)
                } label: {
                    Text(isAdded ? "已收进愿望" : "+ 添进愿望")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(isAdded ? BotanicalTheme.textHint : BotanicalTheme.primaryDark)
                        .padding(.horizontal, 13)
                        .frame(minHeight: 44)
                        .background(BotanicalTheme.primarySoft.opacity(isAdded ? 0.5 : 1.0))
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                .disabled(isAdded)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(BotanicalTheme.primarySoft.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.22), lineWidth: 0.85)
        )
        .frame(maxWidth: 318, alignment: .leading)
    }

    private var thinkingBubble: some View {
        HStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.82)
                .tint(BotanicalTheme.primary)
            Text("小圆雀正在想怎么回你…")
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

        return HStack(alignment: .bottom, spacing: 8) {
            TextField("想聊什么都可以…", text: $userInput, axis: .vertical)
                .lineLimit(1...4)
                .font(.system(size: 14.5))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($isInputFocused)
                .submitLabel(.send)
                .onSubmit {
                    submitCurrentInput()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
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
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.92))
            .disabled(!canSend)
            .accessibilityLabel("发送")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            BotanicalTheme.canvas
                .opacity(0.96)
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            Divider().opacity(0.45)
        }
    }

    // MARK: - 多轮对话状态与发送逻辑

    private var defaultGreetingOutcome: AppState.BirdCompanionChatOutcome {
        AppState.BirdCompanionChatOutcome(
            replyText: "嗨，这会儿刚好有空？不管是想分享件开心的小事、随便闲聊几句，还是心里有点沉想找人说说话，我都在这儿听着。",
            suggestedStep: nil,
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

    private func conversationHistorySnapshot() -> [(isUser: Bool, text: String)] {
        messages.compactMap { entry -> (isUser: Bool, text: String)? in
            switch entry {
            case .user(_, let text):
                let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                return clean.isEmpty ? nil : (isUser: true, text: clean)
            case .bird(_, let outcome, _, let isGreeting):
                if isGreeting { return nil }
                if let err = outcome.aiErrorHint, !err.isEmpty { return nil }
                let clean = outcome.replyText.trimmingCharacters(in: .whitespacesAndNewlines)
                return clean.isEmpty ? nil : (isUser: false, text: clean)
            }
        }
    }

    private func sendMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isThinking else { return }
        let historySnapshot = conversationHistorySnapshot()
        SensoryFeedbackService.shared.lightTap()
        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
            messages.append(.user(text: trimmed))
            isThinking = true
        }
        requestReply(for: trimmed, history: historySnapshot)
    }

    private func retryMessage(failedEntryId: UUID, text: String) {
        guard !isThinking else { return }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
            messages.removeAll { $0.id == failedEntryId }
        }
        // 取除去刚重试那条尾部 user 之前的历史，避免把同一句 user 传两次
        var historySnapshot = conversationHistorySnapshot()
        if let last = historySnapshot.last, last.isUser && last.text == text {
            historySnapshot.removeLast()
        }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
            isThinking = true
        }
        requestReply(for: text, history: historySnapshot)
    }

    private func requestReply(for text: String, history: [(isUser: Bool, text: String)]) {
        Task {
            let res = await appState.requestBirdCompanionChat(
                history: history,
                userText: text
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
        if raw.contains("开心") || raw.contains("高兴") || raw.contains("不错") || raw.contains("顺") || raw.contains("好消息") || raw.contains("很棒") {
            return .joyful
        }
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
        return appState.activeManualSmartCheckIn ?? .calm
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
