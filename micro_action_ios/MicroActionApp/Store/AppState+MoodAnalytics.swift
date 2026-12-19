import Foundation

// MARK: - 情绪气象站本机真实统计引擎（100% 源自 smartSignals / moodJournalEntries / shineRecords，零兜底）

extension AppState {
    private struct MoodTimelineEvent {
        let timestampMs: Int64
        let orderIndex: Int
        let dayKey: String
        let emotion: SmartEmotionCheckIn
        let isFromSignal: Bool
    }

    /// 汇总指定观测周期内的真实情绪气象快照（严格零兜底、绝不伪造任何缺省数据）
    func moodAnalyticsSnapshot(for period: MoodAnalyticsPeriod, now: Date = Date()) -> MoodAnalyticsSnapshot {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: now)
        let startDay = cal.date(byAdding: .day, value: -(period.dayCount - 1), to: todayStart) ?? todayStart
        let startMs = Int64(startDay.timeIntervalSince1970 * 1000)
        let endMs = Int64(now.timeIntervalSince1970 * 1000)

        // 1. 生成周期内连续每日骨架（从旧到新）
        var dayMetaList: [(date: Date, dayKey: String)] = []
        dayMetaList.reserveCapacity(period.dayCount)
        for offset in 0..<period.dayCount {
            let dayDate = cal.date(byAdding: .day, value: offset, to: startDay) ?? startDay
            let noonDate = cal.date(bySettingHour: 12, minute: 0, second: 0, of: dayDate) ?? dayDate
            let noonMs = Int64(noonDate.timeIntervalSince1970 * 1000)
            let dayKey = GentleCompanionEngine.formatLocalDayKey(noonMs)
            dayMetaList.append((dayDate, dayKey))
        }
        let periodDayKeySet = Set(dayMetaList.map(\.dayKey))

        // 2. 提取周期内手选天气信号（smartSignals）
        var signalEvents: [MoodTimelineEvent] = []
        for (idx, signal) in smartSignals.enumerated() {
            guard signal.timestampMs >= startMs && signal.timestampMs <= endMs else { continue }
            guard let emotion = Self.resolveManualCheckIn(from: signal) else { continue }
            let dayKey = GentleCompanionEngine.formatLocalDayKey(signal.timestampMs)
            guard periodDayKeySet.contains(dayKey) else { continue }
            signalEvents.append(
                MoodTimelineEvent(
                    timestampMs: signal.timestampMs,
                    orderIndex: idx,
                    dayKey: dayKey,
                    emotion: emotion,
                    isFromSignal: true
                )
            )
        }

        // 3. 提取周期内加密情绪手记，并与 60 秒内同情绪手选信号去重合并
        let periodJournals = moodJournalEntries.filter { entry in
            entry.createdAtMs >= startMs
                && entry.createdAtMs <= endMs
                && periodDayKeySet.contains(entry.dayKey)
        }

        var mergedMoodEvents = signalEvents
        var transitionEvents = signalEvents
        var nextVirtualOrder = smartSignals.count

        for journal in periodJournals {
            let hasNearbyDuplicateSignal = signalEvents.contains { ev in
                ev.dayKey == journal.dayKey
                    && ev.emotion == journal.emotion
                    && abs(ev.timestampMs - journal.createdAtMs) <= 60_000
            }
            if !hasNearbyDuplicateSignal {
                let event = MoodTimelineEvent(
                    timestampMs: journal.createdAtMs,
                    orderIndex: nextVirtualOrder,
                    dayKey: journal.dayKey,
                    emotion: journal.emotion,
                    isFromSignal: false
                )
                mergedMoodEvents.append(event)
                transitionEvents.append(event)
                nextVirtualOrder += 1
            }

            if let afterMood = journal.afterMood {
                let afterMs = journal.afterUpdatedAtMs ?? journal.createdAtMs
                if afterMs >= startMs && afterMs <= endMs {
                    let afterDayKey = GentleCompanionEngine.formatLocalDayKey(afterMs)
                    let hasNearbyAfterSignal = signalEvents.contains { ev in
                        ev.dayKey == afterDayKey
                            && ev.emotion == afterMood
                            && abs(ev.timestampMs - afterMs) <= 60_000
                    }
                    if !hasNearbyAfterSignal {
                        transitionEvents.append(
                            MoodTimelineEvent(
                                timestampMs: afterMs,
                                orderIndex: nextVirtualOrder,
                                dayKey: afterDayKey,
                                emotion: afterMood,
                                isFromSignal: false
                            )
                        )
                        nextVirtualOrder += 1
                    }
                }
            }
        }

        mergedMoodEvents.sort { lhs, rhs in
            if lhs.timestampMs != rhs.timestampMs { return lhs.timestampMs < rhs.timestampMs }
            return lhs.orderIndex < rhs.orderIndex
        }
        transitionEvents.sort { lhs, rhs in
            if lhs.timestampMs != rhs.timestampMs { return lhs.timestampMs < rhs.timestampMs }
            return lhs.orderIndex < rhs.orderIndex
        }

        // 4. 统计每日 shineRecords 真实印章数
        var shineCountByDayKey: [String: Int] = [:]
        for record in shineRecords {
            guard record.timestamp >= startMs && record.timestamp <= endMs else { continue }
            let dayKey = GentleCompanionEngine.formatLocalDayKey(record.timestamp)
            guard periodDayKeySet.contains(dayKey) else { continue }
            shineCountByDayKey[dayKey, default: 0] += 1
        }

        // 5. 按日分组并组装每日真实天气轨迹
        let eventsByDay = Dictionary(grouping: mergedMoodEvents, by: \.dayKey)
        let journalsByDay = Dictionary(grouping: periodJournals, by: \.dayKey)

        var dailyPoints: [MoodDailyWeatherPoint] = []
        dailyPoints.reserveCapacity(dayMetaList.count)
        var recordedDaysCount = 0
        var lowMoodSelfCareSealCount = 0
        var lowMoodDaysCount = 0

        for meta in dayMetaList {
            let dayEvents = eventsByDay[meta.dayKey] ?? []
            let dayJournals = (journalsByDay[meta.dayKey] ?? []).sorted { $0.createdAtMs > $1.createdAtMs }
            let signalCount = dayEvents.filter(\.isFromSignal).count
            let shineCount = shineCountByDayKey[meta.dayKey] ?? 0
            let latestEmotion = dayEvents.last?.emotion

            if latestEmotion != nil || !dayJournals.isEmpty {
                recordedDaysCount += 1
            }

            let hasLowCareMood = dayEvents.contains { $0.emotion.isLowCareMood }
                || dayJournals.contains { $0.emotion.isLowCareMood }
            if hasLowCareMood {
                lowMoodDaysCount += 1
                if shineCount > 0 {
                    lowMoodSelfCareSealCount += shineCount
                }
            }

            dailyPoints.append(
                MoodDailyWeatherPoint(
                    id: meta.dayKey,
                    date: meta.date,
                    dayKey: meta.dayKey,
                    latestEmotion: latestEmotion,
                    signalCheckInCount: signalCount,
                    journalCount: dayJournals.count,
                    totalCheckInCount: dayEvents.count,
                    shineSealCount: shineCount,
                    journals: dayJournals
                )
            )
        }

        // 6. 统计 5 态情绪分布与主导天气
        var emotionCounts: [SmartEmotionCheckIn: Int] = [:]
        var emotionLatestTimestamp: [SmartEmotionCheckIn: Int64] = [:]
        for event in mergedMoodEvents {
            emotionCounts[event.emotion, default: 0] += 1
            emotionLatestTimestamp[event.emotion] = event.timestampMs
        }
        let totalEmotionCount = mergedMoodEvents.count

        let distributions: [MoodDistributionEntry] = SmartEmotionCheckIn.analyticsOrderedCases.map { emotion in
            let count = emotionCounts[emotion] ?? 0
            let ratio = totalEmotionCount > 0 ? Double(count) / Double(totalEmotionCount) : 0.0
            return MoodDistributionEntry(
                id: emotion.rawValue,
                emotion: emotion,
                count: count,
                ratio: ratio,
                percentage: totalEmotionCount > 0 ? Int(round(ratio * 100.0)) : 0
            )
        }

        let dominantEmotion: SmartEmotionCheckIn? = {
            guard totalEmotionCount > 0 else { return nil }
            return distributions
                .filter { $0.count > 0 }
                .max { lhs, rhs in
                    if lhs.count != rhs.count { return lhs.count < rhs.count }
                    let lTs = emotionLatestTimestamp[lhs.emotion] ?? 0
                    let rTs = emotionLatestTimestamp[rhs.emotion] ?? 0
                    return lTs < rTs
                }?
                .emotion
        }()

        // 7. 计算近周期「阵雨/阴云/起风 -> 转晴（含晴空暖阳与晴朗微风）」真实次数
        var rainToSunTransitions = 0
        var hasPendingUneasy = false
        for event in transitionEvents {
            if event.emotion.isPositive {
                if hasPendingUneasy {
                    rainToSunTransitions += 1
                    hasPendingUneasy = false
                }
            } else {
                hasPendingUneasy = true
            }
        }

        // 8. 统计高频情绪原因 Top 6 及正/负向分别分布（100% 源自 moodJournalEntries.reasonTags）
        var reasonCounts: [MoodReasonTag: Int] = [:]
        for journal in periodJournals {
            for tag in Set(journal.reasonTags) {
                reasonCounts[tag, default: 0] += 1
            }
        }
        let tagOrder = Dictionary(uniqueKeysWithValues: MoodReasonTag.allCases.enumerated().map { ($1, $0) })

        func buildReasonEntries(from filtered: [(key: MoodReasonTag, value: Int)], total: Int) -> [MoodReasonStatEntry] {
            filtered
                .sorted { lhs, rhs in
                    if lhs.value != rhs.value { return lhs.value > rhs.value }
                    return (tagOrder[lhs.key] ?? 0) < (tagOrder[rhs.key] ?? 0)
                }
                .prefix(6)
                .map { tag, count in
                    let ratio = total > 0 ? Double(count) / Double(total) : 0.0
                    return MoodReasonStatEntry(
                        id: tag.rawValue,
                        tag: tag,
                        count: count,
                        ratio: ratio,
                        percentage: total > 0 ? Int(round(ratio * 100.0)) : 0
                    )
                }
        }

        let positiveCounts = reasonCounts.filter { $0.key.isPositive && $0.value > 0 }
        let negativeCounts = reasonCounts.filter { !$0.key.isPositive && $0.value > 0 }
        let allActiveCounts = reasonCounts.filter { $0.value > 0 }

        let totalReasonMentions = allActiveCounts.values.reduce(0, +)
        let totalPositiveReasonMentions = positiveCounts.values.reduce(0, +)
        let totalNegativeReasonMentions = negativeCounts.values.reduce(0, +)

        let topReasons = buildReasonEntries(from: Array(allActiveCounts), total: totalReasonMentions)
        let positiveReasons = buildReasonEntries(from: Array(positiveCounts), total: totalPositiveReasonMentions)
        let negativeReasons = buildReasonEntries(from: Array(negativeCounts), total: totalNegativeReasonMentions)

        // 9. 统计福格 4 招化解真实选用与转轻量/转好次数
        var strategyChosenCounts: [MoodFoggStrategy: Int] = [:]
        var strategyAfterCounts: [MoodFoggStrategy: Int] = [:]
        var strategyImprovedCounts: [MoodFoggStrategy: Int] = [:]

        for journal in periodJournals {
            guard let strategy = journal.chosenStrategy else { continue }
            strategyChosenCounts[strategy, default: 0] += 1
            if let afterMood = journal.afterMood {
                strategyAfterCounts[strategy, default: 0] += 1
                if afterMood.analyticsHeavinessRank < journal.emotion.analyticsHeavinessRank {
                    strategyImprovedCounts[strategy, default: 0] += 1
                }
            }
        }

        let strategyStats: [MoodStrategyStatEntry] = MoodFoggStrategy.allCases.map { strategy in
            MoodStrategyStatEntry(
                id: strategy.rawValue,
                strategy: strategy,
                chosenCount: strategyChosenCounts[strategy] ?? 0,
                recordedAfterCount: strategyAfterCounts[strategy] ?? 0,
                improvedCount: strategyImprovedCounts[strategy] ?? 0
            )
        }
        let totalStrategyChosenCount = strategyStats.reduce(0) { $0 + $1.chosenCount }
        let totalStrategyImprovedCount = strategyStats.reduce(0) { $0 + $1.improvedCount }

        return MoodAnalyticsSnapshot(
            period: period,
            startDate: startDay,
            endDate: now,
            dailyPoints: dailyPoints,
            recordedDaysCount: recordedDaysCount,
            totalEmotionCount: totalEmotionCount,
            distributions: distributions,
            dominantEmotion: dominantEmotion,
            rainToSunTransitions: rainToSunTransitions,
            topReasons: topReasons,
            positiveReasons: positiveReasons,
            negativeReasons: negativeReasons,
            totalReasonMentions: totalReasonMentions,
            totalPositiveReasonMentions: totalPositiveReasonMentions,
            totalNegativeReasonMentions: totalNegativeReasonMentions,
            strategyStats: strategyStats,
            totalStrategyChosenCount: totalStrategyChosenCount,
            totalStrategyImprovedCount: totalStrategyImprovedCount,
            lowMoodSelfCareSealCount: lowMoodSelfCareSealCount,
            lowMoodDaysCount: lowMoodDaysCount,
            journalCountInPeriod: periodJournals.count,
            totalJournalCountAllTime: moodJournalEntries.count
        )
    }

    private static func resolveManualCheckIn(from signal: SmartNowSignal) -> SmartEmotionCheckIn? {
        switch signal.kind {
        case .manualJoyful:
            return .joyful
        case .manualCalm:
            return .calm
        case .manualTense:
            return signal.note == SmartEmotionCheckIn.anxious.shortTitle ? .anxious : .tense
        case .manualTired:
            return .tired
        case .manualSad:
            return .sad
        default:
            return nil
        }
    }
}
