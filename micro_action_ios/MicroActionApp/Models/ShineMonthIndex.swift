import Foundation

/// 单日微步归档桶（同日多步自动聚合为 1 枚叶片/花枝，保证单月纸页天然封顶 ≤ 31 枚）
struct ShineDayBucket: Identifiable, Equatable, Sendable {
    let id: String // "yyyy-MM-dd"
    let year: Int
    let month: Int
    let day: Int
    var records: [ShineRecord]
    var totalWeight: Int
    var hasGrand: Bool

    /// 1: 单叶（1–2 步）| 2: 双叶小枝（3–5 步）| 3: 繁花露珠枝（>=6 步或含火漆留念）
    var botanicalTier: Int {
        if totalWeight >= 6 || hasGrand { return 3 }
        if totalWeight >= 3 { return 2 }
        return 1
    }
}

/// 单月微步归档桶（默认只摊开当前月，支持 12 格年度微缩目录与往月布局缓存）
struct ShineMonthBucket: Identifiable, Equatable, Sendable {
    let id: String // "yyyy-MM"
    let year: Int
    let month: Int
    var days: [ShineDayBucket] // 按 day 升序，至多 31 项
    var recordCount: Int
    var totalWeightedSteps: Int

    var activeDayCount: Int { days.count }

    /// 根据自然月映射到森境物种序号，复用包内全套无白边透明水彩叶 PNG
    var seasonalSpeciesIndex: Int {
        switch month {
        case 3, 4: return 1 // 春樱（CanopyGrowthLeafSakura）
        case 5, 6: return 0 // 古橡（CanopyGrowthLeafOak）
        case 7, 8: return 4 // 翠竹（CanopyGrowthLeafBamboo）
        case 9, 10: return 2 // 红枫（CanopyGrowthLeafMaple）
        case 11, 12: return 3 // 冷杉（CanopyGrowthLeafCedar）
        default: return 5 // 暖椰（CanopyGrowthLeafPalm）
        }
    }

    var leafAssetName: String {
        ForestTreeCatalog.species(forTreeIndex: seasonalSpeciesIndex).leafAsset
    }

    var seasonalLeafLabel: String {
        switch month {
        case 3, 4: return "春樱压花"
        case 5, 6: return "初夏橡叶"
        case 7, 8: return "盛夏翠竹"
        case 9, 10: return "秋霜红枫"
        case 11, 12: return "冬夜冷杉"
        default: return "暖春椰影"
        }
    }
}

/// 全量发光记录的内存按月/日分桶索引（启动 O(N) 建表，日常打卡 O(1) 增量更新）
struct ShineMonthIndex: Equatable, Sendable {
    static let empty = ShineMonthIndex()

    private(set) var totalRecordCount: Int = 0
    private(set) var totalWeightedSteps: Int = 0
    private(set) var bucketsByKey: [String: ShineMonthBucket] = [:]
    private(set) var availableYears: [Int] = []
    private(set) var sortedMonthKeys: [String] = []

    private var monthKeyByRecordId: [String: String] = [:]
    private var dayKeyByRecordId: [String: String] = [:]

    static func monthKey(year: Int, month: Int) -> String {
        String(format: "%04d-%02d", year, month)
    }

    static func dayKey(year: Int, month: Int, day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func build(from records: [ShineRecord], calendar: Calendar = .current) -> ShineMonthIndex {
        var index = ShineMonthIndex()
        for record in records {
            index.insert(record, calendar: calendar)
        }
        return index
    }

    mutating func insert(_ record: ShineRecord, calendar: Calendar = .current) {
        if monthKeyByRecordId[record.id] != nil {
            return
        }

        let date = Date(timeIntervalSince1970: TimeInterval(record.timestamp) / 1000.0)
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        let mKey = Self.monthKey(year: year, month: month)
        let dKey = Self.dayKey(year: year, month: month, day: day)
        let weight = record.effectiveWeight

        totalRecordCount += 1
        totalWeightedSteps += weight
        monthKeyByRecordId[record.id] = mKey
        dayKeyByRecordId[record.id] = dKey

        if var mBucket = bucketsByKey[mKey] {
            if let dIdx = mBucket.days.firstIndex(where: { $0.id == dKey }) {
                var dayBucket = mBucket.days[dIdx]
                // 按 timestamp 降序保持当日最新在前
                let insertPos = dayBucket.records.firstIndex(where: { $0.timestamp <= record.timestamp }) ?? dayBucket.records.endIndex
                dayBucket.records.insert(record, at: insertPos)
                dayBucket.totalWeight += weight
                dayBucket.hasGrand = dayBucket.hasGrand || record.isGrand
                mBucket.days[dIdx] = dayBucket
            } else {
                let newDay = ShineDayBucket(
                    id: dKey,
                    year: year,
                    month: month,
                    day: day,
                    records: [record],
                    totalWeight: weight,
                    hasGrand: record.isGrand
                )
                let pos = mBucket.days.firstIndex(where: { $0.day > day }) ?? mBucket.days.endIndex
                mBucket.days.insert(newDay, at: pos)
            }
            mBucket.recordCount += 1
            mBucket.totalWeightedSteps += weight
            bucketsByKey[mKey] = mBucket
        } else {
            let newDay = ShineDayBucket(
                id: dKey,
                year: year,
                month: month,
                day: day,
                records: [record],
                totalWeight: weight,
                hasGrand: record.isGrand
            )
            let newMonth = ShineMonthBucket(
                id: mKey,
                year: year,
                month: month,
                days: [newDay],
                recordCount: 1,
                totalWeightedSteps: weight
            )
            bucketsByKey[mKey] = newMonth
            refreshKeyOrder()
        }
    }

    @discardableResult
    mutating func remove(id: String) -> Bool {
        guard let mKey = monthKeyByRecordId.removeValue(forKey: id),
              let dKey = dayKeyByRecordId.removeValue(forKey: id),
              var mBucket = bucketsByKey[mKey],
              let dIdx = mBucket.days.firstIndex(where: { $0.id == dKey }),
              let rIdx = mBucket.days[dIdx].records.firstIndex(where: { $0.id == id }) else {
            return false
        }

        let removed = mBucket.days[dIdx].records.remove(at: rIdx)
        let weight = removed.effectiveWeight
        totalRecordCount = max(0, totalRecordCount - 1)
        totalWeightedSteps = max(0, totalWeightedSteps - weight)

        if mBucket.days[dIdx].records.isEmpty {
            mBucket.days.remove(at: dIdx)
        } else {
            mBucket.days[dIdx].totalWeight = max(0, mBucket.days[dIdx].totalWeight - weight)
            mBucket.days[dIdx].hasGrand = mBucket.days[dIdx].records.contains(where: \.isGrand)
        }

        if mBucket.days.isEmpty {
            bucketsByKey.removeValue(forKey: mKey)
            refreshKeyOrder()
        } else {
            mBucket.recordCount = max(0, mBucket.recordCount - 1)
            mBucket.totalWeightedSteps = max(0, mBucket.totalWeightedSteps - weight)
            bucketsByKey[mKey] = mBucket
        }
        return true
    }

    func todayStats(now: Date = Date(), calendar: Calendar = .current) -> (count: Int, weightedSteps: Int) {
        let comps = calendar.dateComponents([.year, .month, .day], from: now)
        guard let y = comps.year, let m = comps.month, let d = comps.day else {
            return (0, 0)
        }
        let mKey = Self.monthKey(year: y, month: m)
        let dKey = Self.dayKey(year: y, month: m, day: d)
        guard let dayBucket = bucketsByKey[mKey]?.days.first(where: { $0.id == dKey }) else {
            return (0, 0)
        }
        return (dayBucket.records.count, dayBucket.totalWeight)
    }

    func bucket(year: Int, month: Int) -> ShineMonthBucket? {
        bucketsByKey[Self.monthKey(year: year, month: month)]
    }

    func months(inYear year: Int) -> [ShineMonthBucket] {
        (1...12).compactMap { bucket(year: year, month: $0) }
    }

    private mutating func refreshKeyOrder() {
        sortedMonthKeys = bucketsByKey.keys.sorted(by: >)
        availableYears = Array(Set(bucketsByKey.values.map(\.year))).sorted(by: >)
    }
}
