import Foundation

struct AIModelStat: Codable, Hashable {
    var tokens: Double?
    var requests: Int?
}

struct AIProvider: Codable, Identifiable, Hashable {
    var key: String?
    var name: String?
    var ok: Bool?
    var balance: Double?
    var spentToday: Double?
    var spentAll: Double?
    var requestsToday: Int?
    var models: [String: AIModelStat]?
    var error: String?
    var stale: Bool?

    private enum CodingKeys: String, CodingKey {
        case key, name, ok, balance, models, error, stale
        case spentToday = "spent_today"
        case spentAll = "spent_all"
        case requestsToday = "requests_today"
    }

    var id: String { key ?? name ?? "provider" }
    var title: String { name ?? key ?? "Провайдер" }
}

struct AIBalance: Codable {
    var updated: Double?
    var day: String?
    var total: Double?
    var spentToday: Double?
    var providers: [AIProvider]?

    private enum CodingKeys: String, CodingKey {
        case updated, day, total, providers
        case spentToday = "spent_today"
    }
}

struct AIDaily: Codable, Hashable {
    var d: String?
    var t: Double?
}

struct AIUsage: Codable {
    var updated: Double?
    var total: Double?
    var today: Double?
    var week: Double?
    var daily: [AIDaily]?
    var providers: [AIProvider]?
}

struct AIUsageResponse: Codable {
    var success: Bool?
    var usage: AIUsage?
    var balance: AIBalance?
}

/// 1 196 207 904 → «1.20 млрд», 9 614 397 → «9.61 млн»
func fmtTokens(_ value: Double) -> String {
    let n = abs(value)
    if n >= 1_000_000_000 { return String(format: "%.2f млрд", value / 1_000_000_000) }
    if n >= 1_000_000 { return String(format: "%.2f млн", value / 1_000_000) }
    if n >= 1_000 { return String(format: "%.1f тыс.", value / 1_000) }
    return String(Int(value))
}
