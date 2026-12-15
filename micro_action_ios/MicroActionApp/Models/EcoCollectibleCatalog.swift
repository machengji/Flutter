import Foundation
import SwiftUI

/// Opal 级 3D 藏品 4 档稀缺度
enum EcoCollectibleRarity: String, CaseIterable, Identifiable {
    case evergreen = "常青微光"
    case dew = "晨露奇遇"
    case spirit = "森境灵物"
    case relic = "流光秘藏"

    var id: String { rawValue }

    var badgeText: String { rawValue }

    var accentHex: UInt32 {
        switch self {
        case .evergreen: return 0x3D7A5E
        case .dew: return 0x4E8FA8
        case .spirit: return 0xC68B3A
        case .relic: return 0x9C5570
        }
    }

    var sortRank: Int {
        switch self {
        case .evergreen: return 0
        case .dew: return 1
        case .spirit: return 2
        case .relic: return 3
        }
    }
}

/// 18 种独立 3D 几何雕塑造型
enum Collectible3DShapeKind: String, CaseIterable {
    case sproutDrop       // 01 青瓷初芽露滴
    case teaCup           // 02 暖陶手作茶盏
    case acornGem         // 03 林间翠玉橡果
    case mossStone        // 04 溪畔苔藓卵石
    case bambooSpoon      // 05 青竹小茶匙
    case incenseBurner    // 06 白瓷静息香炉
    case dawnCrescent     // 07 晨曦白玉弯月
    case nightLantern     // 08 深夜萤火灯笼
    case starHourglass    // 09 微步星砂沙漏
    case windChime        // 10 春风琉璃风铃
    case lowBatteryShell  // 11 低电量柔光螺贝
    case birdFigurine     // 12 青玉小圆雀雕塑
    case ginkgoAmber      // 13 银杏琥珀切片
    case crystalCluster   // 14 松石微光晶簇
    case magnoliaBud      // 15 玉兰露珠花苞
    case waxSeal          // 16 暖金火漆印章
    case pineconeAmber    // 17 雪松琥珀松果
    case forestCompass    // 18 森境年轮罗盘
}

struct EcoCollectibleSpec: Identifiable, Hashable {
    let id: String
    let order: Int
    let name: String
    let subtitle: String
    let rarity: EcoCollectibleRarity
    let shapeKind: Collectible3DShapeKind
    let primaryHex: UInt32
    let secondaryHex: UInt32
    let unlockRule: String
    let story: String
}

struct EcoCollectibleState: Identifiable {
    let spec: EcoCollectibleSpec
    let isUnlocked: Bool
    let progressText: String
    let inscribedStepText: String?
    let unlockedTimestampMs: Int64?

    var id: String { spec.id }
}

/// 18 件 4 档稀缺度「森境 3D 藏品」图鉴目录与真实行为解锁计算引擎
enum EcoCollectibleCatalog {
    static let allSpecs: [EcoCollectibleSpec] = [
        // 1. 常青微光（6 件：1 ~ 30 步稳步解锁）
        EcoCollectibleSpec(
            id: "col_01", order: 1, name: "初芽青瓷露", subtitle: "Caeladon Bud",
            rarity: .evergreen, shapeKind: .sproutDrop, primaryHex: 0x62A88B, secondaryHex: 0xD9F0E2,
            unlockRule: "点亮人生第 1 个微步",
            story: "在还没看清整座森林的时候，先落在掌心里的第一滴清晨露水。"
        ),
        EcoCollectibleSpec(
            id: "col_02", order: 2, name: "暖陶慢茶盏", subtitle: "Warm Stoneware Cup",
            rarity: .evergreen, shapeKind: .teaCup, primaryHex: 0xB8714E, secondaryHex: 0xEDE2CF,
            unlockRule: "累计微步达到 5 步",
            story: "不必一次喝完整壶热茶，先捧暖手心五分钟就足够好了。"
        ),
        EcoCollectibleSpec(
            id: "col_03", order: 3, name: "翠玉小橡果", subtitle: "Jade Acorn",
            rarity: .evergreen, shapeKind: .acornGem, primaryHex: 0x4E855F, secondaryHex: 0x9F6D48,
            unlockRule: "累计微步达到 10 步",
            story: "每颗大目标，最初都不过是一颗能握在指尖的小橡果。"
        ),
        EcoCollectibleSpec(
            id: "col_04", order: 4, name: "溪畔青苔石", subtitle: "Moss Riverstone",
            rarity: .evergreen, shapeKind: .mossStone, primaryHex: 0x6D8C78, secondaryHex: 0x4B6F56,
            unlockRule: "累计微步达到 15 步",
            story: "被流水温柔打磨过的小石头，从不用棱角刺伤自己。"
        ),
        EcoCollectibleSpec(
            id: "col_05", order: 5, name: "青竹细茶匙", subtitle: "Bamboo Chashaku",
            rarity: .evergreen, shapeKind: .bambooSpoon, primaryHex: 0x7BA57A, secondaryHex: 0xDCE8CF,
            unlockRule: "累计微步达到 22 步",
            story: "一次只舀起一小勺刚刚好的分量，心里便不再发慌。"
        ),
        EcoCollectibleSpec(
            id: "col_06", order: 6, name: "白瓷静息炉", subtitle: "Quiet Porcelain Censer",
            rarity: .evergreen, shapeKind: .incenseBurner, primaryHex: 0xEAE4D6, secondaryHex: 0x78A18B,
            unlockRule: "累计微步达到 30 步",
            story: "在喧嚣的任务清单之外，给自己点亮一盏安静的留白。"
        ),

        // 2. 晨露奇遇（5 件：真实时间与行为时刻触发）
        EcoCollectibleSpec(
            id: "col_07", order: 7, name: "晨光白玉月", subtitle: "Morning Crescent",
            rarity: .dew, shapeKind: .dawnCrescent, primaryHex: 0xF1E8CE, secondaryHex: 0xD4B26A,
            unlockRule: "在清晨 05:00–09:59 间点亮任意 1 步",
            story: "天刚微亮时迈出的那一寸小步，像悬在早雾里的温柔弦月。"
        ),
        EcoCollectibleSpec(
            id: "col_08", order: 8, name: "月夜萤火灯", subtitle: "Firefly Lantern",
            rarity: .dew, shapeKind: .nightLantern, primaryHex: 0x2F5E52, secondaryHex: 0xF3CA73,
            unlockRule: "在夜晚 21:00–03:59 间记录 1 步温柔收尾",
            story: "哪怕夜深了，你仍然愿意温柔停下来收尾今天，很值得被抱抱。"
        ),
        EcoCollectibleSpec(
            id: "col_09", order: 9, name: "两分钟星砂漏", subtitle: "Two-Minute Hourglass",
            rarity: .dew, shapeKind: .starHourglass, primaryHex: 0x6AA3B5, secondaryHex: 0xE7C582,
            unlockRule: "把任意大愿望拆解出至少 1 个子步骤",
            story: "流过瓶颈的只有几粒细沙，刚好够把卡住的事情动起来。"
        ),
        EcoCollectibleSpec(
            id: "col_10", order: 10, name: "春风青琉璃铃", subtitle: "Breeze Glass Bell",
            rarity: .dew, shapeKind: .windChime, primaryHex: 0x7AB5A5, secondaryHex: 0xE6F4EE,
            unlockRule: "累计 3 个不同活跃日期都在走路",
            story: "三天不一定连续，只要风再吹过，风铃还是会轻轻响。"
        ),
        EcoCollectibleSpec(
            id: "col_11", order: 11, name: "低电量柔光螺", subtitle: "Low-Energy Shell",
            rarity: .dew, shapeKind: .lowBatteryShell, primaryHex: 0xD8A78E, secondaryHex: 0xF7EFE5,
            unlockRule: "保存或完成至少 1 项自定义微习惯或锚点",
            story: "电量只剩一点点时，躲进贝壳里只照顾眼前一件事就够了。"
        ),

        // 3. 森境灵物（4 件：50 ~ 300 步中长期里程碑）
        EcoCollectibleSpec(
            id: "col_12", order: 12, name: "青玉小圆雀", subtitle: "Celadon Finch Totem",
            rarity: .spirit, shapeKind: .birdFigurine, primaryHex: 0x70A88E, secondaryHex: 0xF5EFE0,
            unlockRule: "累计微步达到 50 步",
            story: "你的掌心小雀已经记住了你的脚步声，无论快慢都陪着你。"
        ),
        EcoCollectibleSpec(
            id: "col_13", order: 13, name: "秋光银杏琥珀", subtitle: "Ginkgo Amber",
            rarity: .spirit, shapeKind: .ginkgoAmber, primaryHex: 0xDA9F49, secondaryHex: 0xFFE6A8,
            unlockRule: "累计微步达到 100 步",
            story: "一百步认真度过的平凡片刻，在透明琥珀里安静地发着光。"
        ),
        EcoCollectibleSpec(
            id: "col_14", order: 14, name: "松石翠玉晶簇", subtitle: "Pine Crystal Cluster",
            rarity: .spirit, shapeKind: .crystalCluster, primaryHex: 0x4F9B8C, secondaryHex: 0xBCECE0,
            unlockRule: "累计微步达到 180 步（点亮整棵古橡）",
            story: "第一棵 180 步生命树圆满合围，这是时间替你凝结的晶石。"
        ),
        EcoCollectibleSpec(
            id: "col_15", order: 15, name: "晨露白玉兰苞", subtitle: "Jade Magnolia",
            rarity: .spirit, shapeKind: .magnoliaBud, primaryHex: 0xF0EDE4, secondaryHex: 0xE6A79C,
            unlockRule: "累计微步达到 300 步",
            story: "不抢先在春天前绽放，按着自己的节气慢慢攒足花气。"
        ),

        // 4. 流光秘藏（3 件：深化心理契约珍藏）
        EcoCollectibleSpec(
            id: "col_16", order: 16, name: "手作暖金火漆印", subtitle: "Artisan Wax Seal",
            rarity: .relic, shapeKind: .waxSeal, primaryHex: 0xB85F42, secondaryHex: 0xE7C278,
            unlockRule: "累计完成 12 次隆重落印留念",
            story: "每一次盖下印章，都是在跟曾经对自己严苛的习惯温柔告别。"
        ),
        EcoCollectibleSpec(
            id: "col_17", order: 17, name: "越冬琥珀松果", subtitle: "Winter Solstice Cone",
            rarity: .relic, shapeKind: .pineconeAmber, primaryHex: 0x9C653E, secondaryHex: 0xDFB874,
            unlockRule: "在经历过护根休整间隔（≥2天）后依然重新走起",
            story: "哪怕中间停过很多天，再抬头出发依然是崭新的好天气。"
        ),
        EcoCollectibleSpec(
            id: "col_18", order: 18, name: "森境年轮星盘", subtitle: "Sylva Ring Compass",
            rarity: .relic, shapeKind: .forestCompass, primaryHex: 0x2F5F4A, secondaryHex: 0xDFB66A,
            unlockRule: "累计微步达到 360 步或集齐 24 张四季签",
            story: "你已经不再需要证明自己有多努力，走在自己的林间本身就是答案。"
        )
    ]

    static func evaluate(
        shineRecords: [ShineRecord],
        plans: [PlanItem],
        habits: [HabitItem],
        anchors: [AnchorItem],
        collectedFortuneIds: Set<String>
    ) -> [EcoCollectibleState] {
        // 按正序还原每一步编号与露珠体量加权累计步数
        let chrono = Array(shineRecords.reversed())
        var cumulativeWeights: [Int] = []
        var runningWeight = 0
        for rec in chrono {
            runningWeight += rec.effectiveWeight
            cumulativeWeights.append(runningWeight)
        }
        let total = runningWeight
        let cal = Calendar.current

        let morningRec = chrono.enumerated().first(where: { _, rec in
            let h = cal.component(.hour, from: Date(timeIntervalSince1970: Double(rec.timestamp) / 1000.0))
            return h >= 5 && h < 10
        })
        let nightRec = chrono.enumerated().first(where: { _, rec in
            let h = cal.component(.hour, from: Date(timeIntervalSince1970: Double(rec.timestamp) / 1000.0))
            return h >= 21 || h < 4
        })

        var uniqueDays: [String] = []
        var seenDays = Set<String>()
        var gapReturnRec: (offset: Int, element: ShineRecord)? = nil
        var prevDayDate: Date? = nil

        for (idx, rec) in chrono.enumerated() {
            let d = Date(timeIntervalSince1970: Double(rec.timestamp) / 1000.0)
            let dayStart = cal.startOfDay(for: d)
            let key = GentleCompanionEngine.formatLocalDayKey(rec.timestamp)
            if seenDays.insert(key).inserted {
                uniqueDays.append(key)
                if let prev = prevDayDate,
                   let diff = cal.dateComponents([.day], from: prev, to: dayStart).day,
                   diff >= 2,
                   gapReturnRec == nil {
                    gapReturnRec = (idx, rec)
                }
                prevDayDate = dayStart
            }
        }

        let hasSubPlan = plans.contains { $0.parentId != nil }
        let hasCustomHabitOrAnchor = habits.contains { !$0.isBuiltinLocked } || !anchors.isEmpty
        let grandRecs = chrono.filter(\.isGrand)

        let dateFmt = BotanicalTheme.monthDayCNFormatter

        func inscription(stepIdx: Int?, fallbackNote: String? = nil) -> String? {
            if let i = stepIdx, i >= 0, i < chrono.count {
                let rec = chrono[i]
                let dStr = dateFmt.string(from: Date(timeIntervalSince1970: Double(rec.timestamp) / 1000.0))
                return "\(dStr) · 第 \(i + 1) 次微步「\(rec.title)」"
            }
            return fallbackNote
        }

        func timestampForThreshold(_ threshold: Int) -> Int64? {
            guard let idx = cumulativeWeights.firstIndex(where: { $0 >= threshold }) else { return nil }
            return chrono[idx].timestamp
        }

        func inscriptionForThreshold(_ threshold: Int) -> String? {
            guard let idx = cumulativeWeights.firstIndex(where: { $0 >= threshold }) else { return nil }
            let rec = chrono[idx]
            let dStr = dateFmt.string(from: Date(timeIntervalSince1970: Double(rec.timestamp) / 1000.0))
            return "\(dStr) · 第 \(threshold) 步「\(rec.title)」"
        }

        return allSpecs.map { spec in
            var unlocked = false
            var progressText = ""
            var inscribed: String? = nil
            var unlockedTs: Int64? = nil

            switch spec.id {
            case "col_01":
                unlocked = total >= 1
                progressText = unlocked ? "已点亮" : "0/1 步"
                inscribed = unlocked ? inscriptionForThreshold(1) : nil
                unlockedTs = unlocked ? timestampForThreshold(1) : nil
            case "col_02":
                unlocked = total >= 5
                progressText = unlocked ? "已点亮" : "\(min(total, 5))/5 步"
                inscribed = unlocked ? inscriptionForThreshold(5) : nil
                unlockedTs = unlocked ? timestampForThreshold(5) : nil
            case "col_03":
                unlocked = total >= 10
                progressText = unlocked ? "已点亮" : "\(min(total, 10))/10 步"
                inscribed = unlocked ? inscriptionForThreshold(10) : nil
                unlockedTs = unlocked ? timestampForThreshold(10) : nil
            case "col_04":
                unlocked = total >= 15
                progressText = unlocked ? "已点亮" : "\(min(total, 15))/15 步"
                inscribed = unlocked ? inscriptionForThreshold(15) : nil
                unlockedTs = unlocked ? timestampForThreshold(15) : nil
            case "col_05":
                unlocked = total >= 22
                progressText = unlocked ? "已点亮" : "\(min(total, 22))/22 步"
                inscribed = unlocked ? inscriptionForThreshold(22) : nil
                unlockedTs = unlocked ? timestampForThreshold(22) : nil
            case "col_06":
                unlocked = total >= 30
                progressText = unlocked ? "已点亮" : "\(min(total, 30))/30 步"
                inscribed = unlocked ? inscriptionForThreshold(30) : nil
                unlockedTs = unlocked ? timestampForThreshold(30) : nil
            case "col_07":
                unlocked = morningRec != nil
                progressText = unlocked ? "晨光点亮" : "待早间相遇"
                inscribed = morningRec.flatMap { inscription(stepIdx: $0.offset) }
                unlockedTs = morningRec?.element.timestamp
            case "col_08":
                unlocked = nightRec != nil
                progressText = unlocked ? "夜灯守护" : "待夜间收尾"
                inscribed = nightRec.flatMap { inscription(stepIdx: $0.offset) }
                unlockedTs = nightRec?.element.timestamp
            case "col_09":
                unlocked = hasSubPlan
                progressText = unlocked ? "已会拆小步" : "待拆解子步"
                inscribed = hasSubPlan ? "来自亲手把大愿望拆小的那刻" : nil
            case "col_10":
                unlocked = uniqueDays.count >= 3
                progressText = unlocked ? "已点亮" : "\(min(uniqueDays.count, 3))/3 天"
                inscribed = unlocked ? "已累计陪伴 \(uniqueDays.count) 个温润日子" : nil
                unlockedTs = unlocked ? timestampForThreshold(1) : nil
            case "col_11":
                unlocked = hasCustomHabitOrAnchor
                progressText = unlocked ? "已安放日常" : "待种下习惯/锚点"
                inscribed = unlocked ? "写进了自己的生活节拍里" : nil
            case "col_12":
                unlocked = total >= 50
                progressText = unlocked ? "已点亮" : "\(min(total, 50))/50 步"
                inscribed = unlocked ? inscriptionForThreshold(50) : nil
                unlockedTs = unlocked ? timestampForThreshold(50) : nil
            case "col_13":
                unlocked = total >= 100
                progressText = unlocked ? "已点亮" : "\(min(total, 100))/100 步"
                inscribed = unlocked ? inscriptionForThreshold(100) : nil
                unlockedTs = unlocked ? timestampForThreshold(100) : nil
            case "col_14":
                unlocked = total >= 180
                progressText = unlocked ? "古橡圆满" : "\(min(total, 180))/180 步"
                inscribed = unlocked ? inscriptionForThreshold(180) : nil
                unlockedTs = unlocked ? timestampForThreshold(180) : nil
            case "col_15":
                unlocked = total >= 300
                progressText = unlocked ? "已点亮" : "\(min(total, 300))/300 步"
                inscribed = unlocked ? inscriptionForThreshold(300) : nil
                unlockedTs = unlocked ? timestampForThreshold(300) : nil
            case "col_16":
                unlocked = grandRecs.count >= 12
                progressText = unlocked ? "火漆封存" : "\(min(grandRecs.count, 12))/12 印"
                if grandRecs.count >= 12 {
                    let rec12 = grandRecs[11]
                    let dStr = dateFmt.string(from: Date(timeIntervalSince1970: Double(rec12.timestamp) / 1000.0))
                    inscribed = "\(dStr) · 第 12 次落印「\(rec12.title)」"
                    unlockedTs = rec12.timestamp
                }
            case "col_17":
                unlocked = gapReturnRec != nil
                progressText = unlocked ? "越冬再发" : "护根休整后回归"
                inscribed = gapReturnRec.flatMap { inscription(stepIdx: $0.offset) }
                unlockedTs = gapReturnRec?.element.timestamp
            case "col_18":
                unlocked = total >= 360 || collectedFortuneIds.count >= 24
                progressText = unlocked ? "流光常驻" : "\(total)/360 步 · \(collectedFortuneIds.count)/24 签"
                if unlocked {
                    if total >= 360 {
                        inscribed = inscriptionForThreshold(360)
                        unlockedTs = timestampForThreshold(360)
                    } else {
                        inscribed = "已集齐 \(collectedFortuneIds.count) 枚四季松弛签"
                    }
                }
            default:
                break
            }

            return EcoCollectibleState(
                spec: spec,
                isUnlocked: unlocked,
                progressText: progressText,
                inscribedStepText: inscribed,
                unlockedTimestampMs: unlockedTs
            )
        }
    }
}
