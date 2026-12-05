import Foundation

// MARK: - Заметки

struct NoteItem: Codable, Identifiable, Hashable {
    var id: Int
    var title: String
    var body: String
    var tags: [String]
    var pinned: Bool
    var updated: String?
    var created: String?
}

struct NoteTag: Codable, Hashable, Identifiable {
    var tag: String
    var n: Int
    var id: String { tag }
}

struct NotesResponse: Codable {
    var success: Bool?
    var notes: [NoteItem]?
    var tags: [NoteTag]?
}

// MARK: - Буфер обмена

struct ClipItem: Codable, Identifiable, Hashable {
    var id: Int
    var body: String
    var createdAt: String?
}

struct ClipsResponse: Codable {
    var success: Bool?
    var items: [ClipItem]?
}

// MARK: - Список покупок

struct ShopItem: Codable, Identifiable, Hashable {
    var id: Int
    var title: String
    var note: String?
    var done: Bool?
    var price: Int?
    var who: String?
}

struct ShopState: Codable {
    var items: [ShopItem]?
}

struct ShopResponse: Codable {
    var success: Bool?
    var state: ShopState?
    var error: String?
}

// MARK: - Машина

struct AvtoItem: Codable, Identifiable, Hashable {
    var id: Int
    var d: String?
    var km: Int?
    var kind: String?
    var cost: Double?
    var note: String?
}

struct AvtoResponse: Codable {
    var success: Bool?
    var items: [AvtoItem]?
    var total: Double?
}

// MARK: - Коммуналка

struct CommunalMeter: Codable, Hashable {
    var now: Double?
    var was: Double?
}

struct CommunalMonth: Codable {
    var light: CommunalMeter?
    var water: CommunalMeter?
    var gas: CommunalMeter?
    var zhku: CommunalMeter?
    var kaprem: CommunalMeter?
    var trash: CommunalMeter?
}

struct CommunalResponse: Codable {
    var tariffs: [String: Double]?
    var months: [String: CommunalMonth]?
}

// MARK: - План операций

struct PlanOperation: Codable, Hashable {
    var time: String?
    var patient: String?
    var diagnosis: String?
    var surgery: String?
    var room: String?
    var anesthesia: String?
    var doctor: String?
    var plannedTime: String?
    var actualTime: String?
    var returnTime: String?
    var status: String?
}

struct PlanTheater: Codable, Identifiable, Hashable {
    var id: Int
    var name: String
    var operations: [PlanOperation]?
}

struct PlanDay: Codable, Hashable {
    var date: String?
    var weekday: String?
    var theaters: [PlanTheater]?
}

struct PlanResponse: Codable {
    var ok: Bool?
    var month: Int?
    var label: String?
    var year: Int?
    var days: [String: PlanDay]?
    var error: String?
    var stale: Bool?
}

// MARK: - Истории операций

struct StoryOperation: Codable, Identifiable, Hashable {
    var id: String
    var date: String?
    var patient: String?
    var operation: String?
    var surgeon: String?
    var surgeonKey: String?
    var cancelled: Bool?
    var mis: Bool?
}

struct StoriesResponse: Codable {
    var ok: Bool?
    var month: Int?
    var label: String?
    var surgeons: [String]?
    var operations: [StoryOperation]?
    var error: String?
}

// MARK: - Поиск

struct SearchFile: Codable, Hashable {
    var id: Int?
    var name: String?
    var path: String?
}

struct SearchNote: Codable, Hashable {
    var id: Int
    var title: String
    var tags: [String]
    var snippet: String?
    var updated: String?
}

struct SearchClip: Codable, Hashable {
    var id: Int
    var text: String
    var created: String?
}

struct SearchResponse: Codable {
    var success: Bool?
    var q: String?
    var notes: [SearchNote]?
    var subs: [SubItem]?
    var clips: [SearchClip]?
    var files: [SearchFile]?
    var tools: [ToolItem]?
    var total: Int?
}

struct SimpleAck: Codable {
    var success: Bool?
    var id: Int?
    var error: String?
}
