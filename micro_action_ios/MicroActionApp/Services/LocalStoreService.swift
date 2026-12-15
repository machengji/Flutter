import Foundation

/// 完整本地数据快照（同时兼容原生 v2/v3 JSON 与 Flutter 历史版本导出的 schemaVersion 2 JSON）
struct AppBackupData: Codable, Equatable, Sendable {
    static let currentBackupSchemaVersion: Int = 3

    var backupSchemaVersion: Int
    var appVersion: String?
    var plans: [PlanItem]
    var habits: [HabitItem]
    var anchors: [AnchorItem]
    var shineRecords: [ShineRecord]
    var customAffirmations: [String]
    var rainbowRatio: Int
    var fortuneRatio: Int?
    var aiRatio: Int
    var soundEnabled: Bool
    var aiPersona: AiCelebrationPersona
    var themeSkin: CelebrationThemeSkin
    var soundPack: CelebrationSoundPack
    var autoCalendarFootprint: Bool
    var twoWayRemindersSync: Bool
    var isCelebrationRandomStyle: Bool?
    var fixedCelebrationStyleIndex: Int?
    var enabledCelebrationRituals: [String]?
    var customCelebrationRituals: [String]?
    var isCelebrationRitualRandom: Bool?
    var fixedCelebrationRitual: String?
    var hapticProfileRaw: String?
    // v3+ 可选扩展兼容字段（旧备份缺失时按 nil 解码，绝不破坏历史恢复）
    var celebrationRhythmModeRaw: String?
    var celebrationLayoutStyleRaw: String?
    var appearanceModeRaw: String?
    // Build 14 福格体系深化可选兼容字段（旧备份缺失时按 nil 解码，100% 向后兼容）
    var celebrationRitualSceneRaw: String?
    var oldKnots: [OldKnotRecord]?
    var focusMaps: [FocusMapSession]?

    enum CodingKeys: String, CodingKey {
        case backupSchemaVersion, appVersion
        case plans, habits, anchors, shineRecords, customAffirmations
        case rainbowRatio, celebrationRainbowRatio, fortuneRatio, aiRatio
        case soundEnabled, celebrationSoundEnabled
        case aiPersona, themeSkin, soundPack
        case autoCalendarFootprint, twoWayRemindersSync
        case isCelebrationRandomStyle, fixedCelebrationStyleIndex
        case enabledCelebrationRituals, customCelebrationRituals, isCelebrationRitualRandom, fixedCelebrationRitual
        case hapticProfileRaw
        case celebrationRhythmModeRaw, celebrationLayoutStyleRaw, appearanceModeRaw
        case celebrationRitualSceneRaw, oldKnots, focusMaps
    }

    static let empty = AppBackupData(
        backupSchemaVersion: currentBackupSchemaVersion,
        appVersion: nil,
        plans: [],
        habits: [],
        anchors: [],
        shineRecords: [],
        customAffirmations: [],
        rainbowRatio: 65,
        fortuneRatio: 25,
        aiRatio: 0,
        soundEnabled: true,
        aiPersona: .sweetBestie,
        themeSkin: .emerald,
        soundPack: .crystalBell,
        autoCalendarFootprint: true,
        twoWayRemindersSync: false
    )

    init(
        backupSchemaVersion: Int = AppBackupData.currentBackupSchemaVersion,
        appVersion: String? = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
        plans: [PlanItem],
        habits: [HabitItem],
        anchors: [AnchorItem],
        shineRecords: [ShineRecord],
        customAffirmations: [String],
        rainbowRatio: Int,
        fortuneRatio: Int? = nil,
        aiRatio: Int = 0,
        soundEnabled: Bool,
        aiPersona: AiCelebrationPersona,
        themeSkin: CelebrationThemeSkin,
        soundPack: CelebrationSoundPack,
        autoCalendarFootprint: Bool,
        twoWayRemindersSync: Bool,
        isCelebrationRandomStyle: Bool? = nil,
        fixedCelebrationStyleIndex: Int? = nil,
        enabledCelebrationRituals: [String]? = nil,
        customCelebrationRituals: [String]? = nil,
        isCelebrationRitualRandom: Bool? = nil,
        fixedCelebrationRitual: String? = nil,
        hapticProfileRaw: String? = nil,
        celebrationRhythmModeRaw: String? = nil,
        celebrationLayoutStyleRaw: String? = nil,
        appearanceModeRaw: String? = nil,
        celebrationRitualSceneRaw: String? = nil,
        oldKnots: [OldKnotRecord]? = nil,
        focusMaps: [FocusMapSession]? = nil
    ) {
        self.backupSchemaVersion = backupSchemaVersion
        self.appVersion = appVersion
        self.plans = plans
        self.habits = habits
        self.anchors = anchors
        self.shineRecords = shineRecords
        self.customAffirmations = customAffirmations
        self.rainbowRatio = rainbowRatio
        self.fortuneRatio = fortuneRatio
        self.aiRatio = aiRatio
        self.soundEnabled = soundEnabled
        self.aiPersona = aiPersona
        self.themeSkin = themeSkin
        self.soundPack = soundPack
        self.autoCalendarFootprint = autoCalendarFootprint
        self.twoWayRemindersSync = twoWayRemindersSync
        self.isCelebrationRandomStyle = isCelebrationRandomStyle
        self.fixedCelebrationStyleIndex = fixedCelebrationStyleIndex
        self.enabledCelebrationRituals = enabledCelebrationRituals
        self.customCelebrationRituals = customCelebrationRituals
        self.isCelebrationRitualRandom = isCelebrationRitualRandom
        self.fixedCelebrationRitual = fixedCelebrationRitual
        self.hapticProfileRaw = hapticProfileRaw
        self.celebrationRhythmModeRaw = celebrationRhythmModeRaw
        self.celebrationLayoutStyleRaw = celebrationLayoutStyleRaw
        self.appearanceModeRaw = appearanceModeRaw
        self.celebrationRitualSceneRaw = celebrationRitualSceneRaw
        self.oldKnots = oldKnots
        self.focusMaps = focusMaps
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        backupSchemaVersion = try c.decodeIfPresent(Int.self, forKey: .backupSchemaVersion) ?? 2
        appVersion = try c.decodeIfPresent(String.self, forKey: .appVersion)
        plans = try c.decodeIfPresent([PlanItem].self, forKey: .plans) ?? []
        habits = try c.decodeIfPresent([HabitItem].self, forKey: .habits) ?? []
        anchors = try c.decodeIfPresent([AnchorItem].self, forKey: .anchors) ?? []
        shineRecords = try c.decodeIfPresent([ShineRecord].self, forKey: .shineRecords) ?? []
        customAffirmations = try c.decodeIfPresent([String].self, forKey: .customAffirmations) ?? []

        let nativeRatio = try c.decodeIfPresent(Int.self, forKey: .rainbowRatio)
        let flutterRatio = try c.decodeIfPresent(Int.self, forKey: .celebrationRainbowRatio)
        let decodedRainbow = max(0, min(100, nativeRatio ?? flutterRatio ?? 65))
        fortuneRatio = try c.decodeIfPresent(Int.self, forKey: .fortuneRatio)
        let decodedAi = max(0, min(100, (try c.decodeIfPresent(Int.self, forKey: .aiRatio)) ?? 0))
        if decodedAi + decodedRainbow > 100 {
            aiRatio = decodedAi
            rainbowRatio = max(0, 100 - decodedAi)
        } else {
            aiRatio = decodedAi
            rainbowRatio = decodedRainbow
        }

        let nativeSound = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled)
        let flutterSound = try c.decodeIfPresent(Bool.self, forKey: .celebrationSoundEnabled)
        soundEnabled = nativeSound ?? flutterSound ?? true

        aiPersona = (try? c.decodeIfPresent(AiCelebrationPersona.self, forKey: .aiPersona)) ?? .sweetBestie
        themeSkin = (try? c.decodeIfPresent(CelebrationThemeSkin.self, forKey: .themeSkin)) ?? .emerald
        soundPack = (try? c.decodeIfPresent(CelebrationSoundPack.self, forKey: .soundPack)) ?? .crystalBell
        autoCalendarFootprint = try c.decodeIfPresent(Bool.self, forKey: .autoCalendarFootprint) ?? true
        twoWayRemindersSync = try c.decodeIfPresent(Bool.self, forKey: .twoWayRemindersSync) ?? false
        isCelebrationRandomStyle = try c.decodeIfPresent(Bool.self, forKey: .isCelebrationRandomStyle)
        fixedCelebrationStyleIndex = try c.decodeIfPresent(Int.self, forKey: .fixedCelebrationStyleIndex)
        enabledCelebrationRituals = try c.decodeIfPresent([String].self, forKey: .enabledCelebrationRituals)
        customCelebrationRituals = try c.decodeIfPresent([String].self, forKey: .customCelebrationRituals)
        isCelebrationRitualRandom = try c.decodeIfPresent(Bool.self, forKey: .isCelebrationRitualRandom)
        fixedCelebrationRitual = try c.decodeIfPresent(String.self, forKey: .fixedCelebrationRitual)
        hapticProfileRaw = try c.decodeIfPresent(String.self, forKey: .hapticProfileRaw)
        celebrationRhythmModeRaw = try c.decodeIfPresent(String.self, forKey: .celebrationRhythmModeRaw)
        celebrationLayoutStyleRaw = try c.decodeIfPresent(String.self, forKey: .celebrationLayoutStyleRaw)
        appearanceModeRaw = try c.decodeIfPresent(String.self, forKey: .appearanceModeRaw)
        celebrationRitualSceneRaw = try c.decodeIfPresent(String.self, forKey: .celebrationRitualSceneRaw)
        oldKnots = try c.decodeIfPresent([OldKnotRecord].self, forKey: .oldKnots)
        focusMaps = try c.decodeIfPresent([FocusMapSession].self, forKey: .focusMaps)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(backupSchemaVersion, forKey: .backupSchemaVersion)
        try c.encodeIfPresent(appVersion, forKey: .appVersion)
        try c.encode(plans, forKey: .plans)
        try c.encode(habits, forKey: .habits)
        try c.encode(anchors, forKey: .anchors)
        try c.encode(shineRecords, forKey: .shineRecords)
        try c.encode(customAffirmations, forKey: .customAffirmations)
        try c.encode(rainbowRatio, forKey: .rainbowRatio)
        try c.encodeIfPresent(fortuneRatio, forKey: .fortuneRatio)
        try c.encode(aiRatio, forKey: .aiRatio)
        try c.encode(soundEnabled, forKey: .soundEnabled)
        try c.encode(aiPersona, forKey: .aiPersona)
        try c.encode(themeSkin, forKey: .themeSkin)
        try c.encode(soundPack, forKey: .soundPack)
        try c.encode(autoCalendarFootprint, forKey: .autoCalendarFootprint)
        try c.encode(twoWayRemindersSync, forKey: .twoWayRemindersSync)
        try c.encodeIfPresent(isCelebrationRandomStyle, forKey: .isCelebrationRandomStyle)
        try c.encodeIfPresent(fixedCelebrationStyleIndex, forKey: .fixedCelebrationStyleIndex)
        try c.encodeIfPresent(enabledCelebrationRituals, forKey: .enabledCelebrationRituals)
        try c.encodeIfPresent(customCelebrationRituals, forKey: .customCelebrationRituals)
        try c.encodeIfPresent(isCelebrationRitualRandom, forKey: .isCelebrationRitualRandom)
        try c.encodeIfPresent(fixedCelebrationRitual, forKey: .fixedCelebrationRitual)
        try c.encodeIfPresent(hapticProfileRaw, forKey: .hapticProfileRaw)
        try c.encodeIfPresent(celebrationRhythmModeRaw, forKey: .celebrationRhythmModeRaw)
        try c.encodeIfPresent(celebrationLayoutStyleRaw, forKey: .celebrationLayoutStyleRaw)
        try c.encodeIfPresent(appearanceModeRaw, forKey: .appearanceModeRaw)
        try c.encodeIfPresent(celebrationRitualSceneRaw, forKey: .celebrationRitualSceneRaw)
        try c.encodeIfPresent(oldKnots, forKey: .oldKnots)
        try c.encodeIfPresent(focusMaps, forKey: .focusMaps)
    }
}

/// 本地 JSON 持久化服务（数据默认全部存储于用户设备本地；支持冷热按年分片落盘与串行 IO 队列防卡顿）
final class LocalStoreService {
    private struct ColdYearSignature: Equatable {
        let count: Int
        let minTs: Int64
        let maxTs: Int64
        let weightSum: Int
    }

    private struct ShineYearShardPayload: Codable {
        let year: Int
        let records: [ShineRecord]
    }

    private static let ioQueue = DispatchQueue(label: "com.microaction.localstore.io", qos: .utility)
    private let fileURL: URL
    private let shardsDirURL: URL
    private var writtenColdYearSignatures: [Int: ColdYearSignature] = [:]

    init(fileName: String = "micro_action_store_v2.json") {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.fileURL = docs.appendingPathComponent(fileName)
        self.shardsDirURL = Self.deriveShardsDirURL(from: self.fileURL)
    }

    init(customURL: URL) {
        self.fileURL = customURL
        self.shardsDirURL = Self.deriveShardsDirURL(from: customURL)
    }

    private static func deriveShardsDirURL(from mainURL: URL) -> URL {
        let baseName = mainURL.deletingPathExtension().lastPathComponent
        return mainURL.deletingLastPathComponent().appendingPathComponent("\(baseName)_shine_shards", isDirectory: true)
    }

    func load() -> AppBackupData {
        Self.ioQueue.sync {
            let fileExists = FileManager.default.fileExists(atPath: fileURL.path)
            var decoded: AppBackupData? = nil
            if fileExists,
               let data = try? Data(contentsOf: fileURL),
               let parsed = try? JSONDecoder().decode(AppBackupData.self, from: data) {
                decoded = parsed
            }

            let coldRecords = Self.loadColdShardRecords(from: shardsDirURL)
            guard var base = decoded else {
                guard !coldRecords.isEmpty else { return .empty }
                var restored = AppBackupData.empty
                restored.shineRecords = coldRecords
                return restored
            }

            if !coldRecords.isEmpty {
                var byId: [String: ShineRecord] = [:]
                byId.reserveCapacity(base.shineRecords.count + coldRecords.count)
                for rec in base.shineRecords {
                    byId[rec.id] = rec
                }
                for rec in coldRecords where byId[rec.id] == nil {
                    byId[rec.id] = rec
                }
                base.shineRecords = byId.values.sorted {
                    if $0.timestamp != $1.timestamp { return $0.timestamp > $1.timestamp }
                    return $0.id > $1.id
                }
            }
            return base
        }
    }

    func save(_ state: AppBackupData) {
        let targetURL = self.fileURL
        let shardDir = self.shardsDirURL
        Self.ioQueue.sync {
            self.writePartitionedSnapshot(state, to: targetURL, shardsDir: shardDir)
        }
    }

    func saveAsync(_ state: AppBackupData) {
        let targetURL = self.fileURL
        let shardDir = self.shardsDirURL
        Self.ioQueue.async { [weak self] in
            self?.writePartitionedSnapshot(state, to: targetURL, shardsDir: shardDir)
        }
    }

    private func writePartitionedSnapshot(_ state: AppBackupData, to url: URL, shardsDir: URL) {
        let cal = Calendar.current
        let currentYear = cal.component(.year, from: Date())
        var hotRecords: [ShineRecord] = []
        var coldByYear: [Int: [ShineRecord]] = [:]

        for rec in state.shineRecords {
            let recYear = cal.component(.year, from: Date(timeIntervalSince1970: TimeInterval(rec.timestamp) / 1000.0))
            if recYear >= currentYear {
                hotRecords.append(rec)
            } else {
                coldByYear[recYear, default: []].append(rec)
            }
        }

        // 1. 若存在往年（冷年）记录，增量写入按年分片 JSON；未变更冷年跳过写盘（0 次冗余 IO）
        let fm = FileManager.default
        if !coldByYear.isEmpty {
            if !fm.fileExists(atPath: shardsDir.path) {
                try? fm.createDirectory(at: shardsDir, withIntermediateDirectories: true)
            }
            for (year, records) in coldByYear {
                let sig = Self.makeColdSignature(records)
                let shardURL = shardsDir.appendingPathComponent("shine_\(year).json")
                if writtenColdYearSignatures[year] == sig && fm.fileExists(atPath: shardURL.path) {
                    continue
                }
                do {
                    let payload = ShineYearShardPayload(year: year, records: records)
                    let data = try JSONEncoder().encode(payload)
                    try data.write(to: shardURL, options: .atomic)
                    writtenColdYearSignatures[year] = sig
                } catch {
                    print("[LocalStoreService] 冷分片(\(year))保存失败: \(error)")
                }
            }
        }

        // 2. 清理已不存在数据的历史冷分片（例如导入恢复覆盖或清空数据）
        if fm.fileExists(atPath: shardsDir.path),
           let files = try? fm.contentsOfDirectory(at: shardsDir, includingPropertiesForKeys: nil) {
            for f in files where f.lastPathComponent.hasPrefix("shine_") && f.pathExtension == "json" {
                let rawYear = f.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "shine_", with: "")
                if let y = Int(rawYear), coldByYear[y] == nil {
                    try? fm.removeItem(at: f)
                    writtenColdYearSignatures.removeValue(forKey: y)
                }
            }
        }

        // 3. 热年主文件仅保留当年（>= currentYear）发光记录，保证平时写盘耗时永远恒定在毫秒级
        var hotState = state
        hotState.shineRecords = hotRecords
        Self.writeSnapshot(hotState, to: url)
    }

    private static func makeColdSignature(_ records: [ShineRecord]) -> ColdYearSignature {
        var minTs = Int64.max
        var maxTs = Int64.min
        var weightSum = 0
        for rec in records {
            if rec.timestamp < minTs { minTs = rec.timestamp }
            if rec.timestamp > maxTs { maxTs = rec.timestamp }
            weightSum += rec.effectiveWeight
        }
        return ColdYearSignature(count: records.count, minTs: minTs, maxTs: maxTs, weightSum: weightSum)
    }

    private static func loadColdShardRecords(from shardsDir: URL) -> [ShineRecord] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: shardsDir.path),
              let files = try? fm.contentsOfDirectory(at: shardsDir, includingPropertiesForKeys: nil) else {
            return []
        }
        var collected: [ShineRecord] = []
        let decoder = JSONDecoder()
        for url in files where url.lastPathComponent.hasPrefix("shine_") && url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let shard = try? decoder.decode(ShineYearShardPayload.self, from: data) else {
                continue
            }
            collected.append(contentsOf: shard.records)
        }
        return collected
    }

    private static func writeSnapshot(_ state: AppBackupData, to url: URL) {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(state)
            try data.write(to: url, options: .atomic)
        } catch {
            print("[LocalStoreService] 保存失败: \(error)")
        }
    }

    func exportJSONString(_ state: AppBackupData) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(state)
        guard let str = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "LocalStore", code: -1, userInfo: [NSLocalizedDescriptionKey: "JSON 编码失败"])
        }
        return str
    }

    func decodeJSONString(_ raw: String) throws -> AppBackupData {
        var clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.hasPrefix("\u{FEFF}") {
            clean.removeFirst()
        }
        guard let data = clean.data(using: .utf8) else {
            throw NSError(domain: "LocalStore", code: -2, userInfo: [NSLocalizedDescriptionKey: "无效文本格式"])
        }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NSError(domain: "LocalStore", code: -3, userInfo: [NSLocalizedDescriptionKey: "备份文件顶层必须是 JSON 对象"])
        }
        let knownKeys: Set<String> = ["plans", "habits", "anchors", "shineRecords", "customAffirmations", "schemaVersion"]
        guard !knownKeys.isDisjoint(with: obj.keys) else {
            throw NSError(domain: "LocalStore", code: -4, userInfo: [NSLocalizedDescriptionKey: "未识别到微步或历史版本的备份数据字段"])
        }
        let decoded = try JSONDecoder().decode(AppBackupData.self, from: data)
        if decoded.backupSchemaVersion > AppBackupData.currentBackupSchemaVersion {
            throw NSError(
                domain: "LocalStore",
                code: 409,
                userInfo: [NSLocalizedDescriptionKey: "该备份来自更新版本（v\(decoded.backupSchemaVersion)），请先将当前设备上的应用更新至最新版本后再导入，以确保全部数据完整恢复。"]
            )
        }
        return decoded
    }
}
