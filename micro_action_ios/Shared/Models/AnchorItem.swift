import Foundation

/// 锚点重复周期
enum AnchorRepeatCycle: String, Codable, CaseIterable, Sendable {
    case daily = "每天"
    case weekdays = "工作日"
    case weekends = "周末"
    case weekly = "每周"
    case monthly = "每月"

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        switch raw {
        case "工作日", "weekdays":
            self = .weekdays
        case "周末", "休息日", "weekends":
            self = .weekends
        case "每周", "每周一次", "weekly":
            self = .weekly
        case "每月", "每月一次", "monthly":
            self = .monthly
        default:
            self = .daily
        }
    }
}

/// 锚点大致生活时段（无手机心智触达 & 桌面小组件静默匹配）
enum AnchorRoughWindow: String, Codable, CaseIterable, Identifiable, Sendable {
    case morning = "晨起"
    case noon = "午间"
    case evening = "傍晚"
    case night = "睡前"

    var id: String { rawValue }
    var shortLabel: String { rawValue }

    var timeRangeHint: String {
        switch self {
        case .morning: return "05:00 – 11:29"
        case .noon: return "11:30 – 16:59"
        case .evening: return "17:00 – 20:59"
        case .night: return "21:00 – 04:59"
        }
    }

    var iconName: String {
        switch self {
        case .morning: return "sunrise.fill"
        case .noon: return "sun.max.fill"
        case .evening: return "sunset.fill"
        case .night: return "moon.stars.fill"
        }
    }

    static func current(for date: Date = Date(), calendar: Calendar = .current) -> AnchorRoughWindow {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let mins = (comps.hour ?? 8) * 60 + (comps.minute ?? 0)
        if mins >= 5 * 60 && mins < 11 * 60 + 30 { return .morning }
        if mins >= 11 * 60 + 30 && mins < 17 * 60 { return .noon }
        if mins >= 17 * 60 && mins < 21 * 60 { return .evening }
        return .night
    }
}

/// 锚点触发双轨模式（100% 保留固定时间，并列新增生活尾动作与双轨并行）
enum AnchorTriggerTrack: String, Codable, CaseIterable, Identifiable, Sendable {
    case dualTrack = "双轨并行"
    case lifeCue = "生活动作"
    case timedClock = "固定时间"

    var id: String { rawValue }
    var shortTitle: String { rawValue }

    var subtitle: String {
        switch self {
        case .dualTrack: return "到点通知 + 脑海尾动作/视线物双保险"
        case .lifeCue: return "不靠手机响铃，借生活动作自然想起"
        case .timedClock: return "按固定 HH:mm 时间与周期准点提醒"
        }
    }
}

/// 福格时间锚点模型（完整兼容 Flutter 历史导出 JSON 的 time / repeatMode / isReminderEnabled 字段）
struct AnchorItem: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var name: String
    var triggerTime: String // "HH:mm"
    var repeatCycle: AnchorRepeatCycle
    var weeklyWeekday: Int // 1=周日, 2=周一 ... 7=周六
    var monthlyDay: Int    // 1...31
    var reminderEnabled: Bool
    var alarmEnabled: Bool // 是否开启附加闹钟强提醒（时效性通知 + 间隔连响 3 次 + 5 分钟再响）
    var planIds: [String]
    var habitIds: [String]
    var createTime: Int64

    // Build 13 双轨无手机心智引擎扩展字段（全部 Optional + decodeIfPresent 默认 nil，零隐式兜底）
    var triggerTrack: AnchorTriggerTrack? = nil
    var lifeCueAction: String? = nil
    var roughWindow: AnchorRoughWindow? = nil
    var physicalCue: String? = nil
    var naturalRecallCount: Int? = nil
    var lastNaturalRecallMs: Int64? = nil
    var rehearsedAtMs: Int64? = nil

    enum CodingKeys: String, CodingKey {
        case id, name, triggerTime, time, repeatCycle, repeatMode
        case weeklyWeekday, monthlyDay, reminderEnabled, isReminderEnabled, alarmEnabled
        case planIds, habitIds, createTime
        case triggerTrack, lifeCueAction, roughWindow, physicalCue
        case naturalRecallCount, lastNaturalRecallMs, rehearsedAtMs
    }

    init(
        id: String = UUID().uuidString,
        name: String,
        triggerTime: String = "08:30",
        repeatCycle: AnchorRepeatCycle = .daily,
        weeklyWeekday: Int = 2,
        monthlyDay: Int = 1,
        reminderEnabled: Bool = true,
        alarmEnabled: Bool = false,
        planIds: [String] = [],
        habitIds: [String] = [],
        createTime: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        triggerTrack: AnchorTriggerTrack? = nil,
        lifeCueAction: String? = nil,
        roughWindow: AnchorRoughWindow? = nil,
        physicalCue: String? = nil,
        naturalRecallCount: Int? = nil,
        lastNaturalRecallMs: Int64? = nil,
        rehearsedAtMs: Int64? = nil
    ) {
        self.id = id
        self.name = name
        self.triggerTime = triggerTime
        self.repeatCycle = repeatCycle
        self.weeklyWeekday = min(7, max(1, weeklyWeekday))
        self.monthlyDay = min(31, max(1, monthlyDay))
        self.reminderEnabled = reminderEnabled
        self.alarmEnabled = alarmEnabled
        self.planIds = planIds
        self.habitIds = habitIds
        self.createTime = createTime
        self.triggerTrack = triggerTrack
        self.lifeCueAction = lifeCueAction
        self.roughWindow = roughWindow
        self.physicalCue = physicalCue
        self.naturalRecallCount = naturalRecallCount
        self.lastNaturalRecallMs = lastNaturalRecallMs
        self.rehearsedAtMs = rehearsedAtMs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        triggerTrack = try c.decodeIfPresent(AnchorTriggerTrack.self, forKey: .triggerTrack)
        let nativeTime = try c.decodeIfPresent(String.self, forKey: .triggerTime)
        let flutterTime = try c.decodeIfPresent(String.self, forKey: .time)
        triggerTime = nativeTime ?? flutterTime ?? (triggerTrack == .lifeCue ? "" : "08:30")
        let nativeCycle = try c.decodeIfPresent(AnchorRepeatCycle.self, forKey: .repeatCycle)
        let flutterCycle = try c.decodeIfPresent(AnchorRepeatCycle.self, forKey: .repeatMode)
        repeatCycle = nativeCycle ?? flutterCycle ?? .daily
        weeklyWeekday = min(7, max(1, try c.decodeIfPresent(Int.self, forKey: .weeklyWeekday) ?? 2))
        monthlyDay = min(31, max(1, try c.decodeIfPresent(Int.self, forKey: .monthlyDay) ?? 1))
        let nativeRem = try c.decodeIfPresent(Bool.self, forKey: .reminderEnabled)
        let flutterRem = try c.decodeIfPresent(Bool.self, forKey: .isReminderEnabled)
        reminderEnabled = nativeRem ?? flutterRem ?? true
        alarmEnabled = try c.decodeIfPresent(Bool.self, forKey: .alarmEnabled) ?? false
        planIds = try c.decodeIfPresent([String].self, forKey: .planIds) ?? []
        habitIds = try c.decodeIfPresent([String].self, forKey: .habitIds) ?? []
        createTime = try c.decodeIfPresent(Int64.self, forKey: .createTime) ?? Int64(Date().timeIntervalSince1970 * 1000)
        lifeCueAction = try c.decodeIfPresent(String.self, forKey: .lifeCueAction)
        roughWindow = try c.decodeIfPresent(AnchorRoughWindow.self, forKey: .roughWindow)
        physicalCue = try c.decodeIfPresent(String.self, forKey: .physicalCue)
        naturalRecallCount = try c.decodeIfPresent(Int.self, forKey: .naturalRecallCount)
        lastNaturalRecallMs = try c.decodeIfPresent(Int64.self, forKey: .lastNaturalRecallMs)
        rehearsedAtMs = try c.decodeIfPresent(Int64.self, forKey: .rehearsedAtMs)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(triggerTime, forKey: .triggerTime)
        try c.encode(repeatCycle, forKey: .repeatCycle)
        try c.encode(weeklyWeekday, forKey: .weeklyWeekday)
        try c.encode(monthlyDay, forKey: .monthlyDay)
        try c.encode(reminderEnabled, forKey: .reminderEnabled)
        try c.encode(alarmEnabled, forKey: .alarmEnabled)
        try c.encode(planIds, forKey: .planIds)
        try c.encode(habitIds, forKey: .habitIds)
        try c.encode(createTime, forKey: .createTime)
        try c.encodeIfPresent(triggerTrack, forKey: .triggerTrack)
        try c.encodeIfPresent(lifeCueAction, forKey: .lifeCueAction)
        try c.encodeIfPresent(roughWindow, forKey: .roughWindow)
        try c.encodeIfPresent(physicalCue, forKey: .physicalCue)
        try c.encodeIfPresent(naturalRecallCount, forKey: .naturalRecallCount)
        try c.encodeIfPresent(lastNaturalRecallMs, forKey: .lastNaturalRecallMs)
        try c.encodeIfPresent(rehearsedAtMs, forKey: .rehearsedAtMs)
    }

    var effectiveTriggerTrack: AnchorTriggerTrack {
        if let triggerTrack { return triggerTrack }
        let hasCue = !(lifeCueAction?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        return hasCue ? .dualTrack : .timedClock
    }

    var trimmedLifeCueAction: String? {
        guard let v = lifeCueAction?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
        return v
    }

    var trimmedPhysicalCue: String? {
        guard let v = physicalCue?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
        return v
    }

    var inferredRoughWindow: AnchorRoughWindow? {
        if let roughWindow { return roughWindow }
        guard let hm = hourAndMinute else { return nil }
        let mins = hm.hour * 60 + hm.minute
        if mins >= 5 * 60 && mins < 11 * 60 + 30 { return .morning }
        if mins >= 11 * 60 + 30 && mins < 17 * 60 { return .noon }
        if mins >= 17 * 60 && mins < 21 * 60 { return .evening }
        return .night
    }

    var displayTriggerBadge: String {
        if effectiveTriggerTrack == .lifeCue {
            return inferredRoughWindow?.shortLabel ?? "生活锚点"
        }
        return triggerTime
    }

    var hourAndMinute: (hour: Int, minute: Int)? {
        let parts = triggerTime.split(separator: ":")
        guard parts.count == 2,
              let h = Int(parts[0]),
              let m = Int(parts[1]),
              (0...23).contains(h),
              (0...59).contains(m) else {
            return nil
        }
        return (h, m)
    }

    static func weekdayDisplayName(_ weekday: Int) -> String {
        switch weekday {
        case 1: return "周日"
        case 2: return "周一"
        case 3: return "周二"
        case 4: return "周三"
        case 5: return "周四"
        case 6: return "周五"
        case 7: return "周六"
        default: return "周一"
        }
    }

    /// 完整可读周期描述（如「每天」「每周三」「每月15日」）
    var scheduleLabel: String {
        switch repeatCycle {
        case .daily: return "每天"
        case .weekdays: return "工作日"
        case .weekends: return "周末"
        case .weekly: return "每\(Self.weekdayDisplayName(weeklyWeekday))"
        case .monthly: return "每月\(monthlyDay)日"
        }
    }

    /// 计算当前时间之后真正下一次触发的精确日期（严格匹配每天/工作日/周末/每周/每月规则）
    func nextFireDate(after now: Date = Date(), calendar: Calendar = .current) -> Date? {
        guard let hm = hourAndMinute else { return nil }
        let startOfToday = calendar.startOfDay(for: now)

        for dayOffset in 0...62 {
            guard let dayDate = calendar.date(byAdding: .day, value: dayOffset, to: startOfToday) else { continue }
            let wd = calendar.component(.weekday, from: dayDate)
            let dayOfMonth = calendar.component(.day, from: dayDate)

            let matchesCycle: Bool
            switch repeatCycle {
            case .daily:
                matchesCycle = true
            case .weekdays:
                matchesCycle = (2...6).contains(wd)
            case .weekends:
                matchesCycle = (wd == 1 || wd == 7)
            case .weekly:
                matchesCycle = (wd == weeklyWeekday)
            case .monthly:
                matchesCycle = (dayOfMonth == monthlyDay)
            }

            guard matchesCycle else { continue }

            var comps = calendar.dateComponents([.year, .month, .day], from: dayDate)
            comps.hour = hm.hour
            comps.minute = hm.minute
            comps.second = 0

            if let candidate = calendar.date(from: comps), candidate > now {
                return candidate
            }
        }
        return nil
    }

    /// 下一节拍的可读时间摘要（如「今天 · 每天」「明天 · 工作日」「周六 · 周末」「12月1日 · 每月1日」）
    func nextFireSummary(after now: Date = Date(), calendar: Calendar = .current) -> String {
        guard let fireDate = nextFireDate(after: now, calendar: calendar) else {
            return scheduleLabel
        }
        if calendar.isDateInToday(fireDate) {
            return "今天 · \(scheduleLabel)"
        }
        if calendar.isDateInTomorrow(fireDate) {
            return "明天 · \(scheduleLabel)"
        }
        let startNow = calendar.startOfDay(for: now)
        let startFire = calendar.startOfDay(for: fireDate)
        let days = calendar.dateComponents([.day], from: startNow, to: startFire).day ?? 0
        if days < 7 {
            let wd = calendar.component(.weekday, from: fireDate)
            let wdText = Self.weekdayDisplayName(wd)
            return repeatCycle == .weekly ? "本\(wdText)" : "\(wdText) · \(scheduleLabel)"
        }
        let month = calendar.component(.month, from: fireDate)
        let day = calendar.component(.day, from: fireDate)
        return "\(month)月\(day)日 · \(scheduleLabel)"
    }
}
