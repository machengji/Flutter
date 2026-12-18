import Foundation

/// 习惯状态
enum HabitStatus: String, Codable, CaseIterable, Sendable {
    case active = "进行中"
    case stopped = "已停用"

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        switch raw {
        case "已停用", "已停止", "stopped", "paused":
            self = .stopped
        default:
            self = .active
        }
    }
}

/// 习惯滋养节奏类型（支持非每日频率，绝不把「非每天」强迫成每日考勤）
enum HabitRhythmKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case freeform = "随心滋养"
    case weeklyTarget = "每周几次"
    case specificDays = "指定星期"
    case dailyGentle = "每日轻润"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .freeform: return "无频次考核，做一次就算一次"
        case .weeklyTarget: return "按自然周达标，达标后安心留白"
        case .specificDays: return "只在选定星期出现，其余日自动歇着"
        case .dailyGentle: return "希望每天顺手做，仍可随时今日留白"
        }
    }
}

/// 习惯节奏配置（完全向后兼容老版本 nil）
struct HabitRhythm: Codable, Equatable, Sendable {
    var kind: HabitRhythmKind
    var weeklyTargetCount: Int?
    var weekdays: [Int]?

    static let freeform = HabitRhythm(kind: .freeform, weeklyTargetCount: nil, weekdays: nil)
    static let dailyGentle = HabitRhythm(kind: .dailyGentle, weeklyTargetCount: nil, weekdays: nil)

    static func weekly(_ count: Int) -> HabitRhythm {
        HabitRhythm(kind: .weeklyTarget, weeklyTargetCount: max(1, min(6, count)), weekdays: nil)
    }

    static func specificDays(_ days: [Int]) -> HabitRhythm {
        let valid = Array(Set(days.filter { (1...7).contains($0) })).sorted()
        return HabitRhythm(kind: .specificDays, weeklyTargetCount: nil, weekdays: valid.isEmpty ? [2, 4, 6] : valid)
    }

    /// 简短节奏摘要（如「随心」「每周 3 天」「工作日」「周一/三/五」「每日轻润」）
    var shortSummaryText: String {
        switch kind {
        case .freeform:
            return "随心"
        case .weeklyTarget:
            let target = max(1, min(6, weeklyTargetCount ?? 3))
            return "每周 \(target) 天"
        case .specificDays:
            let set = Set(weekdays ?? [])
            if set == Set([2, 3, 4, 5, 6]) { return "工作日" }
            if set == Set([1, 7]) { return "周末" }
            let names: [Int: String] = [2: "一", 3: "二", 4: "三", 5: "四", 6: "五", 7: "六", 1: "日"]
            let order = [2, 3, 4, 5, 6, 7, 1]
            let picked = order.filter { set.contains($0) }.compactMap { names[$0] }
            return picked.isEmpty ? "指定日" : "周" + picked.joined(separator: "/")
        case .dailyGentle:
            return "每日轻润"
        }
    }
}

/// 习惯当日正交状态（取代“做/没做”二元考卷）
enum HabitDailyState: Equatable, Sendable {
    case checkedToday
    case cycleSatisfied
    case offSchedule
    case restingToday
    case availableToday
    case dormant
}

/// 习惯双段分区切换（简单的地方「此刻顺手」 vs 积累的地方「习惯库」）
enum HabitPoolTab: String, CaseIterable, Identifiable, Sendable {
    case currentMoment = "此刻顺手"
    case library = "习惯库"

    var id: String { rawValue }
}

/// 习惯库筛选维度（零兜底，严格按真实字段过滤）
enum HabitLibraryFilter: Equatable, Hashable, Sendable {
    case all
    case core
    case byAnchor
    case unbound
    case window(AnchorRoughWindow)

    var title: String {
        switch self {
        case .all: return "全部"
        case .core: return "核心"
        case .byAnchor: return "按锚点"
        case .unbound: return "未绑锚点"
        case .window(let roughWindow): return roughWindow.shortLabel
        }
    }
}

/// 习惯轻装整理综合评分拆解（福格三要素 M/A/P + 添加时间顺序 T，满分 100，未标记维度严格记 0）
struct HabitFoggScoreBreakdown: Equatable, Sendable {
    let motivationScore: Int   // 0 / 6 / 24 / 40（未标记严格为 0）
    let abilityScore: Int      // 0 / 18 / 25（改小标题、30 秒起步微步或显式标记已够小）
    let promptScore: Int       // 0 / 20（是否绑定真实生活锚点）
    let timeOrderScore: Int    // 0...15（按真实 createTime 顺序线性加权，先添加优先）
    let hasAnyFoggSignal: Bool // 至少设置过 1 项福格要素

    var foggElementsScore: Int {
        motivationScore + abilityScore + promptScore
    }

    var totalScore: Int {
        foggElementsScore + timeOrderScore
    }
}

/// 微习惯模型（记录每日打卡时间戳历史、累计次数、弹性节奏、主动留白日与福格三要素整理状态，完整兼容历史导出 JSON）
struct HabitItem: Identifiable, Codable, Equatable, Sendable {
    static let builtinCelebrateId = "builtin_core_celebrate_habit"
    static let builtinSimplifyId = "builtin_core_simplify_habit"

    static func isBuiltinLockedId(_ id: String) -> Bool {
        id == builtinCelebrateId || id == builtinSimplifyId
    }

    var isBuiltinLocked: Bool { Self.isBuiltinLockedId(id) }

    var builtinPriority: Int {
        switch id {
        case Self.builtinCelebrateId: return 0
        case Self.builtinSimplifyId: return 1
        default: return 99
        }
    }

    /// 双基石常驻核心习惯的具体原理与实操介绍
    var builtinGuideText: String? {
        switch id {
        case Self.builtinCelebrateId:
            return "福格行为模型核心：大脑靠「即时正向情绪」记住好习惯。每做完一件小事，立刻微笑、握拳或按住圆章庆祝一次，就能把新行动稳稳刻进神经回路。"
        case Self.builtinSimplifyId:
            return "行动卡住往往不是意志力不够，而是第一步阻力太大。把太难的事不断拆小到「30 秒就能无痛动手」的微步，先动起来就赢了一半。"
        default:
            return nil
        }
    }

    var id: String
    var name: String
    var status: HabitStatus
    var createTime: Int64
    var totalDays: Int
    var completionHistory: [Int64]
    var isPinned: Bool
    var isCoreHabit: Bool
    var starterStep: String?
    // Build 11 向后兼容扩展字段（全部 Optional + decodeIfPresent 默认 nil，绝不篡改老数据）
    var rhythm: HabitRhythm? = nil
    var restDayKeys: [String]? = nil
    // 习惯轻装整理福格三要素与温和降档扩展字段（全部 Optional + decodeIfPresent 默认 nil，零隐式兜底）
    var motivationLevel: PlanMotivationLevel? = nil
    var actionAbilityTiny: Bool? = nil
    var foggReviewedAtMs: Int64? = nil
    var originalWarmName: String? = nil
    var lastTouchedAtMs: Int64? = nil
    // Build 14 福格 ABC 显式庆祝与温和生长/繁殖扩展字段（全部 Optional + decodeIfPresent 默认 nil，100% 向后兼容）
    var celebrationCue: String? = nil
    var gentleBaselineStep: String? = nil
    var grownFromHabitId: String? = nil
    var growthStageLevel: Int? = nil

    var effectiveLastTouchedMs: Int64 {
        lastTouchedAtMs ?? createTime
    }

    /// 是否曾做过「常温降档」改小标题（原始热血标题仍保留且与当前标题不同）
    var isWarmDowngraded: Bool {
        guard let orig = originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !orig.isEmpty else { return false }
        return orig != name
    }

    var trimmedStarterStep: String? {
        guard let v = starterStep?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
        return v
    }

    var trimmedCelebrationCue: String? {
        guard let v = celebrationCue?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
        return v
    }

    var trimmedGentleBaselineStep: String? {
        guard let v = gentleBaselineStep?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
        return v
    }

    enum CodingKeys: String, CodingKey {
        case id, name, status, createTime, totalDays, completionHistory, isPinned, isCoreHabit, starterStep
        case rhythm, restDayKeys
        case motivationLevel, actionAbilityTiny, foggReviewedAtMs, originalWarmName, lastTouchedAtMs
        case celebrationCue, gentleBaselineStep, grownFromHabitId, growthStageLevel
    }

    init(
        id: String = UUID().uuidString,
        name: String,
        status: HabitStatus = .active,
        createTime: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        totalDays: Int = 0,
        completionHistory: [Int64] = [],
        isPinned: Bool = false,
        isCoreHabit: Bool = false,
        starterStep: String? = nil,
        rhythm: HabitRhythm? = nil,
        restDayKeys: [String]? = nil,
        motivationLevel: PlanMotivationLevel? = nil,
        actionAbilityTiny: Bool? = nil,
        foggReviewedAtMs: Int64? = nil,
        originalWarmName: String? = nil,
        lastTouchedAtMs: Int64? = nil,
        celebrationCue: String? = nil,
        gentleBaselineStep: String? = nil,
        grownFromHabitId: String? = nil,
        growthStageLevel: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.status = status
        self.createTime = createTime
        self.totalDays = totalDays
        self.completionHistory = completionHistory
        self.isPinned = isPinned
        self.isCoreHabit = isCoreHabit
        self.starterStep = starterStep
        self.rhythm = rhythm
        self.restDayKeys = restDayKeys
        self.motivationLevel = motivationLevel
        self.actionAbilityTiny = actionAbilityTiny
        self.foggReviewedAtMs = foggReviewedAtMs
        self.originalWarmName = originalWarmName
        self.lastTouchedAtMs = lastTouchedAtMs
        self.celebrationCue = celebrationCue
        self.gentleBaselineStep = gentleBaselineStep
        self.grownFromHabitId = grownFromHabitId
        self.growthStageLevel = growthStageLevel
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        status = (try? container.decode(HabitStatus.self, forKey: .status)) ?? .active
        createTime = (try? container.decode(Int64.self, forKey: .createTime)) ?? Int64(Date().timeIntervalSince1970 * 1000)
        totalDays = try container.decodeIfPresent(Int.self, forKey: .totalDays) ?? 0
        completionHistory = try container.decodeIfPresent([Int64].self, forKey: .completionHistory) ?? []
        isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        isCoreHabit = try container.decodeIfPresent(Bool.self, forKey: .isCoreHabit) ?? false
        starterStep = try container.decodeIfPresent(String.self, forKey: .starterStep)
        rhythm = try container.decodeIfPresent(HabitRhythm.self, forKey: .rhythm)
        restDayKeys = try container.decodeIfPresent([String].self, forKey: .restDayKeys)
        motivationLevel = try container.decodeIfPresent(PlanMotivationLevel.self, forKey: .motivationLevel)
        actionAbilityTiny = try container.decodeIfPresent(Bool.self, forKey: .actionAbilityTiny)
        foggReviewedAtMs = try container.decodeIfPresent(Int64.self, forKey: .foggReviewedAtMs)
        originalWarmName = try container.decodeIfPresent(String.self, forKey: .originalWarmName)
        lastTouchedAtMs = try container.decodeIfPresent(Int64.self, forKey: .lastTouchedAtMs)
        celebrationCue = try container.decodeIfPresent(String.self, forKey: .celebrationCue)
        gentleBaselineStep = try container.decodeIfPresent(String.self, forKey: .gentleBaselineStep)
        grownFromHabitId = try container.decodeIfPresent(String.self, forKey: .grownFromHabitId)
        growthStageLevel = try container.decodeIfPresent(Int.self, forKey: .growthStageLevel)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(status, forKey: .status)
        try container.encode(createTime, forKey: .createTime)
        try container.encode(totalDays, forKey: .totalDays)
        try container.encode(completionHistory, forKey: .completionHistory)
        try container.encode(isPinned, forKey: .isPinned)
        try container.encode(isCoreHabit, forKey: .isCoreHabit)
        try container.encodeIfPresent(starterStep, forKey: .starterStep)
        try container.encodeIfPresent(rhythm, forKey: .rhythm)
        try container.encodeIfPresent(restDayKeys, forKey: .restDayKeys)
        try container.encodeIfPresent(motivationLevel, forKey: .motivationLevel)
        try container.encodeIfPresent(actionAbilityTiny, forKey: .actionAbilityTiny)
        try container.encodeIfPresent(foggReviewedAtMs, forKey: .foggReviewedAtMs)
        try container.encodeIfPresent(originalWarmName, forKey: .originalWarmName)
        try container.encodeIfPresent(lastTouchedAtMs, forKey: .lastTouchedAtMs)
        try container.encodeIfPresent(celebrationCue, forKey: .celebrationCue)
        try container.encodeIfPresent(gentleBaselineStep, forKey: .gentleBaselineStep)
        try container.encodeIfPresent(grownFromHabitId, forKey: .grownFromHabitId)
        try container.encodeIfPresent(growthStageLevel, forKey: .growthStageLevel)
    }

    static func formatDayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 1970
        let m = comps.month ?? 1
        let d = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// 计算今日（或指定日期）已真实打卡次数
    func todayCheckCount(referenceDate: Date = Date(), calendar: Calendar = .current) -> Int {
        let dayStart = calendar.startOfDay(for: referenceDate)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
        let startMs = Int64(dayStart.timeIntervalSince1970 * 1000)
        let endMs = Int64(dayEnd.timeIntervalSince1970 * 1000)
        return completionHistory.filter { $0 >= startMs && $0 < endMs }.count
    }

    /// 检查某日是否被用户主动标记为「今日留白」
    func isResting(on date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let keys = restDayKeys, !keys.isEmpty else { return false }
        return keys.contains(Self.formatDayKey(date, calendar: calendar))
    }

    /// 按自然周（周一至周日）统计本周真实打卡去重自然日数
    func weekCheckedUniqueDayCount(referenceDate: Date = Date(), calendar: Calendar = .current) -> Int {
        let refDayStart = calendar.startOfDay(for: referenceDate)
        let weekday = calendar.component(.weekday, from: refDayStart)
        let daysFromMonday = (weekday + 5) % 7
        guard let weekStart = calendar.date(byAdding: .day, value: -daysFromMonday, to: refDayStart),
              let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) else {
            return 0
        }
        let startMs = Int64(weekStart.timeIntervalSince1970 * 1000)
        let endMs = Int64(weekEnd.timeIntervalSince1970 * 1000)
        var uniqueKeys = Set<String>()
        for ts in completionHistory where ts >= startMs && ts < endMs {
            uniqueKeys.insert(Self.formatDayKey(Date(timeIntervalSince1970: TimeInterval(ts) / 1000.0), calendar: calendar))
        }
        return uniqueKeys.count
    }

    /// 判断指定日期是否属于该习惯的计划日（仅 .specificDays 限制星期，其余均返回 true）
    func isScheduled(on date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let rhythm, rhythm.kind == .specificDays else { return true }
        let days = rhythm.weekdays ?? []
        guard !days.isEmpty else { return true }
        let wd = calendar.component(.weekday, from: date)
        return days.contains(wd)
    }

    /// 计算习惯在指定日期的四态正交状态（绝不造假、绝不静默把历史旧数据按每日考核）
    func dailyState(on date: Date = Date(), calendar: Calendar = .current) -> HabitDailyState {
        if status == .stopped { return .dormant }
        if todayCheckCount(referenceDate: date, calendar: calendar) > 0 { return .checkedToday }
        if isResting(on: date, calendar: calendar) { return .restingToday }
        if let rhythm, rhythm.kind == .weeklyTarget,
           let target = rhythm.weeklyTargetCount, target > 0,
           weekCheckedUniqueDayCount(referenceDate: date, calendar: calendar) >= target {
            return .cycleSatisfied
        }
        if !isScheduled(on: date, calendar: calendar) { return .offSchedule }
        return .availableToday
    }

    /// 计算距最近一次真实打卡的自然日间隔；无真实历史记录返回 nil（排除新建习惯首次打卡）
    func daysSinceLastCheck(referenceDate: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let latestMs = completionHistory.max() else { return nil }
        let lastDate = Date(timeIntervalSince1970: TimeInterval(latestMs) / 1000.0)
        let lastDayStart = calendar.startOfDay(for: lastDate)
        let refDayStart = calendar.startOfDay(for: referenceDate)
        let diff = calendar.dateComponents([.day], from: lastDayStart, to: refDayStart).day ?? 0
        return max(0, diff)
    }

    /// 展示用简短节奏标签（历史 nil 展示「随心」）
    var rhythmDisplayLabel: String {
        rhythm?.shortSummaryText ?? "随心"
    }

    /// 真实打卡累计达到 7 次及以上，可轻声邀请体验「温和生长 / 同锚点繁殖」
    var isReadyForGentleGrowth: Bool {
        status == .active && totalDays >= 7
    }
}

/// 本土微习惯配方灵感（含福格经典「毛伊习惯」及日常高适配顺手配方）
struct TinyHabitRecipe: Identifiable, Equatable, Sendable {
    let id: String
    let categoryTag: String
    let title: String
    let anchorCue: String
    let starterStep: String
    let celebrationCue: String
    let roughWindow: AnchorRoughWindow
    let defaultTime: String
    let isMauiHabit: Bool
    let storyNote: String
}

enum TinyHabitRecipeCatalog {
    static let allRecipes: [TinyHabitRecipe] = [
        TinyHabitRecipe(
            id: "recipe_maui",
            categoryTag: "福格经典 · 晨起",
            title: "毛伊清晨微光",
            anchorCue: "双脚一落床踩地之后",
            starterStep: "深呼吸一口，轻声说「今天会是个好日子」",
            celebrationCue: "嘴角微扬点个头，心里放一颗暖光",
            roughWindow: .morning,
            defaultTime: "07:30",
            isMauiHabit: true,
            storyNote: "BJ 福格验证数万人的经典配方，用 2 秒开启晨间正面基调"
        ),
        TinyHabitRecipe(
            id: "recipe_water",
            categoryTag: "身体关照 · 晨起",
            title: "接温水抿一口",
            anchorCue: "把牙刷放回杯子之后",
            starterStep: "倒半杯温水，先抿一大口润润嗓子",
            celebrationCue: "轻轻舒一口气，夸自己「很会照顾自己」",
            roughWindow: .morning,
            defaultTime: "08:00",
            isMauiHabit: false,
            storyNote: "顺手搭在洗漱收尾动作上，零额外心力负担"
        ),
        TinyHabitRecipe(
            id: "recipe_floss",
            categoryTag: "健康守护 · 晚间",
            title: "用牙线清洁 1 颗牙",
            anchorCue: "晚间刷完牙漱完口之后",
            starterStep: "抽出一段牙线，只认真清 1 颗牙缝",
            celebrationCue: "对着镜子眨眨眼，心里比个「赞」",
            roughWindow: .night,
            defaultTime: "22:30",
            isMauiHabit: false,
            storyNote: "把门槛缩到“只清 1 颗”，通常顺手就多清了几颗"
        ),
        TinyHabitRecipe(
            id: "recipe_shoulder",
            categoryTag: "久坐解压 · 午后",
            title: "合电脑绕肩 2 圈",
            anchorCue: "下班合上笔记本电脑之后",
            starterStep: "站起身向后慢慢绕动肩膀 2 圈",
            celebrationCue: "静静呼出长气，手按胸口「辛苦啦」",
            roughWindow: .evening,
            defaultTime: "18:30",
            isMauiHabit: false,
            storyNote: "最适合工位或书桌的静默防社死微习惯"
        ),
        TinyHabitRecipe(
            id: "recipe_lunch_walk",
            categoryTag: "体态轻活 · 午间",
            title: "饭后站立 30 秒",
            anchorCue: "吃完午饭放下筷子之后",
            starterStep: "先站起来看窗外远方 30 秒再坐下",
            celebrationCue: "在心里给自己点亮一朵小绿叶",
            roughWindow: .noon,
            defaultTime: "12:30",
            isMauiHabit: false,
            storyNote: "公开场合也零尴尬，温和减轻午后犯困"
        ),
        TinyHabitRecipe(
            id: "recipe_home_entry",
            categoryTag: "心情切换 · 归家",
            title: "进门放下重担深呼吸",
            anchorCue: "回家顺手挂好钥匙之后",
            starterStep: "站定缓慢呼气 3 秒，把工作情绪留在门外",
            celebrationCue: "暗暗微笑，对自己说「安全回到港湾」",
            roughWindow: .evening,
            defaultTime: "19:30",
            isMauiHabit: false,
            storyNote: "给下班与生活之间切出一条温柔分界线"
        ),
        TinyHabitRecipe(
            id: "recipe_reading",
            categoryTag: "静心充电 · 睡前",
            title: "翻开书读 1 句话",
            anchorCue: "睡前给手机插好充电线之后",
            starterStep: "拿起枕边书翻开读完任意 1 句话",
            celebrationCue: "轻轻合书抚过封面，微笑点头",
            roughWindow: .night,
            defaultTime: "22:45",
            isMauiHabit: false,
            storyNote: "插上手机那刻把注意力无缝交接给纸质书"
        ),
        TinyHabitRecipe(
            id: "recipe_tidying",
            categoryTag: "秩序留白 · 睡前",
            title: "归位桌面 1 件小物",
            anchorCue: "夜里关掉台灯准备起身时",
            starterStep: "只把桌面上最顺手的一支笔或水杯放回原位",
            celebrationCue: "默念一声「明早会谢谢现在的自己」",
            roughWindow: .night,
            defaultTime: "22:15",
            isMauiHabit: false,
            storyNote: "1 件就好，绝不把微步扩成大扫除"
        )
    ]
}
