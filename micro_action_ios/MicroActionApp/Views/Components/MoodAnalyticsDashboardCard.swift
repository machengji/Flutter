import SwiftUI

/// 旗舰级「情绪气象站」卡片（6 态统一 BotanicalMoodIconView + 紧凑纵向密度 + 正/负向诱因概览 + 手记默认折叠近 3 条，零兜底、无违禁图标）
struct MoodAnalyticsDashboardCard: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedPeriod: MoodAnalyticsPeriod = .twoWeeks
    @State private var selectedDayKey: String? = nil
    @State private var showAllPeriodJournals: Bool = false
    @State private var showStrategyDetails: Bool = false
    @Namespace private var periodNamespace

    private var snapshot: MoodAnalyticsSnapshot {
        appState.moodAnalyticsSnapshot(for: selectedPeriod)
    }

    /// 本周期全部真实情绪手记（按时间倒序、按 id 去重）
    private func periodJournals(from data: MoodAnalyticsSnapshot) -> [MoodReliefJournalEntry] {
        var seen = Set<String>()
        var result: [MoodReliefJournalEntry] = []
        for point in data.dailyPoints {
            for entry in point.journals where seen.insert(entry.id).inserted {
                result.append(entry)
            }
        }
        return result.sorted { $0.createdAtMs > $1.createdAtMs }
    }

    var body: some View {
        let data = snapshot
        let selectedPoint = selectedDayKey.flatMap { key in
            data.dailyPoints.first(where: { $0.dayKey == key })
        }
        let journals = periodJournals(from: data)

        VStack(alignment: .leading, spacing: 14) {
            headerSection(data: data)

            periodSegmentedBar

            if !data.hasAnyData {
                emptyStateSection(data: data)
            } else {
                compactSummaryStrip(data: data)

                calendarStripSection(data: data, selectedPoint: selectedPoint)

                Divider().opacity(0.32)

                distributionSection(data: data)

                if !data.positiveReasons.isEmpty || !data.negativeReasons.isEmpty {
                    Divider().opacity(0.32)
                    reasonsOverviewSection(data: data)
                }

                if data.totalStrategyChosenCount > 0 {
                    Divider().opacity(0.32)
                    collapsibleStrategySection(data: data)
                }

                if !journals.isEmpty {
                    Divider().opacity(0.32)
                    periodJournalsFoldSection(journals: journals)
                }

                warmSelfCareFooter(data: data)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 22, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
        .onChange(of: selectedPeriod) { _ in
            selectedDayKey = nil
            showAllPeriodJournals = false
        }
    }

    // MARK: - 1. 顶部标题与快捷胶囊（44pt 舒适热区）

    private func headerSection(data: MoodAnalyticsSnapshot) -> some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(spacing: 9) {
                BotanicalMoodIconView(
                    emotion: data.dominantEmotion ?? .calm,
                    size: 30,
                    showBackdrop: true
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("情绪气象站")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    if data.hasAnyData {
                        Text("\(data.period.title)记录 \(data.recordedDaysCount) 天 · \(data.totalEmotionCount) 次")
                            .font(.system(size: 11.5, weight: .medium))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    } else {
                        Text("\(data.period.title)暂未记下晴雨")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(BotanicalTheme.textHint)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                if !appState.moodJournalEntries.isEmpty {
                    Button {
                        SensoryFeedbackService.shared.lightTap()
                        appState.openMoodJournalHistory()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text("手记")
                                .font(.system(size: 11.5, weight: .bold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundColor(BotanicalTheme.primaryDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(BotanicalTheme.primarySoft)
                        .clipShape(Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                    .accessibilityLabel("查看全部加密情绪手记")
                }

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.openMoodReliefSheet(for: nil)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 11, weight: .bold))
                        Text("记一笔")
                            .font(.system(size: 11.5, weight: .bold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(BotanicalTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.8), lineWidth: 0.7))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ScaleBounceButtonStyle(scale: 0.96))
                .accessibilityLabel("记录一条新的情绪天气或手记")
            }
        }
    }

    // MARK: - 2. 顶部周期分段控件（近 7 天 / 近 14 天 / 近 30 天）

    private var periodSegmentedBar: some View {
        HStack(spacing: 4) {
            ForEach(MoodAnalyticsPeriod.allCases) { period in
                let isSelected = (selectedPeriod == period)
                Button {
                    SensoryFeedbackService.shared.selection()
                    if reduceMotion {
                        selectedPeriod = period
                    } else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            selectedPeriod = period
                        }
                    }
                } label: {
                    Text(period.title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(isSelected ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(BotanicalTheme.surfaceElevated)
                                    .shadow(color: BotanicalTheme.shadowLight, radius: 4, y: 1.5)
                                    .padding(.vertical, 4)
                                    .matchedGeometryEffect(id: "moodPeriodSeg", in: periodNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
        .background(BotanicalTheme.surfaceMuted)
        .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.85), lineWidth: 0.8))
        .clipShape(Capsule())
    }

    // MARK: - 3. 顶部紧凑核心事实摘要条

    private func compactSummaryStrip(data: MoodAnalyticsSnapshot) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                if let dominant = data.dominantEmotion,
                   let entry = data.distributions.first(where: { $0.emotion == dominant }) {
                    HStack(spacing: 5) {
                        BotanicalMoodIconView(emotion: dominant, size: 15)
                        Text("主天气 · \(dominant.weatherLabel) \(entry.percentage)%")
                            .font(.system(size: 11.5, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.textPrimary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(weatherFillColor(for: dominant))
                    .clipShape(Capsule())
                }

                if data.rainToSunTransitions > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "sun.horizon.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("转晴 \(data.rainToSunTransitions) 次")
                            .font(.system(size: 11.5, weight: .bold))
                            .monospacedDigit()
                    }
                    .foregroundColor(BotanicalTheme.warmInk)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.warmBg)
                    .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 0.7))
                    .clipShape(Capsule())
                }

                if data.lowMoodSelfCareSealCount > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("阴雨照顾 \(data.lowMoodSelfCareSealCount) 枚")
                            .font(.system(size: 11.5, weight: .bold))
                            .monospacedDigit()
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
            }
        }
    }

    // MARK: - 4. 空态展示（零假数据）

    private func emptyStateSection(data: MoodAnalyticsSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                BotanicalMoodIconView(emotion: .joyful, size: 32, showBackdrop: true)

                Text("\(data.period.title)还没有记录过心情天气。心情明亮、安稳，或者起风发沉时，随时记一笔，这里会安安静静为你保留晴雨轨迹。")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .lineSpacing(3.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BotanicalTheme.surfaceMuted.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            if data.totalJournalCountAllTime > 0 {
                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.openMoodJournalHistory()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("已有 \(data.totalJournalCountAllTime) 条加密手记，点此查看全部")
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 5. 交互式 7 / 14 / 30 天统一图标日历条

    private func calendarStripSection(
        data: MoodAnalyticsSnapshot,
        selectedPoint: MoodDailyWeatherPoint?
    ) -> some View {
        let columnCount = (data.period == .month) ? 6 : 7
        let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: columnCount)

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text("每日晴雨轨迹")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Spacer(minLength: 4)

                Text(selectedPoint != nil ? "再次轻点收起" : "轻点天气日看详情")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            LazyVGrid(columns: columns, spacing: 5) {
                ForEach(data.dailyPoints) { point in
                    calendarDayCell(point: point, period: data.period)
                }
            }

            if let point = selectedPoint {
                selectedDayDetailCard(point: point)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func calendarDayCell(point: MoodDailyWeatherPoint, period: MoodAnalyticsPeriod) -> some View {
        let cal = Calendar.current
        let isToday = cal.isDateInToday(point.date)
        let dayNum = cal.component(.day, from: point.date)
        let isSelected = (selectedDayKey == point.dayKey)
        let displayEmotion = point.latestEmotion ?? point.journals.first?.emotion
        let iconSize: CGFloat = (period == .week) ? 24 : ((period == .twoWeeks) ? 20 : 18)
        let cellHeight: CGFloat = (period == .week) ? 54 : ((period == .twoWeeks) ? 48 : 44)

        return Group {
            if point.hasAnyRecord {
                Button {
                    SensoryFeedbackService.shared.selection()
                    if reduceMotion {
                        selectedDayKey = isSelected ? nil : point.dayKey
                    } else {
                        withAnimation(.easeOut(duration: 0.18)) {
                            selectedDayKey = isSelected ? nil : point.dayKey
                        }
                    }
                } label: {
                    dayCellContent(
                        point: point,
                        period: period,
                        isToday: isToday,
                        dayNum: dayNum,
                        isSelected: isSelected,
                        displayEmotion: displayEmotion,
                        iconSize: iconSize,
                        cellHeight: cellHeight
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityLabel(for: point, emotion: displayEmotion))
            } else {
                dayCellContent(
                    point: point,
                    period: period,
                    isToday: isToday,
                    dayNum: dayNum,
                    isSelected: false,
                    displayEmotion: nil,
                    iconSize: iconSize,
                    cellHeight: cellHeight
                )
                .accessibilityLabel(accessibilityLabel(for: point, emotion: nil))
            }
        }
    }

    private func dayCellContent(
        point: MoodDailyWeatherPoint,
        period: MoodAnalyticsPeriod,
        isToday: Bool,
        dayNum: Int,
        isSelected: Bool,
        displayEmotion: SmartEmotionCheckIn?,
        iconSize: CGFloat,
        cellHeight: CGFloat
    ) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 2) {
                Text(dayCellLabel(date: point.date, dayNum: dayNum, isToday: isToday, period: period))
                    .font(.system(size: 11, weight: isToday ? .bold : .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(
                        isToday
                            ? BotanicalTheme.primaryDark
                            : (displayEmotion != nil ? BotanicalTheme.textSecondary : BotanicalTheme.textHint)
                    )
                    .lineLimit(1)

                if !point.journals.isEmpty {
                    Circle()
                        .fill(weatherAccentColor(for: displayEmotion ?? .calm))
                        .frame(width: 4.5, height: 4.5)
                }
            }

            if let emotion = displayEmotion {
                BotanicalMoodIconView(emotion: emotion, size: iconSize)
            } else {
                Circle()
                    .fill(BotanicalTheme.border.opacity(0.45))
                    .frame(width: 5, height: 5)
                    .frame(width: iconSize, height: iconSize)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: cellHeight)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    displayEmotion.map { weatherFillColor(for: $0) }
                        ?? BotanicalTheme.surfaceMuted.opacity(0.42)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(
                    isSelected
                        ? BotanicalTheme.textPrimary.opacity(0.68)
                        : (isToday ? BotanicalTheme.primary.opacity(0.48) : Color.clear),
                    lineWidth: isSelected ? 1.5 : (isToday ? 1.0 : 0)
                )
        )
        .contentShape(Rectangle())
    }

    private func dayCellLabel(date: Date, dayNum: Int, isToday: Bool, period: MoodAnalyticsPeriod) -> String {
        if isToday { return "今" }
        if period == .week {
            let weekday = BotanicalTheme.weekdayShortFormatter.string(from: date).replacingOccurrences(of: "周", with: "")
            return "\(weekday)\(dayNum)"
        }
        return "\(dayNum)"
    }

    private func accessibilityLabel(for point: MoodDailyWeatherPoint, emotion: SmartEmotionCheckIn?) -> String {
        let dateStr = BotanicalTheme.monthDayCNFormatter.string(from: point.date)
        if let emotion {
            return "\(dateStr)，\(emotion.weatherLabel)，记录 \(point.totalCheckInCount) 次"
        }
        return "\(dateStr)，无情绪记录"
    }

    private func selectedDayDetailCard(point: MoodDailyWeatherPoint) -> some View {
        let dateStr = BotanicalTheme.monthDayCNFormatter.string(from: point.date)
        let displayEmotion = point.latestEmotion ?? point.journals.first?.emotion

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if let emotion = displayEmotion {
                    BotanicalMoodIconView(emotion: emotion, size: 24, showBackdrop: true)
                } else {
                    Image(systemName: "calendar")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                }

                VStack(alignment: .leading, spacing: 1) {
                    if let emotion = displayEmotion {
                        Text("\(dateStr) · \(emotion.weatherLabel)")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textPrimary)
                    } else {
                        Text("\(dateStr) · 当天无情绪记录")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }

                    let metaParts = dayDetailMetaParts(point: point)
                    if !metaParts.isEmpty {
                        Text(metaParts.joined(separator: " · "))
                            .font(.system(size: 11, weight: .medium))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.textSecondary)
                    }
                }

                Spacer(minLength: 4)
            }

            if !point.journals.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(point.journals) { journal in
                        dayJournalSummaryRow(journal, showDate: false)
                    }
                }
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surfaceMuted.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.65), lineWidth: 0.7)
        )
    }

    private func dayDetailMetaParts(point: MoodDailyWeatherPoint) -> [String] {
        var parts: [String] = []
        if point.totalCheckInCount > 0 {
            parts.append("记录 \(point.totalCheckInCount) 次")
        }
        if point.journalCount > 0 {
            parts.append("手记 \(point.journalCount) 条")
        }
        if point.shineSealCount > 0 {
            parts.append("微步印章 \(point.shineSealCount) 枚")
        }
        return parts
    }

    private func dayJournalSummaryRow(_ journal: MoodReliefJournalEntry, showDate: Bool) -> some View {
        let trimmedReason = journal.reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
        let isLightened = journal.afterMood.map {
            $0.analyticsHeavinessRank < journal.emotion.analyticsHeavinessRank
        } ?? false
        let dateLabel = BotanicalTheme.monthDayCNFormatter.string(
            from: Date(timeIntervalSince1970: TimeInterval(journal.createdAtMs) / 1000.0)
        )

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                BotanicalMoodIconView(emotion: journal.emotion, size: 18)

                Text(journal.emotion.weatherLabel)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)

                if showDate {
                    Text(dateLabel)
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.textHint)
                }

                if !journal.reasonTags.isEmpty {
                    Text(journal.reasonTags.map(\.title).joined(separator: " · "))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if let after = journal.afterMood, isLightened {
                    HStack(spacing: 3) {
                        BotanicalMoodIconView(emotion: after, size: 13)
                        Text(after.isPositive ? "后来\(after.analyticsShortWeatherName)了" : "后来转轻")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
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
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.surface.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(BotanicalTheme.border.opacity(0.65), lineWidth: 0.65)
        )
    }

    // MARK: - 6. 6 态情绪气象分布（紧凑条形图）

    private func distributionSection(data: MoodAnalyticsSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("6 态情绪气象分布")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Spacer(minLength: 4)

                Text("共 \(data.totalEmotionCount) 次")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            VStack(spacing: 6.5) {
                ForEach(data.distributions) { item in
                    HStack(spacing: 8) {
                        BotanicalMoodIconView(emotion: item.emotion, size: 20)

                        Text(item.emotion.weatherLabel)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(item.count > 0 ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                            .frame(width: 56, alignment: .leading)
                            .lineLimit(1)

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(BotanicalTheme.surfaceMuted)
                                if item.count > 0 {
                                    Capsule()
                                        .fill(weatherBarGradient(for: item.emotion))
                                        .frame(width: max(10, geo.size.width * CGFloat(item.ratio)))
                                }
                            }
                        }
                        .frame(height: 7.5)

                        Text(item.count > 0 ? "\(item.count) 次 · \(item.percentage)%" : "0 次")
                            .font(.system(size: 11.5, weight: item.count > 0 ? .bold : .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(item.count > 0 ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                            .frame(minWidth: 66, alignment: .trailing)
                    }
                }
            }
        }
    }

    // MARK: - 7. 正/负向诱因概览（紧凑胶囊排布，告别大格子占屏）

    private func reasonsOverviewSection(data: MoodAnalyticsSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text("正 / 负向情绪诱因概览")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer(minLength: 4)
                Text("共 \(data.totalReasonMentions) 次标记")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            if !data.positiveReasons.isEmpty {
                reasonGroupRow(
                    title: "晴光来源",
                    accent: Color(hex: 0xE5A94C),
                    chipBackground: Color(hex: 0xE5A94C).opacity(0.14),
                    items: Array(data.positiveReasons.prefix(4))
                )
            }

            if !data.negativeReasons.isEmpty {
                reasonGroupRow(
                    title: "波动诱因",
                    accent: BotanicalTheme.primaryDark,
                    chipBackground: BotanicalTheme.surfaceMuted.opacity(0.82),
                    items: Array(data.negativeReasons.prefix(4))
                )
            }
        }
    }

    private func reasonGroupRow(
        title: String,
        accent: Color,
        chipBackground: Color,
        items: [MoodReasonStatEntry]
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(BotanicalTheme.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(items) { item in
                        HStack(spacing: 5) {
                            Image(systemName: item.tag.iconName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(accent)
                            Text(item.tag.title)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(BotanicalTheme.textPrimary)
                                .lineLimit(1)
                            Text("\(item.count)次")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(accent)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(chipBackground)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.border.opacity(0.6), lineWidth: 0.6))
                    }
                }
            }
        }
    }

    // MARK: - 8. 福格 4 招化解观察（默认折叠，按需展开）

    private func collapsibleStrategySection(data: MoodAnalyticsSnapshot) -> some View {
        let gridColumns = [
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8)
        ]

        return VStack(alignment: .leading, spacing: 8) {
            Button {
                SensoryFeedbackService.shared.selection()
                if reduceMotion {
                    showStrategyDetails.toggle()
                } else {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        showStrategyDetails.toggle()
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text("福格 4 招化解观察")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(BotanicalTheme.textPrimary)

                    Text("选用 \(data.totalStrategyChosenCount) 次")
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(BotanicalTheme.textSecondary)

                    if data.totalStrategyImprovedCount > 0 {
                        Text("\(data.totalStrategyImprovedCount) 次变轻")
                            .font(.system(size: 11, weight: .bold))
                            .monospacedDigit()
                            .foregroundColor(BotanicalTheme.primaryDark)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(BotanicalTheme.primarySoft)
                            .clipShape(Capsule())
                    }

                    Spacer(minLength: 4)

                    Image(systemName: showStrategyDetails ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.textHint)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showStrategyDetails {
                LazyVGrid(columns: gridColumns, spacing: 8) {
                    ForEach(data.strategyStats) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                Image(systemName: item.strategy.iconName)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(item.chosenCount > 0 ? BotanicalTheme.primaryDark : BotanicalTheme.textHint)
                                Text(item.strategy.title)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(item.chosenCount > 0 ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.84)
                            }

                            Text(item.chosenCount > 0 ? "选用 \(item.chosenCount) 次" : "暂未选用")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(item.chosenCount > 0 ? BotanicalTheme.textPrimary : BotanicalTheme.textHint)

                            if item.chosenCount > 0 && item.recordedAfterCount > 0 {
                                Text("\(item.recordedAfterCount) 次回访 · \(item.improvedCount) 次转轻")
                                    .font(.system(size: 11, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundColor(item.improvedCount > 0 ? BotanicalTheme.primaryDark : BotanicalTheme.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            item.chosenCount > 0
                                ? BotanicalTheme.primarySoft.opacity(0.45)
                                : BotanicalTheme.surfaceMuted.opacity(0.45)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: - 9. 本周期情绪手记默认折叠区（默认仅展近 3 条，可展开全部）

    private func periodJournalsFoldSection(journals: [MoodReliefJournalEntry]) -> some View {
        let visibleJournals = showAllPeriodJournals ? journals : Array(journals.prefix(3))
        let hiddenCount = max(0, journals.count - 3)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("近期情绪手记")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)

                Text("\(journals.count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())

                Spacer(minLength: 4)

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    appState.openMoodJournalHistory()
                } label: {
                    HStack(spacing: 2) {
                        Text("全部手记")
                            .font(.system(size: 11.5, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 6) {
                ForEach(visibleJournals) { journal in
                    dayJournalSummaryRow(journal, showDate: true)
                }
            }

            if hiddenCount > 0 {
                Button {
                    SensoryFeedbackService.shared.selection()
                    if reduceMotion {
                        showAllPeriodJournals.toggle()
                    } else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            showAllPeriodJournals.toggle()
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(showAllPeriodJournals ? "收起多余手记" : "展开全部（还有 \(hiddenCount) 条）")
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                        Image(systemName: showAllPeriodJournals ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .background(BotanicalTheme.surfaceMuted.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - 10. 低落日温柔照顾印章总结条

    private func warmSelfCareFooter(data: MoodAnalyticsSnapshot) -> some View {
        let iconName: String
        let iconColor: Color
        let message: String

        if data.lowMoodSelfCareSealCount > 0 {
            iconName = "checkmark.seal.fill"
            iconColor = BotanicalTheme.primaryDark
            message = "阴雨天也好好照顾了自己 \(data.lowMoodSelfCareSealCount) 次（覆盖 \(data.lowMoodDaysCount) 个低落/薄雾日里的真实微步）"
        } else if data.lowMoodDaysCount > 0 {
            iconName = "heart.fill"
            iconColor = BotanicalTheme.goldInk
            message = "这期间有 \(data.lowMoodDaysCount) 天情绪有点沉或起雾，先停下来休息、不催促自己，本身就是很好的照顾。"
        } else {
            iconName = "leaf.fill"
            iconColor = BotanicalTheme.primary
            message = "\(data.period.title)没有记录到阴雨低落天气，顺着此刻的步调轻松走就好。"
        }

        return HStack(alignment: .top, spacing: 8) {
            Image(systemName: iconName)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(iconColor)
                .padding(.top, 1.5)

            Text(message)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundColor(BotanicalTheme.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BotanicalTheme.warmBg)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(BotanicalTheme.warmBorder, lineWidth: 0.8)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - 6 态颜色映射（含 .joyful 暖琥珀金 #E5A94C）

    private func weatherFillColor(for checkIn: SmartEmotionCheckIn) -> Color {
        switch checkIn {
        case .joyful: return Color(hex: 0xE5A94C).opacity(0.16)
        case .calm: return BotanicalTheme.primarySoft
        case .tense: return BotanicalTheme.signalSoft
        case .anxious: return Color(hex: 0x7A8EA8).opacity(0.16)
        case .sad: return BotanicalTheme.info.opacity(0.16)
        case .tired: return BotanicalTheme.surfaceMuted
        }
    }

    private func weatherAccentColor(for checkIn: SmartEmotionCheckIn) -> Color {
        switch checkIn {
        case .joyful: return Color(hex: 0xE5A94C)
        case .calm: return BotanicalTheme.primary
        case .tense: return BotanicalTheme.signal
        case .anxious: return Color(hex: 0x7A8EA8)
        case .sad: return BotanicalTheme.info
        case .tired: return BotanicalTheme.textSecondary
        }
    }

    private func weatherBarGradient(for checkIn: SmartEmotionCheckIn) -> LinearGradient {
        let base = weatherAccentColor(for: checkIn)
        return LinearGradient(
            colors: [base.opacity(0.62), base],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}
