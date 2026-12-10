import WidgetKit
import SwiftUI

struct ShineJarEntry: TimelineEntry {
    let date: Date
    let snapshot: ShineWidgetSnapshot
}

struct ShineJarProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShineJarEntry {
        ShineJarEntry(
            date: Date(),
            snapshot: ShineWidgetSnapshot(
                todayShineCount: 5,
                totalShineCount: 42,
                themeId: CelebrationThemeSkin.emerald.rawValue,
                latestActionTitle: "整理桌面 3 分钟",
                seedColorSeeds: [0, 1, 2, 3, 4],
                updatedAtMs: 0,
                pendingPlans: [
                    WidgetPlanSummary(id: "p1", title: "读 5 页书", pendingSubCount: 2),
                    WidgetPlanSummary(id: "p2", title: "出门散步 10 分钟", pendingSubCount: 0),
                    WidgetPlanSummary(id: "p3", title: "整理今晚清单", pendingSubCount: 0)
                ],
                pendingHabits: [
                    WidgetHabitSummary(id: "h1", title: "喝一杯温水", todayCount: 0, isCore: true),
                    WidgetHabitSummary(id: "h2", title: "深呼吸 3 次", todayCount: 1, isCore: false)
                ],
                totalPendingPlans: 3,
                todayHabitsDone: 1,
                totalHabitsCount: 2,
                treeSpeciesIndex: 0
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ShineJarEntry) -> Void) {
        let loaded = SharedWidgetStore.load()
        if context.isPreview && loaded.updatedAtMs == 0 && loaded.pendingPlans.isEmpty && loaded.pendingHabits.isEmpty {
            completion(placeholder(in: context))
        } else {
            completion(ShineJarEntry(date: Date(), snapshot: loaded))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ShineJarEntry>) -> Void) {
        let now = Date()
        let entry = ShineJarEntry(date: now, snapshot: SharedWidgetStore.load())
        let thirtyMin = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        let tomorrowStart = Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now).addingTimeInterval(5)
        let nextRefresh = min(thirtyMin, tomorrowStart)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

private struct WidgetPalette {
    let isDark: Bool
    let isAccented: Bool

    var bg: Color {
        if isAccented { return Color.clear }
        return isDark ? Color(hex: 0x0A100D) : Color(hex: 0xF0F4EF)
    }
    var cardBg: Color {
        if isAccented { return Color.primary.opacity(0.08) }
        return isDark ? Color(hex: 0x141F1A).opacity(0.92) : Color.white.opacity(0.86)
    }
    var cardBorder: Color {
        if isAccented { return Color.primary.opacity(0.18) }
        return isDark ? Color(hex: 0x7CD4A8).opacity(0.20) : Color(hex: 0x184E38).opacity(0.12)
    }
    var inkPrimary: Color {
        isDark ? Color(hex: 0xEFF5F1) : Color(hex: 0x15241C)
    }
    var inkSecondary: Color {
        isDark ? Color(hex: 0x9FB2A7) : Color(hex: 0x485B51)
    }
    var accentGreen: Color {
        isDark ? Color(hex: 0x6ECC9E) : Color(hex: 0x1B5E42)
    }
    var accentGold: Color {
        isDark ? Color(hex: 0xF0C25C) : Color(hex: 0xC98D2B)
    }
    var trackBg: Color {
        isDark ? Color.white.opacity(0.12) : Color(hex: 0x1B5E42).opacity(0.12)
    }
}

struct ShineJarWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    var entry: ShineJarProvider.Entry

    private var isAccented: Bool {
        renderingMode == .accented
    }

    private var palette: WidgetPalette {
        WidgetPalette(isDark: colorScheme == .dark, isAccented: isAccented)
    }

    private var snap: ShineWidgetSnapshot { entry.snapshot }

    private var isSnapshotFromToday: Bool {
        guard snap.updatedAtMs > 0 else { return false }
        let updatedDate = Date(timeIntervalSince1970: Double(snap.updatedAtMs) / 1000.0)
        return Calendar.current.isDateInToday(updatedDate)
    }

    private var effectiveTodayShineCount: Int {
        isSnapshotFromToday ? snap.todayShineCount : 0
    }

    private var effectiveTodayHabitsDone: Int {
        isSnapshotFromToday ? snap.todayHabitsDone : 0
    }

    private var treeProgress: ForestTreeProgressSummary {
        ForestTreeCatalog.computeProgress(totalShineCount: snap.totalShineCount)
    }

    private var activeSpecies: ForestSpeciesDescriptor {
        ForestTreeCatalog.species(forTreeIndex: treeProgress.activeTreeIndex)
    }

    private func deepLinkURL(host: String, id: String) -> URL {
        let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? id
        return URL(string: "\(SharedWidgetStore.urlScheme)://\(host)?id=\(encoded)")
            ?? URL(string: "\(SharedWidgetStore.urlScheme)://open")!
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("\(effectiveTodayShineCount)")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                }
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: "leaf.fill")
                    Text("今日微步 +\(effectiveTodayShineCount)")
                        .font(.system(size: 13, weight: .bold))
                        .monospacedDigit()
                }
                Text("\(activeSpecies.displayName) · \(treeProgress.currentTreeStepCount)/\(ForestTreeCatalog.stepsPerTree) 叶")
                    .font(.system(size: 11))
                    .opacity(0.85)
            }
        case .systemLarge:
            largeWidgetView
        case .systemMedium:
            mediumWidgetView
        default:
            smallWidgetView
        }
    }

    // MARK: - 小号小组件 (2x2 纯矢量低内存 <8MB)

    private var smallWidgetView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(palette.accentGreen)
                Text("微步成长树")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundColor(palette.inkPrimary)
                Spacer()
            }

            Spacer(minLength: 2)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("+\(effectiveTodayShineCount)")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(palette.accentGreen)
                Text("今日微步")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(palette.inkSecondary)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(activeSpecies.displayName)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(palette.inkPrimary)
                    Spacer()
                    Text("\(treeProgress.currentTreeStepCount)/\(ForestTreeCatalog.stepsPerTree)")
                        .font(.system(size: 10.5, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(palette.inkSecondary)
                }

                GeometryReader { geo in
                    let ratio = min(1.0, CGFloat(treeProgress.currentTreeStepCount) / CGFloat(ForestTreeCatalog.stepsPerTree))
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.trackBg)
                        Capsule()
                            .fill(palette.accentGreen)
                            .frame(width: max(ratio > 0 ? 6 : 0, geo.size.width * ratio))
                    }
                }
                .frame(height: 6)
            }

            Text(treeProgress.stageTitle)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(palette.inkSecondary)
                .lineLimit(1)
        }
        .padding(14)
        .widgetBackground(palette.bg)
    }

    // MARK: - 中号小组件 (4x2 成长树进度 + 快捷微步)

    private var mediumWidgetView: some View {
        HStack(spacing: 12) {
            // 左侧：成长树摘要
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(palette.accentGreen)
                    Text(activeSpecies.displayName)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(palette.inkPrimary)
                        .lineLimit(1)
                }

                Text("+\(effectiveTodayShineCount)")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(palette.accentGreen)

                Text("第 \(treeProgress.currentTreeStepCount)/\(ForestTreeCatalog.stepsPerTree) 叶 · \(treeProgress.stageTitle)")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(palette.inkSecondary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if snap.totalHabitsCount > 0 {
                    Text("习惯 \(effectiveTodayHabitsDone)/\(snap.totalHabitsCount)")
                        .font(.system(size: 10.5, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(palette.accentGold)
                } else {
                    Text("暂无微习惯")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(palette.inkSecondary)
                }
            }
            .frame(width: 118, alignment: .leading)

            // 右侧：待办愿望快签（共享 urlScheme，零造假分母）
            VStack(alignment: .leading, spacing: 6) {
                Text("顺手完成一小步")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(palette.inkSecondary)

                if snap.pendingPlans.isEmpty {
                    Spacer()
                    Text("此刻清单轻盈，去种下新愿望吧")
                        .font(.system(size: 11.5))
                        .foregroundColor(palette.inkSecondary)
                    Spacer()
                } else {
                    ForEach(snap.pendingPlans.prefix(3)) { plan in
                        Link(destination: deepLinkURL(host: "complete-plan", id: plan.id)) {
                            HStack(spacing: 6) {
                                Image(systemName: "circle")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(palette.accentGreen)
                                Text(plan.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(palette.inkPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(palette.cardBg)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(palette.cardBorder, lineWidth: 0.8))
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .widgetBackground(palette.bg)
    }

    // MARK: - 大号小组件 (4x4 成长树 + 愿望 + 习惯总览)

    private var largeWidgetView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(palette.accentGreen)
                    Text("微步成长树 · \(activeSpecies.displayName)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(palette.inkPrimary)
                }
                Spacer()
                Text("今日 +\(effectiveTodayShineCount)")
                    .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(palette.accentGreen)
            }

            // 100 步进度条
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(treeProgress.stageTitle)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(palette.inkSecondary)
                    Spacer()
                    Text("\(treeProgress.currentTreeStepCount) / \(ForestTreeCatalog.stepsPerTree) 叶 · 生态 \(treeProgress.ecoUnlockedCount)/5")
                        .font(.system(size: 11, weight: .bold))
                        .monospacedDigit()
                        .foregroundColor(palette.inkSecondary)
                }
                GeometryReader { geo in
                    let ratio = min(1.0, CGFloat(treeProgress.currentTreeStepCount) / CGFloat(ForestTreeCatalog.stepsPerTree))
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.trackBg)
                        Capsule()
                            .fill(palette.accentGreen)
                            .frame(width: max(ratio > 0 ? 6 : 0, geo.size.width * ratio))
                    }
                }
                .frame(height: 6)
            }

            // 待办愿望区
            VStack(alignment: .leading, spacing: 5) {
                Text("进行中愿望（\(snap.totalPendingPlans)）")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(palette.inkSecondary)

                if snap.pendingPlans.isEmpty {
                    Text("当前没有待办愿望，给自己一点松弛空白")
                        .font(.system(size: 12))
                        .foregroundColor(palette.inkSecondary)
                        .padding(.vertical, 6)
                } else {
                    ForEach(snap.pendingPlans.prefix(3)) { plan in
                        Link(destination: deepLinkURL(host: "complete-plan", id: plan.id)) {
                            HStack(spacing: 7) {
                                Image(systemName: "circle")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(palette.accentGreen)
                                Text(plan.title)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(palette.inkPrimary)
                                    .lineLimit(1)
                                Spacer()
                                if plan.pendingSubCount > 0 {
                                    Text("\(plan.pendingSubCount) 小步")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(palette.inkSecondary)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(palette.cardBg)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(palette.cardBorder, lineWidth: 0.8))
                        }
                    }
                }
            }

            // 每日微习惯区（彻底删除 max(1, snap.totalHabitsCount) 造假分母）
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("今日微习惯")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(palette.inkSecondary)
                    Spacer()
                    if snap.totalHabitsCount > 0 {
                        Text("\(effectiveTodayHabitsDone) / \(snap.totalHabitsCount)")
                            .font(.system(size: 11, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(palette.accentGold)
                    } else {
                        Text("暂无微习惯")
                            .font(.system(size: 11))
                            .foregroundColor(palette.inkSecondary)
                    }
                }

                if !snap.pendingHabits.isEmpty {
                    ForEach(snap.pendingHabits.prefix(2)) { habit in
                        let effectiveHabitToday = isSnapshotFromToday ? habit.todayCount : 0
                        Link(destination: deepLinkURL(host: "complete-habit", id: habit.id)) {
                            HStack(spacing: 7) {
                                Image(systemName: effectiveHabitToday > 0 ? "checkmark.circle.fill" : "circle.dashed")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(effectiveHabitToday > 0 ? palette.accentGreen : palette.accentGold)
                                Text(habit.title)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(palette.inkPrimary)
                                    .lineLimit(1)
                                Spacer()
                                if effectiveHabitToday > 0 {
                                    Text("今日 \(effectiveHabitToday) 次")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundColor(palette.accentGreen)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6.5)
                            .background(palette.cardBg)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(palette.cardBorder, lineWidth: 0.8))
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .widgetBackground(palette.bg)
    }
}

private extension View {
    @ViewBuilder
    func widgetBackground(_ color: Color) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(color, for: .widget)
        } else {
            self.background(color)
        }
    }
}

struct ShineJarWidget: Widget {
    let kind: String = "ShineJarWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ShineJarProvider()) { entry in
            ShineJarWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("微步成长树")
        .description("1 步长 1 叶，随时查看成长树进度并一键完成手边一小步。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
    }
}
