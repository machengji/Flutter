import SwiftUI

/// Build 15 统一融合页「此刻」：一屏完成 状态判断 → 一键下一步 → 手动自述 → 自动低电量设置 → 需要时才展开工具
struct FusedNowSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var openedAt: Date = Date()
    @State private var didTakeAction: Bool = false
    @State private var activeSubSheet: SmartNowSubSheet? = nil

    private enum SmartNowSubSheet: Identifiable {
        case pam
        case growth(HabitItem)

        var id: String {
            switch self {
            case .pam: return "pam"
            case .growth(let habit): return "growth_\(habit.id)"
            }
        }
    }

    private var assessment: SmartNowAssessment {
        appState.smartNowAssessment
    }

    private var readyHabit: HabitItem? {
        appState.habits.first(where: { $0.isReadyForGentleGrowth })
    }

    var body: some View {
        let now = appState.smartNowAssessment
        let next = appState.smartNextAction()
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    statusCard(now, next: next)
                    nextActionCard(next)
                    checkInCard(now)
                    autoLowEnergyCard(now)
                    gentleNudgeCard()
                    toolsCard()
                    privacyCard()
                }
                .padding(20)
                .padding(.bottom, 20)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("此刻")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .sheet(item: $activeSubSheet) { sub in
                switch sub {
                case .pam:
                    PAMTroubleshootSheet(target: .general)
                        .environmentObject(appState)
                case .growth(let habit):
                    HabitGentleGrowthSheet(habit: habit)
                        .environmentObject(appState)
                }
            }
        }
        .onAppear {
            openedAt = Date()
        }
        .onDisappear {
            // 只是翻了很久没有动手：作为一个轻量节奏信号，绝不算作完成
            if !didTakeAction, Date().timeIntervalSince(openedAt) >= 4.0 {
                appState.smartRecord(.browsingWithoutAction)
                appState.smartRebuildAndReschedule(nowMs: Int64(Date().timeIntervalSince1970 * 1000))
            }
        }
    }

    // MARK: - 状态卡

    private func moodAccent(_ mood: SmartNowMood) -> Color {
        switch mood {
        case .calm: return BotanicalTheme.primary
        case .tense: return BotanicalTheme.warmInk
        case .tired: return BotanicalTheme.info
        case .overloaded: return BotanicalTheme.warmInk
        }
    }

    private func statusCard(_ now: SmartNowAssessment, next: SmartNextAction) -> some View {
        let accent = moodAccent(now.mood)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: now.mood.symbolName)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(accent)
                    .frame(width: 42, height: 42)
                    .background(accent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("此刻 · 本地状态推测")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textHint)
                    Text(now.headline)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                }
                Spacer(minLength: 0)
            }

            Text(now.subline)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3.5)
                .fixedSize(horizontal: false, vertical: true)

            if !now.reasons.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(now.reasons.prefix(4).enumerated()), id: \.offset) { _, reason in
                        HStack(alignment: .top, spacing: 6) {
                            Circle()
                                .fill(accent.opacity(0.7))
                                .frame(width: 4, height: 4)
                                .padding(.top, 5)
                            Text(reason)
                                .font(.system(size: 11.5))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.surfaceMuted.opacity(0.62))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: accent, interactive: false, shadowRadius: 10)
    }

    // MARK: - 一键下一步

    private func nextActionCard(_ next: SmartNextAction) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: next.kind == .breathe ? "wind" : "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.primary)
                Text("现在只做这一件")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                Spacer()
                Text(next.kind.actionLabel)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
            }

            Text(next.title)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(next.tinyStep)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textPrimary.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            Text(next.contextLine)
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)

            Button {
                performNextAction()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: next.kind == .breathe ? "heart.circle.fill" : "seal.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(next.buttonTitle)
                        .font(.system(size: 14.5, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(BotanicalTheme.primaryGradient)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
            .accessibilityIdentifier("smart_now_do_next_button")

            if next.kind != .breathe {
                Text("点按后会进入原有的盖章确认，未盖章不会记完成。")
                    .font(.system(size: 10.5))
                    .foregroundColor(BotanicalTheme.textHint)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 10)
    }

    private func performNextAction() {
        didTakeAction = true
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            Task { @MainActor in
                await appState.smartPerformNextAction()
            }
        }
    }

    // MARK: - 现在感觉怎么样（用户自述优先）

    private func checkInCard(_ now: SmartNowAssessment) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("现在感觉怎么样？点一下告诉我")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)
            Text("你的选择比系统推测更准；说「还好」会立即降低紧绷判断。")
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(SmartEmotionCheckIn.allCases) { feeling in
                    Button {
                        didTakeAction = true
                        appState.smartCheckIn(feeling)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: feeling.symbolName)
                                .font(.system(size: 12, weight: .bold))
                            Text(feeling.title)
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .foregroundColor(feeling.isUneasy && now.mood == .tense ? BotanicalTheme.onPrimary : BotanicalTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(feeling.isUneasy && now.mood == .tense ? BotanicalTheme.primary : BotanicalTheme.surfaceMuted.opacity(0.85))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
            }

            HStack(spacing: 8) {
                Button {
                    openSelfCompassion()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "heart.circle.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("三步自我关怀")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))

                Button {
                    openBirdVenting()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "bird.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("和小圆雀说两句")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(BotanicalTheme.warmBg)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.8))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.info, interactive: false, shadowRadius: 8)
    }

    private func openSelfCompassion() {
        didTakeAction = true
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.presentSelfCompassionBreak(step: 0)
        }
    }

    private func openBirdVenting() {
        didTakeAction = true
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.pendingBirdVentingDraft = nil
            appState.shouldPresentBirdVenting = true
        }
    }

    // MARK: - 自动低电量护盾

    private func autoLowEnergyCard(_ now: SmartNowAssessment) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(
                get: { appState.autoLowEnergyEnabled },
                set: { newValue in
                    SensoryFeedbackService.shared.selection()
                    didTakeAction = true
                    appState.setSmartAutoLowEnergyEnabled(newValue)
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自动切入低电量护盾")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text("可随时关闭；只在本机根据操作节奏判断")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .tint(BotanicalTheme.primary)

            VStack(alignment: .leading, spacing: 5) {
                Text("会怎么判断？")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Text("综合信号之一达到高置信：① 5 分钟内来回切页 ≥ 5 次 ② 15 分钟内连续取消打卡/盖章 ≥ 3 次 ③ 23 点后仍在翻清单 ④ 你亲口点了「有点累」。一次打开或单纯犹豫不会直接触发。")
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.surfaceMuted.opacity(0.62))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            if appState.autoLowEnergyActivated {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "moon.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.info)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("今天已由智能护盾自动切入低电量")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.info)
                        Text("原因：\(now.reasons.prefix(2).joined(separator: "；"))。")
                            .font(.system(size: 11.5))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(BotanicalTheme.info.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button {
                    didTakeAction = true
                    SensoryFeedbackService.shared.selection()
                    appState.setDailyEnergyLevel(.light)
                } label: {
                    Text("切回轻盈（今天不再自动切回）")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            } else if appState.dailyEnergyLevel == .low {
                Text("当前：低电量护盾已开启（你手动切的）")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.info)
            } else {
                Text(appState.autoLowEnergyEnabled ? "当前：轻盈模式，护盾待命中" : "当前：已关闭自动护盾，只有你手动切才会变")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.info, interactive: false, shadowRadius: 8)
    }

    // MARK: - 温柔提醒开关

    private func gentleNudgeCard() -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(
                get: { appState.smartNudgeEnabled },
                set: { newValue in
                    SensoryFeedbackService.shared.selection()
                    didTakeAction = true
                    appState.setSmartNudgeEnabled(newValue)
                }
            )) {
                Text("允许本地温柔提醒")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
            }
            .tint(BotanicalTheme.primary)

            Text("仅在状态明显紧绷或低电量时，在主界面顶部轻提示一次；系统通知每天最多 1 条、深夜不打扰。不会推销、不会催促完成清单。")
                .font(.system(size: 11.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.gold, interactive: false, shadowRadius: 8)
    }

    // MARK: - 工具折叠区：平常用不到时不露脸

    private func toolsCard() -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "wrench.and.screwdriver")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
                Text("需要时，再展开工具")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            Text("只有这里需要你主动点开；平常在上方做一件小事就够了。")
                .font(.system(size: 11))
                .foregroundColor(BotanicalTheme.textHint)

            toolRow(icon: "wrench.and.screwdriver", title: "15 秒排障", subtitle: "说不清卡在哪？从提示、能力、意愿找一下") {
                didTakeAction = true
                activeSubSheet = .pam
            }
            Divider().opacity(0.45)
            toolRow(icon: "bolt.fill", title: "3 分钟闪光闪电战", subtitle: "想顺手连扫几件小事时再用") {
                openRootTool(.flashBlitz)
            }
            Divider().opacity(0.45)
            toolRow(icon: "compass.drawing", title: "焦点地图找黄金行为", subtitle: "想认真挑一件高影响又愿意做的事") {
                openRootTool(.focusMap)
            }
            Divider().opacity(0.45)
            toolRow(icon: "scissors", title: "轻解旧结", subtitle: "想温柔松开一个反复出现的老习惯") {
                openRootTool(.oldKnot)
            }
            Divider().opacity(0.45)
            toolRow(icon: "seal.fill", title: "5 大改变技能与身份印记", subtitle: "想看看自己已经长出了哪些能力") {
                openRootTool(.skillsIdentity)
            }
            if let habit = readyHabit {
                Divider().opacity(0.45)
                toolRow(icon: "arrow.triangle.branch", title: "温和生长 / 繁殖", subtitle: "「\(habit.name)」已打卡满 7 次，可长高一档") {
                    didTakeAction = true
                    activeSubSheet = .growth(habit)
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.secondary, interactive: false, shadowRadius: 8)
    }

    private func toolRow(
        icon: String,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            action()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(width: 30, height: 30)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(BotanicalTheme.textHint)
            }
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func openRootTool(_ route: FoggToolSheetRoute) {
        didTakeAction = true
        appState.activeSmartNudge = nil
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            appState.activeFoggToolSheet = route
        }
    }

    // MARK: - 隐私与边界

    private func privacyCard() -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textHint)
                Text("仅在本机观察，不做心理诊断")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }
            Text("记录的是：打开次数、短时切换页面、取消打卡/盖章、你点的感受按钮与今日电量切换。只保存在本机，不写入导出的备份文件，不上传。推测只代表节奏变化，如果持续难受，请找信任的人或专业机构聊聊。")
                .font(.system(size: 11))
                .foregroundColor(BotanicalTheme.textHint)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                didTakeAction = true
                appState.clearSmartSignals()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .bold))
                    Text("清空我的节奏记录（共 \(appState.smartSignals.count) 条）")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(BotanicalTheme.textSecondary)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(BotanicalTheme.surfaceMuted.opacity(0.75))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(appState.smartSignals.isEmpty)
            .opacity(appState.smartSignals.isEmpty ? 0.55 : 1.0)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.textSecondary, interactive: false, shadowRadius: 6)
    }
}

/// 主界面顶部轻量温柔提醒横幅（只在状态明显紧绷/低电量时短暂出现，一次可点按钮直接照做）
struct SmartNowNudgeBanner: View {
    let nudge: SmartNowNudge
    let onOpenNow: () -> Void
    let onAction: () -> Void
    let onDismiss: () -> Void

    private var accent: Color {
        switch nudge.mood {
        case .tired: return BotanicalTheme.info
        case .tense, .overloaded: return BotanicalTheme.warmInk
        case .calm: return BotanicalTheme.primary
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: nudge.mood.symbolName)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(accent)
                .frame(width: 32, height: 32)
                .background(accent.opacity(0.12))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(nudge.title)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(1)
                Text(nudge.message)
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(2)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                SensoryFeedbackService.shared.lightTap()
                onOpenNow()
            }

            Spacer(minLength: 2)

            Button {
                SensoryFeedbackService.shared.lightTap()
                onAction()
            } label: {
                Text(nudge.actionTitle)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.onPrimary)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(accent)
                    .clipShape(Capsule())
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.95))

            Button {
                SensoryFeedbackService.shared.lightTap()
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(BotanicalTheme.textHint)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("收起提醒")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .liquidGlassCard(cornerRadius: 18, tint: accent, interactive: false, shadowRadius: 8)
        .accessibilityIdentifier("smart_now_nudge_banner")
    }
}
