import Foundation

struct DashUser: Codable, Equatable {
    var id: Int
    var username: String
    var displayName: String?
    var themeMode: String?
    var avatar: String?

    var display: String { (displayName?.isEmpty == false ? displayName! : username) }
    var initials: String {
        let source = display.trimmingCharacters(in: .whitespaces)
        let parts = source.split(separator: " ")
        if parts.count >= 2, let a = parts[0].first, let b = parts[1].first {
            return String(a).uppercased() + String(b).uppercased()
        }
        return String(source.prefix(1)).uppercased()
    }
}

struct MobileUserResponse: Codable {
    var ok: Bool?
    var user: DashUser?
    var error: String?
}

struct IncomeResponse: Codable {
    var success: Bool?
    var amount: Double?
    var year: Int?
    var month: Int?
}

struct ShiftResponse: Codable {
    var success: Bool?
    var found: Bool?
    var text: String?
    var sub: String?
}

struct TaskItem: Codable, Identifiable, Hashable {
    var id: Int
    var title: String
    var done: Int
    var dueAt: Int?
    var createdAt: Int?
    var updatedAt: Int?

    var isDone: Bool { done == 1 }
}

struct TasksResponse: Codable {
    var items: [TaskItem]?
}

struct ToolItem: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var path: String
    var icon: String?
    var color: String?
    var clickCount: Int?
}

struct ToolsResponse: Codable {
    var tools: [ToolItem]?
}

struct UserInfoResponse: Codable {
    var user: DashUser?
}

// MARK: - Виджеты главной

struct WidgetsResponse: Codable {
    var success: Bool?
    var widgets: Widgets?
}

struct Widgets: Codable {
    var weather: WeatherWidget?
    var server: ServerWidget?
    var vps: VPSWidget?
    var traffic: TrafficWidget?
}

struct WeatherWidget: Codable {
    var ok: Bool?
    var desc: String?
    var icon: String?
    var temp: Int?
    var feels: Int?
    var wind: Int?
    var hum: Int?
    var tmin: Int?
    var tmax: Int?
    var precip: Int?
    var code: Int?
}

struct ServerWidget: Codable {
    var ok: Bool?
    var level: String?
    var why: [String]?
    var diskFreeGb: Double?
    var diskPct: Int?
    var memPct: Int?
    var load: Double?
    var uptimeDays: Double?
    var failed: Int?
    var backup: String?
}

struct VPSWidget: Codable {
    var ok: Bool?
    var level: String?
    var ip: String?
    var url: String?
    var syncOk: Bool?
    var syncAgo: String?
    var rxGb: Double?
    var txGb: Double?
}

struct TrafficWidget: Codable {
    var ok: Bool?
    var city: String?
    var atHome: Bool?
    var fromName: String?
    var toName: String?
    var home: String?
    var work: String?
    var hasKey: Bool?
    var minutes: Int?
    var distanceKm: Double?
}

struct NotificationsResponse: Codable {
    var success: Bool?
    var items: [NotificationItem]?
    var unread: Int?
}

struct NotificationItem: Codable, Identifiable {
    var id: Int
    var source: String?
    var title: String
    var body: String?
    var tag: String?
    var read: Bool?
    var createdAt: String?
    var targetYear: Int?
    var targetMonth: Int?
    var targetDay: Int?
}
