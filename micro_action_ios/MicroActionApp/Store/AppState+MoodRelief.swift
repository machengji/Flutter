import Foundation

extension AppState {
    // MARK: - 情绪手记路由

    /// 打开坏心情情绪手记弹窗（不传情绪时按当前真实观察状态作展示初值，绝不伪造后台信号）
    func openMoodReliefSheet(for emotion: SmartEmotionCheckIn? = nil) {
        let resolved: SmartEmotionCheckIn
        if let emotion {
            resolved = emotion
        } else if let careEmotion = activeEmotionWeatherCare {
            resolved = careEmotion
        } else if let activeManual = activeManualSmartCheckIn {
            resolved = activeManual
        } else {
            switch smartNowAssessment.mood {
            case .calm: resolved = .calm
            case .tense: resolved = .tense
            case .sad: resolved = .sad
            case .tired: resolved = .tired
            case .overloaded: resolved = .anxious
            }
        }
        pendingMoodReliefEmotion = resolved
        shouldPresentMoodReliefSheet = true
    }

    /// 打开私密情绪手记历史页
    func openMoodJournalHistory() {
        shouldPresentMoodJournalHistory = true
    }

    // MARK: - 手记增删查清

    func moodJournalEntries(forDayKey dayKey: String) -> [MoodReliefJournalEntry] {
        moodJournalEntries.filter { $0.dayKey == dayKey }
    }

    func markMoodJournalBrightened(
        id: String,
        afterMood: SmartEmotionCheckIn = .calm,
        now: Date = Date()
    ) {
        guard let idx = moodJournalEntries.firstIndex(where: { $0.id == id }) else { return }
        moodJournalEntries[idx].afterMood = afterMood
        moodJournalEntries[idx].afterUpdatedAtMs = Int64(now.timeIntervalSince1970 * 1000)
        moodJournalStore.save(moodJournalEntries)
    }

    func deleteMoodJournalEntry(id: String) {
        let countBefore = moodJournalEntries.count
        moodJournalEntries.removeAll { $0.id == id }
        if moodJournalEntries.count != countBefore {
            moodJournalStore.save(moodJournalEntries)
        }
    }

    func clearAllMoodJournalEntries() {
        moodJournalEntries = []
        moodJournalStore.clear()
        aiMoodReliefInFlightTask?.cancel()
        aiMoodReliefInFlightTask = nil
        aiMoodReliefInFlightKey = nil
        aiMoodReliefMemoryCache.removeAll()
    }

    // MARK: - 情绪手记 1 步直存好心情与福格 4 招核心提交（严格零兜底）

    /// 正向情绪（晴空暖阳 / 晴朗微风）1 步直存好心情手记
    @discardableResult
    func savePositiveMoodJournal(
        emotion: SmartEmotionCheckIn,
        reasonTags: [MoodReasonTag] = [],
        noteText: String = "",
        celebrationCue: String? = nil,
        linkedAssetKind: MoodLinkedAssetKind = .recordOnly,
        now: Date = Date()
    ) -> MoodReliefJournalEntry {
        let safeKind: MoodLinkedAssetKind = (linkedAssetKind == .celebrationOnly) ? .celebrationOnly : .recordOnly
        let result = commitMoodFoggRelief(
            emotion: emotion,
            reasonTags: reasonTags,
            reasonText: noteText,
            strategy: safeKind == .celebrationOnly ? .gentleRest : nil,
            celebrationCue: celebrationCue,
            recordOnly: safeKind == .recordOnly,
            now: now
        )
        return result.entry
    }

    @discardableResult
    func commitMoodFoggRelief(
        emotion: SmartEmotionCheckIn,
        reasonTags: [MoodReasonTag],
        reasonText: String,
        strategy: MoodFoggStrategy?,
        anchorCue: String? = nil,
        tinyAction: String? = nil,
        celebrationCue: String? = nil,
        aiResult: AiMoodFoggReliefResult? = nil,
        targetPlanId: String? = nil,
        completeImmediately: Bool = false,
        switchToLowEnergy: Bool = false,
        recordOnly: Bool = false,
        now: Date = Date()
    ) -> (entry: MoodReliefJournalEntry, feedbackHint: String?) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let dayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)

        let cleanReasonText = reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAnchor: String? = {
            let trimmed = anchorCue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? nil : trimmed
        }()
        let normalizedAction: String? = {
            let trimmed = tinyAction?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? nil : trimmed
        }()
        let normalizedCelebration: String? = {
            let trimmed = celebrationCue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? nil : trimmed
        }()

        let primaryReasonLabel: String? = {
            if let firstTag = reasonTags.first {
                return firstTag.title
            }
            if !cleanReasonText.isEmpty {
                return String(cleanReasonText.prefix(12))
            }
            return nil
        }()
        let contextLabel = primaryReasonLabel.map { "\(emotion.shortTitle)·\($0)" } ?? emotion.shortTitle

        var resolvedStrategy: MoodFoggStrategy? = recordOnly ? nil : strategy
        var linkedAssetKind: MoodLinkedAssetKind = .recordOnly
        var linkedAssetId: String? = nil
        var feedbackHint: String? = nil
        var celebrationTitle: String = normalizedCelebration ?? {
            if emotion == .joyful { return "留住此刻的晴空暖阳" }
            if emotion == .calm { return "记下此刻的晴朗微风" }
            return "允许自己如实感受此刻"
        }()

        if let activeStrategy = resolvedStrategy {
            switch activeStrategy {
            case .pearlHabit:
                if let cue = normalizedAnchor, let step = normalizedAction {
                    let pearlName = String(step.prefix(20))
                    if let created = addPearlAnchor(
                        name: pearlName,
                        emotionTag: contextLabel,
                        lifeCueAction: cue,
                        calmActionStep: step,
                        createHabit: true,
                        celebrationCue: normalizedCelebration
                    ) {
                        linkedAssetKind = .pearlAnchor
                        linkedAssetId = created.anchor.id
                        celebrationTitle = normalizedCelebration ?? "把「\(cue)」酿成一颗静心珍珠"
                    } else {
                        resolvedStrategy = nil
                        linkedAssetKind = .recordOnly
                        feedbackHint = "触发时机或微步无效，已保存此刻心情手记"
                    }
                } else {
                    resolvedStrategy = nil
                    linkedAssetKind = .recordOnly
                    feedbackHint = "触发时机或微步为空，已为你仅保存此刻心情手记"
                }

            case .tinyMicroStep:
                if let step = normalizedAction {
                    if completeImmediately {
                        linkedAssetKind = .immediateMicroStepDone
                        linkedAssetId = nil
                        celebrationTitle = normalizedCelebration ?? step
                    } else if let pid = targetPlanId?.trimmingCharacters(in: .whitespacesAndNewlines),
                              !pid.isEmpty {
                        if let sub = addSubPlan(parentId: pid, name: step) {
                            linkedAssetKind = .subPlan
                            linkedAssetId = sub.id
                            celebrationTitle = normalizedCelebration ?? "拆出 30 秒微步「\(step)」"
                        } else {
                            resolvedStrategy = nil
                            linkedAssetKind = .recordOnly
                            feedbackHint = "目标愿望不存在，已保存此刻心情手记"
                        }
                    } else {
                        let hasDeskSlot = todayDeskPlans.count < todayDeskCapacity
                        let deskKey = hasDeskSlot ? todayDayKey(now: now) : nil
                        if !hasDeskSlot {
                            feedbackHint = "今日小木盘已满，已放进愿望池随时可做"
                        }
                        if let plan = addPlan(
                            name: step,
                            isEasyToHandle: true,
                            deskDateKey: deskKey,
                            dewdropSize: .light,
                            originSpark: "源自情绪手记（\(contextLabel)）"
                        ) {
                            linkedAssetKind = .plan
                            linkedAssetId = plan.id
                            celebrationTitle = normalizedCelebration ?? "种下轻步愿望「\(step)」"
                        } else {
                            resolvedStrategy = nil
                            linkedAssetKind = .recordOnly
                            feedbackHint = "微步内容无效，已保存此刻心情手记"
                        }
                    }
                } else {
                    resolvedStrategy = nil
                    linkedAssetKind = .recordOnly
                    feedbackHint = "未填写微步内容，已保存此刻心情手记"
                }

            case .untanglePrompt:
                if let step = normalizedAction {
                    let triggerPrompt = normalizedAnchor ?? ""
                    if let knot = addOldKnot(
                        knotTitle: contextLabel,
                        triggerPrompt: triggerPrompt,
                        strategy: .removePrompt,
                        actionPlan: step
                    ) {
                        linkedAssetKind = .oldKnot
                        linkedAssetId = knot.id
                        if let normalizedCelebration {
                            celebrationTitle = normalizedCelebration
                        } else if !triggerPrompt.isEmpty {
                            celebrationTitle = "隔开烦心诱因「\(triggerPrompt)」"
                        } else {
                            celebrationTitle = "隔开烦心诱因「\(step)」"
                        }
                    } else {
                        resolvedStrategy = nil
                        linkedAssetKind = .recordOnly
                        feedbackHint = "隔离行动无效，已保存此刻心情手记"
                    }
                } else {
                    resolvedStrategy = nil
                    linkedAssetKind = .recordOnly
                    feedbackHint = "未填写隔离行动，已保存此刻心情手记"
                }

            case .gentleRest:
                if switchToLowEnergy && !emotion.isPositive {
                    setDailyEnergyLevel(.low)
                }
                linkedAssetKind = .celebrationOnly
                linkedAssetId = nil
                celebrationTitle = normalizedCelebration ?? (emotion.isPositive ? "好好收藏这份好心情" : "低电量先安顿好自己")
            }
        }

        // 若当日尚无对应情绪信号，或情绪相对当日最后一次记录发生变化，静默写入信号刷新天气轨迹（不重复弹窗）
        syncMoodSignalIfChangedForJournal(emotion: emotion, dayKey: dayKey, nowMs: nowMs)

        if !recordOnly && linkedAssetKind != .recordOnly {
            pendingMoodReliefCelebration = (emotion: emotion, title: celebrationTitle)
        }

        let entry = MoodReliefJournalEntry(
            createdAtMs: nowMs,
            dayKey: dayKey,
            emotion: emotion,
            reasonTags: reasonTags,
            reasonText: cleanReasonText,
            chosenStrategy: resolvedStrategy,
            anchorCue: normalizedAnchor,
            tinyAction: normalizedAction,
            celebrationCue: normalizedCelebration,
            aiResult: aiResult,
            linkedAssetKind: linkedAssetKind,
            linkedAssetId: linkedAssetId
        )

        moodJournalEntries.insert(entry, at: 0)
        if moodJournalEntries.count > 500 {
            moodJournalEntries = Array(moodJournalEntries.prefix(500))
        }
        moodJournalStore.save(moodJournalEntries)
        return (entry, feedbackHint)
    }

    private func syncMoodSignalIfChangedForJournal(
        emotion: SmartEmotionCheckIn,
        dayKey: String,
        nowMs: Int64
    ) {
        func resolveCheckIn(from signal: SmartNowSignal) -> SmartEmotionCheckIn? {
            switch signal.kind {
            case .manualJoyful: return .joyful
            case .manualCalm: return .calm
            case .manualTired: return .tired
            case .manualSad: return .sad
            case .manualTense:
                return signal.note == SmartEmotionCheckIn.anxious.shortTitle ? .anxious : .tense
            default:
                return nil
            }
        }

        let latestTodayEmotion = smartSignals
            .enumerated()
            .filter { GentleCompanionEngine.formatLocalDayKey($0.element.timestampMs) == dayKey }
            .compactMap { idx, sig -> (index: Int, ts: Int64, checkIn: SmartEmotionCheckIn)? in
                guard let checkIn = resolveCheckIn(from: sig) else { return nil }
                return (idx, sig.timestampMs, checkIn)
            }
            .max { lhs, rhs in
                if lhs.ts != rhs.ts { return lhs.ts < rhs.ts }
                return lhs.index < rhs.index
            }?
            .checkIn

        guard latestTodayEmotion != emotion else { return }

        switch emotion {
        case .joyful:
            let untilMs = nowMs + SmartNowStore.calmOverrideDurationMs
            calmOverrideUntilMs = untilMs
            SmartNowStore.saveCalmOverrideUntilMs(untilMs, to: defaults)
            smartRecord(.manualJoyful, nowMs: nowMs)
        case .calm:
            let untilMs = nowMs + SmartNowStore.calmOverrideDurationMs
            calmOverrideUntilMs = untilMs
            SmartNowStore.saveCalmOverrideUntilMs(untilMs, to: defaults)
            smartRecord(.manualCalm, nowMs: nowMs)
        case .tense, .anxious:
            calmOverrideUntilMs = nil
            SmartNowStore.saveCalmOverrideUntilMs(nil, to: defaults)
            smartRecord(.manualTense, note: emotion.shortTitle, nowMs: nowMs)
        case .sad:
            calmOverrideUntilMs = nil
            SmartNowStore.saveCalmOverrideUntilMs(nil, to: defaults)
            smartRecord(.manualSad, nowMs: nowMs)
        case .tired:
            calmOverrideUntilMs = nil
            SmartNowStore.saveCalmOverrideUntilMs(nil, to: defaults)
            smartRecord(.manualTired, nowMs: nowMs)
        }
        smartRebuildAndReschedule(nowMs: nowMs)
    }

    /// 将当前情绪手记上下文转交小圆雀倾诉弹窗
    func handoffMoodReliefToBirdVenting(
        emotion: SmartEmotionCheckIn,
        reasonTags: [MoodReasonTag],
        reasonText: String
    ) {
        let tagTitles = reasonTags.map(\.title)
        let cleanText = reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
        var parts: [String] = []
        if !tagTitles.isEmpty {
            parts.append(tagTitles.joined(separator: "、"))
        }
        if !cleanText.isEmpty {
            parts.append(cleanText)
        }
        if parts.isEmpty {
            pendingBirdVentingDraft = emotion.isPositive
                ? "【\(emotion.shortTitle)】现在心情挺舒展，想和你分享一下"
                : "【\(emotion.shortTitle)】现在心里有点沉，想停下来和你说说"
        } else {
            pendingBirdVentingDraft = emotion.isPositive
                ? "【\(emotion.shortTitle)】\(parts.joined(separator: "，"))，想和你说说这份好心情"
                : "【\(emotion.shortTitle)】\(parts.joined(separator: "，"))，想停一下和你说说"
        }
        shouldPresentBirdVenting = true
    }
}
