import SwiftUI

private struct FlashBlitzEntry: Identifiable, Equatable {
    let id: String
    let title: String
    let planId: String?
}

/// 第二批：3 分钟闪光闪电战 & 90 秒倒计时中场肯定庆祝
struct FlashBlitzSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var remainingSec: Int = 180
    @State private var isRunning: Bool = false
    @State private var midCelebrationShown: Bool = false
    @State private var midCelebrationAcked: Bool = false
    @State private var timerFinishedShown: Bool = false
    @State private var customMicroText: String = ""
    @State private var customEntries: [FlashBlitzEntry] = []
    @State private var checkedIds: Set<String> = []
    @State private var blitzTask: Task<Void, Never>? = nil

    private var candidateEntries: [FlashBlitzEntry] {
        appState.flashBlitzCandidates(limit: 6).map {
            FlashBlitzEntry(id: "plan_\($0.id)", title: $0.name, planId: $0.id)
        }
    }

    private var allEntries: [FlashBlitzEntry] {
        customEntries + candidateEntries
    }

    private var selectedEntries: [FlashBlitzEntry] {
        allEntries.filter { checkedIds.contains($0.id) }
    }

    private var timerButtonTitle: String {
        if isRunning { return "暂停" }
        if remainingSec < 180 { return "继续" }
        return "开始 3 分钟"
    }

    private var elapsedSeconds: Int {
        max(1, 180 - remainingSec)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    timerHeroCard
                    if midCelebrationShown && !midCelebrationAcked {
                        midtermCelebrationBanner
                    }
                    if timerFinishedShown {
                        timerFinishedBanner
                    }
                    customMicroAddRow
                    candidatesChecklistCard
                    finishBlitzButton
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .navigationTitle("3 分钟连做几件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        blitzTask?.cancel()
                        dismiss()
                    } label: {
                        Text("收起")
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("收起")
                }
            }
            .onDisappear {
                blitzTask?.cancel()
                blitzTask = nil
            }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }

    private var timerHeroCard: some View {
        let mm = remainingSec / 60
        let ss = remainingSec % 60
        let timeStr = String(format: "%02d:%02d", mm, ss)

        return VStack(spacing: 10) {
            Text("趁有空，顺手做完几件小事")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)

            Text(timeStr)
                .font(.system(size: 44, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(BotanicalTheme.primaryDark)

            HStack(spacing: 10) {
                Button {
                    toggleTimer()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isRunning ? "pause.fill" : "bolt.fill")
                        Text(timerButtonTitle)
                    }
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                if remainingSec < 180 {
                    Button("重置") {
                        blitzTask?.cancel()
                        isRunning = false
                        remainingSec = 180
                        midCelebrationShown = false
                        midCelebrationAcked = false
                        timerFinishedShown = false
                    }
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
                    .buttonStyle(CardPressButtonStyle())
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.gold, interactive: false, shadowRadius: 8)
    }

    private var midtermCelebrationBanner: some View {
        let ritual = appState.pickCelebrationRitual(seed: selectedEntries.count + 9)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sun.max.fill")
                    .foregroundColor(BotanicalTheme.goldInk)
                Text("过半啦，给自己点个赞")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(BotanicalTheme.warmInk)
            }
            Text("顺手夸自己：\(ritual)")
                .font(.system(size: 12.5))
                .foregroundColor(BotanicalTheme.textPrimary)
            Button("继续") {
                SensoryFeedbackService.shared.microStepComplete()
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    midCelebrationAcked = true
                }
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(BotanicalTheme.onPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(BotanicalTheme.goldInk)
            .clipShape(Capsule())
            .buttonStyle(CardPressButtonStyle())
        }
        .padding(14)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.gold.opacity(0.65), lineWidth: 1.0))
    }

    private var timerFinishedBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "seal.fill")
                    .foregroundColor(BotanicalTheme.primaryDark)
                Text("3 分钟到啦，先歇口气")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }
            Text("勾出做完的小事，去盖章记录吧。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)
        }
        .padding(13)
        .background(BotanicalTheme.primarySoft)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var customMicroAddRow: some View {
        HStack(spacing: 8) {
            TextField("临时加一件小事（如：回个消息）", text: $customMicroText)
                .font(.system(size: 13))
                .submitLabel(.done)
                .onSubmit { appendCustomMicro() }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button {
                appendCustomMicro()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .frame(width: 36, height: 36)
                    .background(BotanicalTheme.primary)
                    .clipShape(Circle())
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(CardPressButtonStyle())
            .accessibilityLabel("添加小事")
            .disabled(customMicroText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private var candidatesChecklistCard: some View {
        let entries = allEntries
        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("顺手小事")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("已勾 \(selectedEntries.count) 项")
                    .font(.system(size: 11.5, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.primaryDark)
            }

            if entries.isEmpty {
                Text("在上方加一条小事，做完打勾即可")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
            } else {
                ForEach(entries) { entry in
                    blitzChecklistRow(entry: entry)
                }
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 6)
    }

    private func blitzChecklistRow(entry: FlashBlitzEntry) -> some View {
        let checked = checkedIds.contains(entry.id)
        let rowBg: Color = checked ? BotanicalTheme.primarySoft : BotanicalTheme.surfaceMuted
        return Button {
            SensoryFeedbackService.shared.lightTap()
            withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                if checked {
                    checkedIds.remove(entry.id)
                } else {
                    checkedIds.insert(entry.id)
                }
            }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(checked ? BotanicalTheme.primary : BotanicalTheme.textHint)
                Text(entry.title)
                    .font(.system(size: 13, weight: checked ? .semibold : .regular))
                    .strikethrough(checked, color: BotanicalTheme.textHint)
                    .foregroundColor(checked ? BotanicalTheme.textSecondary : BotanicalTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer()
                if entry.planId != nil {
                    Text("愿望待办")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textHint)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(BotanicalTheme.surface)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(rowBg)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(CardPressButtonStyle())
    }

    private var finishBlitzButton: some View {
        let picked = selectedEntries
        let canSeal = !picked.isEmpty
        let planIds = picked.compactMap(\.planId)
        let customOnlyTitles = picked.filter { $0.planId == nil }.map(\.title)
        let allTitles = picked.map(\.title)

        return Button {
            blitzTask?.cancel()
            isRunning = false
            SensoryFeedbackService.shared.lightTap()
            let secs = elapsedSeconds
            dismiss()
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 180_000_000)
                await appState.completeFlashBlitzSession(
                    completedPlanIds: planIds,
                    completedItemTitles: allTitles,
                    customTitles: customOnlyTitles,
                    durationSeconds: secs
                )
            }
        } label: {
            Text(canSeal ? "完成这 \(picked.count) 件并盖章" : "先勾 1 件即可完成")
                .font(.system(size: 14.5, weight: .bold))
                .monospacedDigit()
                .foregroundColor(BotanicalTheme.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(canSeal ? BotanicalTheme.primary : BotanicalTheme.textHint.opacity(0.45))
                .clipShape(Capsule())
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
        .disabled(!canSeal)
    }

    private func appendCustomMicro() {
        let trimmed = customMicroText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.selection()
        let entry = FlashBlitzEntry(id: "custom_\(UUID().uuidString)", title: trimmed, planId: nil)
        customEntries.insert(entry, at: 0)
        customMicroText = ""
    }

    private func toggleTimer() {
        if isRunning {
            blitzTask?.cancel()
            blitzTask = nil
            isRunning = false
            return
        }
        SensoryFeedbackService.shared.lightTap()
        isRunning = true
        blitzTask = Task { @MainActor in
            while remainingSec > 0 && !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled else { return }
                remainingSec = max(0, remainingSec - 1)
                if remainingSec <= 90 && !midCelebrationShown {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        midCelebrationShown = true
                    }
                    SensoryFeedbackService.shared.microStepComplete()
                }
            }
            if remainingSec == 0 && !Task.isCancelled {
                isRunning = false
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    timerFinishedShown = true
                }
                SensoryFeedbackService.shared.microStepComplete()
            }
        }
    }
}
