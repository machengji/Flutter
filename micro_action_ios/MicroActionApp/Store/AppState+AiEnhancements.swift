import Foundation

// MARK: - Build 20：全链路零兜底 AI 增强引擎（TTL 持久化缓存 + 指纹单飞去重 + 严格白名单校验）

extension AppState {
    private static let aiNowRerankCacheKey = "micro_ai_now_rerank_cache_v1"
    private static let aiTomorrowPickCacheKey = "micro_ai_tomorrow_pick_cache_v1"
    private static let aiTroubleshootCacheKey = "micro_ai_troubleshoot_cache_v1"
    private static let aiGoodnightCareCacheKey = "micro_ai_goodnight_care_cache_v1"
    private static let aiEmotionWhisperCacheKey = "micro_ai_emotion_whisper_cache_v1"
    private static let aiAutoBirdPeriodsKey = "micro_ai_auto_bird_periods_v1"

    private static let aiNowRerankTtlMs: Int64 = 30 * 60 * 1000
    private static let aiTomorrowPickTtlMs: Int64 = 6 * 60 * 60 * 1000
    private static let aiTroubleshootTtlMs: Int64 = 7 * 24 * 60 * 60 * 1000
    private static let aiEmotionWhisperTtlMs: Int64 = 30 * 60 * 1000
    private static let maxTroubleshootCacheCount = 40

    private struct CachedAiNowRerank: Codable {
        let fingerprint: String
        let items: [AiNowRerankItem]
        let ts: Int64
    }

    private struct CachedAiTomorrowPick: Codable {
        let fingerprint: String
        let result: AiTomorrowPickResult
        let ts: Int64
    }

    private struct CachedAiTroubleshootEntry: Codable {
        let fingerprint: String
        let result: AiTroubleshootStepsResult
        let ts: Int64
    }

    private struct CachedAiGoodnightCare: Codable {
        let dayKey: String
        let dayPhase: String?
        let fingerprint: String
        let result: AiGoodnightCareResult
        let ts: Int64
    }

    private struct CachedAiEmotionWhisper: Codable {
        let requestKey: String
        let text: String
        let ts: Int64
    }

    /// 唯一有效开关：必须已配置真实 API Key 且用户未关闭智能增强
    var isAiSmartEnhancementActive: Bool {
        isAiApiConfigured && aiSmartEnhancementEnabled
    }

    private var isUiSnapshotNetworkBlocked: Bool {
        #if DEBUG
        if UISnapshotLaunchConfig.isEnabled {
            return true
        }
        #endif
        return ProcessInfo.processInfo.arguments.contains("-ui-snapshot")
    }

    /// 切换智能增强总开关：关闭时立即取消在途请求并清空 AI 增强槽位（保留纯本地主路径）
    func setAiSmartEnhancementEnabled(_ enabled: Bool) {
        aiSmartEnhancementEnabled = enabled
        if !enabled {
            cancelAndResetAiEnhancements()
        }
    }

    func cancelAndResetAiEnhancements() {
        aiNowInFlightFingerprint = nil
        isLoadingAiNowRerank = false
        aiNowRerankMap = [:]

        aiTomorrowInFlightFingerprint = nil
        isLoadingAiTomorrowPick = false
        aiTomorrowPick = nil
        aiTomorrowError = nil

        aiGoodnightInFlightFingerprint = nil
        isLoadingAiGoodnightCare = false
        aiGoodnightCare = nil

        aiEmotionWhisperInFlightKey = nil
        isLoadingAiEmotionWhisper = false
        aiEmotionWhisper = nil
        aiEmotionWhisperError = nil

        for (_, task) in aiTroubleshootInFlightTasks {
            task.cancel()
        }
        aiTroubleshootInFlightTasks.removeAll()
        aiMoodReliefInFlightTask?.cancel()
        aiMoodReliefInFlightTask = nil
        aiMoodReliefInFlightKey = nil
        aiMoodReliefMemoryCache.removeAll()
        lastAutoBirdRadarPeriodKey = nil

        let instanceId = ObjectIdentifier(self)
        Self.aiBehaviorReviewTasks[instanceId]?.cancel()
        Self.aiBehaviorReviewTasks.removeValue(forKey: instanceId)
        Self.aiBehaviorReviewInFlightIds.remove(instanceId)
        Self.aiBehaviorLastErrorByInstance.removeValue(forKey: instanceId)
        SmartNowStore.saveAiBehaviorVerdict(nil, to: defaults)

        if birdMoodRadar?.source == .aiPerception {
            resetBirdMoodRadarToLocal()
        }
    }

    // MARK: - 1. 行动舞台 AI 轻重排（30 分钟时段桶 + 候选指纹 TTL 缓存，严格白名单 Top 3）

    func refreshAiNowRerankIfNeeded(candidates: [SmartNextAction], now: Date = Date()) {
        guard isAiSmartEnhancementActive else {
            aiNowInFlightFingerprint = nil
            isLoadingAiNowRerank = false
            aiNowRerankMap = [:]
            return
        }
        guard !isUiSnapshotNetworkBlocked else {
            aiNowInFlightFingerprint = nil
            isLoadingAiNowRerank = false
            return
        }

        let realCandidates = candidates.filter { $0.kind != .breathe }
        let candidateSlice = Array(realCandidates.prefix(12))
        guard !candidateSlice.isEmpty else {
            aiNowInFlightFingerprint = nil
            isLoadingAiNowRerank = false
            aiNowRerankMap = [:]
            return
        }

        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let whitelistIds = Set(candidateSlice.map(\.id))
        let bucket = Int64(now.timeIntervalSince1970) / 1800
        let period = DayPeriodEngine.currentPeriod(for: now)
        let periodLabel: String = {
            switch period {
            case .morning: return "晨间"
            case .noon: return "午后"
            case .dusk: return "暮夜"
            }
        }()
        let energyLabel = dailyEnergyLevel.displayName
        let moodLabel = activeManualSmartCheckIn?.shortTitle
            ?? smartCurrentAssessment(nowMs: nowMs).mood.shortLabel

        let candidateFp = candidateSlice.map { action in
            "\(action.id)|\(action.title)|\(action.tinyStep ?? "")|\(action.relevanceScore)"
        }.joined(separator: ";")
        let fingerprint = "\(bucket)|\(moodLabel)|\(energyLabel)|\(candidateFp)"

        if let cached = loadAiNowRerankCache(),
           cached.fingerprint == fingerprint,
           nowMs - cached.ts >= 0,
           nowMs - cached.ts < Self.aiNowRerankTtlMs {
            let validated = buildValidatedNowRerankResult(from: cached.items, whitelistIds: whitelistIds)
            if !validated.map.isEmpty {
                aiNowInFlightFingerprint = nil
                isLoadingAiNowRerank = false
                aiNowRerankMap = validated.map
                return
            }
        }

        if isLoadingAiNowRerank && aiNowInFlightFingerprint == fingerprint {
            return
        }

        aiNowRerankMap = [:]
        aiNowInFlightFingerprint = fingerprint
        isLoadingAiNowRerank = true

        let payloadCandidates: [(id: String, title: String, kindLabel: String, meta: String)] = candidateSlice
            .map { action in
                var metaParts: [String] = []
                if let tiny = action.tinyStep?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !tiny.isEmpty, tiny != action.title {
                    metaParts.append(String(tiny.prefix(16)))
                }
                if let badge = action.reasonBadge?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !badge.isEmpty {
                    metaParts.append(String(badge.prefix(10)))
                }
                if metaParts.isEmpty {
                    let ctx = action.contextLine.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !ctx.isEmpty {
                        metaParts.append(String(ctx.prefix(16)))
                    }
                }
                return (
                    id: action.id,
                    title: action.title,
                    kindLabel: action.kind.actionLabel,
                    meta: metaParts.joined(separator: "·")
                )
            }

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.aiNowInFlightFingerprint == fingerprint {
                    self.isLoadingAiNowRerank = false
                    self.aiNowInFlightFingerprint = nil
                }
            }
            do {
                let items = try await self.deepSeek.rerankNowActions(
                    candidates: payloadCandidates,
                    moodLabel: moodLabel,
                    energyLabel: energyLabel,
                    periodLabel: periodLabel
                )
                guard self.aiNowInFlightFingerprint == fingerprint,
                      self.isAiSmartEnhancementActive else {
                    return
                }
                let validated = self.buildValidatedNowRerankResult(from: items, whitelistIds: whitelistIds)
                guard !validated.map.isEmpty else {
                    // 越界或空结果全部丢弃，严禁填充本地伪造项
                    self.aiNowRerankMap = [:]
                    return
                }
                self.aiNowRerankMap = validated.map
                self.saveAiNowRerankCache(
                    CachedAiNowRerank(
                        fingerprint: fingerprint,
                        items: validated.orderedItems,
                        ts: Int64(Date().timeIntervalSince1970 * 1000)
                    )
                )
            } catch {
                guard self.aiNowInFlightFingerprint == fingerprint else { return }
                // 静默保留本地规则排序，绝不造假填入 aiNowRerankMap
                self.aiNowRerankMap = [:]
            }
        }
    }

    private func buildValidatedNowRerankResult(
        from items: [AiNowRerankItem],
        whitelistIds: Set<String>
    ) -> (orderedItems: [AiNowRerankItem], map: [String: AiNowRerankItem]) {
        var ordered: [AiNowRerankItem] = []
        var result: [String: AiNowRerankItem] = [:]
        for item in items {
            let cid = item.id.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanReason = item.reason.trimmingCharacters(in: .whitespacesAndNewlines)
            guard whitelistIds.contains(cid),
                  !cleanReason.isEmpty,
                  result[cid] == nil else { continue }
            let cleanStep = item.microStep?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let normalized = AiNowRerankItem(
                id: cid,
                reason: cleanReason,
                microStep: (cleanStep?.isEmpty == false) ? cleanStep : nil
            )
            ordered.append(normalized)
            result[cid] = normalized
            if ordered.count >= 3 { break }
        }
        return (ordered, result)
    }

    private func loadAiNowRerankCache() -> CachedAiNowRerank? {
        guard let data = defaults.data(forKey: Self.aiNowRerankCacheKey) else { return nil }
        return try? JSONDecoder().decode(CachedAiNowRerank.self, from: data)
    }

    private func saveAiNowRerankCache(_ entry: CachedAiNowRerank) {
        if let data = try? JSONEncoder().encode(entry) {
            defaults.set(data, forKey: Self.aiNowRerankCacheKey)
        }
    }

    // MARK: - 2. 明日安排 AI 挑选（严格候选门禁 + 6 小时缓存 + 换一批绕过缓存 + 严格白名单）

    func requestAiTomorrowRecommendation(excludingIds: [String] = [], now: Date = Date()) {
        aiTomorrowError = nil

        guard isAiApiConfigured else {
            aiTomorrowInFlightFingerprint = nil
            isLoadingAiTomorrowPick = false
            aiTomorrowPick = nil
            aiTomorrowError = "尚未配置 AI 接口，请前往「设置」填入个人 API Key"
            return
        }
        guard aiSmartEnhancementEnabled else {
            aiTomorrowInFlightFingerprint = nil
            isLoadingAiTomorrowPick = false
            aiTomorrowPick = nil
            aiTomorrowError = "AI 智能增强已关闭，可在设置中开启"
            return
        }
        guard !isUiSnapshotNetworkBlocked else {
            aiTomorrowInFlightFingerprint = nil
            isLoadingAiTomorrowPick = false
            return
        }

        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let tomorrowKey = tomorrowDayKey(referenceDate: now)
        let excludeSet = Set(excludingIds)
        let capacity = tomorrowDeskCapacity(for: now)

        let eligiblePlans = topLevelOngoingPlans
            .filter { plan in
                isEligibleForTodayDesk(plan)
                    && plan.motivationLevel != .low
                    && plan.deskDateKey != tomorrowKey
                    && (plan.resurfaceAtMs == nil || (plan.resurfaceAtMs ?? 0) <= nowMs)
                    && !excludeSet.contains(plan.id)
            }
            .map { plan in
                (plan: plan, score: tomorrowRecommendScore(for: plan, includeTodayCarryover: true, now: now))
            }
            .sorted { lhs, rhs in
                if lhs.score.totalScore != rhs.score.totalScore {
                    return lhs.score.totalScore > rhs.score.totalScore
                }
                if lhs.plan.createTime != rhs.plan.createTime {
                    return lhs.plan.createTime < rhs.plan.createTime
                }
                return lhs.plan.id < rhs.plan.id
            }

        let candidateSlice = Array(eligiblePlans.prefix(16))
        guard !candidateSlice.isEmpty else {
            aiTomorrowInFlightFingerprint = nil
            isLoadingAiTomorrowPick = false
            aiTomorrowPick = nil
            aiTomorrowError = excludeSet.isEmpty
                ? "暂无已确认起手小步的候选愿望可供推荐"
                : "暂无更多可换的候选愿望"
            return
        }

        let whitelistIds = Set(candidateSlice.map(\.plan.id))
        let poolFp = candidateSlice.map { entry in
            let plan = entry.plan
            return "\(plan.id)|\(plan.name)|\(plan.dueDateMs ?? 0)|\(plan.priorityLevel)|\(plan.motivationLevel.map { String($0.rawValue) } ?? "")|\(plan.deskDateKey ?? "")"
        }.joined(separator: ";")
        let excludeFp = excludeSet.sorted().joined(separator: ",")
        let fingerprint = "\(tomorrowKey)|cap=\(capacity)|ex=\(excludeFp)|\(poolFp)"

        // excludingIds 非空（换一批）时强制绕过旧缓存
        if excludingIds.isEmpty,
           let cached = loadAiTomorrowPickCache(),
           cached.fingerprint == fingerprint,
           nowMs - cached.ts >= 0,
           nowMs - cached.ts < Self.aiTomorrowPickTtlMs,
           let validated = validateTomorrowPickResult(cached.result, whitelistIds: whitelistIds, capacity: capacity) {
            aiTomorrowInFlightFingerprint = nil
            isLoadingAiTomorrowPick = false
            aiTomorrowPick = validated
            aiTomorrowError = nil
            return
        }

        if isLoadingAiTomorrowPick && aiTomorrowInFlightFingerprint == fingerprint {
            return
        }

        aiTomorrowInFlightFingerprint = fingerprint
        isLoadingAiTomorrowPick = true

        let poolPayload: [(id: String, title: String, meta: String)] = candidateSlice.map { entry in
            let plan = entry.plan
            var metaParts = Array(entry.score.reasonBadges.prefix(2))
            if plan.deskDateKey == todayKey {
                metaParts.append("今日未完")
            }
            return (
                id: plan.id,
                title: plan.name,
                meta: metaParts.joined(separator: "·")
            )
        }
        let todayCarryoverCount = candidateSlice.filter { $0.plan.deskDateKey == todayKey }.count
        let energyLabel = dailyEnergyLevel.displayName
        let shouldPersistCache = excludingIds.isEmpty

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.aiTomorrowInFlightFingerprint == fingerprint {
                    self.isLoadingAiTomorrowPick = false
                    self.aiTomorrowInFlightFingerprint = nil
                }
            }
            do {
                let rawResult = try await self.deepSeek.selectTomorrowPlans(
                    pool: poolPayload,
                    capacity: capacity,
                    energyLabel: energyLabel,
                    todayCarryoverCount: todayCarryoverCount
                )
                guard self.aiTomorrowInFlightFingerprint == fingerprint,
                      self.isAiSmartEnhancementActive else {
                    return
                }
                guard let validated = self.validateTomorrowPickResult(
                    rawResult,
                    whitelistIds: whitelistIds,
                    capacity: capacity
                ) else {
                    self.aiTomorrowPick = nil
                    self.aiTomorrowError = "AI 返回的愿望编号不在真实待选池中，已拦截并请重试"
                    return
                }
                self.aiTomorrowPick = validated
                self.aiTomorrowError = nil
                if shouldPersistCache {
                    self.saveAiTomorrowPickCache(
                        CachedAiTomorrowPick(
                            fingerprint: fingerprint,
                            result: validated,
                            ts: Int64(Date().timeIntervalSince1970 * 1000)
                        )
                    )
                }
            } catch {
                guard self.aiTomorrowInFlightFingerprint == fingerprint else { return }
                self.aiTomorrowPick = nil
                self.aiTomorrowError = error.localizedDescription
            }
        }
    }

    private func validateTomorrowPickResult(
        _ result: AiTomorrowPickResult,
        whitelistIds: Set<String>,
        capacity: Int
    ) -> AiTomorrowPickResult? {
        guard capacity > 0 else { return nil }
        let cleanSummary = result.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanSummary.isEmpty else { return nil }

        var seen = Set<String>()
        var validPicks: [AiTomorrowPickItem] = []
        for pick in result.picks {
            let pid = pick.id.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanReason = pick.reason.trimmingCharacters(in: .whitespacesAndNewlines)
            guard whitelistIds.contains(pid),
                  !cleanReason.isEmpty,
                  seen.insert(pid).inserted else { continue }
            validPicks.append(AiTomorrowPickItem(id: pid, reason: cleanReason))
            if validPicks.count >= capacity { break }
        }
        guard !validPicks.isEmpty else { return nil }
        return AiTomorrowPickResult(picks: validPicks, summary: cleanSummary)
    }

    private func loadAiTomorrowPickCache() -> CachedAiTomorrowPick? {
        guard let data = defaults.data(forKey: Self.aiTomorrowPickCacheKey) else { return nil }
        return try? JSONDecoder().decode(CachedAiTomorrowPick.self, from: data)
    }

    private func saveAiTomorrowPickCache(_ entry: CachedAiTomorrowPick) {
        if let data = try? JSONEncoder().encode(entry) {
            defaults.set(data, forKey: Self.aiTomorrowPickCacheKey)
        }
    }

    // MARK: - 3. PAM 卡点排障 AI 建议（7 天持久化缓存最多 40 条 + 任务切换防竞态）

    func requestAiTroubleshootSteps(
        targetKey: String,
        kind: String,
        name: String,
        subs: [String],
        stage: String,
        factor: String?
    ) async -> Result<AiTroubleshootStepsResult, Error> {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else {
            return .failure(DeepSeekService.ServiceError.emptyResponse)
        }
        let cleanSubs = subs
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let cleanFactor = factor?.trimmingCharacters(in: .whitespacesAndNewlines)
        let factorValue = (cleanFactor?.isEmpty == false) ? cleanFactor : nil

        let cacheKey = "\(targetKey)|\(kind)|\(stage)|\(factorValue ?? "")"
        let fingerprint = "\(cleanName)|\(cleanSubs.joined(separator: ","))|\(stage)|\(factorValue ?? "")"
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)

        if let cached = loadAiTroubleshootCache(key: cacheKey, fingerprint: fingerprint, nowMs: nowMs) {
            return .success(cached)
        }

        guard isAiApiConfigured else {
            return .failure(DeepSeekService.ServiceError.missingApiKey)
        }
        guard aiSmartEnhancementEnabled else {
            return .failure(NSError(
                domain: "AppState.AiEnhancements",
                code: 403,
                userInfo: [NSLocalizedDescriptionKey: "AI 智能增强已关闭"]
            ))
        }
        guard !isUiSnapshotNetworkBlocked else {
            return .failure(CancellationError())
        }

        let taskKey = "\(cacheKey)|\(fingerprint)"
        for (existingKey, existingTask) in aiTroubleshootInFlightTasks
        where existingKey.hasPrefix("\(targetKey)|") && existingKey != taskKey {
            existingTask.cancel()
            aiTroubleshootInFlightTasks.removeValue(forKey: existingKey)
        }

        if let existingTask = aiTroubleshootInFlightTasks[taskKey] {
            return await existingTask.value
        }

        var hintParts: [String] = []
        if let factorValue {
            hintParts.append(String(factorValue.prefix(10)))
        }
        if !cleanSubs.isEmpty {
            let subText = cleanSubs.prefix(3).map { String($0.prefix(12)) }.joined(separator: "、")
            hintParts.append("已有:\(subText)")
        }
        let blockerHint: String? = hintParts.isEmpty ? nil : hintParts.joined(separator: "|")

        let task = Task<Result<AiTroubleshootStepsResult, Error>, Never> { @MainActor [weak self] in
            guard let self else { return .failure(CancellationError()) }
            defer {
                if !Task.isCancelled {
                    self.aiTroubleshootInFlightTasks.removeValue(forKey: taskKey)
                }
            }
            do {
                let result = try await self.deepSeek.suggestTroubleshootMicroSteps(
                    targetTitle: cleanName,
                    stageLabel: stage,
                    blockerHint: blockerHint
                )
                if Task.isCancelled {
                    return .failure(CancellationError())
                }
                let saveTs = Int64(Date().timeIntervalSince1970 * 1000)
                self.saveAiTroubleshootCache(
                    key: cacheKey,
                    fingerprint: fingerprint,
                    result: result,
                    ts: saveTs
                )
                return .success(result)
            } catch {
                if Task.isCancelled {
                    return .failure(CancellationError())
                }
                return .failure(error)
            }
        }

        aiTroubleshootInFlightTasks[taskKey] = task
        return await task.value
    }

    private func loadAiTroubleshootCache(key: String, fingerprint: String, nowMs: Int64) -> AiTroubleshootStepsResult? {
        guard let data = defaults.data(forKey: Self.aiTroubleshootCacheKey),
              let map = try? JSONDecoder().decode([String: CachedAiTroubleshootEntry].self, from: data),
              let entry = map[key],
              entry.fingerprint == fingerprint,
              nowMs - entry.ts >= 0,
              nowMs - entry.ts < Self.aiTroubleshootTtlMs else {
            return nil
        }
        return entry.result
    }

    private func saveAiTroubleshootCache(
        key: String,
        fingerprint: String,
        result: AiTroubleshootStepsResult,
        ts: Int64
    ) {
        var map = (defaults.data(forKey: Self.aiTroubleshootCacheKey).flatMap {
            try? JSONDecoder().decode([String: CachedAiTroubleshootEntry].self, from: $0)
        }) ?? [:]
        map = map.filter { ts - $0.value.ts >= 0 && ts - $0.value.ts < Self.aiTroubleshootTtlMs }
        map[key] = CachedAiTroubleshootEntry(fingerprint: fingerprint, result: result, ts: ts)
        if map.count > Self.maxTroubleshootCacheCount {
            let trimmed = map.sorted { $0.value.ts > $1.value.ts }.prefix(Self.maxTroubleshootCacheCount)
            map = Dictionary(uniqueKeysWithValues: trimmed.map { ($0.key, $0.value) })
        }
        if let data = try? JSONEncoder().encode(map) {
            defaults.set(data, forKey: Self.aiTroubleshootCacheKey)
        }
    }

    // MARK: - 4. 低电量森林庇护所 AI 温情关怀（昼夜相位隔离，低电量休息庇护态或全完成后同日同相位同进度缓存 1 次）

    func refreshAiGoodnightCareIfNeeded(now: Date = Date()) {
        guard isAiSmartEnhancementActive else {
            aiGoodnightInFlightFingerprint = nil
            isLoadingAiGoodnightCare = false
            aiGoodnightCare = nil
            return
        }
        guard !isUiSnapshotNetworkBlocked else {
            aiGoodnightInFlightFingerprint = nil
            isLoadingAiGoodnightCare = false
            return
        }

        let hour = Calendar.current.component(.hour, from: now)
        let isEvening = (hour >= 19 || hour < 5)
        let dayPhase = isEvening ? "evening" : "day"
        let isLowEnergyShelter = (dailyEnergyLevel == .low)
            && (isLowEnergyResting || !todayDeskPlans.contains { $0.status == .ongoing })
        let isAllDeskCompleted = todayDeskPlans.isEmpty && !todayDeskCompletedItems.isEmpty

        guard isLowEnergyShelter || isAllDeskCompleted else {
            aiGoodnightInFlightFingerprint = nil
            isLoadingAiGoodnightCare = false
            aiGoodnightCare = nil
            return
        }

        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let todayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let realCompletedTitles = shineRecords
            .filter {
                GentleCompanionEngine.formatLocalDayKey($0.timestamp) == todayKey
                    && isRealActionShineRecord($0)
            }
            .map(\.title)

        let moodLabel = activeManualSmartCheckIn?.shortTitle
            ?? smartCurrentAssessment(nowMs: nowMs).mood.shortLabel
        let progressFingerprint = "\(todayKey)|\(dayPhase)|\(dailyEnergyLevel.rawValue)|\(moodLabel)|\(realCompletedTitles.count)|\(realCompletedTitles.joined(separator: ","))"

        if let cached = loadAiGoodnightCache(dayKey: todayKey, dayPhase: dayPhase),
           cached.dayKey == todayKey,
           cached.dayPhase == dayPhase,
           cached.fingerprint == progressFingerprint {
            aiGoodnightInFlightFingerprint = nil
            isLoadingAiGoodnightCare = false
            aiGoodnightCare = cached.result
            return
        }

        if isLoadingAiGoodnightCare && aiGoodnightInFlightFingerprint == progressFingerprint {
            return
        }

        aiGoodnightCare = nil
        aiGoodnightInFlightFingerprint = progressFingerprint
        isLoadingAiGoodnightCare = true

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.aiGoodnightInFlightFingerprint == progressFingerprint {
                    self.isLoadingAiGoodnightCare = false
                    self.aiGoodnightInFlightFingerprint = nil
                }
            }
            do {
                let result = try await self.deepSeek.generateLowEnergyGoodnightCare(
                    todayDone: realCompletedTitles,
                    moodLabel: moodLabel,
                    hour: hour,
                    isEvening: isEvening
                )
                guard self.aiGoodnightInFlightFingerprint == progressFingerprint,
                      self.isAiSmartEnhancementActive else {
                    return
                }
                self.aiGoodnightCare = result
                self.saveAiGoodnightCache(
                    CachedAiGoodnightCare(
                        dayKey: todayKey,
                        dayPhase: dayPhase,
                        fingerprint: progressFingerprint,
                        result: result,
                        ts: Int64(Date().timeIntervalSince1970 * 1000)
                    ),
                    dayKey: todayKey,
                    dayPhase: dayPhase
                )
            } catch {
                guard self.aiGoodnightInFlightFingerprint == progressFingerprint else { return }
                // 失败保持 aiGoodnightCare 为空，严禁拿本地语料冒充 AI
                self.aiGoodnightCare = nil
            }
        }
    }

    private func loadAiGoodnightCache(dayKey: String, dayPhase: String) -> CachedAiGoodnightCare? {
        guard let data = defaults.data(forKey: Self.aiGoodnightCareCacheKey) else { return nil }
        let cacheKey = "\(dayKey)|\(dayPhase)"
        if let map = try? JSONDecoder().decode([String: CachedAiGoodnightCare].self, from: data),
           let entry = map[cacheKey],
           entry.dayKey == dayKey,
           entry.dayPhase == dayPhase {
            return entry
        }
        if let legacy = try? JSONDecoder().decode(CachedAiGoodnightCare.self, from: data),
           legacy.dayKey == dayKey,
           legacy.dayPhase == dayPhase {
            return legacy
        }
        return nil
    }

    private func saveAiGoodnightCache(_ entry: CachedAiGoodnightCare, dayKey: String, dayPhase: String) {
        var map = (defaults.data(forKey: Self.aiGoodnightCareCacheKey).flatMap {
            try? JSONDecoder().decode([String: CachedAiGoodnightCare].self, from: $0)
        }) ?? [:]
        map = map.filter { $0.value.dayKey == dayKey }
        map["\(dayKey)|\(dayPhase)"] = entry
        if let data = try? JSONEncoder().encode(map) {
            defaults.set(data, forKey: Self.aiGoodnightCareCacheKey)
        }
    }

    // MARK: - 5. 情绪天气卡 AI 独立轻语（严格独立槽位、失败保留 error 允许重试、绝不拿本地语料顶替）

    func requestAiEmotionWeatherWhisper(for emotion: SmartEmotionCheckIn, now: Date = Date()) {
        guard isAiApiConfigured else {
            aiEmotionWhisperInFlightKey = nil
            aiEmotionWhisper = nil
            aiEmotionWhisperError = "尚未配置 AI 接口，请前往「设置」填入个人 API Key"
            isLoadingAiEmotionWhisper = false
            return
        }
        guard aiSmartEnhancementEnabled else {
            aiEmotionWhisperInFlightKey = nil
            aiEmotionWhisper = nil
            aiEmotionWhisperError = "AI 智能增强已关闭，可在设置中开启"
            isLoadingAiEmotionWhisper = false
            return
        }
        guard !isUiSnapshotNetworkBlocked else {
            aiEmotionWhisperInFlightKey = nil
            isLoadingAiEmotionWhisper = false
            return
        }

        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let dayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let period = DayPeriodEngine.currentPeriod(for: now)
        let toneTag = emotion.isPositive ? "pos" : "care"
        let requestKey = "\(dayKey)|\(period.rawValue)|\(emotion.rawValue)|\(toneTag)"

        if isLoadingAiEmotionWhisper && aiEmotionWhisperInFlightKey == requestKey {
            return
        }

        let hadErrorBefore = (aiEmotionWhisperError != nil)

        // 先清旧 error，设为非错态
        aiEmotionWhisperError = nil
        aiEmotionWhisper = nil

        if !hadErrorBefore,
           let cached = loadAiEmotionWhisperCache(for: emotion),
           cached.requestKey == requestKey,
           nowMs - cached.ts >= 0,
           nowMs - cached.ts < Self.aiEmotionWhisperTtlMs {
            aiEmotionWhisperInFlightKey = nil
            isLoadingAiEmotionWhisper = false
            aiEmotionWhisper = cached.text
            return
        }

        isLoadingAiEmotionWhisper = true
        aiEmotionWhisperInFlightKey = requestKey

        let recentSummary = "\(period.label) · 今日已完成 \(todayShineCount) 步 · 电量\(dailyEnergyLevel.shortLabel)"

        Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.aiEmotionWhisperInFlightKey == requestKey {
                    self.isLoadingAiEmotionWhisper = false
                    self.aiEmotionWhisperInFlightKey = nil
                }
            }
            do {
                let text = try await self.deepSeek.generateEmotionWeatherWhisper(
                    emotionTitle: emotion.title,
                    weatherLabel: emotion.weatherLabel,
                    recentWeatherSummary: recentSummary,
                    isPositive: emotion.isPositive
                )
                guard self.aiEmotionWhisperInFlightKey == requestKey,
                      self.isAiSmartEnhancementActive else {
                    return
                }
                let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty else {
                    self.aiEmotionWhisper = nil
                    self.aiEmotionWhisperError = "AI 返回内容为空，请重试"
                    self.removeAiEmotionWhisperCache(for: emotion)
                    return
                }
                self.aiEmotionWhisper = cleaned
                self.aiEmotionWhisperError = nil
                self.saveAiEmotionWhisperCache(
                    CachedAiEmotionWhisper(
                        requestKey: requestKey,
                        text: cleaned,
                        ts: Int64(Date().timeIntervalSince1970 * 1000)
                    ),
                    for: emotion
                )
            } catch {
                guard self.aiEmotionWhisperInFlightKey == requestKey else { return }
                self.aiEmotionWhisper = nil
                self.aiEmotionWhisperError = error.localizedDescription
                self.removeAiEmotionWhisperCache(for: emotion)
            }
        }
    }

    private func loadAiEmotionWhisperCache(for emotion: SmartEmotionCheckIn) -> CachedAiEmotionWhisper? {
        guard let data = defaults.data(forKey: Self.aiEmotionWhisperCacheKey) else { return nil }
        if let map = try? JSONDecoder().decode([String: CachedAiEmotionWhisper].self, from: data) {
            return map[emotion.rawValue]
        }
        return try? JSONDecoder().decode(CachedAiEmotionWhisper.self, from: data)
    }

    private func saveAiEmotionWhisperCache(_ entry: CachedAiEmotionWhisper, for emotion: SmartEmotionCheckIn) {
        var map: [String: CachedAiEmotionWhisper] = (defaults.data(forKey: Self.aiEmotionWhisperCacheKey).flatMap {
            try? JSONDecoder().decode([String: CachedAiEmotionWhisper].self, from: $0)
        }) ?? [:]
        map[emotion.rawValue] = entry
        if let data = try? JSONEncoder().encode(map) {
            defaults.set(data, forKey: Self.aiEmotionWhisperCacheKey)
        }
    }

    private func removeAiEmotionWhisperCache(for emotion: SmartEmotionCheckIn) {
        guard let data = defaults.data(forKey: Self.aiEmotionWhisperCacheKey),
              var map = try? JSONDecoder().decode([String: CachedAiEmotionWhisper].self, from: data) else {
            return
        }
        map.removeValue(forKey: emotion.rawValue)
        if let encoded = try? JSONEncoder().encode(map) {
            defaults.set(encoded, forKey: Self.aiEmotionWhisperCacheKey)
        }
    }

    // MARK: - 6. 小圆雀 AI 情绪雷达自动静默刷新（早/午/晚每日至多 3 次，尊重快照测试模式）

    func refreshBirdMoodRadarAutoIfNeeded(now: Date = Date()) {
        guard isAiSmartEnhancementActive, !isUiSnapshotNetworkBlocked else { return }

        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let dayKey = GentleCompanionEngine.formatLocalDayKey(nowMs)
        let period = DayPeriodEngine.currentPeriod(for: now)
        let periodKey = "\(dayKey)|\(period.rawValue)"

        guard lastAutoBirdRadarPeriodKey != periodKey else { return }

        let recordedToday = loadAutoBirdRadarPeriods(forDayKey: dayKey)
        guard !recordedToday.contains(periodKey), recordedToday.count < 3 else {
            lastAutoBirdRadarPeriodKey = periodKey
            return
        }

        if let existing = birdMoodRadar,
           existing.source == .aiPerception,
           nowMs - lastBirdAiFetchAtMs < Self.birdRadarCacheTtlMs {
            lastAutoBirdRadarPeriodKey = periodKey
            return
        }

        guard !isRefreshingBirdRadar else { return }
        lastAutoBirdRadarPeriodKey = periodKey
        let previousUpdatedAtMs = birdMoodRadar?.updatedAtMs

        Task { @MainActor [weak self] in
            guard let self,
                  self.isAiSmartEnhancementActive,
                  !self.isUiSnapshotNetworkBlocked else {
                return
            }
            await self.refreshBirdMoodRadar(force: true, now: now)
            let didUpdateFreshAi = (self.birdRadarErrorMessage == nil)
                && (self.birdMoodRadar?.source == .aiPerception)
                && (self.birdMoodRadar?.updatedAtMs != previousUpdatedAtMs)
            if didUpdateFreshAi {
                self.recordAutoBirdRadarPeriod(periodKey, dayKey: dayKey)
            } else {
                // 自动静默刷新失败时不显示报错横幅，也不消耗当日配额，静默切回本地感知快照
                self.birdRadarErrorMessage = nil
                if self.lastAutoBirdRadarPeriodKey == periodKey {
                    self.lastAutoBirdRadarPeriodKey = nil
                }
                if self.birdMoodRadar == nil || (nowMs - (self.birdMoodRadar?.updatedAtMs ?? 0)) >= Self.birdRadarCacheTtlMs {
                    self.resetBirdMoodRadarToLocal(now: now)
                }
            }
        }
    }

    private func loadAutoBirdRadarPeriods(forDayKey dayKey: String) -> [String] {
        let prefix = "\(dayKey)|"
        return (defaults.stringArray(forKey: Self.aiAutoBirdPeriodsKey) ?? []).filter {
            $0.hasPrefix(prefix)
        }
    }

    private func recordAutoBirdRadarPeriod(_ periodKey: String, dayKey: String) {
        var current = loadAutoBirdRadarPeriods(forDayKey: dayKey)
        if !current.contains(periodKey) {
            current.append(periodKey)
        }
        defaults.set(Array(current.prefix(3)), forKey: Self.aiAutoBirdPeriodsKey)
    }

    // MARK: - 7. 情绪手记福格 4 招 AI 化解（纯内存 30 分钟缓存最多 10 条，绝不写入 UserDefaults）

    private static let aiMoodReliefTtlMs: Int64 = 30 * 60 * 1000
    private static let maxMoodReliefMemoryCacheCount = 10

    func requestAiMoodFoggRelief(
        emotion: SmartEmotionCheckIn,
        reasonTags: [MoodReasonTag],
        reasonText: String,
        preferredStrategy: MoodFoggStrategy? = nil
    ) async -> Result<AiMoodFoggReliefResult, Error> {
        let cleanTags = reasonTags.map(\.title)
        let cleanReason = reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTags.isEmpty || !cleanReason.isEmpty else {
            return .failure(DeepSeekService.ServiceError.emptyResponse)
        }
        guard isAiApiConfigured else {
            return .failure(DeepSeekService.ServiceError.missingApiKey)
        }
        guard aiSmartEnhancementEnabled else {
            return .failure(NSError(
                domain: "AppState.AiEnhancements",
                code: 403,
                userInfo: [NSLocalizedDescriptionKey: "AI 智能增强已关闭"]
            ))
        }
        guard !isUiSnapshotNetworkBlocked else {
            return .failure(CancellationError())
        }

        let deskHints = Array(
            todayDeskPlans
                .filter { $0.status == .ongoing }
                .map { String($0.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(12)) }
                .filter { !$0.isEmpty }
                .prefix(3)
        )

        let tagKey = reasonTags.map(\.rawValue).sorted().joined(separator: ",")
        let strategyKey = preferredStrategy.map { String($0.rawValue) } ?? "auto"
        let hintsKey = deskHints.joined(separator: ",")
        let toneTag = emotion.isPositive ? "pos" : "neg"
        let cacheKey = "\(emotion.rawValue)|\(toneTag)|\(tagKey)|\(cleanReason)|\(strategyKey)|\(hintsKey)"

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        aiMoodReliefMemoryCache = aiMoodReliefMemoryCache.filter {
            nowMs - $0.value.ts >= 0 && nowMs - $0.value.ts < Self.aiMoodReliefTtlMs
        }
        if let cached = aiMoodReliefMemoryCache[cacheKey] {
            return .success(cached.result)
        }

        if aiMoodReliefInFlightKey == cacheKey,
           let existingTask = aiMoodReliefInFlightTask,
           !existingTask.isCancelled {
            return await existingTask.value
        }

        aiMoodReliefInFlightTask?.cancel()
        aiMoodReliefInFlightKey = cacheKey
        let task = Task<Result<AiMoodFoggReliefResult, Error>, Never> { @MainActor [weak self] in
            guard let self else { return .failure(CancellationError()) }
            defer {
                if self.aiMoodReliefInFlightKey == cacheKey && !Task.isCancelled {
                    self.aiMoodReliefInFlightTask = nil
                    self.aiMoodReliefInFlightKey = nil
                }
            }
            do {
                let result = try await self.deepSeek.generateMoodFoggRelief(
                    emotionTitle: emotion.title,
                    weatherLabel: emotion.weatherLabel,
                    reasonTags: cleanTags,
                    reasonText: cleanReason,
                    preferredStrategy: preferredStrategy,
                    deskPlanHints: deskHints,
                    isPositive: emotion.isPositive
                )
                if Task.isCancelled || !self.isAiSmartEnhancementActive {
                    return .failure(CancellationError())
                }
                let saveTs = Int64(Date().timeIntervalSince1970 * 1000)
                self.aiMoodReliefMemoryCache = self.aiMoodReliefMemoryCache.filter {
                    saveTs - $0.value.ts >= 0 && saveTs - $0.value.ts < Self.aiMoodReliefTtlMs
                }
                self.aiMoodReliefMemoryCache[cacheKey] = AiMoodReliefMemoryEntry(result: result, ts: saveTs)
                if self.aiMoodReliefMemoryCache.count > Self.maxMoodReliefMemoryCacheCount {
                    let trimmed = self.aiMoodReliefMemoryCache
                        .sorted { $0.value.ts > $1.value.ts }
                        .prefix(Self.maxMoodReliefMemoryCacheCount)
                    self.aiMoodReliefMemoryCache = Dictionary(uniqueKeysWithValues: trimmed.map { ($0.key, $0.value) })
                }
                return .success(result)
            } catch {
                if Task.isCancelled {
                    return .failure(CancellationError())
                }
                return .failure(error)
            }
        }
        aiMoodReliefInFlightTask = task
        return await task.value
    }

    // MARK: - 8. Build 26 行为状态静默低频联合研判（2 小时冷却 + 45 分钟缓存 + 零兜底）

    private static var aiBehaviorReviewInFlightIds: Set<ObjectIdentifier> = []
    private static var aiBehaviorReviewTasks: [ObjectIdentifier: Task<Void, Never>] = [:]
    private static var aiBehaviorLastErrorByInstance: [ObjectIdentifier: String] = [:]

    /// 供内部静默排查与单测核验（绝不弹窗打扰用户）
    var lastAiBehaviorReviewError: String? {
        Self.aiBehaviorLastErrorByInstance[ObjectIdentifier(self)]
    }

    /// 后台静默低频行为状态联合研判：
    /// - 仅当已开 AI 智能增强、无有效手动打卡覆盖、本地行为分进入疑似波动区间（tension >= 32 || fatigue >= 36）
    ///   且距上次 AI 研判已满 2 小时（7,200,000 ms）冷却时才触发；
    /// - 失败仅静默记录错误，绝不弹窗、绝不拿本地话术冒充 AI 研判结果。
    func requestAiBehaviorStateReviewIfNeeded(now: Date = Date()) {
        guard isAiSmartEnhancementActive, !isUiSnapshotNetworkBlocked else { return }
        guard activeManualSmartCheckIn == nil else { return }

        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        let lastEvalMs = SmartNowStore.loadAiBehaviorLastEvalMs(from: defaults)
        if lastEvalMs > 0,
           nowMs - lastEvalMs >= 0,
           nowMs - lastEvalMs < SmartNowStore.aiBehaviorCooldownMs {
            return
        }

        let baseAssessment = smartLocalBaseAssessment(nowMs: nowMs)
        guard baseAssessment.tensionScore >= 32 || baseAssessment.fatigueScore >= 36 else {
            return
        }

        let instanceId = ObjectIdentifier(self)
        guard !Self.aiBehaviorReviewInFlightIds.contains(instanceId) else { return }

        Self.aiBehaviorReviewInFlightIds.insert(instanceId)
        Self.aiBehaviorLastErrorByInstance.removeValue(forKey: instanceId)
        SmartNowStore.saveAiBehaviorLastEvalMs(nowMs, to: defaults)

        let periodLabel = DayPeriodEngine.currentPeriod(for: now).label
        let todaySteps = todayShineCount
        let recentSwitches = countRecentSmartSignals(.quickSwitch, nowMs: nowMs, windowMs: 15 * 60 * 1000)
        let recentReopens = countRecentSmartSignals(.emptyReopen, nowMs: nowMs, windowMs: 30 * 60 * 1000)
        let recentCancels = countRecentSmartSignals(.cancelledAction, nowMs: nowMs, windowMs: 30 * 60 * 1000)
        let recentDeckSkips = countRecentSmartSignals(.deckSkipBurst, nowMs: nowMs, windowMs: 30 * 60 * 1000)
        let latestMoodLabel = latestRecentManualMoodLabel(nowMs: nowMs, windowMs: 24 * 60 * 60 * 1000)
        let pendingDeskCount = todayDeskPlans.filter { $0.status == .ongoing }.count

        let task = Task { @MainActor [weak self] in
            defer {
                Self.aiBehaviorReviewInFlightIds.remove(instanceId)
                Self.aiBehaviorReviewTasks.removeValue(forKey: instanceId)
            }
            guard let self else { return }
            do {
                let verdict = try await self.deepSeek.assessUserStateFromBehavior(
                    periodLabel: periodLabel,
                    todaySteps: todaySteps,
                    recentSwitches: recentSwitches,
                    recentReopens: recentReopens,
                    recentCancels: recentCancels,
                    recentDeckSkips: recentDeckSkips,
                    latestMoodLabel: latestMoodLabel,
                    pendingDeskCount: pendingDeskCount
                )
                guard !Task.isCancelled,
                      self.isAiSmartEnhancementActive,
                      self.activeManualSmartCheckIn == nil else {
                    return
                }
                SmartNowStore.saveAiBehaviorVerdict(verdict, to: self.defaults)
                if verdict.suppressBanner || verdict.mood == "calm",
                   self.activeSmartNudge?.mood == .tense {
                    self.activeSmartNudge = nil
                }
                self.objectWillChange.send()
            } catch {
                guard !Task.isCancelled else { return }
                // 严格零兜底：静默记录错误，绝不弹窗、绝不拿本地规则冒充 AI 研判
                Self.aiBehaviorLastErrorByInstance[instanceId] = error.localizedDescription
            }
        }
        Self.aiBehaviorReviewTasks[instanceId] = task
    }

    private func countRecentSmartSignals(
        _ kind: SmartNowSignalKind,
        nowMs: Int64,
        windowMs: Int64
    ) -> Int {
        smartSignals.reduce(0) { partial, sig in
            guard sig.kind == kind else { return partial }
            let delta = nowMs - sig.timestampMs
            return (delta >= 0 && delta <= windowMs) ? partial + 1 : partial
        }
    }

    private func latestRecentManualMoodLabel(nowMs: Int64, windowMs: Int64) -> String? {
        let manualKinds: Set<SmartNowSignalKind> = [.manualJoyful, .manualCalm, .manualTense, .manualTired, .manualSad]
        guard let latest = smartSignals.last(where: { sig in
            manualKinds.contains(sig.kind) && (nowMs - sig.timestampMs) >= 0 && (nowMs - sig.timestampMs) <= windowMs
        }) else {
            return nil
        }
        switch latest.kind {
        case .manualJoyful: return SmartEmotionCheckIn.joyful.shortTitle
        case .manualCalm: return SmartEmotionCheckIn.calm.shortTitle
        case .manualTense: return latest.note ?? SmartEmotionCheckIn.tense.shortTitle
        case .manualTired: return SmartEmotionCheckIn.tired.shortTitle
        case .manualSad: return SmartEmotionCheckIn.sad.shortTitle
        default: return nil
        }
    }
}
