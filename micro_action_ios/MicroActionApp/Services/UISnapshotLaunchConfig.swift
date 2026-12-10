import Foundation

enum UISnapshotScene: String, CaseIterable {
    case plans
    case habits
    case anchors
    case insights
    case welcomeEnvelope = "welcome_envelope"
    case welcomeLetter = "welcome_letter"
    case celebration
    case growthTree = "growth_tree"
    case drawer

    var mainTab: MainTabView.ActiveTab? {
        switch self {
        case .plans: return .plans
        case .habits: return .habits
        case .anchors: return .anchors
        case .insights: return .insights
        case .welcomeEnvelope, .welcomeLetter, .celebration, .growthTree, .drawer:
            return nil
        }
    }
}

enum UISnapshotSeedMode: String {
    case demo
    case empty
}

/// 仅供 DEBUG UI 自动截屏流水线使用的显式启动参数解析器（Release 构建下恒为关闭态）
enum UISnapshotLaunchConfig {
    #if DEBUG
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
        args.contains("-ui-snapshot")
    }

    static var scene: UISnapshotScene? {
        guard isEnabled, let raw = value(after: "-snapshot-scene") else { return nil }
        return UISnapshotScene(rawValue: raw)
    }

    static var appearanceMode: AppAppearanceMode? {
        guard isEnabled, let raw = value(after: "-snapshot-appearance") else { return nil }
        switch raw {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    static var seedMode: UISnapshotSeedMode? {
        guard isEnabled, let raw = value(after: "-snapshot-seed") else { return nil }
        return UISnapshotSeedMode(rawValue: raw)
    }

    static var overrideHour: Double? {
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
    #else
    static let isEnabled: Bool = false
    static let scene: UISnapshotScene? = nil
    static let appearanceMode: AppAppearanceMode? = nil
    static let seedMode: UISnapshotSeedMode? = nil
    static let overrideHour: Double? = nil
    static let shouldDisableAudioAndHaptics: Bool = false
    #endif
}
