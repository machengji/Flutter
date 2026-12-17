import Foundation

/// 森境访客图鉴条目（24 位真实情境生态访客）
struct FieldVisitorEntry: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let title: String
    let assetName: String?
    let symbolName: String
    let requirementText: String
    let story: String
    let progressCurrent: Int
    let progressTarget: Int

    var isUnlocked: Bool { progressCurrent >= progressTarget }
    var progressRatio: Double {
        guard progressTarget > 0 else { return 0 }
        return min(1.0, max(0.0, Double(progressCurrent) / Double(progressTarget)))
    }
}

/// 小圆雀可佩戴信物（24 件真实微步达成礼）
struct BirdKeepsakeToken: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let badgeSymbol: String
    let tintHex: UInt32
    let unlockHint: String
    let isUnlocked: Bool
}

/// 跨天森境明信片（24 张按真实去重打卡日期升序生成）
struct FieldPostcardEntry: Identifiable, Equatable, Sendable {
    let id: String
    let dayIndex: Int
    let dateText: String?
    let featuredActionTitle: String?
    let stepCountThatDay: Int
    let biomeIndex: Int
    let seasonLabel: String
    let isUnlocked: Bool
}

/// 奇叶标本图鉴（18 种植物学标本）
struct RareLeafSpecimen: Identifiable, Equatable, Sendable {
    let id: String
    let chineseName: String
    let latinName: String
    let symbolName: String
    let tintHex: UInt32
    let unlockCondition: String
    let fieldNote: String
    let isUnlocked: Bool
}

/// 「森境博物志」四维全量快照
struct FieldJournalSnapshot: Equatable, Sendable {
    let visitors: [FieldVisitorEntry]
    let tokens: [BirdKeepsakeToken]
    let postcards: [FieldPostcardEntry]
    let specimens: [RareLeafSpecimen]

    var unlockedVisitorCount: Int { visitors.filter(\.isUnlocked).count }
    var unlockedTokenCount: Int { tokens.filter(\.isUnlocked).count }
    var unlockedPostcardCount: Int { postcards.filter(\.isUnlocked).count }
    var unlockedSpecimenCount: Int { specimens.filter(\.isUnlocked).count }
}

/// 纯确定性「森境博物志」衍生引擎（完全基于真实记录推导，零造假、零默认补位）
enum FieldJournalEngine {
    private static let postcardDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f
    }()

    static func buildSnapshot(
        shineRecords: [ShineRecord],
        plans: [PlanItem],
        habits: [HabitItem],
        anchors: [AnchorItem],
        collectedFortuneIds: Set<String>
    ) -> FieldJournalSnapshot {
        let calendar = Calendar.current
        let totalSteps = shineRecords.count
        let grandCount = shineRecords.filter(\.isGrand).count
        let completedPlansCount = plans.filter { $0.status == .completed }.count
        let mainContradictionDoneCount = plans.filter { $0.isMainContradiction && $0.status == .completed }.count
        let subStepsTotal = plans.filter { plan in
            guard let pid = plan.parentId else { return false }
            return !pid.isEmpty
        }.count
        let activeAnchorsCount = anchors.filter { $0.effectiveTriggerTrack == .lifeCue || $0.reminderEnabled }.count
        let habitHistoryCount = habits.reduce(0) { $0 + $1.completionHistory.count }

        var morningSteps = 0
        var afternoonSteps = 0
        var nightSteps = 0
        var earlyBirdSteps = 0
        var groupedByDay: [String: (date: Date, records: [ShineRecord])] = [:]

        for rec in shineRecords {
            let date = Date(timeIntervalSince1970: Double(rec.timestamp) / 1000.0)
            let hour = calendar.component(.hour, from: date)
            if hour < 9 { earlyBirdSteps += 1 }
            if hour >= 5 && hour < 12 {
                morningSteps += 1
            } else if hour >= 12 && hour < 18 {
                afternoonSteps += 1
            } else {
                nightSteps += 1
            }

            let dayKey = GentleCompanionEngine.formatLocalDayKey(rec.timestamp)
            if var bucket = groupedByDay[dayKey] {
                bucket.records.append(rec)
                groupedByDay[dayKey] = bucket
            } else {
                groupedByDay[dayKey] = (date: calendar.startOfDay(for: date), records: [rec])
            }
        }

        let sortedDays = groupedByDay.values.sorted { $0.date < $1.date }
        let activeDayCount = sortedDays.count
        let maxActiveIn10Days = computeMaxActiveDaysInWindow(
            dayStarts: sortedDays.map(\.date),
            windowDays: 10,
            calendar: calendar
        )
        let fortuneCount = collectedFortuneIds.count

        // 1. 24 位真实情境森境访客
        let visitors: [FieldVisitorEntry] = [
            FieldVisitorEntry(id: "v-1", name: "橡果小松鼠", title: "林间古橡守护友", assetName: "CanopyEcoBiome0Animal", symbolName: "hare.fill", requirementText: "累计迈出 1 步，踏入古橡林坡", story: "每次你写下一件小事，它都会帮你把最大的一颗烦恼拆成小橡果收进树洞。", progressCurrent: totalSteps, progressTarget: 1),
            FieldVisitorEntry(id: "v-2", name: "提灯樱花兔", title: "垂枝樱谷引路客", assetName: "CanopyEcoBiome1Animal", symbolName: "hare.fill", requirementText: "累计微步达到 180 步（点亮垂枝樱木）", story: "天色暗下来也不怕，它会提着温柔的小铜灯在樱树下等你慢悠悠走来。", progressCurrent: totalSteps, progressTarget: 180),
            FieldVisitorEntry(id: "v-3", name: "枫林暖赤狐", title: "霜染秋坡伴行客", assetName: "CanopyEcoBiome2Animal", symbolName: "flame.fill", requirementText: "累计微步达到 360 步（踏入霜染红枫）", story: "把蓬松的大尾巴借给容易焦虑的人当靠垫，风越凉越暖和。", progressCurrent: totalSteps, progressTarget: 360),
            FieldVisitorEntry(id: "v-4", name: "雾林梅花鹿", title: "静雪冷杉守望客", assetName: "CanopyEcoBiome3Animal", symbolName: "snowflake", requirementText: "累计微步达到 540 步（开启静雪冷杉）", story: "踏雪从来只落很轻很浅的蹄印，从不需要一下子跑完一整座雪原。", progressCurrent: totalSteps, progressTarget: 540),
            FieldVisitorEntry(id: "v-5", name: "溪涧抱竹猫", title: "青雾石涧茶友", assetName: "CanopyEcoBiome4Animal", symbolName: "cup.and.saucer.fill", requirementText: "累计微步达到 720 步（步入溪涧翠竹）", story: "抱着一节清竹就能美滋滋坐一下午，最擅长什么都不干的放松练习。", progressCurrent: totalSteps, progressTarget: 720),
            FieldVisitorEntry(id: "v-6", name: "暖岸小白鸥", title: "暖岸海风报信客", assetName: "CanopyEcoBiome5Animal", symbolName: "bird.fill", requirementText: "累计微步达到 900 步（抵达暖岸椰影）", story: "顺风滑翔是它的拿手好戏，提醒你大部分时间跟着风漂一会儿就好。", progressCurrent: totalSteps, progressTarget: 900),
            FieldVisitorEntry(id: "v-7", name: "苔藓小菌灵", title: "林下潮润初生客", assetName: "CanopyGrowthEcoMushrooms", symbolName: "circle.grid.cross.fill", requirementText: "在单棵成长树积累 18 步", story: "只要你连续出现过几次，森林边缘的苔藓上就会悄悄冒出第一丛野菌。", progressCurrent: totalSteps, progressTarget: 18),
            FieldVisitorEntry(id: "v-8", name: "石灯萤火使", title: "青苔微光值夜客", assetName: "CanopyGrowthEcoLantern", symbolName: "flame.fill", requirementText: "夜间（18 点后）记录至少 5 次微步", story: "哪怕忙碌到傍晚才喘口气，石灯里的小火光也会替你把今天好好照明。", progressCurrent: nightSteps, progressTarget: 5),
            FieldVisitorEntry(id: "v-9", name: "暖壶沏茶师", title: "慢饮三分钟侍茶客", assetName: "CanopyGrowthEcoTeapot", symbolName: "mug.fill", requirementText: "累计完成 60 次温柔微步", story: "坚信再赶的事也得等茶泡开三分钟后再看，热茶能溶解九成紧绷。", progressCurrent: totalSteps, progressTarget: 60),
            FieldVisitorEntry(id: "v-10", name: "营地守灯猫头鹰", title: "暖灯宿营陪伴客", assetName: "CanopyGrowthEcoCamp", symbolName: "tent.fill", requirementText: "累计完成 120 次温柔微步", story: "把森林营地的小灯一直点亮着，不管迷路多少次都能随时走回来。", progressCurrent: totalSteps, progressTarget: 120),
            FieldVisitorEntry(id: "v-11", name: "晨露采集雀", title: "清晨微光同路人", assetName: "CanopyGrowthDewBlossom", symbolName: "sunrise.fill", requirementText: "早间（5–12 点）完成 5 次微步", story: "趁着早晨树叶还没干，用小汤匙收集刚睁眼时那点微不足道的清醒。", progressCurrent: morningSteps, progressTarget: 5),
            FieldVisitorEntry(id: "v-12", name: "火漆邮差雀", title: "珍藏时刻封缄官", assetName: "CanopyBirdStamp", symbolName: "seal.fill", requirementText: "完成 8 次火漆或共振隆重盖印", story: "每天忙着把你值得纪念的小瞬间盖上翡翠铜章，一颗都不许漏记。", progressCurrent: grandCount, progressTarget: 8),
            FieldVisitorEntry(id: "v-13", name: "午茶休憩雀", title: "林荫茶杯好朋友", assetName: "CanopyBirdTea", symbolName: "cup.and.saucer", requirementText: "午后（12–18 点）完成 6 次微步", story: "太阳斜斜照进来时准时端好陶杯，专治下午两点钟的莫名焦虑。", progressCurrent: afternoonSteps, progressTarget: 6),
            FieldVisitorEntry(id: "v-14", name: "秋叶眠眠雀", title: "深度回血守护者", assetName: "CanopyBirdNap", symbolName: "moon.zzz.fill", requirementText: "累计活跃打卡满 5 个不同自然日", story: "教你心安理得盖上落叶被子打盹，电量见底时休息本来就是正经事。", progressCurrent: activeDayCount, progressTarget: 5),
            FieldVisitorEntry(id: "v-15", name: "鼓掌欢呼雀", title: "零内卷头号粉丝", assetName: "CanopyBirdClap", symbolName: "hands.clap.fill", requirementText: "累计完成 15 次微步", story: "哪怕你只是喝了半杯温水、删了三条无用邮件，它照样给你拍红翅膀。", progressCurrent: totalSteps, progressTarget: 15),
            FieldVisitorEntry(id: "v-16", name: "盛典戴帽雀", title: "里程碑首席司仪", assetName: "CanopyBirdCelebrateL3", symbolName: "crown.fill", requirementText: "累计解锁 1 次 180 步圆满树或 45 步", story: "早已戴好橡果小帽和野花环，专等你走到每座森境里程碑时当场开麦。", progressCurrent: totalSteps, progressTarget: 45),
            FieldVisitorEntry(id: "v-17", name: "拆解小工匠", title: "专啃大块头的细工蜂", assetName: nil, symbolName: "scissors", requirementText: "为愿望拆解出至少 3 个微步骤", story: "擅长把看着吓人的大愿望一刀切成两分钟小纸片，拿起来丝毫不费力。", progressCurrent: subStepsTotal, progressTarget: 3),
            FieldVisitorEntry(id: "v-18", name: "破局主攻手", title: "主要矛盾轻骑兵", assetName: nil, symbolName: "target", requirementText: "亲手完成 2 个「主要矛盾」愿望", story: "帮你识别今天真正唯一要紧的那一件事，把其余杂念先礼貌请出客厅。", progressCurrent: mainContradictionDoneCount, progressTarget: 2),
            FieldVisitorEntry(id: "v-19", name: "时辰摆渡铃", title: "锚点节拍唤醒铃", assetName: nil, symbolName: "bell.and.waves.left.and.right.fill", requirementText: "启用至少 3 个日常时间锚点", story: "响起来从来不是为了催命，只是顺手敲一声「嘿，可以借此刻起个头了」。", progressCurrent: activeAnchorsCount, progressTarget: 3),
            FieldVisitorEntry(id: "v-20", name: "基石小石匠", title: "日常微习惯垒石客", assetName: nil, symbolName: "square.stack.3d.up.fill", requirementText: "微习惯累计打卡达到 10 次", story: "用极轻的小石块铺路，不靠毅力硬扛，每天踩稳一块算一块。", progressCurrent: habitHistoryCount, progressTarget: 10),
            FieldVisitorEntry(id: "v-21", name: "寻常早行人", title: "朝雾森林先行客", assetName: nil, symbolName: "sun.horizon.fill", requirementText: "在早上 9 点前迈出 3 次微步", story: "见过树叶上还带着水汽的晨光，走得很慢也不妨碍风景绝佳。", progressCurrent: earlyBirdSteps, progressTarget: 3),
            FieldVisitorEntry(id: "v-22", name: "收集签邮官", title: "松弛四卷鉴赏家", assetName: nil, symbolName: "seal.fill", requirementText: "收集至少 12 张不同的四季松弛签", story: "总把每一枚读着让人瞬间泄掉一口紧绷气的宜忌签压在玻璃桌板下。", progressCurrent: fortuneCount, progressTarget: 12),
            FieldVisitorEntry(id: "v-23", name: "温柔接续燕", title: "步履常青归巢鸟", assetName: nil, symbolName: "calendar.badge.checkmark", requirementText: "累计活跃打卡满 7 个不同自然日", story: "从不算计过去几天漏了几次，只要今天你又走了一步，它便飞回枝头。", progressCurrent: activeDayCount, progressTarget: 7),
            FieldVisitorEntry(id: "v-24", name: "愿望圆成蝶", title: "百步拾光采蜜客", assetName: nil, symbolName: "leaf.circle.fill", requirementText: "累计完成愿望总数达到 10 件", story: "从第一件极小愿望开始，飞越一个个完成时刻，把每滴甜都收成森林蜜。", progressCurrent: completedPlansCount, progressTarget: 10)
        ]

        // 2. 24 件可佩戴小圆雀信物
        let tokens: [BirdKeepsakeToken] = [
            BirdKeepsakeToken(id: "t-1", name: "青玉初芽", badgeSymbol: "leaf.fill", tintHex: 0x2D6A4F, unlockHint: "累计迈出 1 步即可佩戴", isUnlocked: totalSteps >= 1),
            BirdKeepsakeToken(id: "t-2", name: "晨露耳坠", badgeSymbol: "drop.fill", tintHex: 0x4E8E86, unlockHint: "早间迈步满 3 次", isUnlocked: morningSteps >= 3),
            BirdKeepsakeToken(id: "t-3", name: "松鼠橡果帽", badgeSymbol: "seal.fill", tintHex: 0x8F5B34, unlockHint: "拆出至少 2 个微步骤", isUnlocked: subStepsTotal >= 2),
            BirdKeepsakeToken(id: "t-4", name: "小花环冠", badgeSymbol: "rosette", tintHex: 0xD68A8E, unlockHint: "累计步数满 10 步", isUnlocked: totalSteps >= 10),
            BirdKeepsakeToken(id: "t-5", name: "热陶茶杯", badgeSymbol: "cup.and.saucer.fill", tintHex: 0xC67B5C, unlockHint: "午后迈步满 4 次", isUnlocked: afternoonSteps >= 4),
            BirdKeepsakeToken(id: "t-6", name: "翡翠铜章", badgeSymbol: "checkmark.seal.fill", tintHex: 0x245C42, unlockHint: "完成 3 次隆重盖章", isUnlocked: grandCount >= 3),
            BirdKeepsakeToken(id: "t-7", name: "夜读小提灯", badgeSymbol: "flame.fill", tintHex: 0xD49B3B, unlockHint: "夜间微步满 4 次", isUnlocked: nightSteps >= 4),
            BirdKeepsakeToken(id: "t-8", name: "春生竹简", badgeSymbol: "scroll.fill", tintHex: 0x628E6E, unlockHint: "集齐 4 张松弛签", isUnlocked: fortuneCount >= 4),
            BirdKeepsakeToken(id: "t-9", name: "绒羽暖巾", badgeSymbol: "wind", tintHex: 0x7A93A2, unlockHint: "活跃打卡满 3 天", isUnlocked: activeDayCount >= 3),
            BirdKeepsakeToken(id: "t-10", name: "铜铃结绳", badgeSymbol: "bell.fill", tintHex: 0xB88746, unlockHint: "启用 2 个时间锚点", isUnlocked: activeAnchorsCount >= 2),
            BirdKeepsakeToken(id: "t-11", name: "金果胸针", badgeSymbol: "rosette", tintHex: 0xC9983A, unlockHint: "完成 1 件主要矛盾愿望", isUnlocked: mainContradictionDoneCount >= 1),
            BirdKeepsakeToken(id: "t-12", name: "苔石镇纸", badgeSymbol: "hexagon.fill", tintHex: 0x5E7E67, unlockHint: "养成微习惯打卡 6 次", isUnlocked: habitHistoryCount >= 6),
            BirdKeepsakeToken(id: "t-13", name: "浅樱折枝", badgeSymbol: "leaf.circle.fill", tintHex: 0xD897A6, unlockHint: "累计步数满 30 步", isUnlocked: totalSteps >= 30),
            BirdKeepsakeToken(id: "t-14", name: "手帐邮票夹", badgeSymbol: "doc.richtext.fill", tintHex: 0x8F7252, unlockHint: "活跃打卡满 7 天", isUnlocked: activeDayCount >= 7),
            BirdKeepsakeToken(id: "t-15", name: "秋枫书签", badgeSymbol: "bookmark.fill", tintHex: 0xBA683C, unlockHint: "累计完成 5 件愿望", isUnlocked: completedPlansCount >= 5),
            BirdKeepsakeToken(id: "t-16", name: "青瓷香炉", badgeSymbol: "smoke.fill", tintHex: 0x57897C, unlockHint: "隆重盖章满 12 次", isUnlocked: grandCount >= 12),
            BirdKeepsakeToken(id: "t-17", name: "晴云方巾", badgeSymbol: "cloud.fill", tintHex: 0x799DB2, unlockHint: "集齐 15 张松弛签", isUnlocked: fortuneCount >= 15),
            BirdKeepsakeToken(id: "t-18", name: "银杏铜扣", badgeSymbol: "circle.hexagongrid.fill", tintHex: 0xCFA146, unlockHint: "累计步数满 80 步", isUnlocked: totalSteps >= 80),
            BirdKeepsakeToken(id: "t-19", name: "雪松松果", badgeSymbol: "tree.fill", tintHex: 0x456F5D, unlockHint: "活跃打卡满 14 天", isUnlocked: activeDayCount >= 14),
            BirdKeepsakeToken(id: "t-20", name: "森境望远镜", badgeSymbol: "eye.circle.fill", tintHex: 0x62735B, unlockHint: "拆出至少 8 个微步骤", isUnlocked: subStepsTotal >= 8),
            BirdKeepsakeToken(id: "t-21", name: "月雾流苏", badgeSymbol: "moon.fill", tintHex: 0x5A7491, unlockHint: "夜间微步满 20 次", isUnlocked: nightSteps >= 20),
            BirdKeepsakeToken(id: "t-22", name: "四季集邮印", badgeSymbol: "checkmark.seal.fill", tintHex: 0x2F6E4E, unlockHint: "集齐 28 张松弛签", isUnlocked: fortuneCount >= 28),
            BirdKeepsakeToken(id: "t-23", name: "百步羽冠", badgeSymbol: "crown.fill", tintHex: 0xC69335, unlockHint: "点亮第一棵 180 步古橡树", isUnlocked: totalSteps >= ForestTreeCatalog.stepsPerTree),
            BirdKeepsakeToken(id: "t-24", name: "森境钥匙", badgeSymbol: "key.fill", tintHex: 0xA87C38, unlockHint: "完成愿望达到 20 件且累计 360 步", isUnlocked: completedPlansCount >= 20 && totalSteps >= 360)
        ]

        // 3. 24 张跨天真实回忆明信片（严格基于实际活跃天数映射，未到达呈待邮寄态）
        let seasonNames = CelebrationLibrary.fortuneSeasons
        let postcards: [FieldPostcardEntry] = (0..<24).map { idx in
            if idx < sortedDays.count {
                let dayBucket = sortedDays[idx]
                let sortedRecs = dayBucket.records.sorted { $0.timestamp > $1.timestamp }
                let featured = sortedRecs.first(where: { $0.isGrand })?.title ?? sortedRecs.first?.title
                return FieldPostcardEntry(
                    id: "pc-\(idx + 1)",
                    dayIndex: idx + 1,
                    dateText: postcardDateFormatter.string(from: dayBucket.date),
                    featuredActionTitle: featured,
                    stepCountThatDay: dayBucket.records.count,
                    biomeIndex: idx % ForestTreeCatalog.speciesList.count,
                    seasonLabel: seasonNames[idx % seasonNames.count],
                    isUnlocked: true
                )
            } else {
                return FieldPostcardEntry(
                    id: "pc-\(idx + 1)",
                    dayIndex: idx + 1,
                    dateText: nil,
                    featuredActionTitle: nil,
                    stepCountThatDay: 0,
                    biomeIndex: idx % ForestTreeCatalog.speciesList.count,
                    seasonLabel: seasonNames[idx % seasonNames.count],
                    isUnlocked: false
                )
            }
        }

        // 4. 18 种奇叶植物标本
        let specimens: [RareLeafSpecimen] = [
            RareLeafSpecimen(id: "sp-1", chineseName: "古橡初叶", latinName: "Quercus robur", symbolName: "leaf.fill", tintHex: 0x4A7C59, unlockCondition: "累计完成 1 步", fieldNote: "质地厚实微皱的第一片芽叶，证明任何庞大想法都能落地发芽。", isUnlocked: totalSteps >= 1),
            RareLeafSpecimen(id: "sp-2", chineseName: "朝露酢浆", latinName: "Oxalis corniculata", symbolName: "drop.triangle.fill", tintHex: 0x5B9A7F, unlockCondition: "清晨记录满 2 次", fieldNote: "只在早风吹过时舒展叶片，夜间会自动合拢节约力气。", isUnlocked: morningSteps >= 2),
            RareLeafSpecimen(id: "sp-3", chineseName: "垂枝早樱", latinName: "Prunus pendula", symbolName: "leaf.circle.fill", tintHex: 0xD996A4, unlockCondition: "累计完成 12 步", fieldNote: "薄如宣纸的花叶标本，提醒允许自己在步调轻盈时多停留。", isUnlocked: totalSteps >= 12),
            RareLeafSpecimen(id: "sp-4", chineseName: "林下青苔", latinName: "Bryophyta musci", symbolName: "circle.grid.2x2.fill", tintHex: 0x557B5A, unlockCondition: "点亮 18 步苔藓节点", fieldNote: "没有深根也能贴着岩石安静铺成一大片柔软绿毯。", isUnlocked: totalSteps >= 18),
            RareLeafSpecimen(id: "sp-5", chineseName: "银杏扇叶", latinName: "Ginkgo biloba", symbolName: "fanblades.fill", tintHex: 0xCFA146, unlockCondition: "活跃打卡满 4 天", fieldNote: "秋风吹落后夹在手帐里最不易褪色，记录每个平稳回返的日子。", isUnlocked: activeDayCount >= 4),
            RareLeafSpecimen(id: "sp-6", chineseName: "暖秋鸡爪枫", latinName: "Acer palmatum", symbolName: "wind", tintHex: 0xC66B44, unlockCondition: "隆重盖印达到 5 次", fieldNote: "被充分看见、用力庆祝过的日子才会染出这抹透亮的焦糖红。", isUnlocked: grandCount >= 5),
            RareLeafSpecimen(id: "sp-7", chineseName: "尤加利圆叶", latinName: "Eucalyptus cinerea", symbolName: "oval.fill", tintHex: 0x6F9E8D, unlockCondition: "启用至少 1 个锚点", fieldNote: "自带清冽让人深呼吸一口的木质香气，专门抚平急躁心跳。", isUnlocked: activeAnchorsCount >= 1),
            RareLeafSpecimen(id: "sp-8", chineseName: "溪石翠竹", latinName: "Phyllostachys edulis", symbolName: "line.3.horizontal", tintHex: 0x4E8062, unlockCondition: "习惯打卡达到 8 次", fieldNote: "一节一节清晰长起，中间允许短暂留白但从来不断韧。", isUnlocked: habitHistoryCount >= 8),
            RareLeafSpecimen(id: "sp-9", chineseName: "迷迭针叶", latinName: "Salvia rosmarinus", symbolName: "scribble.variable", tintHex: 0x547868, unlockCondition: "拆出 4 个愿望微步骤", fieldNote: "把繁杂庞大分成极细的一簇针叶，攥在手里反而无比安心。", isUnlocked: subStepsTotal >= 4),
            RareLeafSpecimen(id: "sp-10", chineseName: "静雪冷杉针", latinName: "Abies holophylla", symbolName: "snowflake", tintHex: 0x608594, unlockCondition: "夜间记录达到 10 次", fieldNote: "越在寂静清冷的时候越显得墨绿沉稳，替你守住深夜微光。", isUnlocked: nightSteps >= 10),
            RareLeafSpecimen(id: "sp-11", chineseName: "月桂荣誉叶", latinName: "Laurus nobilis", symbolName: "crown", tintHex: 0xB8893D, unlockCondition: "解决 3 件主要矛盾", fieldNote: "不是用来赢过别人的奖牌，只奖励每次亲手安顿自己关键卡点。", isUnlocked: mainContradictionDoneCount >= 3),
            RareLeafSpecimen(id: "sp-12", chineseName: "羊齿蕨羽", latinName: "Pteridium aquilinum", symbolName: "chevron.up.chevron.down", tintHex: 0x4E7755, unlockCondition: "累计完成 45 步", fieldNote: "叶芽最初蜷成温顺小问号，后来慢慢一节节展开整片森林轮廓。", isUnlocked: totalSteps >= 45),
            RareLeafSpecimen(id: "sp-13", chineseName: "薄荷舒缓叶", latinName: "Mentha canadensis", symbolName: "aqi.medium", tintHex: 0x6AA88D, unlockCondition: "收集 10 张松弛签", fieldNote: "夹一页放进茶包，专门对付「觉得还没做够」的内疚错觉。", isUnlocked: fortuneCount >= 10),
            RareLeafSpecimen(id: "sp-14", chineseName: "雪松松针", latinName: "Cedrus deodara", symbolName: "tree", tintHex: 0x3E6856, unlockCondition: "任意 10 天内活跃满 5 天", fieldNote: "一束五针紧紧靠在一起，不必每天硬扛，有松有紧也能稳步向前。", isUnlocked: maxActiveIn10Days >= 5),
            RareLeafSpecimen(id: "sp-15", chineseName: "白三叶草", latinName: "Trifolium repens", symbolName: "suit.club.fill", tintHex: 0x639871, unlockCondition: "累计完成 80 步", fieldNote: "最普通的三片小叶反而最经踩踏和风吹，象征小步也能常青。", isUnlocked: totalSteps >= 80),
            RareLeafSpecimen(id: "sp-16", chineseName: "暖岸海桐", latinName: "Pittosporum tobira", symbolName: "sun.max.fill", tintHex: 0x7A9C67, unlockCondition: "完成愿望达到 12 件", fieldNote: "长在海风坡地，表面闪着温润蜡光，什么烦心咸水都能抖落。", isUnlocked: completedPlansCount >= 12),
            RareLeafSpecimen(id: "sp-17", chineseName: "金丝茶花叶", latinName: "Camellia chrysantha", symbolName: "sun.max.fill", tintHex: 0xC69A42, unlockCondition: "累计完成 120 步", fieldNote: "历经整片暖叶林累积后才抽出的一枝淡金叶脉标本。", isUnlocked: totalSteps >= 120),
            RareLeafSpecimen(id: "sp-18", chineseName: "森境年轮叶", latinName: "Sylva perennis", symbolName: "seal.fill", tintHex: 0x265941, unlockCondition: "走完一整棵 180 步生命树", fieldNote: "整本博物志最末页的压卷珍藏，代表你和自己的微步已经成了朋友。", isUnlocked: totalSteps >= ForestTreeCatalog.stepsPerTree)
        ]

        return FieldJournalSnapshot(
            visitors: visitors,
            tokens: tokens,
            postcards: postcards,
            specimens: specimens
        )
    }

    private static func computeMaxActiveDaysInWindow(
        dayStarts: [Date],
        windowDays: Int,
        calendar: Calendar
    ) -> Int {
        guard !dayStarts.isEmpty, windowDays > 0 else { return 0 }
        var best = 1
        var left = 0
        for right in 0..<dayStarts.count {
            while left < right {
                let diff = calendar.dateComponents([.day], from: dayStarts[left], to: dayStarts[right]).day ?? 0
                if diff >= windowDays {
                    left += 1
                } else {
                    break
                }
            }
            best = max(best, right - left + 1)
        }
        return best
    }
}
