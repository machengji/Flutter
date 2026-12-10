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

/// 今日电量自校准三档（非强制、轻点可切、低电量自动开启单事温柔护盾）
enum DailyEnergyLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case light = "light"
    case steady = "steady"
    case low = "low"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .light: return "顺手轻盈"
        case .steady: return "慢半拍"
        case .low: return "低电量"
        }
    }

    var shortLabel: String {
        switch self {
        case .light: return "轻盈"
        case .steady: return "慢半拍"
        case .low: return "低电量"
        }
    }

    var iconName: String {
        switch self {
        case .light: return "sun.max.fill"
        case .steady: return "cloud.sun.fill"
        case .low: return "moon.fill"
        }
    }

    var gentleSubtitle: String {
        switch self {
        case .light: return "状态顺手，挑一件喜欢的小事轻快开场"
        case .steady: return "放慢一点节奏，30 秒微步就完全算数"
        case .low: return "已开启单事温柔护盾，只照顾眼前最轻的一件事"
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

/// 单次微步发光记录（对应成长树上的一片叶片）
struct ShineRecord: Identifiable, Codable, Equatable, Sendable {
    var id: String
    var timestamp: Int64
    var title: String
    var isGrand: Bool
    var colorSeed: Int

    init(
        id: String = UUID().uuidString,
        timestamp: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        title: String,
        isGrand: Bool = false,
        colorSeed: Int = Int.random(in: 0..<6)
    ) {
        self.id = id
        self.timestamp = timestamp
        self.title = title
        self.isGrand = isGrand
        self.colorSeed = colorSeed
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
        self = CelebrationLayoutStyle(rawValue: raw) ?? .waxStamp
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
    var contentKind: CelebrationContentKind = .praise
    var praiseDimensionLabel: String? = nil
    var fixedCardStyleIndex: Int? = nil
    var initialStamped: Bool = false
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

/// 今日松弛宜忌签（对齐 1B+ 莫兰迪风格）
struct MicroFortuneSlip: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let rarity: FortuneRarity
    let signTitle: String
    let summary: String
    let yiText: String
    let jiText: String

    init(
        id: String,
        rarity: FortuneRarity,
        signTitle: String,
        summary: String = "",
        yiText: String,
        jiText: String
    ) {
        self.id = id
        self.rarity = rarity
        self.signTitle = signTitle
        self.summary = summary
        self.yiText = yiText
        self.jiText = jiText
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

    static let fortuneSlips: [MicroFortuneSlip] = [
        MicroFortuneSlip(id: "f-1", rarity: .ssr, signTitle: "林间慢步签", summary: "今天适合把步幅放小，让舒服的节奏带着走。", yiText: "把剩下的事拆成 2 分钟小片", jiText: "拿别人的进度催促自己"),
        MicroFortuneSlip(id: "f-2", rarity: .ssr, signTitle: "微风舒展签", summary: "你已经把空气松开了，接下来顺着风走就行。", yiText: "起身看一眼窗外或伸展肩背", jiText: "一口气塞满整张清单"),
        MicroFortuneSlip(id: "f-3", rarity: .ssr, signTitle: "暖茶停驻签", summary: "热茶要慢慢喝，日子也值得留出空隙回味。", yiText: "喝口温水，心安理得歇三分钟", jiText: "做完一件事立刻批评自己做得少"),
        MicroFortuneSlip(id: "f-4", rarity: .sr, signTitle: "晨露萌芽签", summary: "所有厚实的树冠，最初都只是一片静静舒展的新叶。", yiText: "只挑最轻快的那件事先开个头", jiText: "等「完全准备好」才肯出发"),
        MicroFortuneSlip(id: "f-5", rarity: .sr, signTitle: "棉纸安眠签", summary: "松弛不是偷懒，是在替明天的自己留住电量。", yiText: "允许未完成的事安静留到明天", jiText: "深夜反复翻看待办徒增焦躁"),
        MicroFortuneSlip(id: "f-6", rarity: .sr, signTitle: "青苔扎根签", summary: "看不见的耐心正在地下悄悄连成一片柔软的根系。", yiText: "夸一夸刚刚迈出第一步的自己", jiText: "小看 30 秒微动作的力量"),
        MicroFortuneSlip(id: "f-7", rarity: .sr, signTitle: "晴云留白签", summary: "画面里留出空白，风和光才能自由穿行进来。", yiText: "给今天主动删掉一件不急的事", jiText: "把自己逼到精疲力竭才肯停"),
        MicroFortuneSlip(id: "f-8", rarity: .r, signTitle: "山谷回声签", summary: "温柔对待自己一次，身体会记住这份安全感。", yiText: "轻拍肩膀告诉自己「这就够好了」", jiText: "因为偶有停顿就全盘否定之前"),
        MicroFortuneSlip(id: "f-9", rarity: .r, signTitle: "溪水绕石签", summary: "遇到难啃的石头，绕一小步或换个角度同样能流过去。", yiText: "把卡壳的大事改成「只打开看一眼」", jiText: "和完美主义硬碰硬"),
        MicroFortuneSlip(id: "f-10", rarity: .r, signTitle: "杏花轻落签", summary: "轻盈的起手往往比沉重的决心走得更远。", yiText: "趁着手顺再记下一个轻松小念头", jiText: "把一次小休息当成半途而废"),
        MicroFortuneSlip(id: "f-11", rarity: .r, signTitle: "松影澄明签", summary: "此刻你就在自己的生活里，已经很稳当了。", yiText: "闭眼深呼吸三次，感受此刻踏实", jiText: "替还没发生的明天提前焦虑"),
        MicroFortuneSlip(id: "f-12", rarity: .r, signTitle: "归途暖灯签", summary: "不管走了几步，晚上回到自己身边永远算数。", yiText: "提前准备一件让自己开心的小事", jiText: "把疲惫当成不够努力的证据")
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

    /// 反内卷温柔称号（严格对齐 celebrationEngine.ts）
    static func computeAntiHustleBadgeTitle(
        stepNumberToday: Int,
        tier: CelebrationTier,
        sourceKind: ShineSourceKind,
        date: Date = Date()
    ) -> String {
        if tier == .replay { return "重温微光" }
        if sourceKind == .companionStillOnPath { return "此刻仍走在路上" }
        if sourceKind == .growthMorningLight { return "一缕晨光" }
        if sourceKind == .welcomeContract { return "温柔启程" }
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
            case .companionStillOnPath: return "此刻仍走在路上"
            case .growthMorningLight: return "送给成长树的一缕晨光"
            default: return nil
            }
        }()
        let milestoneLabel = specialRestMilestone ?? ecoMilestone ?? dailyMilestone

        if input.sourceKind == .companionStillOnPath || input.sourceKind == .growthMorningLight {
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
