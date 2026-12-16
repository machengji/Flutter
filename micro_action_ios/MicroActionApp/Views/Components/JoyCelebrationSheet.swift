import SwiftUI

/// 顶部小圆雀「夸夸自己」收归浮层：完整保留高频开心标签 + 写 1 句放烟花 + 直接盖章
struct JoyCelebrationSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var customJoyText: String = ""
    @FocusState private var isInputFocused: Bool

    private let quickJoyTags = [
        "心情很好",
        "顺手做成一件小事",
        "今天没内耗",
        "好好照顾了自己",
        "刚喘了口气"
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
        .presentationDetents([.height(320), .medium])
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

            VStack(alignment: .leading, spacing: 2) {
                Text("随时为自己庆祝")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Text("不需要等什么大事，当下开心就能先放一把烟花")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.86)
            }

            Spacer(minLength: 4)

            Button {
                triggerCelebration(title: "此刻仍在路上，先为自己放把烟花")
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
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(quickJoyTags, id: \.self) { tag in
                    Button {
                        triggerCelebration(title: tag)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(BotanicalTheme.gold)
                            Text(tag)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.warmInk)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(BotanicalTheme.warmBg)
                        .overlay(
                            Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.85)
                        )
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))
                }
            }
        }
    }

    private var customInputRow: some View {
        HStack(spacing: 8) {
            TextField("写 1 句想夸夸自己或此刻开心的小事…", text: $customJoyText)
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
                let title = trimmedCustom.isEmpty ? "此刻心情很好，奖励自己烟花" : trimmedCustom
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
}
