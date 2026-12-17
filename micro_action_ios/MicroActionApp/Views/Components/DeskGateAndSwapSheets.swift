import SwiftUI

enum DeskTargetDay {
    case today
    case tomorrow
}

/// 「5 秒定起手步」极简 2 选 1 轻窗：
/// 严格门禁拦截未拆小且未确认「已经很小了」的愿望，先写第 1 条起手子步或一键确认够小再上盘
struct TodayDeskStarterGateSheet: View {
    let plan: PlanItem
    let targetDeskLabel: String
    var targetDay: DeskTargetDay = .today
    let onSubmitStarterStep: (String) -> Void
    let onMarkTinyDirect: () -> Void
    let onCancel: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var starterDraft: String = ""
    @FocusState private var isDraftFocused: Bool

    private var trimmedDraft: String {
        starterDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(plan.name)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(targetDay == .tomorrow ? "写好明天要迈出的第 1 小步" : "放进\(targetDeskLabel)前，先写好第 1 小步")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(BotanicalTheme.border, lineWidth: 0.9)
                )

                VStack(alignment: .leading, spacing: 10) {
                    TextField("写第 1 小步…", text: $starterDraft)
                        .font(.system(size: 15))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .padding(.horizontal, 13)
                        .frame(height: 46)
                        .background(BotanicalTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke(isDraftFocused ? BotanicalTheme.primary.opacity(0.65) : BotanicalTheme.borderStrong, lineWidth: 1)
                        )
                        .focused($isDraftFocused)
                        .submitLabel(.done)
                        .onSubmit {
                            submitStarter()
                        }

                    Button {
                        submitStarter()
                    } label: {
                        Text(targetDay == .tomorrow ? "写好了，放明天做" : "写好了，放今天做")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundColor(trimmedDraft.isEmpty ? BotanicalTheme.textHint : BotanicalTheme.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background {
                                if trimmedDraft.isEmpty {
                                    BotanicalTheme.surfaceMuted
                                } else {
                                    BotanicalTheme.primaryGradient
                                }
                            }
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                    .disabled(trimmedDraft.isEmpty)
                }

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    isDraftFocused = false
                    UIApplication.shared.dismissKeyboard()
                    onMarkTinyDirect()
                    dismiss()
                } label: {
                    Text("已经很小了，直接放")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(BotanicalTheme.primarySoft.opacity(0.85))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)
            }
            .padding(18)
            .liquidSheetCanvasBackground()
            .navigationTitle("先定第 1 步")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") {
                        isDraftFocused = false
                        UIApplication.shared.dismissKeyboard()
                        onCancel()
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    isDraftFocused = true
                }
            }
        }
    }

    private func submitStarter() {
        let clean = trimmedDraft
        guard !clean.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        isDraftFocused = false
        UIApplication.shared.dismissKeyboard()
        onSubmitStarterStep(clean)
        dismiss()
    }
}

/// 今日盘 / 明日盘通用「1 进 1 出」轻选卡
struct DeskSlotSwapSheet: View {
    let title: String
    let subtitle: String
    let currentSlots: [TodayDeskSlotPresentation]
    let onPickOutgoing: (String) -> Void
    let onCancel: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text(subtitle)
                    .font(.system(size: 13.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(currentSlots) { slot in
                            Button {
                                SensoryFeedbackService.shared.lightTap()
                                onPickOutgoing(slot.rootPlan.id)
                                dismiss()
                            } label: {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(slot.displayTitle)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(BotanicalTheme.textPrimary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        if let src = slot.sourceLabel {
                                            Text(src)
                                                .font(.system(size: 11.5, weight: .medium))
                                                .foregroundColor(BotanicalTheme.primaryDark)
                                                .lineLimit(1)
                                        } else {
                                            Text("点击换下这一件")
                                                .font(.system(size: 11.5))
                                                .foregroundColor(BotanicalTheme.textHint)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.uturn.backward.circle.fill")
                                        .font(.system(size: 18))
                                        .foregroundColor(BotanicalTheme.primary)
                                }
                                .padding(13)
                                .background(BotanicalTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .stroke(BotanicalTheme.border, lineWidth: 0.9)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(18)
            .liquidSheetCanvasBackground()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("暂不替换") {
                        onCancel()
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
        }
    }
}
