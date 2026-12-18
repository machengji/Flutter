import SwiftUI

/// 私密情绪手记历史列表页（仅本机加密展示，绝不上传或写入系统备份，兼容 Swift 5.9 / iOS 16.0）
struct MoodJournalHistorySheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var pendingDeleteEntry: MoodReliefJournalEntry? = nil

    private var isDark: Bool { colorScheme == .dark }

    private var sortedEntries: [MoodReliefJournalEntry] {
        appState.moodJournalEntries.sorted { lhs, rhs in
            if lhs.createdAtMs != rhs.createdAtMs {
                return lhs.createdAtMs > rhs.createdAtMs
            }
            return lhs.id < rhs.id
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if sortedEntries.isEmpty {
                    emptyStateView
                } else {
                    entriesListView
                }
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("情绪手记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        openNewReliefSheet()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .bold))
                            Text("记一笔")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundColor(BotanicalTheme.primary)
                        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                    }
                }
            }
            .confirmationDialog(
                "确认删除这条情绪手记？",
                isPresented: Binding(
                    get: { pendingDeleteEntry != nil },
                    set: { if !$0 { pendingDeleteEntry = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let entry = pendingDeleteEntry {
                    Button("删除手记", role: .destructive) {
                        SensoryFeedbackService.shared.lightTap()
                        withAnimation(BotanicalMotion.gentleFade) {
                            appState.deleteMoodJournalEntry(id: entry.id)
                        }
                        pendingDeleteEntry = nil
                    }
                }
                Button("先留着", role: .cancel) {
                    pendingDeleteEntry = nil
                }
            } message: {
                Text("删除后将从本机加密手记中移除，无法恢复。")
            }
        }
        .liquidGlassSheet(detents: [.medium, .large], cornerRadius: BotanicalRadius.sheet)
    }

    // MARK: - 空态温柔留白

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 24)

            ZStack {
                Circle()
                    .fill(BotanicalTheme.primarySoft)
                    .frame(width: 82, height: 82)
                Image(systemName: "book.closed")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundColor(BotanicalTheme.primary)
            }

            VStack(spacing: 6) {
                Text("还没有写下过情绪手记")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Text("心里发紧、委屈或累到没电时，都可以先停 10 秒记一笔。手记只加密留在你本机，不进任何系统备份。")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3.5)
                    .padding(.horizontal, 28)
            }

            Button {
                openNewReliefSheet()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13, weight: .bold))
                    Text("记一笔此刻心情")
                        .font(.system(size: 14.5, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.onPrimary)
                .padding(.horizontal, 22)
                .frame(height: 44)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            .padding(.top, 4)

            Spacer(minLength: 36)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 列表态

    private var entriesListView: some View {
        List {
            ForEach(sortedEntries) { entry in
                journalEntryCard(entry)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            SensoryFeedbackService.shared.lightTap()
                            pendingDeleteEntry = entry
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func journalEntryCard(_ entry: MoodReliefJournalEntry) -> some View {
        let timeText = formattedTime(entry.createdAtMs)
        let badge = assetBadgeInfo(for: entry.linkedAssetKind)
        let cleanReason = entry.reasonText.trimmingCharacters(in: .whitespacesAndNewlines)

        return VStack(alignment: .leading, spacing: 10) {
            // 1. 头部：天气符号 + 天气标题 + dayKey + 时间 + 关联资产徽章
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: entry.emotion.weatherSymbol)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.primary)
                    Text(entry.emotion.weatherLabel)
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                }

                Text("\(entry.dayKey) · \(timeText)")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Image(systemName: badge.iconName)
                        .font(.system(size: 11, weight: .bold))
                    Text(badge.label)
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(BotanicalTheme.primarySoft)
                .clipShape(Capsule())
            }

            // 2. 原因标签胶囊
            if !entry.reasonTags.isEmpty {
                JournalChipsFlowLayout(spacing: 6) {
                    ForEach(entry.reasonTags) { tag in
                        HStack(spacing: 4) {
                            Image(systemName: tag.iconName)
                                .font(.system(size: 11, weight: .semibold))
                            Text(tag.title)
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                    }
                }
            }

            // 3. 手写原因正文
            if !cleanReason.isEmpty {
                Text(cleanReason)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(3.5)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // 4. 选用的福格策略与微小行动
            if let strategy = entry.chosenStrategy {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                        Image(systemName: strategy.iconName)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                        Text(strategy.title)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                    }

                    if let cue = entry.anchorCue?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !cue.isEmpty {
                        Text("触发：\(cue)")
                            .font(.system(size: 12))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let action = entry.tinyAction?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !action.isEmpty {
                        Text("微步：\(action)")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let celebration = entry.celebrationCue?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !celebration.isEmpty {
                        Text("肯定：\(celebration)")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.primarySoft.opacity(isDark ? 0.45 : 0.65))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            // 5. 后来放晴了状态行
            HStack {
                if let afterMood = entry.afterMood {
                    HStack(spacing: 5) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.gold)
                        Text("后来放晴了 · \(afterMood.weatherLabel)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.warmInk)
                        if let afterMs = entry.afterUpdatedAtMs {
                            Text(formattedTime(afterMs))
                                .font(.system(size: 11))
                                .foregroundColor(BotanicalTheme.textHint)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.75))
                } else {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        withAnimation(BotanicalMotion.gentleFade) {
                            appState.markMoodJournalBrightened(id: entry.id)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "sun.max")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text("后来放晴了")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 0.8))
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }

                Spacer(minLength: 0)
            }
        }
        .padding(14)
        .lightweightListCard(cornerRadius: 18)
    }

    private func openNewReliefSheet() {
        SensoryFeedbackService.shared.lightTap()
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
            appState.openMoodReliefSheet()
        }
    }

    private func formattedTime(_ epochMs: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(epochMs) / 1000.0)
        return BotanicalTheme.timeHHmmFormatter.string(from: date)
    }

    private func assetBadgeInfo(for kind: MoodLinkedAssetKind) -> (label: String, iconName: String) {
        switch kind {
        case .pearlAnchor:
            return ("情绪珍珠", "drop.circle.fill")
        case .plan:
            return ("轻步愿望", "leaf.fill")
        case .subPlan:
            return ("拆解子步", "arrow.turn.down.right")
        case .oldKnot:
            return ("解结", "eye.slash.fill")
        case .immediateMicroStepDone:
            return ("当下已做完", "checkmark.seal.fill")
        case .celebrationOnly:
            return ("安顿", "moon.zzz.fill")
        case .recordOnly:
            return ("仅记此刻", "bookmark.fill")
        }
    }
}

/// iOS 16 兼容折行流式布局
private struct JournalChipsFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rawW = proposal.width ?? 300
        let maxW = rawW.isFinite ? rawW : 300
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
        let maxW = bounds.width.isFinite ? bounds.width : 300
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
