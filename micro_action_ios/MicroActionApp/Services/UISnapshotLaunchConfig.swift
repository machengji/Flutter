import Foundation

enum UISnapshotScene: String, CaseIterable {
    case plans
    case habits
    case anchors
    case insights
    case plansLowEnergy = "plans_low_energy"
    case welcomeEnvelope = "welcome_envelope"
    case welcomeLetter = "welcome_letter"
    case celebration
    case celebrationPraise = "celebration_praise"
    case celebrationSweet = "celebration_sweet"
    case celebrationJoke = "celebration_joke"
    case celebrationFamous = "celebration_famous"
    case celebrationFortune = "celebration_fortune"
    case celebrationL3 = "celebration_l3"
    case celebrationStamped = "celebration_stamped"
    case celebrationL1Toast = "celebration_l1_toast"
    case growthTree = "growth_tree"
    case forestGallery = "forest_gallery"
    case softReset = "soft_reset"
    case selfCompassion = "self_compassion"
    case drawer
    case settings

    var mainTab: MainTabView.ActiveTab? {
        switch self {
        case .plans, .plansLowEnergy, .celebrationL1Toast, .softReset, .selfCompassion:
            return .plans
        case .habits:
            return .habits
        case .anchors:
            return .anchors
        case .insights:
            return .insights
        case .welcomeEnvelope, .welcomeLetter, .celebration, .celebrationPraise, .celebrationSweet,
             .celebrationJoke, .celebrationFamous, .celebrationFortune, .celebrationL3, .celebrationStamped,
             .growthTree, .forestGallery, .drawer, .settings:
            return nil
        }
    }

    var isCelebrationOverlay: Bool {
        switch self {
        case .celebration, .celebrationPraise, .celebrationSweet, .celebrationJoke,
             .celebrationFamous, .celebrationFortune, .celebrationL3, .celebrationStamped:
            return true
        default:
            return false
        }
    }
}

enum UISnapshotSeedMode: String {
    case demo
    case empty
}

/// 仅供 DEBUG UI 自动截屏流水线使用的配置解析器（支持启动参数与 `microaction://snapshot?...` 单进程热切；Release 下恒为关闭态）
enum UISnapshotLaunchConfig {
    #if DEBUG
    private static var runtimeEnabled: Bool = false
    private static var runtimeScene: UISnapshotScene? = nil
    private static var runtimeAppearance: AppAppearanceMode? = nil
    private static var runtimeSeed: UISnapshotSeedMode? = nil
    private static var runtimeHour: Double? = nil
    private static var runtimeAckToken: String = "0"

    private static var args: [String] {
        ProcessInfo.processInfo.arguments
    }

    private static func value(after flag: String) -> String? {
        let list = args
        guard let idx = list.firstIndex(of: flag), idx + 1 < list.count else {
            return nil
        }
        return list[idx + 1]
    }

    static var isEnabled: Bool {
        runtimeEnabled || args.contains("-ui-snapshot")
    }

    static var scene: UISnapshotScene? {
        if let runtimeScene { return runtimeScene }
        guard isEnabled, let raw = value(after: "-snapshot-scene") else { return nil }
        return UISnapshotScene(rawValue: raw)
    }

    static var appearanceMode: AppAppearanceMode? {
        if let runtimeAppearance { return runtimeAppearance }
        guard isEnabled, let raw = value(after: "-snapshot-appearance") else { return nil }
        switch raw {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    static var seedMode: UISnapshotSeedMode? {
        if let runtimeSeed { return runtimeSeed }
        guard isEnabled, let raw = value(after: "-snapshot-seed") else { return nil }
        return UISnapshotSeedMode(rawValue: raw)
    }

    static var overrideHour: Double? {
        if let runtimeHour { return runtimeHour }
        guard isEnabled,
              let raw = value(after: "-snapshot-hour"),
              let hour = Double(raw),
              hour.isFinite,
              (0.0...24.0).contains(hour) else {
            return nil
        }
        return hour
    }

    static var shouldDisableAudioAndHaptics: Bool {
        isEnabled
    }

    static var ackToken: String {
        runtimeAckToken
    }

    /// 解析 `microaction://snapshot?scene=...&appearance=...&seed=...&hour=...` 并原地更新运行时快照路由
    @discardableResult
    static func applyRuntimeURL(_ url: URL) -> Bool {
        guard url.host == "snapshot",
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return false
        }
        let items = comps.queryItems ?? []
        func q(_ name: String) -> String? {
            items.first(where: { $0.name == name })?.value
        }

        runtimeEnabled = true
        if let sceneRaw = q("scene"), let parsed = UISnapshotScene(rawValue: sceneRaw) {
            runtimeScene = parsed
        }
        if let appRaw = q("appearance") {
            switch appRaw {
            case "light": runtimeAppearance = .light
            case "dark": runtimeAppearance = .dark
            default: break
            }
        }
        if let seedRaw = q("seed"), let parsed = UISnapshotSeedMode(rawValue: seedRaw) {
            runtimeSeed = parsed
        }
        if let hourRaw = q("hour"), let parsed = Double(hourRaw), parsed.isFinite, (0.0...24.0).contains(parsed) {
            runtimeHour = parsed
        }
        if let seqRaw = q("seq"), !seqRaw.isEmpty {
            runtimeAckToken = seqRaw
        }
        return true
    }
    #else
    static let isEnabled: Bool = false
    static let scene: UISnapshotScene? = nil
    static let appearanceMode: AppAppearanceMode? = nil
    static let seedMode: UISnapshotSeedMode? = nil
    static let overrideHour: Double? = nil
    static let shouldDisableAudioAndHaptics: Bool = false
    static let ackToken: String = "0"
    #endif
}
