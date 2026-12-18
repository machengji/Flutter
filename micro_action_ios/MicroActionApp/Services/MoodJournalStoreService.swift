import Foundation

/// 私密情绪手记独立硬件级保护存储（使用 NSFileProtectionComplete 隔离落盘，绝不混入主备份）
final class MoodJournalStoreService {
    private static let ioQueue = DispatchQueue(label: "com.microaction.moodjournal.io", qos: .utility)
    private static let maxEntries = 500
    private static let defaultFileName = "micro_action_mood_journal_private_v1.json"

    private let fileURL: URL

    init(customURL: URL? = nil) {
        if let customURL {
            self.fileURL = customURL
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            self.fileURL = docs.appendingPathComponent(Self.defaultFileName)
        }
    }

    func load() -> [MoodReliefJournalEntry] {
        let targetURL = self.fileURL
        return Self.ioQueue.sync {
            let fm = FileManager.default
            guard fm.fileExists(atPath: targetURL.path),
                  let data = try? Data(contentsOf: targetURL),
                  let decoded = try? JSONDecoder().decode([MoodReliefJournalEntry].self, from: data) else {
                return []
            }
            return decoded
        }
    }

    func save(_ entries: [MoodReliefJournalEntry]) {
        let targetURL = self.fileURL
        let trimmed = entries
            .enumerated()
            .sorted { lhs, rhs in
                if lhs.element.createdAtMs != rhs.element.createdAtMs {
                    return lhs.element.createdAtMs > rhs.element.createdAtMs
                }
                return lhs.offset < rhs.offset
            }
            .prefix(Self.maxEntries)
            .map(\.element)

        Self.ioQueue.sync {
            let fm = FileManager.default
            let dirURL = targetURL.deletingLastPathComponent()
            if !fm.fileExists(atPath: dirURL.path) {
                try? fm.createDirectory(at: dirURL, withIntermediateDirectories: true)
            }
            do {
                let data = try JSONEncoder().encode(trimmed)
                try data.write(to: targetURL, options: [.atomic, .completeFileProtection])
            } catch {
                print("[MoodJournalStoreService] 加密写盘失败: \(error)")
            }
        }
    }

    func clear() {
        let targetURL = self.fileURL
        Self.ioQueue.sync {
            let fm = FileManager.default
            if fm.fileExists(atPath: targetURL.path) {
                do {
                    try fm.removeItem(at: targetURL)
                } catch {
                    if let emptyData = try? JSONEncoder().encode([MoodReliefJournalEntry]()) {
                        try? emptyData.write(to: targetURL, options: [.atomic, .completeFileProtection])
                    }
                }
            }
        }
    }
}
