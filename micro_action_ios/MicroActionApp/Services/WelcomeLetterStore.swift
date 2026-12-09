import Foundation

/// 首启开局信件「初见 · 微步」持久化存储（一次签收或跳过后永久不再自动弹出）
final class WelcomeLetterStore {
    static let shared = WelcomeLetterStore()

    private static let seenKey = "micro_action_welcome_letter_seen_v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var hasSeenLetter: Bool {
        defaults.bool(forKey: Self.seenKey)
    }

    func shouldPresentOnLaunch() -> Bool {
        !hasSeenLetter
    }

    func markAsSeen() {
        defaults.set(true, forKey: Self.seenKey)
    }
}
