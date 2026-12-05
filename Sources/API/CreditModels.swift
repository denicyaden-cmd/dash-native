import Foundation

/// Кредит из модуля «Кредиты» (/kredity/api.php) — реальные задолженности, а не строка бюджета.
struct CreditFull: Codable, Identifiable, Hashable {
    var id: Int
    var bank: String?
    var title: String?
    var kind: String?
    var creditLimit: Double?
    var debt: Double?
    var monthlyPayment: Double?
    var nextPaymentDate: String?
    var endDate: String?
    var overdue: Double?
    var account: String?
    var note: String?
    var active: Bool?

    var display: String {
        let t = (title ?? "").trimmingCharacters(in: .whitespaces)
        return t.isEmpty ? (bank ?? "Кредит") : t
    }
}

struct CreditsTotals: Codable {
    var debt: Double?
    var monthly: Double?
    var overdue: Double?
    var count: Int?
}

struct CreditsState: Codable {
    var success: Bool?
    var credits: [CreditFull]?
    var totals: CreditsTotals?
}
