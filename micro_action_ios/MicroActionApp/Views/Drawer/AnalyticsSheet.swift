import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 成长洞察 2.0：顶部莫兰迪双环节奏大卡（支持导出本周复盘海报）+ 三段式聚焦视图（总览 / 愿望 / 习惯）+ 跨 Tab 跳转闭环
struct AnalyticsTabView: View {
    var onSwitchToPlans: (() -> Void)? = nil
    var onSwitchToHabits: (() -> Void)? = nil

    enum Segment: String, CaseIterable, Identifiable {
        case overview = "总览"
        case wishes = "愿望"
        case habits = "习惯"
        var id: String { rawValue }
    }

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @State private var selectedSegment: Segment = .overview
    @State private var trendWindowDays: Int = 7
    @State private var exportToast: String? = nil
    @State private var toastDismissTask: Task<Void, Never>? = nil
    @State private var isExporting: Bool = false
    @State private var paywallContext: ProPaywallContext? = nil
    @State private var showAiExportSheet: Bool = false
    @State private var showLightenDeclutter: Bool = false
    @Namespace private var segmentNS

    private var snapshot: LocalAnalyticsSnapshot {
        LocalAnalyticsEngine.analyze(
            plans: appState.plans,
            habits: appState.habits,
            anchors: appState.anchors,
            records: appState.shineRecords
        )
    }

    var body: some View {
        let data = snapshot

        ScrollView(showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 16) {
                ScrollMotionPauseProbe()
                    .frame(width: 0, height: 0)

                if let toast = exportToast {
                    Text(toast)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(BotanicalTheme.primaryDark)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .frame(maxWidth: .infinity)
                        .transition(.opacity)
                }

                // 0. 与前 3 Tab 统一的极简 1B+ 莫兰迪无框顶区（1:1 对齐 Web InsightsTabView）
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("微步洞察")
                            .font(.system(size: 23, weight: .heavy, design: .rounded))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(1)
                            .shadow(color: BotanicalTheme.canvas.opacity(0.68), radius: 8, x: 0, y: 1)

                        Text(
                            appState.shineRecords.isEmpty
                                ? "迈出第 1 步，轨迹即刻亮起"
                                : "累计 \(appState.totalShineSteps) 步 · 近 7 日活跃 \(data.activeDays7) 天"
                        )
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Menu {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            if !proStore.isPro {
                                paywallContext = .aiDataExport
                                return
                            }
                            showAiExportSheet = true
                        } label: {
                            Label("导出给 AI 分析", systemImage: "square.and.arrow.up")
                        }

                        Button {
                            exportWeeklyPoster(data: data)
                        } label: {
                            Label("生成周报海报", systemImage: "photo.on.rectangle.angled")
                        }
                        .disabled(isExporting)
                    } label: {
                        HStack(spacing: 5) {
                            if isExporting {
                                ProgressView()
                                    .scaleEffect(0.65)
                                    .tint(BotanicalTheme.primary)
                            } else {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 11.5, weight: .bold))
                            }
                            Text(isExporting ? "生成中" : "导出")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(BotanicalTheme.primary)
                        .padding(.horizontal, 13)
                        .frame(height: 36)
                        .liquidGlassCapsule(tint: BotanicalTheme.primaryLight, interactive: true, shadowRadius: 8)
                    }
                    .disabled(isExporting)
                }
                .padding(.top, 4)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    LinearGradient(
                        stops: [
                            .init(color: BotanicalTheme.divider, location: 0.0),
                            .init(color: BotanicalTheme.border, location: 0.48),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(height: 1)
                    .opacity(0.42)
                }

                // 1. 顶部莫兰迪双环节奏大卡（轻点可展开四维拆解，100% 双模自适应语义色）
                MorandiHeroRhythmCard(
                    data: data,
                    todayCount: appState.todayShineCount
                )

                // 2. 三段式切换胶囊（总览 / 愿望 / 习惯，1:1 对齐 Web .canopy-seg-control）
                HStack(spacing: 4) {
                    ForEach(Segment.allCases) { seg in
                        let isSelected = selectedSegment == seg
                        Button {
                            SensoryFeedbackService.shared.selection()
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                                selectedSegment = seg
                            }
                        } label: {
                            Text(seg.rawValue)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(isSelected ? BotanicalTheme.primary : BotanicalTheme.textSecondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 34)
                                .background {
                                    if isSelected {
                                        Capsule()
                                            .fill(BotanicalTheme.surfaceElevated)
                                            .shadow(color: BotanicalTheme.shadowLight, radius: 4, y: 1.5)
                                            .matchedGeometryEffect(id: "insightSeg", in: segmentNS)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(BotanicalTheme.surfaceMuted)
                .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 1.0))
                .clipShape(Capsule())

                // 3. 分段专属硬核可视化（空数据时呈现极简呼吸感空态，无厚重白框与全 0 灰格子）
                switch selectedSegment {
                case .overview:
                    if appState.dailyEnergyLevel == .low {
                        MoodWeatherRibbonCard(summary: appState.recentMoodWeatherSummary(days: 14))
                    }

                    if appState.shineRecords.isEmpty {
                        BotanicalEmptyPostcardView(
                            badgeIcon: "chart.bar.xaxis",
                            badgeText: "成长热力",
                            accentColor: BotanicalTheme.primary,
                            title: "迈出第一小步，这里就会亮起",
                            subtitle: "热力图与趋势会随每次打卡自然生长",
                            primaryButtonIcon: "arrow.left",
                            primaryButtonTitle: "去迈出第一小步",
                            onPrimaryTap: { onSwitchToPlans?() },
                            compact: true
                        )
                    } else {
                        TwelveWeekHeatmapCard(records: appState.shineRecords)
                        InteractiveTrendBarChartCard(records: appState.shineRecords, days: $trendWindowDays)
                    }

                    if appState.dailyEnergyLevel != .low {
                        MoodWeatherRibbonCard(summary: appState.recentMoodWeatherSummary(days: 14))
                    }

                    WarmWeeklyLetterCard(
                        data: data,
                        onOpenAiSettings: { showAiExportSheet = true }
                    )

                    FoggSkillsIdentitySectionCard()

                case .wishes:
                    if appState.dailyEnergyLevel == .low {
                        MoodWeatherRibbonCard(summary: appState.recentMoodWeatherSummary(days: 14))
                    }

                    if appState.plans.isEmpty {
                        BotanicalEmptyPostcardView(
                            badgeIcon: "checkmark.square.fill",
                            badgeText: "愿望结构",
                            accentColor: BotanicalTheme.primary,
                            title: "还没有记录中的愿望",
                            subtitle: "写下 1 件小事后自动生成分布洞察",
                            primaryButtonIcon: "plus",
                            primaryButtonTitle: "去写下愿望",
                            onPrimaryTap: { onSwitchToPlans?() },
                            compact: true
                        )
                    } else {
                        InspirationVsFootstepsCard(
                            summary7d: data.wishFlow7d,
                            summary30d: data.wishFlow30d
                        ) {
                            SensoryFeedbackService.shared.lightTap()
                            showLightenDeclutter = true
                        }
                        WishStructureDonutCard(
                            mainCount: appState.mainContradictionPlans.count,
                            normalCount: appState.normalOngoingPlans.count,
                            doneCount: appState.completedPlans.count,
                            mainSubRate: data.mainContradictionSubRate
                        )
                        StaleWishAgeRankCard(
                            items: data.staleWishes,
                            defaultCollapsed: appState.dailyEnergyLevel == .low
                        ) { planId in
                            SensoryFeedbackService.shared.lightTap()
                            appState.pendingLocatePlanId = planId
                        }
                    }

                case .habits:
                    let hasHabitActivity = appState.activeHabits.contains { !$0.isBuiltinLocked || !$0.completionHistory.isEmpty }
                    if !hasHabitActivity {
                        BotanicalEmptyPostcardView(
                            badgeIcon: "leaf.fill",
                            badgeText: "习惯矩阵",
                            accentColor: BotanicalTheme.secondary,
                            title: "还没有微习惯打卡记录",
                            subtitle: "建一个 30 秒习惯或打一次卡即刻点亮",
                            primaryButtonIcon: "arrow.left",
                            primaryButtonTitle: "去开始微习惯",
                            onPrimaryTap: { (onSwitchToHabits ?? onSwitchToPlans)?() },
                            compact: true
                        )
                    } else {
                        HabitWeeklyMatrixCard(habits: appState.activeHabits) { habitId in
                            SensoryFeedbackService.shared.lightTap()
                            appState.pendingLocateHabitId = habitId
                        }
                        if !data.habitRanks.isEmpty {
                            HabitRankBarChartCard(items: Array(data.habitRanks.prefix(6)))
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 130)
        }
        .scrollMotionPauseSupport()
        .sheet(isPresented: $showLightenDeclutter) {
            LightenDeclutterSheet()
                .environmentObject(appState)
                .liquidGlassSheet(detents: [.large], cornerRadius: 34)
        }
        .sheet(item: $paywallContext) { ctx in
            ProPaywallSheet(context: ctx)
        }
        .sheet(isPresented: $showAiExportSheet) {
            AiDataExportSheet()
        }
        .onDisappear {
            toastDismissTask?.cancel()
            toastDismissTask = nil
        }
    }

    @MainActor
    private func exportWeeklyPoster(data: LocalAnalyticsSnapshot) {
        guard !isExporting else { return }
        isExporting = true
        SensoryFeedbackService.shared.lightTap()

        let posterView = WeeklyReviewExportPoster(
            data: data,
            todayCount: appState.todayShineCount,
            records: appState.shineRecords
        )
        let renderer = ImageRenderer(content: posterView)
        renderer.scale = 3.0
        guard let uiImage = renderer.uiImage else {
            isExporting = false
            showToast("生成海报失败，请稍后重试")
            return
        }
        PhotoAlbumSaveBridge.save(image: uiImage) { error in
            Task { @MainActor in
                isExporting = false
                if let error {
                    showToast("保存未成功：请在系统设置允许相册写入（\(error.localizedDescription)）", duration: 4.0)
                } else {
                    showToast("本周成长复盘海报已保存至系统相册")
                }
            }
        }
    }

    private func showToast(_ msg: String, duration: TimeInterval = 2.5) {
        toastDismissTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { exportToast = msg }
        let durationNs = UInt64(max(0.5, duration) * 1_000_000_000)
        toastDismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: durationNs)
            guard !Task.isCancelled, exportToast == msg else { return }
            withAnimation(.easeIn(duration: 0.2)) { exportToast = nil }
        }
    }
}

// MARK: - 顶部莫兰迪双环节奏大卡

private struct MorandiHeroRhythmCard: View {
    let data: LocalAnalyticsSnapshot
    let todayCount: Int

    @State private var showBreakdown: Bool = false
    @State private var animateRings: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                // 左侧莫兰迪双层事实环（外环近 7 日点亮呼吸感 4/7 天圆满，内环今日迈步点亮；轻点看真实事实构成）
                ZStack {
                    Circle()
                        .stroke(BotanicalTheme.primarySoft, lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: animateRings ? CGFloat(min(1.0, max(data.activeDays7 > 0 ? 0.08 : 0.0, Double(data.activeDays7) / 4.0))) : 0)
                        .stroke(
                            BotanicalTheme.primaryGradient,
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))

                    Circle()
                        .stroke(BotanicalTheme.signalSoft, lineWidth: 7)
                        .padding(13)
                    Circle()
                        .trim(from: 0, to: animateRings ? CGFloat(min(1.0, max(data.todayStepsCount > 0 ? 0.14 : 0.0, Double(data.todayStepsCount) / 3.0))) : 0)
                        .stroke(
                            LinearGradient(colors: [BotanicalTheme.gold, BotanicalTheme.signal], startPoint: .topLeading, endPoint: .bottomTrailing),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .padding(13)

                    VStack(spacing: 3) {
                        Image(systemName: data.todayStepsCount > 0 ? "sun.max.fill" : "leaf.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(data.todayStepsCount > 0 ? BotanicalTheme.goldInk : BotanicalTheme.primary)
                        HStack(spacing: 2) {
                            Text(data.activeDays7 > 0 ? "\(data.activeDays7)/7天" : "静栖")
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .bold))
                                .rotationEffect(.degrees(showBreakdown ? 180 : 0))
                        }
                        .foregroundColor(BotanicalTheme.textPrimary)
                    }
                }
                .frame(width: 96, height: 96)

                // 右侧：5 档温暖状态词 + 诚实事实行 + 温柔陪伴语
                VStack(alignment: .leading, spacing: 6) {
                    Text(data.phaseTitle)
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Text("本周点亮 \(data.activeDays7) 天 · 今日 \(data.todayStepsCount) 步 · 累计陪伴 \(data.totalCompanionDays) 天")
                        .font(.system(size: 11.5, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(data.summaryLine)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                        .lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // 诚实事实快捷一览条（零打分、零百分比考卷）
            HStack(spacing: 6) {
                factPill(label: "本周微步", value: "+\(data.thisWeekStepsCount)")
                factPill(label: "今日愿望", value: "\(data.todayWishDoneCount) 步")
                factPill(label: "今日习惯", value: "\(data.todayHabitChecksCount) 项")
                factPill(label: "已圆梦", value: "\(data.topCompletedCount) 件")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if showBreakdown {
                VStack(alignment: .leading, spacing: 9) {
                    Divider().opacity(0.45)

                    factRow(title: "本周点亮天数", value: "\(data.activeDays7) / 7 天（满 4 天即舒展）", tint: BotanicalTheme.primary)
                    factRow(title: "今日真实迈步", value: "\(data.todayStepsCount) 步（愿望 \(data.todayWishDoneCount) · 习惯 \(data.todayHabitChecksCount)）", tint: BotanicalTheme.gold)
                    factRow(title: "累计陪伴天数", value: "\(data.totalCompanionDays) 天 · 共 \(data.totalStepsAllTime) 枚印记", tint: BotanicalTheme.primaryDark)
                    factRow(title: "顶层愿望进展", value: "已圆梦 \(data.topCompletedCount) 件 · 愿望池酝酿 \(data.topOngoingCount) 件", tint: BotanicalTheme.signal)

                    HStack(spacing: 6) {
                        Image(systemName: "bolt.heart.fill")
                            .font(.system(size: 11))
                            .foregroundColor(BotanicalTheme.signal)
                        Text(data.nextBoostHint)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.warmInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.warmBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(BotanicalTheme.warmBorder, lineWidth: 0.8)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .contentShape(Rectangle())
        .onTapGesture {
            SensoryFeedbackService.shared.lightTap()
            withAnimation(.spring(response: 0.36, dampingFraction: 0.80)) {
                showBreakdown.toggle()
            }
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(showBreakdown ? "收起四维节奏拆解" : "展开四维节奏拆解")
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight)
        .onAppear {
            withAnimation(.spring(response: 0.78, dampingFraction: 0.86)) {
                animateRings = true
            }
        }
    }

    private func factPill(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(BotanicalTheme.surfaceMuted)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(BotanicalTheme.border, lineWidth: 0.7)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func factRow(title: String, value: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(tint)
                .frame(width: 7, height: 7)
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(BotanicalTheme.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(BotanicalTheme.textPrimary)
        }
    }
}

// MARK: - 总览图表 1：GitHub 风格近 12 周发光热力图（支持点选格子看当日步数）

private struct TwelveWeekHeatmapCard: View {
    let records: [ShineRecord]
    @State private var selectedCell: HeatCell? = nil

    private struct HeatCell: Identifiable, Equatable {
        let id: Int
        let date: Date
        let count: Int
        let isFuture: Bool
    }

    private var gridData: (weeks: [[HeatCell]], total84: Int, activeDays: Int) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let weekday = cal.component(.weekday, from: today) // 1=Sun, 2=Mon...
        let daysFromMonday = (weekday + 5) % 7
        let currentWeekMonday = cal.date(byAdding: .day, value: -daysFromMonday, to: today) ?? today
        let startMonday = cal.date(byAdding: .day, value: -11 * 7, to: currentWeekMonday) ?? today

        var dayCounts: [Date: Int] = [:]
        for r in records {
            let d = cal.startOfDay(for: Date(timeIntervalSince1970: TimeInterval(r.timestamp) / 1000.0))
            dayCounts[d, default: 0] += 1
        }

        var weeks: [[HeatCell]] = []
        var total = 0
        var active = 0
        var idx = 0
        for w in 0..<12 {
            var col: [HeatCell] = []
            for d in 0..<7 {
                let date = cal.date(byAdding: .day, value: w * 7 + d, to: startMonday) ?? today
                let isFuture = date > today
                let cnt = isFuture ? 0 : (dayCounts[date] ?? 0)
                if !isFuture {
                    total += cnt
                    if cnt > 0 { active += 1 }
                }
                col.append(HeatCell(id: idx, date: date, count: cnt, isFuture: isFuture))
                idx += 1
            }
            weeks.append(col)
        }
        return (weeks, total, active)
    }

    var body: some View {
        let res = gridData
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("近 12 周发光热力", systemImage: "square.grid.3x3.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                if let cell = selectedCell {
                    Text(
                        cell.count > 0
                            ? "\(formatShortDate(cell.date)) · \(cell.count) 步微光"
                            : "\(formatShortDate(cell.date)) · 护根蓄能日"
                    )
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(cell.count > 0 ? BotanicalTheme.warmInk : BotanicalTheme.primaryDark)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(cell.count > 0 ? BotanicalTheme.signalSoft : BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                } else {
                    Text("活跃 \(res.activeDays) 天 · \(res.total84) 步")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }

            HStack(spacing: 4) {
                ForEach(res.weeks, id: \.first?.id) { week in
                    VStack(spacing: 4) {
                        ForEach(week) { cell in
                            let isSelected = selectedCell?.id == cell.id
                            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                .fill(cellColor(for: cell))
                                .aspectRatio(1, contentMode: .fit)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                        .stroke(isSelected ? Color(hex: 0xD96B27) : Color.clear, lineWidth: 1.5)
                                )
                                .onTapGesture {
                                    guard !cell.isFuture else { return }
                                    SensoryFeedbackService.shared.selection()
                                    withAnimation(.easeOut(duration: 0.15)) {
                                        selectedCell = (selectedCell?.id == cell.id) ? nil : cell
                                    }
                                }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityLabel("\(formatShortDate(cell.date))，\(cell.count) 步")
                        }
                    }
                }
            }

            if let cell = selectedCell, cell.count == 0 {
                HStack(spacing: 6) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 10.5))
                        .foregroundColor(BotanicalTheme.primary)
                    Text("\(formatShortDate(cell.date)) · 护根蓄能日 · 休息也是生长的一部分")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.primarySoft.opacity(0.55))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack(spacing: 4) {
                Text("轻点任意格子查看当日暖意或护根休息日")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
                Spacer()
                Text("少")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
                ForEach([0, 1, 2, 4, 6], id: \.self) { lv in
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(levelColor(lv))
                        .frame(width: 10, height: 10)
                }
                Text("多")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
    }

    private func cellColor(for cell: HeatCell) -> Color {
        if cell.isFuture { return Color.clear }
        return levelColor(cell.count)
    }

    private func levelColor(_ count: Int) -> Color {
        switch count {
        case 0: return BotanicalTheme.surfaceMuted
        case 1: return BotanicalTheme.primary.opacity(0.28)
        case 2...3: return BotanicalTheme.primary.opacity(0.52)
        case 4...5: return BotanicalTheme.primary.opacity(0.76)
        default: return BotanicalTheme.primary
        }
    }

    private func formatShortDate(_ d: Date) -> String {
        BotanicalTheme.monthDayCNFormatter.string(from: d)
    }
}

// MARK: - 总览卡片 2.5：零内卷「近期心情天气带」（纯本机手选，绝不造假或打分）

private struct MoodWeatherRibbonCard: View {
    let summary: MoodWeatherSummary
    @EnvironmentObject private var appState: AppState
    @State private var selectedDayKey: String? = nil

    private struct RibbonDayCell: Identifiable {
        let id: String
        let date: Date
        let entry: MoodWeatherDayEntry?
        let journals: [MoodReliefJournalEntry]

        var displayCheckIn: SmartEmotionCheckIn? {
            entry?.checkIn ?? journals.first?.emotion
        }

        var hasAnyRecord: Bool {
            entry != nil || !journals.isEmpty
        }
    }

    private var fourteenDayCells: [RibbonDayCell] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let byKey = Dictionary(summary.entries.map { ($0.dayKey, $0) }, uniquingKeysWith: { _, latest in latest })
        return (0..<14).map { offset in
            let dayOffset = offset - 13
            let date = cal.date(byAdding: .day, value: dayOffset, to: today) ?? today
            let noonDate = cal.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
            let ms = Int64(noonDate.timeIntervalSince1970 * 1000)
            let key = GentleCompanionEngine.formatLocalDayKey(ms)
            let dayJournals = appState.moodJournalEntries(forDayKey: key)
            return RibbonDayCell(id: key, date: date, entry: byKey[key], journals: dayJournals)
        }
    }

    var body: some View {
        let cells = fourteenDayCells
        let hasAnyRecentData = cells.contains { $0.hasAnyRecord }
        let selectedCell = selectedDayKey.flatMap { key in
            cells.first(where: { $0.id == key && $0.hasAnyRecord })
        }

        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 6) {
                Label("近期心情天气带", systemImage: "cloud.sun.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                if !appState.moodJournalEntries.isEmpty {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        appState.openMoodJournalHistory()
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text("全部手记")
                                .font(.system(size: 11, weight: .bold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                }
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.openMoodReliefSheet(for: nil)
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 11, weight: .bold))
                        Text("记一笔")
                            .font(.system(size: 11, weight: .bold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.8), lineWidth: 0.7))
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
            }

            if !hasAnyRecentData {
                VStack(alignment: .leading, spacing: 6) {
                    Text("近 14 天还没有记录过心情天气。想倾诉或觉得沉时点选一次感受，这里会安静记下晴雨变化。")
                        .font(.system(size: 12.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineSpacing(3.5)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 2)

                    if !appState.moodJournalEntries.isEmpty {
                        Button {
                            SensoryFeedbackService.shared.lightTap()
                            appState.openMoodJournalHistory()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("已有 \(appState.moodJournalEntries.count) 条加密手记，点此查看全部")
                                    .font(.system(size: 11.5, weight: .semibold))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                HStack(spacing: 4.5) {
                    ForEach(cells) { cell in
                        let isSelected = (selectedDayKey == cell.id)
                        if let checkIn = cell.displayCheckIn {
                            Button {
                                SensoryFeedbackService.shared.selection()
                                withAnimation(.easeOut(duration: 0.16)) {
                                    selectedDayKey = isSelected ? nil : cell.id
                                }
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(weatherFillColor(for: checkIn))
                                        Image(systemName: checkIn.weatherSymbol)
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor(weatherSymbolColor(for: checkIn))
                                    }

                                    if !cell.journals.isEmpty {
                                        Circle()
                                            .fill(weatherSymbolColor(for: checkIn))
                                            .frame(width: 4, height: 4)
                                            .padding(2.5)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 28)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .stroke(
                                            isSelected
                                                ? BotanicalTheme.textPrimary.opacity(0.65)
                                                : (checkIn == .tired ? BotanicalTheme.borderStrong : Color.clear),
                                            lineWidth: isSelected ? 1.4 : 0.75
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        } else {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(BotanicalTheme.surfaceMuted.opacity(0.55))
                                .frame(maxWidth: .infinity)
                                .frame(height: 28)
                        }
                    }
                }

                if let cell = selectedCell, let checkIn = cell.displayCheckIn {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: checkIn.weatherSymbol)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(weatherSymbolColor(for: checkIn))
                            if let entry = cell.entry {
                                Text("\(BotanicalTheme.monthDayCNFormatter.string(from: cell.date)) · \(entry.checkIn.weatherLabel)（当天记录 \(entry.count) 次）")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                            } else {
                                Text("\(BotanicalTheme.monthDayCNFormatter.string(from: cell.date)) · \(checkIn.weatherLabel)（\(cell.journals.count) 条加密手记）")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                            }
                        }

                        if !cell.journals.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(cell.journals) { journal in
                                    dayJournalSummaryRow(journal)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.surfaceMuted.opacity(0.75))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                HStack(spacing: 10) {
                    legendDot(for: .calm, label: "晴")
                    legendDot(for: .tense, label: "风")
                    legendDot(for: .anxious, label: "云")
                    legendDot(for: .sad, label: "阵雨")
                    legendDot(for: .tired, label: "薄雾")
                    Spacer(minLength: 0)
                    Text("近 14 天")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(BotanicalTheme.textHint)
                }

                if summary.hasRainToSunTransition {
                    HStack(spacing: 6) {
                        Image(systemName: "sun.horizon.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.goldInk)
                        Text("经历过阵雨或薄雾的日子，后来也迎来了晴朗微风——情绪像天气一样会慢慢流动。")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.warmBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(BotanicalTheme.warmBorder, lineWidth: 0.75)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
    }

    private func dayJournalSummaryRow(_ journal: MoodReliefJournalEntry) -> some View {
        let trimmedReason = journal.reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: journal.emotion.weatherSymbol)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(weatherSymbolColor(for: journal.emotion))
                Text(journal.emotion.weatherLabel)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)

                if !journal.reasonTags.isEmpty {
                    Text(journal.reasonTags.map(\.title).joined(separator: " · "))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if journal.afterMood == .calm {
                    HStack(spacing: 3) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("后来放晴了")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
            }

            if !trimmedReason.isEmpty {
                Text(trimmedReason)
                    .font(.system(size: 11.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let strategy = journal.chosenStrategy {
                HStack(spacing: 4) {
                    Image(systemName: strategy.iconName)
                        .font(.system(size: 11, weight: .semibold))
                    Text(strategy.title)
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(BotanicalTheme.primaryDark)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.65), lineWidth: 0.6)
        )
    }

    private func legendDot(for checkIn: SmartEmotionCheckIn, label: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(weatherSymbolColor(for: checkIn))
                .frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(BotanicalTheme.textHint)
        }
    }

    private func weatherFillColor(for checkIn: SmartEmotionCheckIn) -> Color {
        switch checkIn {
        case .calm: return BotanicalTheme.primarySoft
        case .tense: return BotanicalTheme.signalSoft
        case .anxious: return BotanicalTheme.goldInk.opacity(0.18)
        case .sad: return BotanicalTheme.info.opacity(0.18)
        case .tired: return BotanicalTheme.surfaceMuted
        }
    }

    private func weatherSymbolColor(for checkIn: SmartEmotionCheckIn) -> Color {
        switch checkIn {
        case .calm: return BotanicalTheme.primary
        case .tense: return BotanicalTheme.signal
        case .anxious: return BotanicalTheme.goldInk
        case .sad: return BotanicalTheme.info
        case .tired: return BotanicalTheme.textSecondary
        }
    }
}

// MARK: - 总览卡片 3：小圆雀的周期温暖来信（真实 AI 深度复盘 + 本地零愧疚周报）

private struct WarmWeeklyLetterCard: View {
    let data: LocalAnalyticsSnapshot
    var onOpenAiSettings: () -> Void

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var proStore: ProStoreService
    @State private var showPaywall: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                LivingCanopyBirdView(
                    performance: .teaSip,
                    size: 34,
                    isStaticExport: true,
                    enableTickleEgg: false,
                    showGroundShadow: false
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("小圆雀的周期来信")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Text(appState.cachedAnalyticsReport != nil ? "已按真实微步历史为你写好" : "从不给未打卡计负分，休息也是在长根")
                        .font(.system(size: 11.5))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }

                Spacer()

                if appState.isAiApiConfigured {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        if !proStore.isPro {
                            showPaywall = true
                            return
                        }
                        appState.runOverviewAnalysis()
                    } label: {
                        Text(appState.isAnalyzingOverview ? "写信中…" : (appState.cachedAnalyticsReport == nil ? "生成 AI 来信" : "重写来信"))
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.onPrimary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(BotanicalTheme.primaryGradient)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(appState.isAnalyzingOverview)
                } else {
                    Text("本地观察")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                }
            }

            if let err = appState.analyticsErrorMessage, !err.isEmpty {
                Text(err)
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.warning)
            }

            if let report = appState.cachedAnalyticsReport {
                Text(report.summary)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                if let highlights = report.highlights, !highlights.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("最近值得肯定的闪光")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                        ForEach(highlights, id: \.self) { h in
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "leaf.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(BotanicalTheme.primary)
                                    .padding(.top, 3)
                                Text(h)
                                    .font(.system(size: 12.5))
                                    .foregroundColor(BotanicalTheme.textSecondary)
                            }
                        }
                    }
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.primarySoft.opacity(0.62))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            } else {
                Text("近 7 天你轻盈点亮了 \(data.activeDays7) 天，累计陪伴自己 \(data.totalCompanionDays) 天。其余未点亮的格子都是你的「护根休整日」，树干的每一圈年轮都在安全地往上累积。")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                if !appState.isAiApiConfigured {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        onOpenAiSettings()
                    } label: {
                        Text("点击打开「AI 数据导出 / 周报」或前往设置接入个人 AI →")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
        .sheet(isPresented: $showPaywall) {
            ProPaywallSheet(context: .aiDataExport)
        }
    }
}

// MARK: - 总览图表 2：可点选趋势柱状图（点柱子直接看当天具体完成的事项）

private struct InteractiveTrendBarChartCard: View {
    let records: [ShineRecord]
    @Binding var days: Int
    @State private var selectedOffset: Int? = nil

    private struct DayPoint: Identifiable {
        let id: Int
        let date: Date
        let label: String
        let dayRecords: [ShineRecord]
        let isToday: Bool
        var count: Int { dayRecords.count }
    }

    private var points: [DayPoint] {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let formatter = days <= 7 ? BotanicalTheme.weekdayShortFormatter : BotanicalTheme.dayNumberFormatter

        return (0..<days).map { offset -> DayPoint in
            let dayOffset = offset - (days - 1)
            let dayDate = cal.date(byAdding: .day, value: dayOffset, to: todayStart) ?? todayStart
            let nextDate = cal.date(byAdding: .day, value: 1, to: dayDate) ?? dayDate
            let startMs = Int64(dayDate.timeIntervalSince1970 * 1000)
            let endMs = Int64(nextDate.timeIntervalSince1970 * 1000)
            let matched = records.filter { $0.timestamp >= startMs && $0.timestamp < endMs }
            let shortLabel: String
            if days <= 7 {
                shortLabel = dayOffset == 0 ? "今天" : formatter.string(from: dayDate).replacingOccurrences(of: "周", with: "")
            } else {
                shortLabel = (offset % 6 == 0 || dayOffset == 0) ? (dayOffset == 0 ? "今" : formatter.string(from: dayDate)) : ""
            }
            return DayPoint(id: offset, date: dayDate, label: shortLabel, dayRecords: matched, isToday: dayOffset == 0)
        }
    }

    var body: some View {
        let data = points
        let maxCount = max(data.map(\.count).max() ?? 1, 1)
        let activeIdx = selectedOffset ?? (data.count - 1)
        let safePoint = (activeIdx >= 0 && activeIdx < data.count) ? data[activeIdx] : nil

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("微步趋势明细", systemImage: "chart.bar.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    windowChip(title: "7天", value: 7)
                    windowChip(title: "30天", value: 30)
                }
                .padding(3)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
            }

            HStack(alignment: .bottom, spacing: days <= 7 ? 10 : 3) {
                ForEach(data) { pt in
                    let isSelected = (safePoint?.id == pt.id)
                    VStack(spacing: 4) {
                        if days <= 7 {
                            Text("\(pt.count)")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(isSelected ? Color(hex: 0xB8531E) : BotanicalTheme.textSecondary)
                                .opacity(pt.count > 0 || isSelected ? 1 : 0.4)
                        }

                        RoundedRectangle(cornerRadius: days <= 7 ? 6 : 2.5, style: .continuous)
                            .fill(
                                isSelected
                                    ? LinearGradient(colors: [Color(hex: 0xF3B65B), Color(hex: 0xE07A38)], startPoint: .top, endPoint: .bottom)
                                    : LinearGradient(colors: [BotanicalTheme.primary.opacity(0.82), BotanicalTheme.primary.opacity(0.45)], startPoint: .top, endPoint: .bottom)
                            )
                            .frame(height: max(6, CGFloat(pt.count) / CGFloat(maxCount) * 74))
                            .frame(maxWidth: .infinity)

                        if !pt.label.isEmpty || days <= 7 {
                            Text(pt.label)
                                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                                .foregroundColor(isSelected ? BotanicalTheme.textPrimary : BotanicalTheme.textSecondary)
                                .lineLimit(1)
                        } else {
                            Color.clear.frame(height: 12)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        SensoryFeedbackService.shared.selection()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            selectedOffset = pt.id
                        }
                    }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("\(formatDayHeader(pt.date, isToday: pt.isToday))，\(pt.count) 项")
                }
            }
            .frame(height: 114, alignment: .bottom)

            // 选中日期的具体完成事项列表
            if let pt = safePoint {
                VStack(alignment: .leading, spacing: 6) {
                    Divider().opacity(0.45)
                    HStack {
                        Text(formatDayHeader(pt.date, isToday: pt.isToday))
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                        Spacer()
                        Text("共 \(pt.count) 项")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }

                    if pt.dayRecords.isEmpty {
                        Text("这一天暂无微步记录")
                            .font(.system(size: 12))
                            .foregroundColor(BotanicalTheme.textHint)
                            .padding(.vertical, 2)
                    } else {
                        ForEach(pt.dayRecords.prefix(5)) { rec in
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(BotanicalTheme.primary)
                                    .frame(width: 5, height: 5)
                                Text(rec.title)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text(formatTime(rec.timestamp))
                                    .font(.system(size: 11, design: .rounded))
                                    .foregroundColor(BotanicalTheme.textHint)
                            }
                        }
                        if pt.dayRecords.count > 5 {
                            Text("还有 \(pt.dayRecords.count - 5) 条记录...")
                                .font(.system(size: 11))
                                .foregroundColor(BotanicalTheme.textHint)
                        }
                    }
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
    }

    private func windowChip(title: String, value: Int) -> some View {
        let selected = days == value
        return Button {
            SensoryFeedbackService.shared.selection()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                days = value
                selectedOffset = value - 1
            }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(selected ? .white : BotanicalTheme.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(selected ? BotanicalTheme.primary : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func formatDayHeader(_ date: Date, isToday: Bool) -> String {
        let formatted = BotanicalTheme.monthDayCNFormatter.string(from: date)
        return isToday ? "今天（\(formatted)）完成的微步" : "\(formatted) 完成的微步"
    }

    private func formatTime(_ ms: Int64) -> String {
        BotanicalTheme.timeHHmmFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(ms) / 1000.0))
    }
}

// MARK: - 愿望图表 1：愿望结构与推进环形图

private struct WishStructureDonutCard: View {
    let mainCount: Int
    let normalCount: Int
    let doneCount: Int
    let mainSubRate: Int?

    var body: some View {
        let total = max(mainCount + normalCount + doneCount, 1)
        let completionRate = Int(round(Double(doneCount) / Double(total) * 100.0))
        let mainEnd = Double(mainCount) / Double(total)
        let normalEnd = mainEnd + Double(normalCount) / Double(total)

        HStack(spacing: 18) {
            ZStack {
                Circle()
                    .stroke(BotanicalTheme.surfaceMuted, lineWidth: 13)

                if mainCount > 0 {
                    Circle()
                        .trim(from: 0, to: mainEnd)
                        .stroke(Color(hex: 0xE07A38), style: StrokeStyle(lineWidth: 13, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                if normalCount > 0 {
                    Circle()
                        .trim(from: mainEnd, to: normalEnd)
                        .stroke(BotanicalTheme.primaryLight, style: StrokeStyle(lineWidth: 13, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                if doneCount > 0 {
                    Circle()
                        .trim(from: normalEnd, to: 1.0)
                        .stroke(BotanicalTheme.primaryDark, style: StrokeStyle(lineWidth: 13, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }

                VStack(spacing: 1) {
                    Text("\(completionRate)%")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.primaryDark)
                    Text("达成率")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
            .frame(width: 92, height: 92)

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("愿望结构分布")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer()
                    if let subRate = mainSubRate {
                        Text("矛盾步骤 \(subRate)%")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(BotanicalTheme.warmInk)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(BotanicalTheme.signalSoft)
                            .clipShape(Capsule())
                    }
                }

                legendRow(color: Color(hex: 0xE07A38), title: "主要矛盾", value: mainCount)
                legendRow(color: BotanicalTheme.primaryLight, title: "进行中愿望", value: normalCount)
                legendRow(color: BotanicalTheme.primaryDark, title: "已达成愿望", value: doneCount)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
    }

    private func legendRow(color: Color, title: String, value: Int) -> some View {
        HStack(spacing: 7) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
            Spacer()
            Text("\(value)")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
        }
    }
}

// MARK: - 愿望图表 2：正在慢慢酝酿的愿望（去内卷命名，点击直达拆小步）

private struct StaleWishAgeRankCard: View {
    let items: [LocalAnalyticsSnapshot.StaleWishEntry]
    let defaultCollapsed: Bool
    let onLocate: (String) -> Void

    @State private var isExpanded: Bool

    init(
        items: [LocalAnalyticsSnapshot.StaleWishEntry],
        defaultCollapsed: Bool = false,
        onLocate: @escaping (String) -> Void
    ) {
        self.items = items
        self.defaultCollapsed = defaultCollapsed
        self.onLocate = onLocate
        self._isExpanded = State(initialValue: !defaultCollapsed)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Button {
                SensoryFeedbackService.shared.selection()
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Label("正在慢慢酝酿的愿望", systemImage: "leaf.circle.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                    Spacer()
                    Text(isExpanded ? (items.isEmpty ? "收起" : "轻点拆小一步") : (items.isEmpty ? "暂无积压" : "轻点展开"))
                        .font(.system(size: 11, weight: isExpanded ? .regular : .semibold))
                        .foregroundColor(isExpanded || items.isEmpty ? BotanicalTheme.textHint : BotanicalTheme.primaryDark)
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !isExpanded {
                Text(
                    items.isEmpty
                        ? "眼前清单很轻盈，暂没有停留很久的愿望。"
                        : "先照顾此刻的呼吸，积压榜已帮你温和收起，准备好再展开轻点拆小步。"
                )
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 4)
            } else if items.isEmpty {
                Text("眼前清单很轻盈，暂没有停留很久的愿望")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.vertical, 8)
            } else {
                let maxDays = max(items.map(\.ageDays).max() ?? 1, 1)
                ForEach(items) { item in
                    Button {
                        onLocate(item.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                if item.isMain {
                                    Image(systemName: "sun.max.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(BotanicalTheme.signal)
                                }
                                Text(item.name)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text(item.ageDays == 0 ? "今天种下" : "安静停留 \(item.ageDays) 天")
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .foregroundColor(item.ageDays >= 7 ? BotanicalTheme.warmInk : BotanicalTheme.textSecondary)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textHint)
                            }

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(BotanicalTheme.surfaceMuted)
                                    Capsule()
                                        .fill(
                                            item.ageDays >= 7
                                                ? LinearGradient(colors: [BotanicalTheme.secondaryLight.opacity(0.85), Color(hex: 0xCBB799).opacity(0.92)], startPoint: .leading, endPoint: .trailing)
                                                : BotanicalTheme.primaryGradient
                                        )
                                        .frame(width: max(12, geo.size.width * CGFloat(max(1, item.ageDays)) / CGFloat(maxDays)))
                                }
                            }
                            .frame(height: 6.5)
                        }
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.accentWarm, interactive: false, shadowRadius: 8)
        .onChange(of: defaultCollapsed) { newCollapsed in
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                isExpanded = !newCollapsed
            }
        }
    }
}

// MARK: - 愿望图表 0：灵感 vs 脚步（进水与出水温柔对照观察）

private struct InspirationVsFootstepsCard: View {
    let summary7d: LocalAnalyticsSnapshot.WishFlowSummary
    let summary30d: LocalAnalyticsSnapshot.WishFlowSummary
    let onOpenDeclutter: () -> Void

    @State private var use30Days: Bool = false

    private var activeSummary: LocalAnalyticsSnapshot.WishFlowSummary {
        use30Days ? summary30d : summary7d
    }

    private var observationText: String {
        let intake = activeSummary.createdCount
        let outflow = activeSummary.completedCount + activeSummary.releasedCount
        if intake == 0 && outflow == 0 {
            return "这段时间静悄悄的，没有新的添录也没有负担。"
        }
        if intake > outflow + 4 {
            return "灵感种下得比消化快一些，去轻装整理台挑几件放回留白吧，主动放下也算完成。"
        }
        return "进水与脚步很均衡，愿望池里每件小事都呼吸得很松弛。"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("灵感 vs 脚步", systemImage: "scale.3d")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    windowPill("近 7 天", isSelected: !use30Days) { use30Days = false }
                    windowPill("近 30 天", isSelected: use30Days) { use30Days = true }
                }
                .padding(3)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
            }

            HStack(spacing: 8) {
                flowTile("新种灵感", value: activeSummary.createdCount, tint: BotanicalTheme.textSecondary)
                flowTile("已走出脚步", value: activeSummary.completedCount, tint: BotanicalTheme.primaryDark)
                flowTile("清醒放下", value: activeSummary.releasedCount, tint: BotanicalTheme.warmInk)
            }

            Text(observationText)
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(3)

            if activeSummary.createdCount > activeSummary.completedCount + activeSummary.releasedCount + 3 {
                Button {
                    onOpenDeclutter()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "wind")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("去轻装整理台做个减法 →")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
    }

    private func windowPill(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            SensoryFeedbackService.shared.selection()
            withAnimation(.easeOut(duration: 0.18)) { action() }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(isSelected ? .white : BotanicalTheme.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(isSelected ? BotanicalTheme.primary : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func flowTile(_ title: String, value: Int, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(tint)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(BotanicalTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(BotanicalTheme.surfaceMuted.opacity(0.68))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - 习惯图表 1：本周 7 天打卡矩阵（点击直接跳回习惯页并展开定位）

private struct HabitWeeklyMatrixCard: View {
    let habits: [HabitItem]
    let onLocate: (String) -> Void

    @State private var matrixHint: String? = nil

    private var last7Days: [(date: Date, label: String, isToday: Bool)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let f = BotanicalTheme.weekdayShortFormatter
        return (0..<7).map { i in
            let offset = i - 6
            let d = cal.date(byAdding: .day, value: offset, to: today) ?? today
            let lbl = offset == 0 ? "今" : f.string(from: d).replacingOccurrences(of: "周", with: "")
            return (d, lbl, offset == 0)
        }
    }

    var body: some View {
        let days = last7Days
        let cal = Calendar.current

        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label("近 7 天习惯打卡矩阵", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("轻点跳转定位")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            if habits.isEmpty {
                Text("暂无进行中的微习惯")
                    .font(.system(size: 13))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .padding(.vertical, 8)
            } else {
                // 列头星期
                HStack(spacing: 6) {
                    Text("习惯")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(BotanicalTheme.textHint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                        Text(d.label)
                            .font(.system(size: 11, weight: d.isToday ? .bold : .medium))
                            .foregroundColor(d.isToday ? Color(hex: 0xB8531E) : BotanicalTheme.textHint)
                            .frame(width: 20)
                    }
                }

                ForEach(habits.prefix(8)) { habit in
                    let doneDays = Set(habit.completionHistory.map { cal.startOfDay(for: Date(timeIntervalSince1970: TimeInterval($0) / 1000.0)) })
                    HStack(spacing: 6) {
                        Button {
                            onLocate(habit.id)
                        } label: {
                            HStack(spacing: 4) {
                                if habit.isCoreHabit {
                                    Image(systemName: "leaf.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(BotanicalTheme.primary)
                                }
                                Text(habit.name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.textPrimary)
                                    .lineLimit(1)
                                Text(habit.rhythmDisplayLabel)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(BotanicalTheme.primaryDark)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(BotanicalTheme.primarySoft.opacity(0.65))
                                    .clipShape(Capsule())
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                            let checked = doneDays.contains(d.date)
                            let resting = !checked && habit.isResting(on: d.date, calendar: cal)
                            let dayState = d.isToday ? habit.dailyState(on: d.date, calendar: cal) : nil
                            let cycleDone = !checked && (dayState == .cycleSatisfied)
                            let offSched = !checked && !resting && ((dayState == .offSchedule) || (!d.isToday && !habit.isScheduled(on: d.date, calendar: cal)))

                            let dotFill: Color = {
                                if checked { return BotanicalTheme.primary }
                                if cycleDone { return BotanicalTheme.primary.opacity(0.28) }
                                if resting { return BotanicalTheme.surfaceMuted }
                                if offSched { return BotanicalTheme.surfaceMuted.opacity(0.45) }
                                return BotanicalTheme.surfaceMuted
                            }()
                            let dotStroke: Color = {
                                if resting { return BotanicalTheme.textHint.opacity(0.38) }
                                if cycleDone { return BotanicalTheme.primary.opacity(0.42) }
                                return Color.clear
                            }()

                            Button {
                                SensoryFeedbackService.shared.selection()
                                if checked {
                                    onLocate(habit.id)
                                } else if resting {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        matrixHint = "「\(habit.name)」这天主动留白，安心歇着也是照顾节奏"
                                    }
                                } else if cycleDone || offSched {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        matrixHint = "「\(habit.name)」这天是非计划或已达周目标的舒展日，零欠账"
                                    }
                                } else {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        matrixHint = "留白不是断掉，而是按当下状态先喘了口气，随时可再起步"
                                    }
                                }
                            } label: {
                                Circle()
                                    .fill(dotFill)
                                    .frame(width: 14, height: 14)
                                    .overlay(
                                        Circle()
                                            .stroke(dotStroke, lineWidth: 1.1)
                                    )
                                    .frame(width: 20, height: 22)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 3)
                }

                if let matrixHint {
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) {
                            self.matrixHint = nil
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "moon.zzz")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(BotanicalTheme.primaryDark)
                            Text(matrixHint)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 4)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(BotanicalTheme.primarySoft.opacity(0.42))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
    }
}

// MARK: - 习惯图表 2：微习惯温柔滋养记录

private struct HabitRankBarChartCard: View {
    let items: [LocalAnalyticsSnapshot.HabitRankEntry]

    var body: some View {
        let maxCount = max(items.map(\.count).max() ?? 1, 1)
        VStack(alignment: .leading, spacing: 11) {
            Label("微习惯温柔滋养记录", systemImage: "leaf.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(BotanicalTheme.textPrimary)

            ForEach(Array(items.enumerated()), id: \.element.id) { idx, habit in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        if habit.isCore {
                            Image(systemName: "leaf.fill")
                                .font(.system(size: 11))
                                .foregroundColor(BotanicalTheme.primary)
                        }
                        Text(habit.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                            .lineLimit(1)
                        Text(habit.rhythmLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(BotanicalTheme.primarySoft.opacity(0.65))
                            .clipShape(Capsule())
                            .lineLimit(1)
                        Spacer()
                        Text("\(habit.count) 次")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(idx == 0 ? Color(hex: 0xB8531E) : BotanicalTheme.primaryDark)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(BotanicalTheme.surfaceMuted)
                            Capsule()
                                .fill(
                                    idx == 0
                                        ? LinearGradient(colors: [Color(hex: 0xF3B65B), Color(hex: 0xE07A38)], startPoint: .leading, endPoint: .trailing)
                                        : BotanicalTheme.primaryGradient
                                )
                                .frame(width: max(10, geo.size.width * CGFloat(habit.count) / CGFloat(maxCount)))
                        }
                    }
                    .frame(height: 8)
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.warning, interactive: false, shadowRadius: 8)
    }
}

// MARK: - 莫兰迪本周成长复盘导出海报（3x 高清保存相册）

private struct WeeklyReviewExportPoster: View {
    let data: LocalAnalyticsSnapshot
    let todayCount: Int
    let records: [ShineRecord]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("微步 · 本周成长复盘")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundColor(Color(hex: 0x1B3F2E))
                    Text(dateRangeLabel)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(hex: 0x5E7A6B))
                }
                Spacer()
                Text(data.phaseTitle)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundColor(Color(hex: 0x2F6E4A))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(hex: 0xE1EFE6))
                    .clipShape(Capsule())
            }

            HStack(spacing: 10) {
                posterStat("本周点亮", "\(data.activeDays7) 天")
                posterStat("累计陪伴", "\(data.totalCompanionDays) 天")
                posterStat("本周微步", "+\(data.thisWeekStepsCount) 步")
            }

            Text(data.summaryLine)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(Color(hex: 0x3A5949))
                .lineSpacing(4)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            HStack {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 11))
                    .foregroundColor(BotanicalTheme.primary)
                Text("微小的每一步，都在悄悄长成森林")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(Color(hex: 0x5E7A6B))
                Spacer()
            }
        }
        .padding(24)
        .frame(width: 360)
        .background(
            LinearGradient(
                colors: [Color(hex: 0xFAF8F3), Color(hex: 0xEBF5EE)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private var dateRangeLabel: String {
        let end = Date()
        let start = Calendar.current.date(byAdding: .day, value: -6, to: end) ?? end
        return "\(BotanicalTheme.dottedDateFormatter.string(from: start)) - \(BotanicalTheme.dottedDateFormatter.string(from: end))"
    }

    private func posterStat(_ title: String, _ val: String) -> some View {
        VStack(spacing: 4) {
            Text(val)
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .foregroundColor(Color(hex: 0x1B3F2E))
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Color(hex: 0x5E7A6B))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.85))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - 100% 本地零愧疚温柔成长评估引擎（彻底废除一切扣分衰减，4/7 天即满暖度）

struct LocalAnalyticsSnapshot {
    struct HabitRankEntry: Identifiable {
        let id: String
        let name: String
        let count: Int
        let isCore: Bool
        let rhythmLabel: String
    }

    struct StaleWishEntry: Identifiable {
        let id: String
        let name: String
        let ageDays: Int
        let isMain: Bool
    }

    struct RhythmDimension: Identifiable {
        let id: String
        let title: String
        let score: Int
        let maxScore: Int
        let tint: Color
    }

    struct IntradayPoint: Identifiable {
        let id: String
        let label: String
        let score: Int?
        let isCurrent: Bool
    }

    struct WishFlowSummary {
        let createdCount: Int
        let completedCount: Int
        let releasedCount: Int
    }

    let vitalityScore: Int
    let todayDeltaScore: Int
    let activeDays7: Int
    let totalCompanionDays: Int
    let todayStepsCount: Int
    let thisWeekStepsCount: Int
    let todayWishDoneCount: Int
    let todayHabitChecksCount: Int
    let topCompletedCount: Int
    let topOngoingCount: Int
    let totalStepsAllTime: Int
    let wishCompletionRate: Double
    let streakDays: Int
    let phaseTitle: String
    let weekDeltaText: String
    let weekDeltaPositive: Bool
    let summaryLine: String
    let nextBoostHint: String
    let rhythmDimensions: [RhythmDimension]
    let intradayPoints: [IntradayPoint]
    let mainContradictionSubRate: Int?
    let staleWishes: [StaleWishEntry]
    let habitRanks: [HabitRankEntry]
    let wishFlow7d: WishFlowSummary
    let wishFlow30d: WishFlowSummary
}

enum LocalAnalyticsEngine {
    static func analyze(
        plans: [PlanItem],
        habits: [HabitItem],
        anchors: [AnchorItem],
        records: [ShineRecord],
        now: Date = Date()
    ) -> LocalAnalyticsSnapshot {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: now)
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)

        let daySet = Set(records.map { cal.startOfDay(for: Date(timeIntervalSince1970: TimeInterval($0.timestamp) / 1000.0)) })
        let totalCompanionDays = daySet.count

        var streak = 0
        var checkDate = todayStart
        if !daySet.contains(todayStart), let yesterday = cal.date(byAdding: .day, value: -1, to: todayStart) {
            checkDate = yesterday
        }
        while daySet.contains(checkDate) {
            streak += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: checkDate) else { break }
            checkDate = prev
        }

        let sevenDaysAgoMs = Int64((cal.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart).timeIntervalSince1970 * 1000)
        let fourteenDaysAgoMs = Int64((cal.date(byAdding: .day, value: -13, to: todayStart) ?? todayStart).timeIntervalSince1970 * 1000)
        let thisWeekCount = records.filter { $0.timestamp >= sevenDaysAgoMs }.count
        let lastWeekCount = records.filter { $0.timestamp >= fourteenDaysAgoMs && $0.timestamp < sevenDaysAgoMs }.count

        let weekDeltaText: String
        let weekDeltaPositive: Bool
        if lastWeekCount == 0 {
            weekDeltaText = thisWeekCount > 0 ? "本周 +\(thisWeekCount) 步" : "护根静栖中"
            weekDeltaPositive = true
        } else {
            let pct = Int(round(Double(thisWeekCount - lastWeekCount) / Double(lastWeekCount) * 100.0))
            weekDeltaPositive = true
            weekDeltaText = pct >= 0 ? "较上周 +\(pct)%" : "本周 \(thisWeekCount) 步"
        }

        let topOngoingPlans = plans.filter { $0.parentId == nil && $0.status == .ongoing }
        let topCompletedPlans = plans.filter { $0.parentId == nil && $0.status == .completed }
        let mainPlans = topOngoingPlans.filter { $0.isMainContradiction }
        let totalWishes = max(topOngoingPlans.count + topCompletedPlans.count, 1)
        let wishRate = Double(topCompletedPlans.count) / Double(totalWishes)

        let mainIds = Set(mainPlans.map(\.id))
        let mainChildren = plans.filter { p in
            guard let pid = p.parentId else { return false }
            return mainIds.contains(pid) && p.status != .archived
        }
        let mainSubRate: Int? = mainChildren.isEmpty
            ? nil
            : Int(round(Double(mainChildren.filter { $0.status == .completed }.count) / Double(mainChildren.count) * 100.0))

        let activeHabits = habits.filter { $0.status == .active }
        let activeDays7 = (0..<7).filter { offset in
            let d = cal.date(byAdding: .day, value: -offset, to: todayStart) ?? todayStart
            return daySet.contains(d)
        }.count

        let todayStartMs = Int64(todayStart.timeIntervalSince1970 * 1000)
        let yesterdayStart = cal.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart
        let yesterdayStartMs = Int64(yesterdayStart.timeIntervalSince1970 * 1000)
        let yesterdaySteps = records.filter { $0.timestamp >= yesterdayStartMs && $0.timestamp < todayStartMs }.count

        // 零愧疚四维暖意模型（彻底废除 dormantDecay 与 todayMildDecay 扣分，日内只增不减）：
        // 1. 累计陪伴根系（25 分）：记录过就永久沉淀，绝不因休息清零
        // 2. 近 7 日柔和呼吸感（35 分）：4/7 天即拿满 35 分，天然预留 3 天护根休息日
        // 3. 今日微步暖意（25 分）：昨日有行动留 10 分暖意余温，今日迈出 1 步即点亮至 17+ 分
        // 4. 愿望轻盈推进（15 分）：近期与历史推进温和累计
        func evaluateScore(at targetDate: Date) -> (total: Int, todayScore: Int, breathScore: Int, rootsScore: Int, wishScore: Int, todaySteps: Int) {
            let targetMs = Int64(targetDate.timeIntervalSince1970 * 1000)
            let stepsUpToT = records.filter { $0.timestamp >= todayStartMs && $0.timestamp <= targetMs }.count
            // 修复习惯双倍计分：仅统计尚未被 ShineRecord(.habit) 覆盖的打卡历史，避免同一习惯重复计分
            let habitRecordsTodayCount = records.filter {
                $0.timestamp >= todayStartMs && $0.timestamp <= targetMs && $0.sourceKind == .habit
            }.count
            let checkedHabitsFallbackCount = habitRecordsTodayCount > 0 ? 0 : activeHabits.filter { habit in
                habit.completionHistory.contains { $0 >= todayStartMs && $0 <= targetMs }
            }.count
            let effectiveHabitChecks = habitRecordsTodayCount + checkedHabitsFallbackCount

            // 1. 今日微步暖意（后台兼容性计算）
            let sToday: Int
            if stepsUpToT > 0 || effectiveHabitChecks > 0 {
                let stepPart = min(7.0, Double(stepsUpToT) * 2.5)
                let habitPart: Double = effectiveHabitChecks >= 2 ? 5.0 : (effectiveHabitChecks == 1 ? 3.0 : 0.0)
                sToday = min(25, 13 + Int(round(stepPart + habitPart)))
            } else if yesterdaySteps > 0 {
                sToday = 10
            } else if !records.isEmpty {
                sToday = 6
            } else {
                sToday = 0
            }

            // 2. 近 7 日柔和呼吸感（4/7 天拿满 35）
            var activeDayScoreUnits = 0.0
            for offset in 0..<7 {
                let dStart = cal.date(byAdding: .day, value: -offset, to: todayStart) ?? todayStart
                let dEnd = cal.date(byAdding: .day, value: 1, to: dStart) ?? dStart
                let dStartMs = Int64(dStart.timeIntervalSince1970 * 1000)
                let dEndMs = Int64(min(dEnd.timeIntervalSince1970, targetDate.timeIntervalSince1970) * 1000)
                guard dEndMs > dStartMs else { continue }
                let cnt = records.filter { $0.timestamp >= dStartMs && $0.timestamp < dEndMs }.count
                if cnt >= 1 {
                    activeDayScoreUnits += 1.0
                }
            }
            let breathRatio = min(1.0, activeDayScoreUnits / 4.0)
            let sBreath = min(35, Int(round(breathRatio * 35.0)))

            // 3. 累计陪伴根系
            let daysUpToT = Set(
                records
                    .filter { $0.timestamp <= targetMs }
                    .map { cal.startOfDay(for: Date(timeIntervalSince1970: TimeInterval($0.timestamp) / 1000.0)) }
            ).count
            let sRoots = min(25, Int(round(sqrt(Double(daysUpToT) / 16.0) * 25.0)))

            // 4. 愿望轻盈推进（严格只看顶层愿望 parentId == nil，杜绝子步充当完整愿望）
            let completedUpToT = topCompletedPlans.filter { p in
                let ct = p.completeTime ?? p.createTime
                return ct <= targetMs
            }.count
            let historyRateUpToT = Double(completedUpToT) / Double(totalWishes)
            let recentCompletedWishes = topCompletedPlans.filter { p in
                guard let ct = p.completeTime else { return false }
                return ct >= sevenDaysAgoMs && ct <= targetMs
            }.count
            let recentWishPart = min(9.0, Double(recentCompletedWishes) * 3.0)
            let historyWishPart = historyRateUpToT * 6.0
            let sWish = min(15, Int(round(recentWishPart + historyWishPart)))

            let total = max(0, min(100, sToday + sBreath + sRoots + sWish))
            return (total, sToday, sBreath, sRoots, sWish, stepsUpToT)
        }

        let currentEval = evaluateScore(at: now)
        // 今日零点（尚未记录今日微步前的起点）作为今日涨幅基线，根治 08:30 前完成任务涨幅归 0 的 Bug
        let startOfTodayBaselineDate = Date(timeIntervalSince1970: TimeInterval(todayStartMs - 1) / 1000.0)
        let startOfTodayBaseline = evaluateScore(at: startOfTodayBaselineDate).total
        let morningDate = cal.date(bySettingHour: 8, minute: 30, second: 0, of: todayStart) ?? todayStart
        let morningBaseline = evaluateScore(at: morningDate).total
        let todayDeltaScore = max(0, currentEval.total - startOfTodayBaseline)

        let vitality = currentEval.total
        let breathScore = currentEval.breathScore
        let todayScore = currentEval.todayScore
        let rootsScore = currentEval.rootsScore
        let wishScore = currentEval.wishScore
        let todayRecords = records.filter { $0.timestamp >= todayStartMs && $0.timestamp <= nowMs }
        let todaySteps = todayRecords.count
        let directWishDoneToday = plans.filter {
            $0.status == .completed
                && $0.isCascadeCompleted != true
                && ($0.completeTime ?? 0) >= todayStartMs
                && ($0.completeTime ?? 0) <= nowMs
        }.count
        let recordWishDoneToday = todayRecords.filter { $0.sourceKind == .plan || $0.sourceKind == .subStep }.count
        let todayWishDoneCount = max(recordWishDoneToday, directWishDoneToday)
        let todayHabitRecordsCount = todayRecords.filter { $0.sourceKind == .habit }.count
        let historyHabitChecksToday = activeHabits.reduce(0) { sum, habit in
            sum + habit.completionHistory.filter { $0 >= todayStartMs && $0 <= nowMs }.count
        }
        let todayHabitChecksCount = max(todayHabitRecordsCount, historyHabitChecksToday)

        // 今日 4 个时段轨迹（严格递推单调不降，彻底杜绝掉分焦虑）
        let noonDate = cal.date(bySettingHour: 12, minute: 0, second: 0, of: todayStart) ?? todayStart
        let eveningDate = cal.date(bySettingHour: 18, minute: 0, second: 0, of: todayStart) ?? todayStart
        let score08 = max(startOfTodayBaseline, morningBaseline)
        let score12 = max(score08, evaluateScore(at: noonDate).total)
        let score18 = max(score12, evaluateScore(at: eveningDate).total)
        let intradayPoints: [LocalAnalyticsSnapshot.IntradayPoint] = [
            .init(id: "08", label: "08:30", score: now >= morningDate ? score08 : nil, isCurrent: false),
            .init(id: "12", label: "12:00", score: now >= noonDate ? score12 : nil, isCurrent: false),
            .init(id: "18", label: "18:00", score: now >= eveningDate ? score18 : nil, isCurrent: false),
            .init(id: "now", label: "此刻", score: vitality, isCurrent: true)
        ]

        let dimensions: [LocalAnalyticsSnapshot.RhythmDimension] = [
            .init(id: "breath", title: "7日呼吸节奏（4天即满）", score: breathScore, maxScore: 35, tint: Color(hex: 0x2F6E4A)),
            .init(id: "roots", title: "累计陪伴根系（永不归零）", score: rootsScore, maxScore: 25, tint: Color(hex: 0xC98D2B)),
            .init(id: "today", title: "今日微步暖意", score: todayScore, maxScore: 25, tint: Color(hex: 0x56A573)),
            .init(id: "wish", title: "愿望轻盈推进", score: wishScore, maxScore: 15, tint: Color(hex: 0xB05315))
        ]

        // 5 档温暖状态词（严格基于真实点亮天数与陪伴事实，告别百分制考核）
        let phaseTitle: String
        if records.isEmpty {
            phaseTitle = "初芽静栖期"
        } else if activeDays7 >= 5 || (activeDays7 >= 4 && todaySteps >= 1) {
            phaseTitle = "暖阳丰茂期"
        } else if activeDays7 >= 3 || (activeDays7 >= 2 && totalCompanionDays >= 7) {
            phaseTitle = "林荫稳步期"
        } else if activeDays7 >= 2 || todaySteps >= 1 {
            phaseTitle = "清风漫步期"
        } else {
            phaseTitle = "微光舒展期"
        }

        let nextBoostHint: String
        if records.isEmpty {
            nextBoostHint = "哪怕今天只喝一杯温水或盖一枚存在印章，树苗也会温柔亮起"
        } else if todaySteps == 0 {
            nextBoostHint = "今天可以安心护根休息；若刚好顺手，完成 1 件 30 秒小事就能点亮今日微步"
        } else if activeDays7 >= 4 {
            nextBoostHint = "本周节奏舒展从容，留出 3 天护根休息日也同样轻盈饱满"
        } else {
            nextBoostHint = "已累计陪伴自己 \(totalCompanionDays) 天，每一小步都在树冠里稳稳算数"
        }

        let summaryLine: String
        if records.isEmpty {
            summaryLine = "迈出第一件 30 秒小事，或者送自己一枚印章，轨迹就会温柔亮起。"
        } else if todaySteps == 0 {
            summaryLine = "已累计陪伴 \(totalCompanionDays) 天，今天护根休息也没关系，随时可轻装起步。"
        } else if !mainPlans.isEmpty {
            summaryLine = "本周点亮 \(activeDays7) 天（4 天即舒展），眼下可顺手照顾「\(mainPlans.first?.name ?? "")」。"
        } else {
            summaryLine = "本周已点亮 \(activeDays7) 天，迈出 \(thisWeekCount) 步微光，节奏正自然升温。"
        }

        let staleWishes: [LocalAnalyticsSnapshot.StaleWishEntry] = topOngoingPlans
            .sorted { $0.createTime < $1.createTime }
            .prefix(6)
            .map { p in
                let age = max(0, Int((nowMs - p.createTime) / 86_400_000))
                return LocalAnalyticsSnapshot.StaleWishEntry(id: p.id, name: p.name, ageDays: age, isMain: p.isMainContradiction)
            }

        let habitRanks = activeHabits
            .sorted { a, b in
                if a.totalDays != b.totalDays { return a.totalDays > b.totalDays }
                return a.isCoreHabit && !b.isCoreHabit
            }
            .map {
                LocalAnalyticsSnapshot.HabitRankEntry(
                    id: $0.id,
                    name: $0.name,
                    count: $0.totalDays,
                    isCore: $0.isCoreHabit,
                    rhythmLabel: $0.rhythmDisplayLabel
                )
            }

        let topWishes = plans.filter { $0.parentId == nil }
        let thirtyDaysAgoMs = Int64((cal.date(byAdding: .day, value: -29, to: todayStart) ?? todayStart).timeIntervalSince1970 * 1000)
        func buildWishFlow(sinceMs: Int64) -> LocalAnalyticsSnapshot.WishFlowSummary {
            let created = topWishes.filter { $0.createTime >= sinceMs }.count
            let completed = topWishes.filter { $0.status == .completed && ($0.completeTime ?? 0) >= sinceMs }.count
            let released = topWishes.filter { ($0.droppedAtMs ?? 0) >= sinceMs }.count
            return LocalAnalyticsSnapshot.WishFlowSummary(
                createdCount: created,
                completedCount: completed,
                releasedCount: released
            )
        }
        let wishFlow7d = buildWishFlow(sinceMs: sevenDaysAgoMs)
        let wishFlow30d = buildWishFlow(sinceMs: thirtyDaysAgoMs)

        return LocalAnalyticsSnapshot(
            vitalityScore: vitality,
            todayDeltaScore: todayDeltaScore,
            activeDays7: activeDays7,
            totalCompanionDays: totalCompanionDays,
            todayStepsCount: todaySteps,
            thisWeekStepsCount: thisWeekCount,
            todayWishDoneCount: todayWishDoneCount,
            todayHabitChecksCount: todayHabitChecksCount,
            topCompletedCount: topCompletedPlans.count,
            topOngoingCount: topOngoingPlans.count,
            totalStepsAllTime: records.count,
            wishCompletionRate: wishRate,
            streakDays: streak,
            phaseTitle: phaseTitle,
            weekDeltaText: weekDeltaText,
            weekDeltaPositive: weekDeltaPositive,
            summaryLine: summaryLine,
            nextBoostHint: nextBoostHint,
            rhythmDimensions: dimensions,
            intradayPoints: intradayPoints,
            mainContradictionSubRate: mainSubRate,
            staleWishes: staleWishes,
            habitRanks: habitRanks,
            wishFlow7d: wishFlow7d,
            wishFlow30d: wishFlow30d
        )
    }
}

/// 兼容旧 Sheet 路由的薄包装层
struct AnalyticsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AnalyticsTabView()
                .liquidSheetCanvasBackground()
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") { dismiss() }
                            .foregroundColor(BotanicalTheme.primary)
                    }
                }
        }
    }
}

// MARK: - 导出简洁基础数据给 AI 分析（支持时间窗口切换、可选内置提示词、一键复制与导出 .md）

enum AiExportTimeWindow: String, CaseIterable, Identifiable {
    case last7Days = "近 7 天"
    case last30Days = "近 30 天"
    case allTime = "全部"

    var id: String { rawValue }

    var dayCount: Int? {
        switch self {
        case .last7Days: return 7
        case .last30Days: return 30
        case .allTime: return nil
        }
    }
}

private struct AiMarkdownDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String

    init(text: String = "") {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let content = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.text = content
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

private enum AiDataExportBuilder {
    @MainActor
    static func buildMarkdown(
        appState: AppState,
        window: AiExportTimeWindow,
        includePrompt: Bool
    ) -> String {
        let now = Date()
        let cal = Calendar.current
        let dateFormatter = BotanicalTheme.isoDayFormatter
        let todayStr = dateFormatter.string(from: now)

        let cutoffMs: Int64? = {
            guard let days = window.dayCount,
                  let startDay = cal.date(byAdding: .day, value: -(days - 1), to: cal.startOfDay(for: now)) else {
                return nil
            }
            return Int64(startDay.timeIntervalSince1970 * 1000)
        }()

        // 1. 过滤窗口内发光记录
        let windowRecords = appState.shineRecords.filter { rec in
            guard let cutoff = cutoffMs else { return true }
            return rec.timestamp >= cutoff
        }

        // 每日发光汇总
        var dailyCounts: [String: Int] = [:]
        for rec in windowRecords {
            let d = Date(timeIntervalSince1970: Double(rec.timestamp) / 1000.0)
            let key = dateFormatter.string(from: d)
            dailyCounts[key, default: 0] += 1
        }
        let activeDaysCount = dailyCounts.count
        let avgPerActiveDay = activeDaysCount > 0 ? Double(windowRecords.count) / Double(activeDaysCount) : 0.0

        // 2. 愿望清单（仅展示顶层愿望及其子步骤进度，去掉 UUID）
        let ongoingTopPlans = appState.ongoingPlans.filter { $0.parentId == nil }
        let completedInWindow = appState.completedPlans.filter { plan in
            guard plan.parentId == nil else { return false }
            guard let cutoff = cutoffMs else { return true }
            guard let completedAt = plan.completeTime else { return false }
            return completedAt >= cutoff
        }

        // 3. 活跃微习惯
        let activeHabits = appState.activeHabits

        // 4. 时间锚点映射表（ID -> 人类可读名称）
        let planNameMap = Dictionary(uniqueKeysWithValues: appState.plans.map { ($0.id, $0.name) })
        let habitNameMap = Dictionary(uniqueKeysWithValues: appState.habits.map { ($0.id, $0.name) })

        var lines: [String] = []

        if includePrompt {
            lines.append("""
            你是一位擅长「福格行为模型（B=MAP）」与自我关怀（Kristin Neff）的温柔成长伙伴。
            核心原则：把自己当小孩温柔肯定自己 × 每件小事必庆祝 × 零愧疚成长（绝不指责、不制造焦虑或催促，充分肯定每一次微小起手与休息护根）。
            请阅读以下我在「微步」App 中导出的真实基础数据，帮我做一次温暖、有洞察、轻盈可落地的复盘分析，包含：
            1. **值得庆祝的亮点**：真心肯定我已经做到的每一件小事与稳健陪伴天数；
            2. **温柔阻力诊断**：针对停留较久的愿望，不批评拖延，而是温和指出哪一步画得太大、怎么降到 30 秒无压起步；
            3. **下周 3 条轻盈微步建议**：给出具体到 30 秒~2 分钟就能顺手开场的下一步微行动或生活锚点建议。

            ---
            """)
        }

        lines.append("# 微步个人成长基础数据（\(window.rawValue)）")
        lines.append("- 导出日期：\(todayStr)")
        lines.append("- 统计窗口：\(window.rawValue)")
        lines.append("")

        // 一、核心概览
        lines.append("## 一、核心概览")
        lines.append("- 窗口内发光次数：\(windowRecords.count) 次（活跃 \(activeDaysCount) 天，活跃日均 \(String(format: "%.1f", avgPerActiveDay)) 次）")
        lines.append("- 进行中愿望：\(ongoingTopPlans.count) 项（其中主要矛盾 \(ongoingTopPlans.filter { $0.isMainContradiction }.count) 项）")
        lines.append("- 窗口内已完成愿望：\(completedInWindow.count) 项")
        lines.append("- 活跃微习惯：\(activeHabits.count) 项（其中基石习惯 \(activeHabits.filter { $0.isCoreHabit }.count) 项）")
        let activeAnchorCount = appState.anchors.filter { $0.effectiveTriggerTrack == .lifeCue || $0.reminderEnabled }.count
        lines.append("- 生活与时间锚点：\(appState.anchors.count) 个（已启用触发 \(activeAnchorCount) 个）")
        lines.append("")

        // 二、微行动愿望清单
        lines.append("## 二、微行动愿望")
        lines.append("### 进行中（\(ongoingTopPlans.count) 项）")
        if ongoingTopPlans.isEmpty {
            lines.append("- 无")
        } else {
            let nowMs = Int64(now.timeIntervalSince1970 * 1000)
            for plan in ongoingTopPlans {
                var tags: [String] = []
                if plan.isMainContradiction { tags.append("主要矛盾") }
                if plan.isPinned { tags.append("置顶") }
                if plan.isEasyToHandle { tags.append("随手可做") }
                let tagPrefix = tags.isEmpty ? "" : "[\(tags.joined(separator: "/"))] "

                let subs = appState.directSubPlans(of: plan.id)
                let subInfo: String
                if !subs.isEmpty {
                    let doneSubs = subs.filter { $0.status == .completed }.count
                    subInfo = " · 微步骤 \(doneSubs)/\(subs.count)"
                } else {
                    subInfo = ""
                }

                let stayDays = max(0, Int((nowMs - plan.createTime) / 86_400_000))
                lines.append("- \(tagPrefix)\(plan.name)\(subInfo) · 已停留 \(stayDays) 天")
            }
        }

        if !completedInWindow.isEmpty {
            lines.append("")
            lines.append("### \(window.rawValue)已完成（\(completedInWindow.count) 项）")
            for plan in completedInWindow.prefix(30) {
                if let doneMs = plan.completeTime {
                    let doneDate = dateFormatter.string(from: Date(timeIntervalSince1970: Double(doneMs) / 1000.0))
                    lines.append("- \(plan.name)（完成于 \(doneDate)）")
                } else {
                    lines.append("- \(plan.name)")
                }
            }
        }
        lines.append("")

        // 三、活跃微习惯
        lines.append("## 三、活跃微习惯（\(activeHabits.count) 项）")
        if activeHabits.isEmpty {
            lines.append("- 无")
        } else {
            for habit in activeHabits {
                var tags: [String] = []
                if habit.isCoreHabit { tags.append("基石") }
                if habit.isPinned { tags.append("置顶") }
                let tagPrefix = tags.isEmpty ? "" : "[\(tags.joined(separator: "/"))] "

                let windowChecks = habit.completionHistory.filter { ts in
                    guard let cutoff = cutoffMs else { return true }
                    return ts >= cutoff
                }.count

                let starterSuffix: String
                if let step = habit.starterStep?.trimmingCharacters(in: .whitespacesAndNewlines), !step.isEmpty {
                    starterSuffix = " · 起步微步：\(step)"
                } else {
                    starterSuffix = ""
                }

                let sevenDayKeys = Set((0..<7).compactMap { offset -> String? in
                    guard let d = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) else { return nil }
                    return HabitItem.formatDayKey(d)
                })
                let recentRestDays = (habit.restDayKeys ?? []).filter { sevenDayKeys.contains($0) }.count
                let restSuffix = recentRestDays > 0 ? " · 近期主动留白 \(recentRestDays) 天" : ""

                lines.append("- \(tagPrefix)\(habit.name) · 节奏：\(habit.rhythmDisplayLabel) · \(window.rawValue)打卡 \(windowChecks) 次 · 累计 \(habit.totalDays) 次\(restSuffix)\(starterSuffix)")
            }
        }
        lines.append("")

        // 四、时间锚点串联
        lines.append("## 四、时间锚点串联（\(appState.anchors.count) 个）")
        if appState.anchors.isEmpty {
            lines.append("- 无")
        } else {
            for anchor in appState.anchors {
                let linkedPlans = anchor.planIds.compactMap { planNameMap[$0] }
                let linkedHabits = anchor.habitIds.compactMap { habitNameMap[$0] }
                var linkedParts: [String] = []
                if !linkedPlans.isEmpty {
                    linkedParts.append("愿望：\(linkedPlans.joined(separator: "、"))")
                }
                if !linkedHabits.isEmpty {
                    linkedParts.append("习惯：\(linkedHabits.joined(separator: "、"))")
                }
                let linkedStr = linkedParts.isEmpty ? "暂未串联行动" : linkedParts.joined(separator: "；")
                let statusTag = anchor.effectiveTriggerTrack == .lifeCue
                    ? "免打扰心智"
                    : (anchor.reminderEnabled ? "已开启" : "已暂停")
                let cueDesc = anchor.trimmedLifeCueAction.map { " · 在「\($0)」后" } ?? ""
                let physicalDesc = anchor.trimmedPhysicalCue.map { " · 见「\($0)」" } ?? ""
                let scheduleDesc = anchor.effectiveTriggerTrack == .lifeCue ? "生活动作" : anchor.scheduleLabel
                lines.append("- \(anchor.displayTriggerBadge)（\(scheduleDesc) · \(statusTag)\(cueDesc)\(physicalDesc)）\(anchor.name) → \(linkedStr)")
            }
        }
        lines.append("")

        // 五、每日发光趋势（全部模式下最多展示近 30 个活跃日，保持精炼）
        let sortedDays = dailyCounts.keys.sorted(by: >)
        let displayDays = Array(sortedDays.prefix(30))
        lines.append("## 五、每日发光趋势")
        if displayDays.isEmpty {
            lines.append("- 窗口内暂无发光记录")
        } else {
            for day in displayDays {
                lines.append("- \(day)：\(dailyCounts[day] ?? 0) 次")
            }
        }

        return lines.joined(separator: "\n")
    }
}

private struct AiDataExportSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedWindow: AiExportTimeWindow = .last30Days
    @State private var includePrompt: Bool = true
    @State private var copiedFeedback: Bool = false
    @State private var exportDoc: AiMarkdownDocument? = nil
    @State private var showFileExporter: Bool = false
    @State private var fileExportTip: String? = nil

    private var generatedMarkdown: String {
        AiDataExportBuilder.buildMarkdown(
            appState: appState,
            window: selectedWindow,
            includePrompt: includePrompt
        )
    }

    private var defaultFileName: String {
        "微步AI分析_\(BotanicalTheme.compactYMDFormatter.string(from: Date())).md"
    }

    var body: some View {
        NavigationStack {
            let markdown = generatedMarkdown

            VStack(spacing: 14) {
                // 1. 时间窗口选择与提示词开关
                VStack(alignment: .leading, spacing: 12) {
                    Picker("时间范围", selection: $selectedWindow) {
                        ForEach(AiExportTimeWindow.allCases) { w in
                            Text(w.rawValue).tag(w)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle(isOn: $includePrompt) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("附带 AI 分析提示词")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                            Text("粘贴给 ChatGPT / DeepSeek / 豆包即可直接输出诊断建议")
                                .font(.system(size: 11.5))
                                .foregroundColor(BotanicalTheme.textSecondary)
                        }
                    }
                    .tint(BotanicalTheme.primary)
                }
                .padding(16)
                .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)

                // 2. 实时字数统计与简洁正文预览
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("精简 Markdown 预览", systemImage: "doc.plaintext")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                        Spacer()
                        Text("约 \(markdown.count) 字 · 无 UUID 杂音")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(BotanicalTheme.primarySoft.opacity(0.8))
                            .clipShape(Capsule())
                    }

                    ScrollView(showsIndicators: true) {
                        Text(markdown)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundColor(BotanicalTheme.textPrimary.opacity(0.88))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .padding(12)
                    }
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(BotanicalTheme.border.opacity(0.8), lineWidth: 0.8)
                    )
                }
                .padding(14)
                .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)

                if let tip = fileExportTip {
                    Text(tip)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .transition(.opacity)
                }

                // 3. 底部双操作按钮：左侧 48×48 圆形分享按钮（导出 .md）+ 右侧主按钮（一键复制发给 AI）
                HStack(spacing: 12) {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        exportDoc = AiMarkdownDocument(text: markdown)
                        showFileExporter = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .frame(width: 48, height: 48)
                            .background(BotanicalTheme.primarySoft.opacity(0.94))
                            .overlay(
                                Circle()
                                    .stroke(BotanicalTheme.primary.opacity(0.24), lineWidth: 1.0)
                            )
                            .clipShape(Circle())
                            .shadow(color: BotanicalTheme.primary.opacity(0.08), radius: 6, y: 2)
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.94))
                    .accessibilityLabel("导出 Markdown 文件")

                    Button {
                        UIPasteboard.general.string = markdown
                        SensoryFeedbackService.shared.lightTap()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                            copiedFeedback = true
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                            withAnimation(.easeOut(duration: 0.25)) {
                                copiedFeedback = false
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: copiedFeedback ? "checkmark.circle.fill" : "doc.on.doc.fill")
                                .font(.system(size: 14, weight: .bold))
                            Text(copiedFeedback ? "已复制，直接粘贴给 AI" : "一键复制发给 AI")
                                .font(.system(size: 14.5, weight: .bold))
                                .lineLimit(1)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(BotanicalTheme.primaryGradient)
                        .clipShape(Capsule())
                        .shadow(color: BotanicalTheme.primary.opacity(0.24), radius: 10, y: 4)
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .liquidSheetCanvasBackground()
            .navigationTitle("导出给 AI 分析")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
            .fileExporter(
                isPresented: $showFileExporter,
                document: exportDoc,
                contentType: .plainText,
                defaultFilename: defaultFileName
            ) { result in
                switch result {
                case .success(let url):
                    withAnimation { fileExportTip = "已保存：\(url.lastPathComponent)" }
                case .failure(let err):
                    withAnimation { fileExportTip = "导出未完成：\(err.localizedDescription)" }
                }
            }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }
}
