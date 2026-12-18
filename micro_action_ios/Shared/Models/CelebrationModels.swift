import Foundation
import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

/// 应用深浅外观模式（跟随系统 / 清晨森雾 / 深森月夜）
enum AppAppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "清晨森雾"
        case .dark: return "深森月夜"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// 今日电量自校准两档（轻盈 / 低电量）
enum DailyEnergyLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case light = "light"
    case low = "low"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .light: return "顺手轻盈"
        case .low: return "低电量"
        }
    }

    var shortLabel: String {
        switch self {
        case .light: return "轻盈"
        case .low: return "低电量"
        }
    }

    var iconName: String {
        switch self {
        case .light: return "sun.max.fill"
        case .low: return "moon.fill"
        }
    }

    var gentleSubtitle: String {
        switch self {
        case .light: return "今日小木盘保留最多 3 件轻任务"
        case .low: return "只专注完成今日小木盘里的任务"
        }
    }

    var deskCapacity: Int {
        switch self {
        case .light: return 3
        case .low: return 1
        }
    }
}

/// 真实可溯源名人名言与传世诗词条目
struct FamousQuoteItem: Codable, Equatable, Sendable {
    let text: String
    let author: String
    let source: String?

    var attributionLine: String {
        if let rawSrc = source?.trimmingCharacters(in: .whitespacesAndNewlines) {
            let trimmedChars = CharacterSet(charactersIn: "《》<>「」『』()（） ")
            let cleanedSrc = rawSrc.trimmingCharacters(in: trimmedChars)
            if !cleanedSrc.isEmpty {
                return "—— \(author)《\(cleanedSrc)》"
            }
        }
        return "—— \(author)"
    }
}

/// 庆祝节奏模式（默认每步精美收藏卡）
enum CelebrationRhythmMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case alwaysFull = "alwaysFull"
    case smart = "smart"
    case quietToast = "quietToast"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .alwaysFull: return "每步精美仪式"
        case .smart: return "智能分层"
        case .quietToast: return "轻盈邮票条"
        }
    }

    var subtitle: String {
        switch self {
        case .alwaysFull:
            return "每次完成小事都展开精装手帐收藏卡，支持单手轻点 0.34s 落印或 0ms 瞬收，不错过任何一次温柔肯定"
        case .smart:
            return "今日首胜、完整愿望与里程碑展精装收藏卡；子步与 30 秒内连打走高定邮票微卡，可一键升格落印"
        case .quietToast:
            return "平时以高定手帐邮票微卡不打断心流，点右侧「盖章留念」即可 0ms 升格精装收藏卡"
        }
    }
}

/// 分层庆祝级别（L1 轻浮条 / L2 完整海报 / L3 里程碑盛典 / Replay 历史重温）
enum CelebrationTier: String, Codable, Equatable, Sendable {
    case l1 = "L1"
    case l2 = "L2"
    case l3 = "L3"
    case replay = "replay"

    static let grand: CelebrationTier = .l3
}

/// 庆祝动作场景分组（防社死切换：全部 / 公开静默 / 居家雀跃 / 深夜舒缓）
enum CelebrationRitualScene: String, Codable, CaseIterable, Identifiable, Sendable {
    case all = "all"
    case publicDiscrete = "publicDiscrete"
    case homeJoy = "homeJoy"
    case bedtimeCalm = "bedtimeCalm"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部分组"
        case .publicDiscrete: return "公开静默防社死"
        case .homeJoy: return "居家雀跃放光"
        case .bedtimeCalm: return "深夜柔光睡前"
        }
    }

    var shortBadge: String {
        switch self {
        case .all: return "全场景"
        case .publicDiscrete: return "工位静音"
        case .homeJoy: return "居家舒展"
        case .bedtimeCalm: return "睡前静心"
        }
    }

    var subtitle: String {
        switch self {
        case .all: return "从全部已启用的庆祝微动作中随机挑选"
        case .publicDiscrete: return "仅挑选眼神点头、指尖轻弹等外人几乎察觉不到的隐蔽仪式"
        case .homeJoy: return "适合独处或在家时，痛快张开双臂或小声喝彩"
        case .bedtimeCalm: return "温柔不提神，适合晚间给情绪盖上暖被子"
        }
    }

    var presetRituals: [String] {
        switch self {
        case .all:
            return CelebrationRitualScene.homeJoy.presetRituals
                + CelebrationRitualScene.publicDiscrete.presetRituals
                + CelebrationRitualScene.bedtimeCalm.presetRituals
        case .publicDiscrete:
            return [
                "悄悄握一下拳再松开，谢谢认真迈步的自己",
                "嘴角微微上扬 2 秒，感受此刻的松弛",
                "慢喝一口温水，允许自己停顿三秒",
                "轻揉两下眉心或虎口，把紧绷慢慢化开",
                "挑一句最偏心自己的话默念一遍，嘴角翘起来",
                "悄悄竖起桌下的大拇指，眼神笃定地点点头"
            ]
        case .homeJoy:
            return [
                "原地轻轻蹦半下，像刚捡到一颗糖的小孩",
                "在心里放一把金色小烟花，大声夸自己「干得漂亮！」",
                "双手举高比个大大的耶，给自己欢呼两秒",
                "轻拍两下自己的头顶或肩膀，认真说声「好厉害！」",
                "对着空气和自己击个掌，啪！这一步超帅",
                "像小圆雀一样抖抖翅膀，甩掉所有沉重只留开心",
                "双臂向上轻轻舒展，拉开紧绷的背脊"
            ]
        case .bedtimeCalm:
            return [
                "把双手交叠轻放在胸口，感受呼吸起伏",
                "闭上眼睛停两秒，安静记住此刻的暖意",
                "呼出一口长气，让肩膀轻轻沉下来 2 秒",
                "深吸一口气再笑着吐出来，给今天的快乐存个档",
                "闭眼微笑两秒，像给今天的月亮盖上暖绒被"
            ]
        }
    }
}

/// 发光记录来源类型
enum ShineSourceKind: String, Codable, Equatable, Sendable {
    case plan
    case subStep
    case habit
    case anchor
    case companionStillOnPath
    case growthMorningLight
    case welcomeContract
    case mindfulRelease
    case naturalRecallAnchor
    case joyCelebration
    case rehearsalLoop
    case flashBlitz
    case pearlShift
    case oldKnotUntangled
    case emotionWeatherCare
}

/// 庆祝卡片 5 频道内容类型（彩虹屁 / 土味情话 / 冷笑话 / 名人名言 / 松弛签）
enum CelebrationContentKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case praise
    case sweet
    case joke
    case famous
    case fortune

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .praise: return "彩虹屁"
        case .sweet: return "土味情话"
        case .joke: return "冷笑话"
        case .famous: return "名人名言"
        case .fortune: return "松弛签"
        }
    }

    var eyebrowLabel: String {
        switch self {
        case .praise: return "内在小孩肯定"
        case .sweet: return "微甜治愈情话"
        case .joke: return "轻松一笑"
        case .famous: return "经典名句寄语"
        case .fortune: return "今日松弛签"
        }
    }
}

/// 单次微步发光记录（对应成长树上的叶片，支持 1~3 档露珠体量权重并向后兼容旧版 JSON）
struct ShineRecord: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var timestamp: Int64
    var title: String
    var isGrand: Bool
    var colorSeed: Int
    var stepWeight: Int? = nil
    var sourceKind: ShineSourceKind? = nil

    var effectiveWeight: Int {
        max(1, stepWeight ?? 1)
    }

    enum CodingKeys: String, CodingKey {
        case id, timestamp, title, isGrand, colorSeed, stepWeight, sourceKind
    }

    init(
        id: String = UUID().uuidString,
        timestamp: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        title: String,
        isGrand: Bool = false,
        colorSeed: Int = Int.random(in: 0..<6),
        stepWeight: Int? = nil,
        sourceKind: ShineSourceKind? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.title = title
        self.isGrand = isGrand
        self.colorSeed = colorSeed
        self.stepWeight = stepWeight
        self.sourceKind = sourceKind
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        timestamp = try c.decode(Int64.self, forKey: .timestamp)
        title = try c.decode(String.self, forKey: .title)
        isGrand = try c.decodeIfPresent(Bool.self, forKey: .isGrand) ?? false
        colorSeed = try c.decodeIfPresent(Int.self, forKey: .colorSeed) ?? 0
        stepWeight = try c.decodeIfPresent(Int.self, forKey: .stepWeight)
        sourceKind = (try? c.decodeIfPresent(ShineSourceKind.self, forKey: .sourceKind)) ?? nil
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(timestamp, forKey: .timestamp)
        try c.encode(title, forKey: .title)
        try c.encode(isGrand, forKey: .isGrand)
        try c.encode(colorSeed, forKey: .colorSeed)
        try c.encodeIfPresent(stepWeight, forKey: .stepWeight)
        try c.encodeIfPresent(sourceKind, forKey: .sourceKind)
    }
}

/// 庆祝海报布局与动画样式（可在设置中自由切换）
enum CelebrationLayoutStyle: String, Codable, CaseIterable, Sendable {
    case classicSpotlight = "classicSpotlight"
    case classicFirework = "classicFirework"
    case waxStamp = "waxStamp"

    var displayName: String {
        switch self {
        case .classicSpotlight: return "森系花信版"
        case .classicFirework: return "春风花瓣版"
        case .waxStamp: return "火漆盖章版"
        }
    }

    init(fromRawCompat raw: String) {
        self = CelebrationLayoutStyle(rawValue: raw) ?? .classicFirework
    }
}

/// L1 轻盈底部浮条事件载荷（2.8 秒自动收起，支持点击「盖章留念」直接升格 L2/L3 海报）
struct MicroShineToastPayload: Identifiable, Equatable, Sendable {
    let id: Int
    let actionTitle: String
    let sourceKind: ShineSourceKind
    let stepNumberToday: Int
    let linkedShineRecordIds: [String]
    let milestoneLabel: String?
    let quote: String
}

/// 触发全屏高光庆祝海报的事件载荷（0ms 落库后展示，固化当时当日步数与关联记录 ID）
struct CelebrationPayload: Identifiable, Equatable, Sendable {
    let id: Int
    let actionTitle: String
    let quote: String
    var sweetQuote: String? = nil
    var jokeQuote: String? = nil
    var famousQuote: FamousQuoteItem? = nil
    var aiQuote: String? = nil
    var fortuneSlip: MicroFortuneSlip? = nil
    let isGrand: Bool
    let milestoneTag: String?
    var tier: CelebrationTier = .l2
    var sourceKind: ShineSourceKind = .plan
    var stepNumberToday: Int = 1
    var totalShineNumber: Int = 1
    var linkedShineRecordIds: [String] = []
    var badgeTitle: String = "今天已上路"
    var antiHustleBadgeTitle: String { badgeTitle }
    var contentKind: CelebrationContentKind = .praise
    var praiseDimensionLabel: String? = nil
    var fixedCardStyleIndex: Int? = nil
    var initialStamped: Bool = false
    var treeStepAlreadyRecordedToday: Bool = false

    var isGentleWeatherCare: Bool {
        sourceKind == .emotionWeatherCare
    }
}

/// 分层庆祝路由入参
struct CelebrationRouteInput: Sendable {
    let rhythmMode: CelebrationRhythmMode
    let sourceKind: ShineSourceKind
    let stepNumberToday: Int
    let previousTotalShine: Int
    let totalShineAfter: Int
    let isLastSubStep: Bool
    let habitTodayCountBefore: Int
    let msSinceLastCelebration: Int64?
    let explicitGrand: Bool
}

/// 分层庆祝路由决策结果
struct CelebrationRouteDecision: Equatable, Sendable {
    let tier: CelebrationTier
    let milestoneLabel: String?
    let reason: String
}

/// AI 专属夸夸官四大人设（Pro 会员核心权益）
enum AiCelebrationPersona: String, Codable, CaseIterable, Identifiable, Sendable {
    case sweetBestie = "sweet_bestie"
    case tsundereRoast = "tsundere_roast"
    case domineeringCeo = "domineering_ceo"
    case coldJokeMaster = "cold_joke_master"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .sweetBestie: return "嘴甜闺蜜"
        case .tsundereRoast: return "冷面吐槽"
        case .domineeringCeo: return "霸总语录"
        case .coldJokeMaster: return "冷笑话大师"
        }
    }

    var iconName: String {
        switch self {
        case .sweetBestie: return "heart.text.square.fill"
        case .tsundereRoast: return "face.smiling.inverse"
        case .domineeringCeo: return "crown.fill"
        case .coldJokeMaster: return "snowflake"
        }
    }

    var subtitle: String {
        switch self {
        case .sweetBestie: return "温柔高情商，放大你的每一个闪光细节"
        case .tsundereRoast: return "嘴硬心软傲娇式肯定，反差感拉满"
        case .domineeringCeo: return "霸总宠溺式表扬，情绪价值拉满"
        case .coldJokeMaster: return "紧扣你刚做的事，现场编一条高级冷笑话"
        }
    }
}

/// 庆祝仪式主题皮肤（4 套）
enum CelebrationThemeSkin: String, Codable, CaseIterable, Identifiable, Sendable {
    case emerald = "emerald"
    case sunsetGold = "sunset_gold"
    case auroraNight = "aurora_night"
    case sakuraMist = "sakura_mist"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .emerald: return "森系翡翠"
        case .sunsetGold: return "落日熔金"
        case .auroraNight: return "深森月夜"
        case .sakuraMist: return "暖杏花环"
        }
    }

    var isPro: Bool { false }

    var bgHex: UInt32 {
        switch self {
        case .emerald: return 0x1B5E42
        case .sunsetGold: return 0x8C3B2B
        case .auroraNight: return 0x162A24
        case .sakuraMist: return 0x7A4B3C
        }
    }

    var peachHex: UInt32 {
        switch self {
        case .emerald: return 0xE6B89C
        case .sunsetGold: return 0xF2BE84
        case .auroraNight: return 0x9BE3BF
        case .sakuraMist: return 0xE9C8B8
        }
    }

    var accentHex: UInt32 {
        switch self {
        case .emerald: return 0x3B8D6A
        case .sunsetGold: return 0xB05315
        case .auroraNight: return 0x6ECC9E
        case .sakuraMist: return 0xC97B5A
        }
    }

    var darkHex: UInt32 {
        switch self {
        case .emerald: return 0x134530
        case .sunsetGold: return 0x4A1810
        case .auroraNight: return 0x0C1A15
        case .sakuraMist: return 0x462E24
        }
    }

    var creamHex: UInt32 {
        switch self {
        case .emerald: return 0xF3F7F2
        case .sunsetGold: return 0xFCF7EE
        case .auroraNight: return 0xF7F3E6
        case .sakuraMist: return 0xFDF7F1
        }
    }

    var goldHex: UInt32 {
        switch self {
        case .emerald: return 0xDFC28C
        case .sunsetGold: return 0xF0C25C
        case .auroraNight: return 0xEBD9B0
        case .sakuraMist: return 0xF0D9B5
        }
    }

    var bgColor: Color { Color(hex: bgHex) }
    var peachColor: Color { Color(hex: peachHex) }
    var accentColor: Color { Color(hex: accentHex) }
    var darkColor: Color { Color(hex: darkHex) }
    var creamColor: Color { Color(hex: creamHex) }
    var goldColor: Color { Color(hex: goldHex) }
}

/// 庆祝微音效风格包（3 套）
enum CelebrationSoundPack: String, Codable, CaseIterable, Identifiable, Sendable {
    case crystalBell = "crystal_bell"
    case warmMarimba = "warm_marimba"
    case royalChord = "royal_chord"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .crystalBell: return "清脆风铃"
        case .warmMarimba: return "柔和木琴"
        case .royalChord: return "典雅和弦"
        }
    }

    var isPro: Bool {
        self != .crystalBell
    }
}

/// 幸运签稀有度
enum FortuneRarity: String, Codable, CaseIterable, Sendable {
    case r = "R"
    case sr = "SR"
    case ssr = "SSR"

    var badgeText: String { rawValue }
}

/// 今日松弛宜忌签（对齐 1B+ 莫兰迪风格与四季集邮册）
struct MicroFortuneSlip: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let rarity: FortuneRarity
    let signTitle: String
    let summary: String
    let yiText: String
    let jiText: String
    let season: String

    enum CodingKeys: String, CodingKey {
        case id, rarity, signTitle, summary, yiText, jiText, season
    }

    init(
        id: String,
        rarity: FortuneRarity,
        signTitle: String,
        summary: String = "",
        yiText: String,
        jiText: String,
        season: String = "春生卷"
    ) {
        self.id = id
        self.rarity = rarity
        self.signTitle = signTitle
        self.summary = summary
        self.yiText = yiText
        self.jiText = jiText
        self.season = season
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        rarity = try c.decode(FortuneRarity.self, forKey: .rarity)
        signTitle = try c.decode(String.self, forKey: .signTitle)
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        yiText = try c.decode(String.self, forKey: .yiText)
        jiText = try c.decode(String.self, forKey: .jiText)
        season = try c.decodeIfPresent(String.self, forKey: .season) ?? "春生卷"
    }
}

/// 4 维温柔夸夸模板（过程看见 / 内在小孩抚慰 / 阻力化解 / 此刻节拍）
struct GentlePraiseTemplate: Sendable {
    let id: String
    let dimensionLabel: String
    let template: String
}

/// 本地温柔反内卷语料库 + 分层庆祝决策引擎（1:1 对齐 web_preview_studio/src/utils/celebrationEngine.ts）
enum CelebrationLibrary {
    static let praiseTemplates: [GentlePraiseTemplate] = [
        // 1. 看见行动
        GentlePraiseTemplate(id: "p-proc-1", dimensionLabel: "看见行动", template: "刚刚把「{action}」轻轻往前推了一寸，这一下完全算数。"),
        GentlePraiseTemplate(id: "p-proc-2", dimensionLabel: "看见行动", template: "「{action}」已经真实发生了，你从念头里走了出来。"),
        GentlePraiseTemplate(id: "p-proc-3", dimensionLabel: "看见行动", template: "哪怕只有短短两分钟，「{action}」也是今天实打实的脚印。"),
        GentlePraiseTemplate(id: "p-proc-4", dimensionLabel: "看见行动", template: "不用等状态满分，刚才你已经稳稳接住了「{action}」。"),
        GentlePraiseTemplate(id: "p-proc-5", dimensionLabel: "看见行动", template: "这件事从「想一想」变成了「做完了」，真替你高兴。"),
        GentlePraiseTemplate(id: "p-proc-6", dimensionLabel: "看见行动", template: "每一次起手都在悄悄改写惯性，刚才的「{action}」算一记好球。"),
        // 2. 温柔肯定
        GentlePraiseTemplate(id: "p-child-1", dimensionLabel: "温柔肯定", template: "把自己当成小朋友夸一夸吧：做完「{action}」，已经很了不起了。"),
        GentlePraiseTemplate(id: "p-child-2", dimensionLabel: "温柔肯定", template: "不需要再挑剔够不够多，此刻认真照顾自己的你值得被抱一下。"),
        GentlePraiseTemplate(id: "p-child-3", dimensionLabel: "温柔肯定", template: "慢一点也没关系，愿意陪自己把「{action}」落下来就已经很温柔。"),
        GentlePraiseTemplate(id: "p-child-4", dimensionLabel: "温柔肯定", template: "今天不用和任何人比较进度，你只管按自己的呼吸往前挪一小步。"),
        GentlePraiseTemplate(id: "p-child-5", dimensionLabel: "温柔肯定", template: "累的时候还能轻轻完成「{action}」，心里的小孩一定松了口气。"),
        GentlePraiseTemplate(id: "p-child-6", dimensionLabel: "温柔肯定", template: "允许自己今天只做小事，也允许自己为这件小事真心开心两秒。"),
        // 3. 化解阻力
        GentlePraiseTemplate(id: "p-fric-1", dimensionLabel: "化解阻力", template: "最重的那道门往往在迈脚前，你刚刚已经跨过「{action}」的门槛了。"),
        GentlePraiseTemplate(id: "p-fric-2", dimensionLabel: "化解阻力", template: "把卡顿化开成轻盈的一步，比硬扛着消耗自己聪明多了。"),
        GentlePraiseTemplate(id: "p-fric-3", dimensionLabel: "化解阻力", template: "念头停在脑海里会越来越沉，落成「{action}」以后空气都轻了。"),
        GentlePraiseTemplate(id: "p-fric-4", dimensionLabel: "化解阻力", template: "没有被畏难拖住脚步，你顺手就把阻力拧小了一格。"),
        GentlePraiseTemplate(id: "p-fric-5", dimensionLabel: "化解阻力", template: "愿意从最小的地方动手，本来就是最稳妥的破局办法。"),
        GentlePraiseTemplate(id: "p-fric-6", dimensionLabel: "化解阻力", template: "拖延遇到「{action}」这样的小步子，悄悄就退让了。"),
        // 4. 此刻节拍
        GentlePraiseTemplate(id: "p-pres-1", dimensionLabel: "此刻节拍", template: "先别急着奔赴下一件，停两秒感受「{action}」落定后的安静。"),
        GentlePraiseTemplate(id: "p-pres-2", dimensionLabel: "此刻节拍", template: "这一步已经稳稳存进今天的树冠里，接下来可以松弛一点。"),
        GentlePraiseTemplate(id: "p-pres-3", dimensionLabel: "此刻节拍", template: "呼吸慢半拍，让刚刚完成的暖意顺着肩膀散开。"),
        GentlePraiseTemplate(id: "p-pres-4", dimensionLabel: "此刻节拍", template: "稳稳的节奏不是一路狂奔，而是走完「{action}」后还能笑一笑。"),
        GentlePraiseTemplate(id: "p-pres-5", dimensionLabel: "此刻节拍", template: "你正走在自己的步调里，风吹过叶片的声音也跟着慢了下来。"),
        GentlePraiseTemplate(id: "p-pres-6", dimensionLabel: "此刻节拍", template: "此刻不必追赶清单，单单是这一小步就够让今天发亮了。")
    ]

    static let playfulQuotes: [String] = [
        "不需要再挑剔够不够多，此刻认真照顾自己的你值得被抱一下。",
        "今天不用和任何人比较进度，你只管按自己的呼吸往前挪一小步。",
        "允许自己今天只做小事，也允许自己为这件小事真心开心两秒。",
        "把卡顿化开成轻盈的一步，比硬扛着消耗自己聪明多了。",
        "愿意从最小的地方动手，本来就是最稳妥的破局办法。",
        "这一步已经稳稳存进今天的树冠里，接下来可以松弛一点。",
        "呼吸慢半拍，让刚刚完成的暖意顺着肩膀散开。",
        "你正走在自己的步调里，风吹过叶片的声音也跟着慢了下来。"
    ]

    /// 习惯断档 ≥3 天后再次打卡的「温柔回归」高治愈短句池（纯中文、反对内疚自责）
    static let gentleReturnQuotes: [String] = [
        "隔了几天依然愿意回头走这一小步，比从不间断更了不起。你从来都在路上。",
        "歇了一阵再回来完全不晚，森林里每片叶子都按照自己的季节重新发芽。",
        "断掉的那几天是给身体回血的留白，今天迈出这一步就已经足够闪亮。",
        "不计较过去空了几格，只为此刻又一次温柔照顾自己的你大声鼓掌。",
        "哪怕停了一周再起手，树干上的每一圈年轮也从来都是你的真实底气。",
        "把自己当成重新出发的小朋友吧，能回来继续走一步已经超棒了。"
    ]

    static let coldJokes: [String] = [
        "知道为什么小狐狸总在雪地里站不稳吗？因为它太狡猾（脚滑）啦。嘴角松一下，慢慢走就好。",
        "一只蜗牛走进奶茶店，问老板能不能点一杯去冰的？老板说可以，但你别急，反正你走过来时冰也化完了。",
        "树叶为什么总喜欢在秋天集体请年假？因为风一吹，它们就觉得「落叶归根，今天先下班」。",
        "胖达去照相馆，为什么从来不问能不能拍彩色照片？因为它觉得黑白本来就是最高级的莫兰迪配色。",
        "两颗小番茄一起过马路，走得慢的那颗被催了一句，结果发生了什么？前面的番茄回头温柔喊：别急，慢慢来，咱不当番茄酱！",
        "为什么橡树从来不担心自己忘记带伞？因为它每天都在认真长叶子，自己就是一把大绿伞。",
        "企鹅走进理发店坐下，理发师为什么愣了三秒？因为企鹅认真地说：「师傅，麻烦帮我把白衬衫剪短一点。」",
        "一朵云飘到山顶突然停住了，山风问它怎么不走了？云说：「刚才走了一小段，我得先停下来给自己鼓两秒掌。」",
        "为什么咖啡豆每天早上都看起来特别有干劲？其实它也没那么有干劲，只是被热水一泡就顺势开工了。",
        "小刺猬去参加聚会前为什么总要深呼吸三次？因为一放松，身上的刺就会软一点，抱起来才不扎手。"
    ]

    static let fortuneSeasons: [String] = ["春生卷", "夏木卷", "秋实卷", "冬藏卷"]

    static let fortuneSlips: [MicroFortuneSlip] = [
        // MARK: 春生卷（12 张）
        MicroFortuneSlip(id: "f-1", rarity: .ssr, signTitle: "林间慢步签", summary: "今天适合把步幅放小，让舒服的节奏带着走。", yiText: "把剩下的事拆成 2 分钟小片", jiText: "拿别人的进度催促自己", season: "春生卷"),
        MicroFortuneSlip(id: "f-2", rarity: .ssr, signTitle: "微风舒展签", summary: "你已经把空气松开了，接下来顺着风走就行。", yiText: "起身看一眼窗外或伸展肩背", jiText: "一口气塞满整张清单", season: "春生卷"),
        MicroFortuneSlip(id: "f-3", rarity: .ssr, signTitle: "暖茶停驻签", summary: "热茶要慢慢喝，日子也值得留出空隙回味。", yiText: "喝口温水，心安理得歇三分钟", jiText: "做完一件事立刻批评自己做得少", season: "春生卷"),
        MicroFortuneSlip(id: "f-4", rarity: .sr, signTitle: "晨露萌芽签", summary: "所有厚实的树冠，最初都只是一片静静舒展的新叶。", yiText: "只挑最轻快的那件事先开个头", jiText: "等「完全准备好」才肯出发", season: "春生卷"),
        MicroFortuneSlip(id: "f-5", rarity: .sr, signTitle: "棉纸安眠签", summary: "松弛不是偷懒，是在替明天的自己留住电量。", yiText: "允许未完成的事安静留到明天", jiText: "深夜反复翻看待办徒增焦躁", season: "春生卷"),
        MicroFortuneSlip(id: "f-6", rarity: .sr, signTitle: "青苔扎根签", summary: "看不见的耐心正在地下悄悄连成一片柔软的根系。", yiText: "夸一夸刚刚迈出第一步的自己", jiText: "小看 30 秒微动作的力量", season: "春生卷"),
        MicroFortuneSlip(id: "f-7", rarity: .sr, signTitle: "晴云留白签", summary: "画面里留出空白，风和光才能自由穿行进来。", yiText: "给今天主动删掉一件不急的事", jiText: "把自己逼到精疲力竭才肯停", season: "春生卷"),
        MicroFortuneSlip(id: "f-8", rarity: .r, signTitle: "山谷回声签", summary: "温柔对待自己一次，身体会记住这份安全感。", yiText: "轻拍肩膀告诉自己「这就够好了」", jiText: "因为偶有停顿就全盘否定之前", season: "春生卷"),
        MicroFortuneSlip(id: "f-9", rarity: .r, signTitle: "溪水绕石签", summary: "遇到难啃的石头，绕一小步或换个角度同样能流过去。", yiText: "把卡壳的大事改成「只打开看一眼」", jiText: "和完美主义硬碰硬", season: "春生卷"),
        MicroFortuneSlip(id: "f-10", rarity: .r, signTitle: "杏花轻落签", summary: "轻盈的起手往往比沉重的决心走得更远。", yiText: "趁着手顺再记下一个轻松小念头", jiText: "把一次小休息当成半途而废", season: "春生卷"),
        MicroFortuneSlip(id: "f-11", rarity: .r, signTitle: "松影澄明签", summary: "此刻你就在自己的生活里，已经很稳当了。", yiText: "闭眼深呼吸三次，感受此刻踏实", jiText: "替还没发生的明天提前焦虑", season: "春生卷"),
        MicroFortuneSlip(id: "f-12", rarity: .r, signTitle: "归途暖灯签", summary: "不管走了几步，晚上回到自己身边永远算数。", yiText: "提前准备一件让自己开心的小事", jiText: "把疲惫当成不够努力的证据", season: "春生卷"),

        // MARK: 夏木卷（12 张）
        MicroFortuneSlip(id: "f-13", rarity: .ssr, signTitle: "浓荫小憩签", summary: "正午太阳很烈的时候，连树叶都懂得收起一点倦意。", yiText: "在树荫感的光线里眯眼发呆五分钟", jiText: "顶着困意硬撑大块任务", season: "夏木卷"),
        MicroFortuneSlip(id: "f-14", rarity: .ssr, signTitle: "竹涧听泉签", summary: "水流不用向谁证明快慢，它只是顺着山势流过。", yiText: "手头做完一件就先停下来喝水", jiText: "一边做当前一边焦虑下一件", season: "夏木卷"),
        MicroFortuneSlip(id: "f-15", rarity: .sr, signTitle: "荷露滚动签", summary: "水珠落到荷叶上很快会滚开，不沾身反而亮晶晶。", yiText: "把今天的小烦恼留在纸面外边", jiText: "在心里反复咀嚼一句无心评价", season: "夏木卷"),
        MicroFortuneSlip(id: "f-16", rarity: .sr, signTitle: "萤灯夜读签", summary: "微弱的光只要停在你掌心附近，就足够照亮一页纸。", yiText: "只翻两页书或只整理桌角一隅", jiText: "嫌弃今晚的步子不够宏大", season: "夏木卷"),
        MicroFortuneSlip(id: "f-17", rarity: .sr, signTitle: "浅海白鸥签", summary: "海鸥不必一直振翅，它有大半时间只是顺风滑翔。", yiText: "把今天待办减半，留出半日滑翔", jiText: "用满格行程证明自己没虚度", season: "夏木卷"),
        MicroFortuneSlip(id: "f-18", rarity: .sr, signTitle: "凉席瓜香签", summary: "快乐常常就躲在几分钟毫无负担的小事里。", yiText: "给自己切一小块喜欢的水果", jiText: "认为「先吃完苦才能配得上甜」", season: "夏木卷"),
        MicroFortuneSlip(id: "f-19", rarity: .r, signTitle: "雨打芭蕉签", summary: "外面下起阵雨，正好理直气壮地在屋檐下慢下来。", yiText: "听一首柔和的歌再决定下一步", jiText: "因计划被打乱就责怪自己", season: "夏木卷"),
        MicroFortuneSlip(id: "f-20", rarity: .r, signTitle: "蒲扇风轻签", summary: "扇一下是一下的凉快，不必攒够一整阵台风再乘凉。", yiText: "每完成一微步就轻轻点头认可", jiText: "非要等到整项目彻底收尾才笑", season: "夏木卷"),
        MicroFortuneSlip(id: "f-21", rarity: .r, signTitle: "夏蝉歇枝签", summary: "声音停下来的间歇，恰恰是森林最好听的时刻。", yiText: "放下手机安静发呆两分钟", jiText: "停下十秒就立刻心慌补作业", season: "夏木卷"),
        MicroFortuneSlip(id: "f-22", rarity: .r, signTitle: "山风穿林签", summary: "有些卡住的地方不是你不够强，只是需要换阵微风吹进来。", yiText: "离开工位走十步换换空气", jiText: "盯着空白屏幕死磕半小时", season: "夏木卷"),
        MicroFortuneSlip(id: "f-23", rarity: .r, signTitle: "井水镇桃签", summary: "把急躁丢进清凉的井水里浸一浸，浮起来再说。", yiText: "挑一句最温柔的话安抚小孩似的自己", jiText: "用刻薄语气在心里催自己快点", season: "夏木卷"),
        MicroFortuneSlip(id: "f-24", rarity: .ssr, signTitle: "星夜晚风签", summary: "今天所有的认真或偷懒，到了傍晚都值得被轻拍入睡。", yiText: "关掉一盏过亮的灯早点歇息", jiText: "拿今天的精力去透支明天的早安", season: "夏木卷"),

        // MARK: 秋实卷（12 张）
        MicroFortuneSlip(id: "f-25", rarity: .ssr, signTitle: "橡果落袋签", summary: "松鼠从不在一天内收完整座林子，它每次只抱一颗橡果回窝。", yiText: "专心抱回眼前最小的那一颗果子", jiText: "盯着整片林子叹气说收不完", season: "秋实卷"),
        MicroFortuneSlip(id: "f-26", rarity: .ssr, signTitle: "枫叶书签", summary: "秋风帮书页吹开夹缝，你只需随手记下一行今日暖意。", yiText: "点亮一颗微步气泡留存纪念", jiText: "觉得平淡的一天没资格被庆祝", season: "秋实卷"),
        MicroFortuneSlip(id: "f-27", rarity: .sr, signTitle: "赤狐巡山签", summary: "毛绒绒的尾巴会先帮小狐狸暖好石头，再坐下来看云。", yiText: "先给自己倒杯热饮再开头干活", jiText: "连坐稳喘气的时间都不肯给", season: "秋实卷"),
        MicroFortuneSlip(id: "f-28", rarity: .sr, signTitle: "桂花酿蜜签", summary: "细碎的努力像小桂花一样不起眼，落满衣襟却满身温柔香。", yiText: "回看这周已经攒下的真实微步", jiText: "只盯着还没划掉的那两行代办", season: "秋实卷"),
        MicroFortuneSlip(id: "f-29", rarity: .sr, signTitle: "暖栗剥壳签", summary: "热乎乎的板栗得一颗颗慢慢剥，急了反倒烫手。", yiText: "把眼下难题只剥开最外一层皮", jiText: "幻想一秒解决整筐未解难题", season: "秋实卷"),
        MicroFortuneSlip(id: "f-30", rarity: .sr, signTitle: "稻穗低头签", summary: "越饱满的日子越沉稳轻缓，无需每时每刻张扬紧绷。", yiText: "按自己舒服的呼吸节拍干三分钟", jiText: "总想和最亢奋时的高峰期较劲", season: "秋实卷"),
        MicroFortuneSlip(id: "f-31", rarity: .r, signTitle: "霜降晴光签", summary: "清冽的早晨里，晒在窗台上的五分钟太阳最值钱。", yiText: "靠着窗边晒两分钟太阳伸展手腕", jiText: "醒来五分钟就开始盘算一整年", season: "秋实卷"),
        MicroFortuneSlip(id: "f-32", rarity: .r, signTitle: "柴门微暖签", summary: "不需要什么远大理由，平安顺遂本身就是极好的一天。", yiText: "温柔肯定此刻没有掉队的自己", jiText: "给自己扣上「还是不够好」的帽子", season: "秋实卷"),
        MicroFortuneSlip(id: "f-33", rarity: .r, signTitle: "雁行云舒签", summary: "掉队一只小鸟时，整个阵型也会慢半拍等它稳住风向。", yiText: "允许习惯偶尔断档后平顺接回来", jiText: "因为漏了一天就干脆放弃全部", season: "秋实卷"),
        MicroFortuneSlip(id: "f-34", rarity: .r, signTitle: "松果入筐签", summary: "小物件齐齐整整放进藤筐里，心里就轻了一半。", yiText: "花两分钟收拾手边三件杂物", jiText: "等待「有整块大扫除时间」再动手", season: "秋实卷"),
        MicroFortuneSlip(id: "f-35", rarity: .r, signTitle: "秋窗读信签", summary: "写给正在路上的自己一句话：今天走慢一点也没关系。", yiText: "选一句喜欢的夸夸贴给自己看", jiText: "把「再坚持一下」当成紧箍咒", season: "秋实卷"),
        MicroFortuneSlip(id: "f-36", rarity: .ssr, signTitle: "林夕晚归签", summary: "暮色四合时，所有的小步子都会变成你身后发亮的灯。", yiText: "点开成长树看看今天长出的新叶", jiText: "晚上还带着白天的紧绷感入睡", season: "秋实卷"),

        // MARK: 冬藏卷（12 张）
        MicroFortuneSlip(id: "f-37", rarity: .ssr, signTitle: "雪杉暖灯签", summary: "越是寂静的寒夜，树下一盏小暖灯越能让人心里笃定。", yiText: "点亮此刻能做的最小一步暖心事", jiText: "在疲惫低能量时逼自己冲刺", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-38", rarity: .ssr, signTitle: "落叶棉被签", summary: "小圆雀盖上干叶子也会乖乖打盹，蓄满明天振翅的劲头。", yiText: "精力见底时安心按「先停一步」", jiText: "把正常的休眠需要当成拖延症", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-39", rarity: .sr, signTitle: "壁炉微火签", summary: "火光不需要烧成篝火节，有一朵平稳小火苗就足够暖手。", yiText: "维持一个 30 秒基石动作就算赢", jiText: "状态不好还嫌自己火花太小", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-40", rarity: .sr, signTitle: "鹿踏浅雪签", summary: "梅花鹿踩过松软积雪，每次落蹄都浅而轻，从不陷入泥淖。", yiText: "只定一个不会失败的起步动作", jiText: "一上来就写十步长程大计划", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-41", rarity: .sr, signTitle: "热奶姜茶签", summary: "捧着温热杯子时，指尖和心情都会一点点软下来。", yiText: "双手搓热敷十秒眼睛再起身", jiText: "边休息边愧疚为什么没在干活", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-42", rarity: .sr, signTitle: "冬芽蛰伏签", summary: "树枝光秃秃的不是没长大，是所有新叶都在悄悄酿着春水。", yiText: "平静接纳正在蓄力的低潮期", jiText: "拿着春天的盛放期对比今天的冬天", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-43", rarity: .r, signTitle: "毛毯蜷窝签", summary: "把自己像个小小孩一样妥帖包好，安全感就回来了。", yiText: "给自己一个深拥或披好外套", jiText: "对自己的小心情漠不关心", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-44", rarity: .r, signTitle: "雪霁初晴签", summary: "乌云散开哪怕只有一条缝，地面上的影子也立刻干净清晰。", yiText: "解决今天最顺手的一句小回复", jiText: "把全世界的重量扛在自己肩上", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-45", rarity: .r, signTitle: "铜铃轻响签", summary: "锚点轻轻响起只是提醒你「可以开始了」，绝不是催命哨。", yiText: "顺着锚点做十秒钟小动作看看", jiText: "听到提醒铃声就觉得被任务追赶", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-46", rarity: .r, signTitle: "松果守炉签", summary: "守着自己手心里这点微光，不与山外的喧嚣比快慢。", yiText: "关掉不必要的外部消息弹窗", jiText: "总在别人的高光滤镜里否定自己", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-47", rarity: .r, signTitle: "年轮悄悄签", summary: "每一圈树干都是诚实的，你的每一次微小在场都不会白费。", yiText: "温柔拍拍此刻还在路上的自己", jiText: "认为慢步走着就算停在原地", season: "冬藏卷"),
        MicroFortuneSlip(id: "f-48", rarity: .ssr, signTitle: "春信将至签", summary: "当你不再苛责自己、只管向前迈小步时，春天已经悄悄敲门了。", yiText: "为今天做到的任何小事盖枚印章", jiText: "用过去的遗憾惩罚现在可爱的你", season: "冬藏卷")
    ]

    /// 渲染 4 维温柔夸夸（严格不兜底空任务名：若 actionTitle 为空则只选不含 {action} 的模板）
    static func renderGentlePraise(for actionTitle: String, recentIds: [String]) -> (id: String, dimensionLabel: String, text: String) {
        let trimmed = actionTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let safeAction = trimmed.count > 14 ? "\(trimmed.prefix(14))…" : trimmed
        let eligible = safeAction.isEmpty
            ? praiseTemplates.filter { !$0.template.contains("{action}") }
            : praiseTemplates
        let fresh = eligible.filter { !recentIds.contains($0.id) }
        let candidates = fresh.isEmpty ? eligible : fresh
        let chosen = candidates.randomElement() ?? praiseTemplates[1]
        let text = chosen.template.replacingOccurrences(of: "{action}", with: safeAction)
        return (chosen.id, chosen.dimensionLabel, text)
    }

    /// 反内卷温柔称号（严格对齐 celebrationEngine.ts，支持习惯断档 ≥3 天温柔回归徽章）
    static func computeAntiHustleBadgeTitle(
        stepNumberToday: Int,
        tier: CelebrationTier,
        sourceKind: ShineSourceKind,
        habitReturnGapDays: Int? = nil,
        date: Date = Date()
    ) -> String {
        if tier == .replay { return "重温微光" }
        if sourceKind == .mindfulRelease { return "轻装前行" }
        if sourceKind == .companionStillOnPath { return "现在仍走在路上" }
        if sourceKind == .growthMorningLight { return "一缕晨光" }
        if sourceKind == .welcomeContract { return "温柔启程" }
        if sourceKind == .naturalRecallAnchor { return "脑海自动响起" }
        if sourceKind == .joyCelebration { return "此刻值得开心" }
        if sourceKind == .rehearsalLoop { return "条件反射连演" }
        if sourceKind == .flashBlitz { return "3 分钟闪光手" }
        if sourceKind == .pearlShift { return "温柔造珍珠" }
        if sourceKind == .oldKnotUntangled { return "轻解旧结人" }
        if sourceKind == .emotionWeatherCare { return "温柔接住自己" }
        if sourceKind == .habit, let gap = habitReturnGapDays, gap >= 3 {
            return "温柔回归 · 重新上路"
        }
        if tier == .l3 { return "森境里程碑" }
        let hour = Calendar.current.component(.hour, from: date)
        if hour >= 21 || hour < 5 {
            return "夜色里的慢行者"
        }
        if stepNumberToday <= 1 { return "今天已上路" }
        if stepNumberToday == 2 { return "松弛散步人" }
        if stepNumberToday <= 4 { return "温柔扎根者" }
        if stepNumberToday <= 9 { return "步履生花人" }
        return "稳步发光者"
    }

    /// 保留旧签名兼容调用方，内部全部改为反内卷温柔称号
    static func computeSocialPersona(todayCount: Int, totalCount: Int, date: Date = Date()) -> String {
        computeAntiHustleBadgeTitle(stepNumberToday: max(1, todayCount), tier: .l2, sourceKind: .plan, date: date)
    }

    /// 分层庆祝核心路由算法（1:1 对齐 celebrationEngine.ts decideCelebrationRoute）
    static func decideCelebrationRoute(_ input: CelebrationRouteInput) -> CelebrationRouteDecision {
        let ecoMilestone = ForestTreeCatalog.detectEcoMilestone(
            previousTotalShine: input.previousTotalShine,
            totalShineAfter: input.totalShineAfter
        )
        let dailyMilestone: String? = {
            switch input.stepNumberToday {
            case 3: return "今日第 3 步"
            case 5: return "今日第 5 步"
            case 10: return "今日第 10 步"
            default: return nil
            }
        }()
        let specialRestMilestone: String? = {
            switch input.sourceKind {
            case .companionStillOnPath: return "现在仍走在路上"
            case .growthMorningLight: return "送给成长树的一缕晨光"
            case .mindfulRelease: return "主动放下 · 轻装前行"
            case .naturalRecallAnchor: return "不靠提醒 · 自然想起"
            case .joyCelebration: return "随时为自己开心"
            case .rehearsalLoop: return "3 轮 A→B→C 闭环连演"
            case .flashBlitz: return "3 分钟闪光闪电战"
            case .pearlShift: return "把情绪沙粒酿成珍珠"
            case .oldKnotUntangled: return "轻解一枚旧习惯毛线结"
            case .emotionWeatherCare: return "阵雨天也接住了自己"
            default: return nil
            }
        }()
        let milestoneLabel = specialRestMilestone ?? ecoMilestone ?? dailyMilestone

        if input.sourceKind == .companionStillOnPath
            || input.sourceKind == .growthMorningLight
            || input.sourceKind == .mindfulRelease
            || input.sourceKind == .naturalRecallAnchor
            || input.sourceKind == .joyCelebration
            || input.sourceKind == .rehearsalLoop
            || input.sourceKind == .flashBlitz
            || input.sourceKind == .pearlShift
            || input.sourceKind == .oldKnotUntangled
            || input.sourceKind == .emotionWeatherCare {
            return CelebrationRouteDecision(tier: .l3, milestoneLabel: milestoneLabel, reason: "gentleRestMilestone")
        }

        if input.explicitGrand {
            return CelebrationRouteDecision(
                tier: milestoneLabel != nil ? .l3 : .l2,
                milestoneLabel: milestoneLabel,
                reason: milestoneLabel != nil ? "explicitGrandMilestone" : "explicitGrand"
            )
        }

        if input.rhythmMode == .quietToast {
            if let eco = ecoMilestone, input.totalShineAfter % ForestTreeCatalog.stepsPerTree == 0 {
                return CelebrationRouteDecision(tier: .l3, milestoneLabel: eco, reason: "quietModeTreeCompleted")
            }
            return CelebrationRouteDecision(tier: .l1, milestoneLabel: milestoneLabel, reason: "quietRhythmMode")
        }

        if input.rhythmMode == .alwaysFull {
            return CelebrationRouteDecision(
                tier: milestoneLabel != nil ? .l3 : .l2,
                milestoneLabel: milestoneLabel,
                reason: milestoneLabel != nil ? "alwaysFullMilestone" : "alwaysFullMode"
            )
        }

        // smart 智能分层
        if let label = milestoneLabel {
            return CelebrationRouteDecision(
                tier: .l3,
                milestoneLabel: label,
                reason: ecoMilestone != nil ? "ecoMilestone" : "dailyStepMilestone"
            )
        }

        if input.stepNumberToday == 1 {
            return CelebrationRouteDecision(tier: .l2, milestoneLabel: nil, reason: "firstWinToday")
        }

        if let ms = input.msSinceLastCelebration, ms < 30_000 {
            return CelebrationRouteDecision(tier: .l1, milestoneLabel: nil, reason: "rapidBurstThrottle")
        }

        if input.sourceKind == .subStep && !input.isLastSubStep {
            return CelebrationRouteDecision(tier: .l1, milestoneLabel: nil, reason: "nonFinalSubStep")
        }

        if input.sourceKind == .habit && input.habitTodayCountBefore >= 1 {
            return CelebrationRouteDecision(tier: .l1, milestoneLabel: nil, reason: "habitRepeatToday")
        }

        return CelebrationRouteDecision(tier: .l2, milestoneLabel: nil, reason: "standardFullRitual")
    }

    /// 拆解冷笑话为（问句/铺垫, 梗底/答案）
    static func splitColdJoke(_ raw: String) -> (setup: String, punchline: String?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ("", nil) }

        for separator in ["？", "?"] {
            if let range = trimmed.range(of: separator) {
                let setup = String(trimmed[..<range.upperBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let rest = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !rest.isEmpty {
                    return (setup, rest)
                }
            }
        }

        for separator in ["\n", "——"] {
            if let range = trimmed.range(of: separator) {
                let setup = String(trimmed[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let rest = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !setup.isEmpty && !rest.isEmpty {
                    return (setup, rest)
                }
            }
        }

        return (trimmed, nil)
    }

    /// 抽取一枚今日松弛宜忌签（支持 LRU 去重）
    static func drawFortuneSlip(totalCount: Int, recentIds: [String] = []) -> MicroFortuneSlip {
        let fresh = fortuneSlips.filter { !recentIds.contains($0.id) }
        let pool = fresh.isEmpty ? fortuneSlips : fresh
        let hitGuaranteedSSR = totalCount > 0 && (totalCount % 5 == 0)
        if hitGuaranteedSSR {
            let ssrPool = pool.filter { $0.rarity == .ssr }
            if let pick = ssrPool.randomElement() { return pick }
        }
        return pool.randomElement() ?? fortuneSlips[0]
    }
}
