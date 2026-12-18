import SwiftUI

/// 顶部小圆雀「夸夸自己」收归浮层：完整保留高频开心标签 + 写 1 句放烟花 + 直接盖章
struct JoyCelebrationSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var customJoyText: String = ""
    @FocusState private var isInputFocused: Bool

    private struct QuickJoyTagItem: Identifiable {
        let title: String
        let careEmotion: SmartEmotionCheckIn?
        var id: String { title }
    }

    private let quickJoyTags: [QuickJoyTagItem] = [
        QuickJoyTagItem(title: "心情很好", careEmotion: nil),
        QuickJoyTagItem(title: "顺手做成一件小事", careEmotion: nil),
        QuickJoyTagItem(title: "今天没内耗", careEmotion: nil),
        QuickJoyTagItem(title: "好好照顾了自己", careEmotion: nil),
        QuickJoyTagItem(title: "刚喘了口气", careEmotion: nil),
        QuickJoyTagItem(title: "难过时也接住了自己", careEmotion: .sad),
        QuickJoyTagItem(title: "累了就安心歇会儿", careEmotion: .tired)
    ]

    private var trimmedCustom: String {
        customJoyText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            headerRow
            quickTagsRow
            customInputRow
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .liquidSheetCanvasBackground()
        .presentationDetents([.height(370), .medium])
        .presentationDragIndicator(.visible)
    }

    private var headerRow: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(BotanicalTheme.warmBg)
                    .frame(width: 38, height: 38)
                    .overlay(Circle().stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
                Image(systemName: "party.popper.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(BotanicalTheme.gold)
            }

            Text("夸夸自己")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            Spacer(minLength: 4)

            Button {
                triggerCelebration(title: "还在路上，先为自己放把烟花")
            } label: {
                Text("直接盖章")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(BotanicalTheme.primaryGradient)
                    .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
        }
    }

    private var quickTagsRow: some View {
        JoyTagsFlowLayout(spacing: 8) {
            ForEach(quickJoyTags) { tag in
                Button {
                    if let careEmotion = tag.careEmotion {
                        triggerEmotionCareCelebration(emotion: careEmotion, title: tag.title)
                    } else {
                        triggerCelebration(title: tag.title)
                    }
                } label: {
                    let isCare = tag.careEmotion != nil
                    let iconName: String = {
                        switch tag.careEmotion {
                        case .sad: return "cloud.drizzle.fill"
                        case .tired: return "cloud.fog.fill"
                        default: return "flame.fill"
                        }
                    }()
                    HStack(spacing: 4) {
                        Image(systemName: iconName)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(isCare ? BotanicalTheme.primaryDark : BotanicalTheme.gold)
                        Text(tag.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(isCare ? BotanicalTheme.primaryDark : BotanicalTheme.warmInk)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(isCare ? BotanicalTheme.primarySoft : BotanicalTheme.warmBg)
                    .overlay(
                        Capsule().stroke(isCare ? BotanicalTheme.primary.opacity(0.24) : BotanicalTheme.warmBorder, lineWidth: 0.85)
                    )
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
            }
        }
    }

    private var customInputRow: some View {
        HStack(spacing: 8) {
            TextField("写 1 句想夸自己的话…", text: $customJoyText)
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textPrimary)
                .focused($isInputFocused)
                .submitLabel(.done)
                .onSubmit {
                    if !trimmedCustom.isEmpty {
                        triggerCelebration(title: trimmedCustom)
                    }
                }

            Button {
                let title = trimmedCustom.isEmpty ? "现在心情很好，奖励自己烟花" : trimmedCustom
                triggerCelebration(title: title)
            } label: {
                HStack(spacing: 3.5) {
                    Image(systemName: "party.popper.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text("放烟花")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundColor(trimmedCustom.isEmpty ? BotanicalTheme.warmInk : BotanicalTheme.onPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(trimmedCustom.isEmpty ? BotanicalTheme.warmBg : BotanicalTheme.primary)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(BotanicalTheme.surfaceMuted)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 0.8)
        )
    }

    private func triggerCelebration(title: String) {
        SensoryFeedbackService.shared.lightTap()
        isInputFocused = false
        let store = appState
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            await store.presentPendingFreeCelebration(
                title: title,
                sourceKind: .joyCelebration,
                emitSensory: true
            )
        }
    }

    private func triggerEmotionCareCelebration(emotion: SmartEmotionCheckIn, title: String) {
        SensoryFeedbackService.shared.lightTap()
        isInputFocused = false
        let store = appState
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            store.presentEmotionWeatherCelebration(for: emotion, customTitle: title)
        }
    }
}

private struct JoyTagsFlowLayout: Layout {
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
