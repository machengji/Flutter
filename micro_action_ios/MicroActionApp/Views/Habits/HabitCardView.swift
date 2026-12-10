import SwiftUI

/// 单条微习惯卡片（完整复刻原版 HabitCard 溪流青碧视觉、50x50 彩蝶蜕变打卡框与内嵌浅青操作托盘）
struct HabitCardView: View {
    let habit: HabitItem
    let isExpanded: Bool
    let onTap: () -> Void
    let onEdit: () -> Void
    var onStarterInputFocused: (() -> Void)? = nil

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @State private var showDeleteConfirm: Bool = false
    @State private var starterDraft: String = ""
    @State private var isAiShrinking: Bool = false
    @State private var aiStarterSuggestions: [String] = []
    @FocusState private var isStarterInputFocused: Bool

    private var isStopped: Bool { habit.status == .stopped }
    private var lastCompleteTime: Int64 { habit.completionHistory.last ?? 0 }
    private var checkAccessibilityLabel: String {
        if isStopped { return "\(habit.name)（已停用）" }
        if habit.todayCheckCount() > 0 { return "再次打卡 \(habit.name)" }
        return "打卡 \(habit.name)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 9) {
                // 34x34/40x40 视觉打卡框 + 44x44pt Apple HIG 标准触控热区
                Button {
                    guard !isStopped else { return }
                    SensoryFeedbackService.shared.microStepComplete()
                    Task {
                        await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
                    }
                } label: {
                    let checkedToday = habit.todayCheckCount() > 0
                    ZStack {
                        if habit.isBuiltinLocked {
                            Circle()
                                .stroke(
                                    Color(hex: 0xD6A64F).opacity(checkedToday ? 0.68 : 0.42),
                                    lineWidth: 1.25
                                )
                                .frame(width: 40, height: 40)
                        }

                        Circle()
                            .fill(
                                isStopped
                                    ? AnyShapeStyle(BotanicalTheme.textHint.opacity(0.10))
                                    : (checkedToday ? AnyShapeStyle(BotanicalTheme.primaryGradient) : AnyShapeStyle(BotanicalTheme.primarySoft.opacity(0.65)))
                            )
                            .frame(width: 34, height: 34)
                            .overlay(
                                Circle()
                                    .stroke(
                                        isStopped
                                            ? BotanicalTheme.textHint.opacity(0.28)
                                            : (checkedToday ? Color.clear : BotanicalTheme.primary.opacity(0.38)),
                                        style: StrokeStyle(lineWidth: 1.4, dash: checkedToday || isStopped ? [] : [3, 2.5])
                                    )
                            )

                        if checkedToday && !isStopped {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                        } else if isStopped {
                            Image(systemName: "pause")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textHint)
                        } else {
                            Image(systemName: "leaf.fill")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primary.opacity(0.75))
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.88))
                .disabled(isStopped)
                .accessibilityLabel(checkAccessibilityLabel)

                // 紧凑标题 + 缩小版起步微步 + 轻量日期
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        if !habit.isBuiltinLocked && habit.isPinned && !isStopped {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.accentWarm)
                        }
                        Text(habit.name)
                            .font(BotanicalTypography.cardTitle)
                            .fontWeight(habit.isCoreHabit && !isStopped ? .semibold : .medium)
                            .foregroundColor(isStopped ? BotanicalTheme.textSecondary : BotanicalTheme.textPrimary)
                            .strikethrough(isStopped, color: BotanicalTheme.textSecondary)
                            .lineLimit(1)

                        if habit.isBuiltinLocked {
                            Text("基石")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(BotanicalTheme.warning)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(BotanicalTheme.gold.opacity(0.18))
                                .overlay(
                                    Capsule()
                                        .stroke(BotanicalTheme.gold.opacity(0.45), lineWidth: 0.6)
                                )
                                .clipShape(Capsule())
                        }
                    }

                    if habit.isBuiltinLocked {
                        let dateText = BotanicalTheme.formatRelativeDate(epochMs: lastCompleteTime)
                        let subtitleText: String = {
                            if let starter = habit.starterStep, !starter.isEmpty {
                                return "\(dateText) · \(starter)"
                            }
                            return dateText
                        }()
                        Text(subtitleText)
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary.opacity(0.85))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    } else {
                        if let starter = habit.starterStep, !starter.isEmpty, !isStopped {
                            HStack(spacing: 4) {
                                Image(systemName: "leaf.arrow.triangle.circlepath")
                                    .font(.system(size: 10.5, weight: .bold))
                                Text("起步微步：\(starter)")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 7.5)
                            .padding(.vertical, 2.5)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                        }

                        Text(
                            isStopped
                                ? "休眠中"
                                : BotanicalTheme.formatRelativeDate(epochMs: lastCompleteTime)
                        )
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary.opacity(0.85))
                    }
                }

                Spacer(minLength: 4)

                // 右侧精简次数徽标（不再与左侧重复）
                if habit.totalDays > 0 {
                    Text("\(habit.totalDays)次")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(isStopped ? BotanicalTheme.textHint : BotanicalTheme.primaryDark)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(isStopped ? BotanicalTheme.surfaceMuted : BotanicalTheme.primarySoft.opacity(0.85))
                        .clipShape(Capsule())
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .animation(.easeOut(duration: 0.2), value: isExpanded)
            }
            .padding(.leading, 7)
            .padding(.trailing, 12)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .onTapGesture {
                onTap()
            }

            // 无框一体式快捷操作延展区（基石习惯展开展示原理介绍 + 拆解微步，但不允许删除/停用）
            if isExpanded {
                VStack(spacing: 8) {
                    Rectangle()
                        .fill(BotanicalTheme.primary.opacity(0.08))
                        .frame(height: 0.6)

                    if let guide = habit.builtinGuideText {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 5) {
                                Image(systemName: "book.pages.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.warmInk)
                                Text("基石原理与说明")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(BotanicalTheme.warmInk)
                            }
                            Text(guide)
                                .font(.system(size: 12))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .background(BotanicalTheme.warmBg.opacity(0.88))
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(BotanicalTheme.warmBorder, lineWidth: 0.8)
                        )
                    }

                    if !isStopped {
                        // 福格微习惯缩小器：把大习惯拆小到 30 秒就能开始
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.down.right.and.arrow.up.left")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(BotanicalTheme.primary)

                                TextField(
                                    habit.starterStep == nil ? "太难坚持？写一个 30 秒起步微步" : "修改起步微步...",
                                    text: $starterDraft
                                )
                                .font(.system(size: 12.5))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .focused($isStarterInputFocused)
                                .onChange(of: isStarterInputFocused) { focused in
                                    if focused {
                                        onStarterInputFocused?()
                                    }
                                }
                                .submitLabel(.done)
                                .onSubmit { saveStarterDraft() }

                                if !starterDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Button {
                                        saveStarterDraft()
                                    } label: {
                                        Text("设为微步")
                                            .font(.system(size: 10.5, weight: .bold))
                                            .foregroundColor(BotanicalTheme.onPrimary)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(BotanicalTheme.primary)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    HStack(spacing: 5) {
                                        Button {
                                            applyLocalTinyStarter()
                                        } label: {
                                            Text("30秒起步")
                                                .font(.system(size: 10.5, weight: .bold))
                                                .foregroundColor(BotanicalTheme.primaryDark)
                                                .padding(.horizontal, 7.5)
                                                .padding(.vertical, 4)
                                                .background(BotanicalTheme.primarySoft)
                                                .clipShape(Capsule())
                                        }
                                        .buttonStyle(.plain)

                                        Button {
                                            triggerAiShrink()
                                        } label: {
                                            HStack(spacing: 3) {
                                                if isAiShrinking {
                                                    ProgressView()
                                                        .tint(BotanicalTheme.primary)
                                                        .scaleEffect(0.65)
                                                }
                                                Text("AI 缩小")
                                                    .font(.system(size: 10.5, weight: .bold))
                                            }
                                            .foregroundColor(BotanicalTheme.primaryDark)
                                            .padding(.horizontal, 7.5)
                                            .padding(.vertical, 4)
                                            .background(BotanicalTheme.primarySoft.opacity(0.85))
                                            .clipShape(Capsule())
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(isAiShrinking)
                                    }
                                }

                                if habit.starterStep != nil {
                                    Button {
                                        SensoryFeedbackService.shared.selection()
                                        starterDraft = ""
                                        appState.updateHabitStarterStep(id: habit.id, starterStep: nil)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 14))
                                            .foregroundColor(BotanicalTheme.textHint)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 36)
                            .background(BotanicalTheme.surface.opacity(0.94))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
                            )

                            if !aiStarterSuggestions.isEmpty {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("点选一个最轻松的起步微步：")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(BotanicalTheme.textSecondary)
                                    ForEach(aiStarterSuggestions, id: \.self) { step in
                                        Button {
                                            SensoryFeedbackService.shared.lightTap()
                                            appState.updateHabitStarterStep(id: habit.id, starterStep: step)
                                            starterDraft = step
                                            withAnimation(.easeOut(duration: 0.2)) {
                                                aiStarterSuggestions = []
                                            }
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: "leaf.fill")
                                                    .font(.system(size: 10))
                                                    .foregroundColor(BotanicalTheme.primary)
                                                Text(step)
                                                    .font(.system(size: 12, weight: .medium))
                                                    .foregroundColor(BotanicalTheme.textPrimary)
                                                    .multilineTextAlignment(.leading)
                                                Spacer(minLength: 4)
                                                Text("采用")
                                                    .font(.system(size: 10, weight: .bold))
                                                    .foregroundColor(BotanicalTheme.primaryDark)
                                            }
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 6)
                                            .background(BotanicalTheme.surface.opacity(0.92))
                                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(8)
                                .background(BotanicalTheme.primarySoft.opacity(0.32))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                        .onAppear {
                            if starterDraft.isEmpty, let existing = habit.starterStep {
                                starterDraft = existing
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        if !isStopped {
                            squareActionButton(
                                icon: "checkmark",
                                color: BotanicalTheme.primary
                            ) {
                                Task {
                                    await appState.checkHabit(id: habit.id, isPro: proStore.isPro)
                                }
                            }
                        }

                        if !habit.isBuiltinLocked {
                            squareActionButton(
                                icon: "pencil",
                                color: BotanicalTheme.secondaryDark,
                                action: onEdit
                            )

                            if !isStopped {
                                squareActionButton(
                                    icon: habit.isCoreHabit ? "flame.fill" : "flame",
                                    color: Color(hex: 0xD96B27),
                                    isHighlighted: habit.isCoreHabit
                                ) {
                                    SensoryFeedbackService.shared.lightTap()
                                    appState.toggleCoreHabit(id: habit.id)
                                }
                            }

                            squareActionButton(
                                icon: habit.isPinned ? "pin.slash" : "pin",
                                color: BotanicalTheme.accentWarm,
                                isHighlighted: habit.isPinned
                            ) {
                                appState.togglePinHabit(id: habit.id)
                            }

                            squareActionButton(
                                icon: isStopped ? "play.fill" : "pause.fill",
                                color: isStopped ? BotanicalTheme.primary : BotanicalTheme.textSecondary
                            ) {
                                appState.toggleHabitStatus(id: habit.id)
                            }

                            squareActionButton(
                                icon: "trash",
                                color: BotanicalTheme.danger,
                                isDanger: true
                            ) {
                                showDeleteConfirm = true
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                .transition(
                    .asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.18).delay(0.05)),
                        removal: .opacity.animation(.easeOut(duration: 0.09))
                    )
                )
            }
        }
        .clipped()
        .background(
            Group {
                if habit.isBuiltinLocked {
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [BotanicalTheme.warmBg, BotanicalTheme.habitCardTint],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                } else {
                    Color.clear
                        .lightweightListCard(
                            cornerRadius: 19,
                            tint: habit.isCoreHabit && !isStopped ? Color(hex: 0xD96B27) : BotanicalTheme.habitAccent
                        )
                }
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .stroke(
                    habit.isBuiltinLocked
                        ? Color(hex: 0xD8B46C).opacity(0.45)
                        : (habit.isCoreHabit && !isStopped ? Color(hex: 0xE6954B).opacity(0.55) : Color.clear),
                    lineWidth: habit.isBuiltinLocked ? 1.0 : 1.1
                )
        )
        .alert("确认删除习惯？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                appState.deleteHabit(id: habit.id)
            }
        } message: {
            Text("确定要删除「\(habit.name)」及历史打卡记录吗？此操作不可撤销。")
        }
    }

    private var badgeFill: AnyShapeStyle {
        if isStopped {
            return AnyShapeStyle(BotanicalTheme.textHint.opacity(0.10))
        }
        if habit.totalDays > 0 {
            return AnyShapeStyle(BotanicalTheme.secondaryGradient)
        }
        return AnyShapeStyle(BotanicalTheme.secondary.opacity(0.06))
    }

    private var badgeBorder: Color {
        if isStopped { return BotanicalTheme.textHint.opacity(0.28) }
        if habit.totalDays > 0 { return BotanicalTheme.secondary }
        return BotanicalTheme.secondary.opacity(0.28)
    }

    private func squareActionButton(
        icon: String,
        color: Color,
        isDanger: Bool = false,
        isHighlighted: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        let effectiveColor = isDanger ? BotanicalTheme.danger : color
        return Button {
            SensoryFeedbackService.shared.selection()
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(effectiveColor)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(
                    isHighlighted
                        ? effectiveColor.opacity(0.14)
                        : (isDanger ? effectiveColor.opacity(0.10) : BotanicalTheme.surfaceMuted.opacity(0.88))
                )
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(effectiveColor.opacity(isHighlighted ? 0.25 : 0.12), lineWidth: 0.9)
                )
        }
        .buttonStyle(ScaleBounceButtonStyle(scale: 0.90))
    }

    private func saveStarterDraft() {
        let trimmed = starterDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        appState.updateHabitStarterStep(id: habit.id, starterStep: trimmed)
        isStarterInputFocused = false
        UIApplication.shared.dismissKeyboard()
    }

    private func applyLocalTinyStarter() {
        let generated = GentleCompanionEngine.generateHabitTinyStarter(habitName: habit.name)
        guard !generated.isEmpty else { return }
        SensoryFeedbackService.shared.lightTap()
        starterDraft = generated
        appState.updateHabitStarterStep(id: habit.id, starterStep: generated)
        isStarterInputFocused = false
        UIApplication.shared.dismissKeyboard()
    }

    private func triggerAiShrink() {
        if !proStore.isPro {
            appState.presentProPaywall(context: .aiHabitShrink)
            return
        }
        guard appState.requireAiApiConfigured() else { return }
        isAiShrinking = true
        Task {
            do {
                let steps = try await appState.previewAiHabitStarterSteps(habitId: habit.id)
                await MainActor.run {
                    isAiShrinking = false
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                        aiStarterSuggestions = Array(steps.prefix(3))
                    }
                }
            } catch {
                await MainActor.run {
                    isAiShrinking = false
                }
            }
        }
    }
}
