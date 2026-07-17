import Foundation

enum HistoryRetention: Int, CaseIterable, Hashable, Sendable {
    case oneDay = 1
    case sevenDays = 7
    case thirtyDays = 30
    case forever = 0

    var title: String {
        switch self {
        case .oneDay: L10n.text("history.retention.one-day")
        case .sevenDays: L10n.text("history.retention.seven-days")
        case .thirtyDays: L10n.text("history.retention.thirty-days")
        case .forever: L10n.text("history.retention.forever")
        }
    }

    func cutoffDate(relativeTo now: Date) -> Date? {
        guard rawValue > 0 else { return nil }
        return Calendar.current.date(byAdding: .day, value: -rawValue, to: now)
    }
}

enum HistoryDisplayLimit: Int, CaseIterable, Hashable, Sendable {
    case fifty = 50
    case oneHundred = 100
    case twoHundred = 200
    case fiveHundred = 500

    var title: String { L10n.text("history.display-limit.format", rawValue) }
}

enum HistoryPreferences {
    static let retentionKey = "historyRetentionDays"
    static let displayLimitKey = "historyDisplayLimit"

    static func retention(in defaults: UserDefaults = .standard) -> HistoryRetention {
        guard defaults.object(forKey: retentionKey) != nil else { return .thirtyDays }
        return HistoryRetention(rawValue: defaults.integer(forKey: retentionKey)) ?? .thirtyDays
    }

    static func displayLimit(in defaults: UserDefaults = .standard) -> HistoryDisplayLimit {
        guard defaults.object(forKey: displayLimitKey) != nil else { return .twoHundred }
        return HistoryDisplayLimit(rawValue: defaults.integer(forKey: displayLimitKey)) ?? .twoHundred
    }

    static func setRetention(_ retention: HistoryRetention, in defaults: UserDefaults = .standard) {
        defaults.set(retention.rawValue, forKey: retentionKey)
    }

    static func setDisplayLimit(_ limit: HistoryDisplayLimit, in defaults: UserDefaults = .standard) {
        defaults.set(limit.rawValue, forKey: displayLimitKey)
    }
}

enum HistoryPolicy {
    static func applying(
        to items: [ClipboardItem],
        retention: HistoryRetention,
        displayLimit: HistoryDisplayLimit,
        now: Date = Date()
    ) -> [ClipboardItem] {
        let pinned = items
            .filter(\.isPinned)
            .sorted { $0.createdAt > $1.createdAt }
        let cutoff = retention.cutoffDate(relativeTo: now)
        let recent = items
            .filter { item in
                guard !item.isPinned else { return false }
                guard let cutoff else { return true }
                return item.createdAt >= cutoff
            }
            .sorted { $0.createdAt > $1.createdAt }

        return pinned + Array(recent.prefix(displayLimit.rawValue))
    }
}
