import SwiftUI

/// 第三批：轻解旧结（福格第 7 章解毛线团：移除提示 / 加一点摩擦 / 替换微行为）
struct OldKnotUntangleSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var knotTitle: String = ""
    @State private var triggerPrompt: String = ""
    @State private var strategy: OldKnotUntangleStrategy = .removePrompt
    @State private var actionPlan: String = ""

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 16) {
                    newKnotFormCard
                    existingKnotsSection
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidSheetCanvasBackground()
            .navigationTitle("改掉老习惯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }

    private var newKnotFormCard: some View {
        let canSave = !knotTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !actionPlan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(alignment: .leading, spacing: 11) {
            TextField("想改掉什么习惯？（如：睡前刷手机）", text: $knotTitle)
                .font(.system(size: 13.5))
                .padding(11)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            TextField("什么时候容易发生？（如：躺上床时）", text: $triggerPrompt)
                .font(.system(size: 13))
                .padding(11)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            strategySelectorRow

            Text(strategy.exampleHint)
                .font(.system(size: 11))
                .foregroundColor(BotanicalTheme.warmInk)

            TextField("打算怎么调整？", text: $actionPlan)
                .font(.system(size: 13.5))
                .padding(11)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            Button("保存") {
                SensoryFeedbackService.shared.lightTap()
                if appState.addOldKnot(
                    knotTitle: knotTitle,
                    triggerPrompt: triggerPrompt,
                    strategy: strategy,
                    actionPlan: actionPlan
                ) != nil {
                    knotTitle = ""
                    triggerPrompt = ""
                    actionPlan = ""
                }
            }
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(BotanicalTheme.onPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(canSave ? BotanicalTheme.primary : BotanicalTheme.textHint.opacity(0.45))
            .clipShape(Capsule())
            .disabled(!canSave)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 6)
    }

    private var strategySelectorRow: some View {
        HStack(spacing: 7) {
            ForEach(OldKnotUntangleStrategy.allCases) { item in
                let active = strategy == item
                let fg: Color = active ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary
                let bg: Color = active ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                        strategy = item
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.symbolName)
                            .font(.system(size: 12, weight: .bold))
                        Text(item.title)
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(fg)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(bg)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var existingKnotsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("已有调整方案")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("已做到 \(appState.oldKnots.filter(\.isUntangled).count) 个")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }

            if appState.oldKnots.isEmpty {
                Text("还没有记录，可以在上方添加一个")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.surfaceMuted.opacity(0.6))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                ForEach(appState.oldKnots) { knot in
                    knotRowCard(knot)
                }
            }
        }
    }

    private func knotRowCard(_ knot: OldKnotRecord) -> some View {
        let cardBg: Color = knot.isUntangled ? BotanicalTheme.primarySoft.opacity(0.45) : BotanicalTheme.surface
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(knot.strategy.title)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())

                if knot.isUntangled {
                    Text("已做到")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                }

                Spacer()

                Button {
                    SensoryFeedbackService.shared.selection()
                    appState.deleteOldKnot(id: knot.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .buttonStyle(.plain)
            }

            Text(knot.knotTitle)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            if !knot.triggerPrompt.isEmpty {
                Text("触发时机：\(knot.triggerPrompt)")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            Text("调整做法：\(knot.actionPlan)")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(BotanicalTheme.primaryDark)

            if !knot.isUntangled {
                Button("刚做到一次 · 打卡") {
                    SensoryFeedbackService.shared.lightTap()
                    dismiss()
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 180_000_000)
                        await appState.celebrateOldKnotUntangled(id: knot.id)
                    }
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.onPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(BotanicalTheme.primary)
                .clipShape(Capsule())
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(BotanicalTheme.border, lineWidth: 0.8))
    }
}
