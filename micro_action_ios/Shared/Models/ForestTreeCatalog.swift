import Foundation
import SwiftUI

/// 成长树 6 大森境群落与 180 步生态体系唯一真相源（同时编入 MicroActionApp 与 ShineJarWidget）
struct ForestSpeciesDescriptor: Identifiable, Equatable, Sendable {
    let id: Int
    let displayName: String
    let biomeTagline: String
    let bgLightAsset: String
    let bgDarkAsset: String
    let trunkAsset: String
    let leafAsset: String
    let animalAsset: String
    let animalName: String
    let groundShadowPrimaryHex: UInt32
    let groundShadowSecondaryHex: UInt32
    let canopyWashPrimaryHex: UInt32
    let canopyWashSecondaryHex: UInt32
    let canopyGlowLightHex: UInt32
    let glowHex: UInt32
    let eco1Label: String
    let eco2Label: String
    let eco3Label: String
    let eco4Label: String
    let eco5Label: String

    var groundShadowPrimary: Color { Color(hex: groundShadowPrimaryHex) }
    var groundShadowSecondary: Color { Color(hex: groundShadowSecondaryHex) }
    var canopyWashPrimary: Color { Color(hex: canopyWashPrimaryHex) }
    var canopyWashSecondary: Color { Color(hex: canopyWashSecondaryHex) }
    var canopyGlowLight: Color { Color(hex: canopyGlowLightHex) }
}

/// 跨 6 棵树后的循环前缀变体（清露 / 晨曦 / 月雾）
struct ForestCycleVariant: Equatable, Sendable {
    let prefix: String?
    let badgeColorHex: UInt32

    var badgeColor: Color { Color(hex: badgeColorHex) }
}

/// 成长树单棵进度快照
struct ForestTreeProgressSummary: Equatable, Sendable {
    let safeTotal: Int
    let totalTreesCount: Int
    let activeTreeIndex: Int
    let currentTreeStepCount: Int
    let visibleLeafCount: Int
    let stageTitle: String
    let ecoUnlockedCount: Int
}

enum ForestTreeCatalog {
    static let stepsPerTree: Int = 180
    static let stepsPerLeaf: Int = 1
    static let ecoMilestoneThresholds: [Int] = [18, 45, 80, 120, 155]

    static let ecoMilestoneLabels: [(step: Int, label: String)] = [
        (18, "苔藓野菌已就位"),
        (45, "青苔石灯已点亮"),
        (80, "枝头羽雀已停驻"),
        (120, "林间茶席已备好"),
        (155, "暖灯营地已落成"),
        (180, "180 步生命树圆满封存")
    ]

    static let speciesList: [ForestSpeciesDescriptor] = [
        ForestSpeciesDescriptor(
            id: 0,
            displayName: "林间古橡",
            biomeTagline: "春日暖雾草坡 · 橡果小松鼠相伴",
            bgLightAsset: "CanopyBiome0OakLight",
            bgDarkAsset: "CanopyBiome0OakDark",
            trunkAsset: "CanopyGrowthTrunkBroadleaf",
            leafAsset: "CanopyGrowthLeafOak",
            animalAsset: "CanopyEcoBiome0Animal",
            animalName: "橡果小松鼠",
            groundShadowPrimaryHex: 0x3A5E35,
            groundShadowSecondaryHex: 0x6A9352,
            canopyWashPrimaryHex: 0x78B286,
            canopyWashSecondaryHex: 0xA4CCA0,
            canopyGlowLightHex: 0xEEF6DC,
            glowHex: 0x1F4A36,
            eco1Label: "苔藓野菌",
            eco2Label: "青苔石灯",
            eco3Label: "枝头羽雀",
            eco4Label: "林间茶席",
            eco5Label: "暖灯营地"
        ),
        ForestSpeciesDescriptor(
            id: 1,
            displayName: "垂枝樱木",
            biomeTagline: "雾粉樱花晴谷 · 提灯樱花兔相伴",
            bgLightAsset: "CanopyBiome1SakuraLight",
            bgDarkAsset: "CanopyBiome1SakuraDark",
            trunkAsset: "CanopyGrowthTrunkBroadleaf",
            leafAsset: "CanopyGrowthLeafSakura",
            animalAsset: "CanopyEcoBiome1Animal",
            animalName: "提灯樱花兔",
            groundShadowPrimaryHex: 0x4A6647,
            groundShadowSecondaryHex: 0x7B9871,
            canopyWashPrimaryHex: 0xE7B4BE,
            canopyWashSecondaryHex: 0xF3D3DA,
            canopyGlowLightHex: 0xFCEBEE,
            glowHex: 0x4E2634,
            eco1Label: "花下苔菌",
            eco2Label: "青苔石灯",
            eco3Label: "樱枝羽雀",
            eco4Label: "花影茶席",
            eco5Label: "暖灯营地"
        ),
        ForestSpeciesDescriptor(
            id: 2,
            displayName: "霜染红枫",
            biomeTagline: "鎏金暖秋坡岭 · 枫林暖赤狐相伴",
            bgLightAsset: "CanopyBiome2MapleLight",
            bgDarkAsset: "CanopyBiome2MapleDark",
            trunkAsset: "CanopyGrowthTrunkBroadleaf",
            leafAsset: "CanopyGrowthLeafMaple",
            animalAsset: "CanopyEcoBiome2Animal",
            animalName: "枫林暖赤狐",
            groundShadowPrimaryHex: 0x8B5A2B,
            groundShadowSecondaryHex: 0xC58D4E,
            canopyWashPrimaryHex: 0xD98659,
            canopyWashSecondaryHex: 0xE9BE78,
            canopyGlowLightHex: 0xFBEBD0,
            glowHex: 0x572B1A,
            eco1Label: "秋坡野菌",
            eco2Label: "青苔石灯",
            eco3Label: "枫枝羽雀",
            eco4Label: "秋日茶席",
            eco5Label: "暖灯营地"
        ),
        ForestSpeciesDescriptor(
            id: 3,
            displayName: "静雪冷杉",
            biomeTagline: "静谧寒雾雪原 · 雾林梅花鹿相伴",
            bgLightAsset: "CanopyBiome3CedarLight",
            bgDarkAsset: "CanopyBiome3CedarDark",
            trunkAsset: "CanopyGrowthTrunkCedar",
            leafAsset: "CanopyGrowthLeafCedar",
            animalAsset: "CanopyEcoBiome3Animal",
            animalName: "雾林梅花鹿",
            groundShadowPrimaryHex: 0x607D92,
            groundShadowSecondaryHex: 0xA2BACB,
            canopyWashPrimaryHex: 0x6E9D96,
            canopyWashSecondaryHex: 0xB4CFD6,
            canopyGlowLightHex: 0xE8F2F6,
            glowHex: 0x1D3A47,
            eco1Label: "雪坡苔菌",
            eco2Label: "雪夜石灯",
            eco3Label: "松枝羽雀",
            eco4Label: "雪地热茶",
            eco5Label: "暖灯营地"
        ),
        ForestSpeciesDescriptor(
            id: 4,
            displayName: "溪涧翠竹",
            biomeTagline: "青雾石涧流水 · 溪涧抱竹猫相伴",
            bgLightAsset: "CanopyBiome4BambooLight",
            bgDarkAsset: "CanopyBiome4BambooDark",
            trunkAsset: "CanopyGrowthTrunkBamboo",
            leafAsset: "CanopyGrowthLeafBamboo",
            animalAsset: "CanopyEcoBiome4Animal",
            animalName: "溪涧抱竹猫",
            groundShadowPrimaryHex: 0x3D6249,
            groundShadowSecondaryHex: 0x6F9477,
            canopyWashPrimaryHex: 0x7DB589,
            canopyWashSecondaryHex: 0xB4D6A8,
            canopyGlowLightHex: 0xEBF5E5,
            glowHex: 0x1D4735,
            eco1Label: "溪边苔菌",
            eco2Label: "竹间石灯",
            eco3Label: "竹梢羽雀",
            eco4Label: "溪石茶席",
            eco5Label: "暖灯营地"
        ),
        ForestSpeciesDescriptor(
            id: 5,
            displayName: "暖岸椰影",
            biomeTagline: "淡青浅海暖沙 · 暖岸小白鸥相伴",
            bgLightAsset: "CanopyBiome5CoastLight",
            bgDarkAsset: "CanopyBiome5CoastDark",
            trunkAsset: "CanopyGrowthTrunkPalm",
            leafAsset: "CanopyGrowthLeafPalm",
            animalAsset: "CanopyEcoBiome5Animal",
            animalName: "暖岸小白鸥",
            groundShadowPrimaryHex: 0x9A7A4E,
            groundShadowSecondaryHex: 0xCFAF80,
            canopyWashPrimaryHex: 0x7EB278,
            canopyWashSecondaryHex: 0xBFD388,
            canopyGlowLightHex: 0xFAF3DA,
            glowHex: 0x3D3422,
            eco1Label: "海岸苔簇",
            eco2Label: "海畔石灯",
            eco3Label: "椰风海雀",
            eco4Label: "暖岸茶席",
            eco5Label: "暖灯营地"
        )
    ]

    static func species(forTreeIndex treeIndex: Int) -> ForestSpeciesDescriptor {
        let safe = max(0, treeIndex)
        return speciesList[safe % speciesList.count]
    }

    static func activeSpeciesIndex(forTotalShine totalShine: Int) -> Int {
        guard totalShine > 0 else { return 0 }
        let treeIdx = (totalShine - 1) / stepsPerTree
        return treeIdx % speciesList.count
    }

    static func cycleVariant(forTreeIndex treeIndex: Int) -> ForestCycleVariant {
        let cycle = max(0, treeIndex) / speciesList.count
        switch cycle {
        case 0: return ForestCycleVariant(prefix: nil, badgeColorHex: 0x1B5E42)
        case 1: return ForestCycleVariant(prefix: "清露", badgeColorHex: 0x3D7E7A)
        case 2: return ForestCycleVariant(prefix: "晨曦", badgeColorHex: 0xB8743B)
        default: return ForestCycleVariant(prefix: "月雾", badgeColorHex: 0x53748C)
        }
    }

    static func speciesTitle(forTreeIndex treeIndex: Int) -> String {
        let sp = species(forTreeIndex: treeIndex)
        let variant = cycleVariant(forTreeIndex: treeIndex)
        if let prefix = variant.prefix {
            return "\(prefix)·\(sp.displayName)"
        }
        return sp.displayName
    }

    static func isMirrored(treeIndex: Int) -> Bool {
        (max(0, treeIndex) / speciesList.count) % 2 == 1
    }

    static func stageTitle(forStepCount stepCount: Int) -> String {
        switch stepCount {
        case 0: return "静待萌芽 · 永不枯萎"
        case 1..<18: return "初生嫩芽"
        case 18..<60: return "抽枝青树"
        case 60..<120: return "繁叶绿冠"
        case 120..<stepsPerTree: return "森境大树"
        default: return "圆满生命树"
        }
    }

    static func computeProgress(
        totalShineCount: Int,
        activeTreeIndex: Int? = nil,
        legacyUnlockedTreeFloor: Int = 0
    ) -> ForestTreeProgressSummary {
        let safeTotal = max(0, totalShineCount)
        let computedTrees = max(1, (max(1, safeTotal) + stepsPerTree - 1) / stepsPerTree)
        let totalTrees = max(computedTrees, legacyUnlockedTreeFloor)
        let treeIdx = min(totalTrees - 1, max(0, activeTreeIndex ?? (computedTrees - 1)))
        let start = treeIdx * stepsPerTree
        let currentSteps = safeTotal <= start ? 0 : min(stepsPerTree, safeTotal - start)
        let leaves = min(stepsPerTree, currentSteps / stepsPerLeaf)
        let ecoCount = ecoMilestoneThresholds.filter { currentSteps >= $0 }.count

        return ForestTreeProgressSummary(
            safeTotal: safeTotal,
            totalTreesCount: totalTrees,
            activeTreeIndex: treeIdx,
            currentTreeStepCount: currentSteps,
            visibleLeafCount: leaves,
            stageTitle: stageTitle(forStepCount: currentSteps),
            ecoUnlockedCount: ecoCount
        )
    }

    /// 检测从 previousTotalShine 增加到 totalShineAfter 之间是否跨过任意生态/成树里程碑
    static func detectEcoMilestone(previousTotalShine: Int, totalShineAfter: Int) -> String? {
        guard totalShineAfter > previousTotalShine, totalShineAfter > 0 else { return nil }
        for s in (previousTotalShine + 1)...totalShineAfter {
            let stepInTree = ((s - 1) % stepsPerTree) + 1
            if let hit = ecoMilestoneLabels.first(where: { $0.step == stepInTree }) {
                return hit.label
            }
        }
        return nil
    }
}
