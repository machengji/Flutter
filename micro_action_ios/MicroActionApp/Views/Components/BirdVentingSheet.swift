import SwiftUI

/// 小圆雀「在路上 · 反自我否定」倾诉卸压浮层
/// - 透明区分「真 AI 深度陪伴（已配 Key）」与「本地温柔护盾（未配 Key 绝不冒充 AI）」
/// - 先用温柔把用户当小朋友的语言接住情绪、阻断自我责备，再给出此刻唯一 2 分钟小事并支持一键开启单事护盾
struct BirdVentingSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var motionService = MotionTiltService.shared

    var onOpenSettingsAi: () -> Void = {}
    var onFocusSingleStep: () -> Void = {}

    @State private var userInput: String = ""
    @State private var isThinking: Bool = false
    @State private var outcome: AppState.BirdVentingOutcome? = nil
    @State private var addedStepSuccess: Bool = false
    @State private var shieldEnabledSuccess: Bool = false
    @FocusState private var isInputFocused: Bool

    private static let quickMoodChips: [String] = [
        "事情太多感觉做不完",
        "总觉得自己不够好",
        "电量见底完全不想动",
        "习惯断了有点自责",
        "脑子很乱不知先做什么"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerCard
                    quickMoodSection
                    inputSection
                    if let res = outcome ?? defaultPreviewOutcome {
                        replySection(res)
                    }
                }
                .padding(18)
            }
            .background(BotanicalTheme.canvas.ignoresSafeArea())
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
                if let draft = appState.pendingBirdVentingDraft, !draft.isEmpty {
                    userInput = draft
                    appState.pendingBirdVentingDraft = nil
                    submitVenting(text: draft)
                }
            }
        }
    }

    private var headerCard: some View {
        HStack(spacing: 12) {
            LivingCanopyBirdView(
                performance: outcome == nil ? .jokeThinking : .welcomeWave,
                size: 62,
                isStaticExport: false,
                enableTickleEgg: true,
                showGroundShadow: false
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text("小圆雀倾诉驿站")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)

                    Text(appState.isAiApiConfigured ? "真 AI 模式" : "本地温柔护盾")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(appState.isAiApiConfigured ? BotanicalTheme.warmInk : BotanicalTheme.primaryDark)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(appState.isAiApiConfigured ? BotanicalTheme.signalSoft : BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }

                Text("不用表现得很厉害，先像对待认真走路的小朋友那样抱抱自己。告诉我此刻哪里让你觉得沉。")
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 1))
    }

    private var quickMoodSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("轻点一句此刻的感受，或自由写下来")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)

            FlowLayoutCompat(spacing: 8) {
                ForEach(Self.quickMoodChips, id: \.self) { chip in
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        userInput = chip
                        submitVenting(text: chip)
                    } label: {
                        Text(chip)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(userInput == chip ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(userInput == chip ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(userInput == chip ? Color.clear : BotanicalTheme.border, lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var inputSection: some View {
        VStack(alignment: .trailing, spacing: 10) {
            TextField("比如：今天清单好长，我是不是又拖延了…", text: $userInput, axis: .vertical)
                .lineLimit(2...4)
                .font(.system(size: 14))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($isInputFocused)
                .padding(12)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(BotanicalTheme.primary.opacity(0.24), lineWidth: 1)
                )

            ArtisanEditorialPillButton(
                title: isThinking ? "小圆雀正在认真倾听…" : "请小圆雀接住我",
                preset: .primaryCTA,
                tilt: motionService.tilt,
                isDisabled: isThinking,
                expandsToFullWidth: true
            ) {
                isInputFocused = false
                submitVenting(text: userInput)
            } leading: {
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 14, weight: .semibold))
            }
        }
    }

    private func replySection(_ res: AppState.BirdVentingOutcome) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    res.isFromAi ? "AI 温柔回信" : "本地温柔算法 · 正在路上",
                    systemImage: res.isFromAi ? "bubble.left.and.bubble.right.fill" : "leaf.fill"
                )
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(res.isFromAi ? BotanicalTheme.warmInk : BotanicalTheme.primaryDark)
                Spacer()
            }

            if let hint = res.aiErrorHint, !hint.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(hint)
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.danger)
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        Task {
                            let localRes = await appState.requestBirdVentingSupport(userText: userInput, forceLocalMode: true)
                            await MainActor.run {
                                withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                                    outcome = localRes
                                }
                            }
                        }
                    } label: {
                        Text("改用本地算法建议（0 Token）")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text(res.empathy)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(4.5)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 6) {
                    Text("此刻唯一可以试试的小小一步")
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
            }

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
                            .frame(height: 40)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        if let matchedId = res.matchedPlanId {
                            appState.addSubPlan(parentId: matchedId, name: res.tinyStep)
                            appState.pendingLocatePlanId = matchedId
                        } else {
                            _ = appState.addPlan(name: res.tinyStep, isEasyToHandle: true)
                        }
                        addedStepSuccess = true
                    } label: {
                        Text(addedStepSuccess ? "已收进愿望" : "+ 把这小步添进愿望")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(addedStepSuccess ? BotanicalTheme.textHint : BotanicalTheme.primaryDark)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(addedStepSuccess)
                }

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.activateLowEnergyFocusShield()
                    shieldEnabledSuccess = true
                    onFocusSingleStep()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        dismiss()
                    }
                } label: {
                    Text(shieldEnabledSuccess ? "已开启单事护盾" : "收起清单只看一步")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.onPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            if !appState.isAiApiConfigured {
                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        onOpenSettingsAi()
                    }
                } label: {
                    Text("在「设置 → AI 与温柔陪伴」填入 API Key 可解锁深度对话 →")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(BotanicalTheme.primary.opacity(0.26), lineWidth: 1)
        )
    }

    private var defaultPreviewOutcome: AppState.BirdVentingOutcome? {
        guard outcome == nil else { return nil }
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

    private func submitVenting(text: String) {
        isThinking = true
        addedStepSuccess = false
        shieldEnabledSuccess = false
        SensoryFeedbackService.shared.lightTap()
        Task {
            let res = await appState.requestBirdVentingSupport(userText: text)
            await MainActor.run {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.85)) {
                    outcome = res
                    isThinking = false
                }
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
