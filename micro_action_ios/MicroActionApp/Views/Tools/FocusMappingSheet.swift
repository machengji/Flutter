import SwiftUI

/// 第三批：焦点地图找黄金行为（双轴真实打分：影响力 1~5 × 可行性与意愿 1~5 -> 黄金行为一键落地）
struct FocusMappingSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var goalTitle: String = ""
    @State private var draftTitle: String = ""
    @State private var draftImpact: Int = 4
    @State private var draftFeasibility: Int = 4
    @State private var draftCandidates: [FocusMapCandidate] = []
    @State private var savedBanner: String? = nil

    private var rankedGolden: [FocusMapCandidate] {
        FocusMappingEngine.rankedGoldenCandidates(from: draftCandidates)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 16) {
                    introBanner
                    goalAndCandidateEditorCard
                    if !draftCandidates.isEmpty {
                        quadrantPreviewCard
                    }
                    savedSessionsSection
                }
                .padding(20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("焦点地图找黄金行为")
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

    private var introBanner: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("别把力气花在吃力又低效的事上")
                .font(.system(size: 15.5, weight: .heavy))
                .foregroundColor(BotanicalTheme.textPrimary)
            Text("写下 1 个愿望和几个备选动作，按「对目标的影响力」与「此刻有多愿意且做得到」真实评估，右上角就是你的黄金行为。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var goalAndCandidateEditorCard: some View {
        let canAppend = !draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: 11) {
            Text("第 1 步 · 我的心愿目标")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            TextField("例如：睡眠更有精力 / 保持身体轻盈", text: $goalTitle)
                .font(.system(size: 13.5))
                .padding(11)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            Divider().opacity(0.45)

            Text("第 2 步 · 添加备选小行为并打分")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            TextField("备选行为（如：睡前手机充在客厅 / 午饭后走 5 分钟）", text: $draftTitle)
                .font(.system(size: 13.5))
                .padding(11)
                .background(BotanicalTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            scorePickerRow(title: "对目标的影响力", value: $draftImpact, tint: BotanicalTheme.gold)
            scorePickerRow(title: "现在做得到且愿意做", value: $draftFeasibility, tint: BotanicalTheme.primary)

            Button("加入焦点地图（\(FocusMappingEngine.classify(impact: draftImpact, feasibility: draftFeasibility).title)）") {
                let clean = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty else { return }
                SensoryFeedbackService.shared.lightTap()
                draftCandidates.append(
                    FocusMapCandidate(
                        title: clean,
                        impactScore: draftImpact,
                        feasibilityScore: draftFeasibility
                    )
                )
                draftTitle = ""
                savedBanner = nil
            }
            .font(.system(size: 13.5, weight: .bold))
            .foregroundColor(BotanicalTheme.onPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(canAppend ? BotanicalTheme.primary : BotanicalTheme.textHint.opacity(0.45))
            .clipShape(Capsule())
            .disabled(!canAppend)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 6)
    }

    private func scorePickerRow(title: String, value: Binding<Int>, tint: Color) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
            Spacer()
            HStack(spacing: 5) {
                ForEach(1...5, id: \.self) { score in
                    let active = value.wrappedValue == score
                    let fg: Color = active ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary
                    let bg: Color = active ? tint : BotanicalTheme.surfaceMuted
                    Button("\(score)") {
                        SensoryFeedbackService.shared.selection()
                        value.wrappedValue = score
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(fg)
                    .frame(width: 28, height: 28)
                    .background(bg)
                    .clipShape(Circle())
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var quadrantPreviewCard: some View {
        let canSaveMap = !goalTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !draftCandidates.isEmpty
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("筛选结果 · 找到 \(rankedGolden.count) 个黄金行为")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer()
            }

            ForEach(draftCandidates) { item in
                candidateQuadrantRow(item)
            }

            if let savedBanner {
                Text(savedBanner)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }

            Button("保存这张焦点地图") {
                SensoryFeedbackService.shared.microStepComplete()
                if appState.saveFocusMapSession(goalTitle: goalTitle, candidates: draftCandidates) != nil {
                    savedBanner = "已保存焦点地图，可在下方把黄金行为一键转为微习惯或愿望！"
                    goalTitle = ""
                    draftCandidates = []
                }
            }
            .font(.system(size: 14, weight: .bold))
            .foregroundColor(BotanicalTheme.onPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(canSaveMap ? BotanicalTheme.gold : BotanicalTheme.textHint.opacity(0.45))
            .clipShape(Capsule())
            .disabled(!canSaveMap)
        }
        .padding(14)
        .background(BotanicalTheme.warmBg)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(BotanicalTheme.warmBorder, lineWidth: 0.9))
    }

    private func candidateQuadrantRow(_ item: FocusMapCandidate) -> some View {
        let isGolden = item.quadrant == .goldenBehavior
        let tagFg: Color = isGolden ? BotanicalTheme.onPrimary : BotanicalTheme.textSecondary
        let tagBg: Color = isGolden ? BotanicalTheme.gold : BotanicalTheme.surfaceMuted
        return HStack(spacing: 8) {
            Text(item.quadrant.title)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(tagFg)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(tagBg)
                .clipShape(Capsule())
            Text(item.title)
                .font(.system(size: 12.5, weight: isGolden ? .bold : .regular))
                .foregroundColor(BotanicalTheme.textPrimary)
            Spacer()
            Text("影\(item.impactScore)·行\(item.feasibilityScore)")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textHint)
        }
        .padding(9)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var savedSessionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !appState.focusMaps.isEmpty {
                Text("已保存的焦点地图")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                ForEach(appState.focusMaps) { session in
                    savedSessionCard(session)
                }
            }
        }
    }

    private func savedSessionCard(_ session: FocusMapSession) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("目标：\(session.goalTitle)")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Button {
                    appState.deleteFocusMapSession(id: session.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .buttonStyle(.plain)
            }

            if session.goldenCandidates.isEmpty {
                Text("本张地图暂无同时满足高影响与高可行的黄金行为，可挑「高影响但暂偏重」再拆小一点。")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
            } else {
                ForEach(session.goldenCandidates) { golden in
                    goldenActionRow(session: session, golden: golden)
                }
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 16, tint: BotanicalTheme.gold, interactive: false, shadowRadius: 5)
    }

    private func goldenActionRow(session: FocusMapSession, golden: FocusMapCandidate) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("黄金行为：\(golden.title)")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(BotanicalTheme.warmInk)

            HStack(spacing: 8) {
                Button(golden.convertedHabitId == nil ? "转成微习惯" : "已转习惯") {
                    SensoryFeedbackService.shared.lightTap()
                    _ = appState.convertFocusCandidateToHabit(
                        sessionId: session.id,
                        candidateId: golden.id,
                        starterStep: golden.title
                    )
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(golden.convertedHabitId == nil ? BotanicalTheme.onPrimary : BotanicalTheme.primaryDark)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(golden.convertedHabitId == nil ? BotanicalTheme.primary : BotanicalTheme.primarySoft)
                .clipShape(Capsule())
                .disabled(golden.convertedHabitId != nil)
                .buttonStyle(.plain)

                Button(golden.convertedPlanId == nil ? "加到今日盘" : "已在今日盘") {
                    SensoryFeedbackService.shared.lightTap()
                    _ = appState.convertFocusCandidateToPlan(sessionId: session.id, candidateId: golden.id)
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(golden.convertedPlanId == nil ? BotanicalTheme.warmInk : BotanicalTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(BotanicalTheme.warmBg)
                .clipShape(Capsule())
                .disabled(golden.convertedPlanId != nil)
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(BotanicalTheme.surface.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
