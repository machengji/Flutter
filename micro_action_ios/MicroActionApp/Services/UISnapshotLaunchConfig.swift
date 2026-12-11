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
    case quickCapture = "quick_capture"
    case growthTree = "growth_tree"
    case forestGallery = "forest_gallery"
    case softReset = "soft_reset"
    case selfCompassion = "self_compassion"
    case drawer
    case settings
    case launchSplash = "launch_splash"
    case birdCompanion = "bird_companion"

    var mainTab: MainTabView.ActiveTab? {
        switch self {
        case .plans, .plansLowEnergy, .quickCapture, .softReset, .selfCompassion, .birdCompanion:
            return .plans
        case .habits:
            return .habits
        case .anchors:
            return .anchors
        case .insights:
            return .insights
        case .welcomeEnvelope, .welcomeLetter, .celebration, .celebrationPraise, .celebrationSweet,
             .celebrationJoke, .celebrationFamous, .celebrationFortune, .celebrationL3, .celebrationStamped,
             .growthTree, .forestGallery, .drawer, .settings, .launchSplash:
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
    private static var runtimeAckToken: String = {
        let list = ProcessInfo.processInfo.arguments
        if let idx = list.firstIndex(of: "-snapshot-batch-index"), idx + 1 < list.count {
            return list[idx + 1]
        }
        return "0"
    }()
    private static var runtimeBatchIndex: Int = {
        let list = ProcessInfo.processInfo.arguments
        if let idx = list.firstIndex(of: "-snapshot-batch-index"),
           idx + 1 < list.count,
           let parsed = Int(list[idx + 1]) {
            return parsed
        }
        return 0
    }()

    struct BatchStep {
        let scene: UISnapshotScene
        let appearance: AppAppearanceMode
        let seed: UISnapshotSeedMode
        let hour: Double
    }

    private static let parsedBatchQueue: [BatchStep] = {
        guard let raw = ProcessInfo.processInfo.environment["SNAPSHOT_QUEUE"], !raw.isEmpty else {
            return []
        }
        return raw.split(separator: ";").compactMap { entry in
            let parts = entry.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 4,
                  let sc = UISnapshotScene(rawValue: parts[0]),
                  let sd = UISnapshotSeedMode(rawValue: parts[2]),
                  let hr = Double(parts[3]), hr.isFinite else {
                return nil
            }
            let ap: AppAppearanceMode = parts[1] == "dark" ? .dark : .light
            return BatchStep(scene: sc, appearance: ap, seed: sd, hour: hr)
        }
    }()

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
            if let idx = Int(seqRaw) {
                runtimeBatchIndex = idx
            }
        }
        return true
    }

    /// 供 DEBUG 快照测试单进程内零重启极速切换至下一场景（0ms 进程内路由）
    @discardableResult
    static func advanceBatchStep() -> Bool {
        let next = runtimeBatchIndex + 1
        guard next >= 0, next < parsedBatchQueue.count else {
            return false
        }
        let step = parsedBatchQueue[next]
        runtimeEnabled = true
        runtimeBatchIndex = next
        runtimeScene = step.scene
        runtimeAppearance = step.appearance
        runtimeSeed = step.seed
        runtimeHour = step.hour
        runtimeAckToken = "\(next)"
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
