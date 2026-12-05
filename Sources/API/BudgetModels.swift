import Foundation

/// Год бюджета: data[год][месяц] = план смен, отработанные дни, доп. доходы.
struct BudgetYear: Decodable {
    private enum CodingKeys: String, CodingKey { case data, credits, subs }

    var data: [String: MonthMap]?
    var credits: [CreditItem]?
    var subs: [SubItem]?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        data = try? container.decodeIfPresent([String: MonthMap].self, forKey: .data)
        credits = try? container.decodeIfPresent([CreditItem].self, forKey: .credits)
        subs = try? container.decodeIfPresent([SubItem].self, forKey: .subs)
    }

    func month(_ year: Int, _ month: Int) -> BudgetMonth {
        data?[String(year)]?.months[String(month)] ?? BudgetMonth()
    }
}

/// Месяцы приходят либо объектом {"0":…}, либо массивом [ … 12 ] — поддерживаем оба вида.
struct MonthMap: Decodable {
    var months: [String: BudgetMonth] = [:]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let dict = try? container.decode([String: BudgetMonth].self) {
            months = dict
            return
        }
        if let array = try? container.decode([BudgetMonth].self) {
            for (index, month) in array.enumerated() {
                months[String(index)] = month
            }
        }
    }
}

/// План/дни приходят либо объектом {"1":…}, либо массивом [null, 12, …] (индекс = день) —
/// API исторически отдаёт оба вида, поэтому поддерживаем оба.
struct DayMap<V: Decodable>: Decodable {
    var items: [String: V] = [:]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let dict = try? container.decode([String: V].self) {
            items = dict
            return
        }
        if let array = try? container.decode([V?].self) {
            for (index, value) in array.enumerated() {
                if let value {
                    items[String(index)] = value
                }
            }
        }
    }
}

struct BudgetMonth: Codable {
    private enum CodingKeys: String, CodingKey { case plan, days, extra }

    var plan: [String: PlanValue]?
    var days: [String: BudgetDay]?
    var extra: [ExtraItem]?

    init() {
        plan = [:]
        days = [:]
        extra = []
    }

    init(from decoder: Decoder) throws {
        guard let container = try? decoder.container(keyedBy: CodingKeys.self) else {
            plan = [:]
            days = [:]
            extra = []
            return
        }
        plan = (try? container.decodeIfPresent(DayMap<PlanValue>.self, forKey: .plan))?.items
        days = (try? container.decodeIfPresent(DayMap<BudgetDay>.self, forKey: .days))?.items
        extra = try? container.decodeIfPresent([ExtraItem].self, forKey: .extra)
    }
}

/// План дня: часы числом или «У» (учебный/уважительный).
enum PlanValue: Codable, Hashable {
    case hours(Double)
    case urgent

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Double.self) {
            self = .hours(value)
            return
        }
        if let text = try? container.decode(String.self) {
            if text == "У" || text.lowercased() == "у" {
                self = .urgent
                return
            }
            if let value = Double(text.replacingOccurrences(of: ",", with: ".")) {
                self = .hours(value)
                return
            }
        }
        self = .urgent
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .hours(let value): try container.encode(value)
        case .urgent: try container.encode("У")
        }
    }

    var hours: Double? {
        if case .hours(let value) = self { return value }
        return nil
    }
}

struct BudgetDay: Codable {
    private enum CodingKeys: String, CodingKey { case worked, urgent, expenses, extra }

    var worked: Double?
    var urgent: Bool?
    var expenses: [ExpenseItem]?
    var extra: [ExtraItem]?

    init() {}

    init(from decoder: Decoder) throws {
        guard let container = try? decoder.container(keyedBy: CodingKeys.self) else {
            worked = nil
            urgent = nil
            expenses = nil
            extra = nil
            return
        }
        urgent = try? container.decodeIfPresent(Bool.self, forKey: .urgent)
        if let value = try? container.decodeIfPresent(Double.self, forKey: .worked) {
            worked = value
        } else if let text = try? container.decodeIfPresent(String.self, forKey: .worked) {
            worked = Double(text.replacingOccurrences(of: ",", with: "."))
        } else {
            worked = nil
        }
        expenses = try? container.decodeIfPresent([ExpenseItem].self, forKey: .expenses)
        extra = try? container.decodeIfPresent([ExtraItem].self, forKey: .extra)
    }
}

struct ExpenseItem: Codable, Hashable {
    private enum CodingKeys: String, CodingKey { case cat, amount }

    var cat: String?
    var amount: Double?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        cat = try? container.decodeIfPresent(String.self, forKey: .cat)
        if let value = try? container.decodeIfPresent(Double.self, forKey: .amount) {
            amount = value
        } else if let text = try? container.decodeIfPresent(String.self, forKey: .amount) {
            amount = Double(text.replacingOccurrences(of: ",", with: "."))
        }
    }
}

struct ExtraItem: Codable, Hashable {
    private enum CodingKeys: String, CodingKey { case src, amount, note, date }

    var src: String?
    var amount: Double?
    var note: String?
    var date: String?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        src = try? container.decodeIfPresent(String.self, forKey: .src)
        note = try? container.decodeIfPresent(String.self, forKey: .note)
        date = try? container.decodeIfPresent(String.self, forKey: .date)
        if let value = try? container.decodeIfPresent(Double.self, forKey: .amount) {
            amount = value
        } else if let text = try? container.decodeIfPresent(String.self, forKey: .amount) {
            amount = Double(text.replacingOccurrences(of: ",", with: "."))
        }
    }
}

struct CreditItem: Codable, Hashable, Identifiable {
    private enum CodingKeys: String, CodingKey { case id, bank, type, amount, day, active, note }

    var id: Int?
    var bank: String?
    var type: String?
    var amount: Double?
    var day: Int?
    var active: Bool?
    var note: String?

    var title: String { bank?.isEmpty == false ? bank! : "Кредит" }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try? c.decodeIfPresent(Int.self, forKey: .id)
        bank = try? c.decodeIfPresent(String.self, forKey: .bank)
        type = try? c.decodeIfPresent(String.self, forKey: .type)
        day = try? c.decodeIfPresent(Int.self, forKey: .day)
        active = try? c.decodeIfPresent(Bool.self, forKey: .active)
        note = try? c.decodeIfPresent(String.self, forKey: .note)
        if let v = try? c.decodeIfPresent(Double.self, forKey: .amount) { amount = v }
        else if let t = try? c.decodeIfPresent(String.self, forKey: .amount) { amount = Double(t.replacingOccurrences(of: ",", with: ".")) }
        else { amount = nil }
    }
}

struct SubItem: Codable, Hashable, Identifiable {
    private enum CodingKeys: String, CodingKey { case id, service, type, amount, day, active, note }

    var id: Int?
    var service: String?
    var type: String?
    var amount: Double?
    var day: Int?
    var active: Bool?
    var note: String?

    var title: String { service?.isEmpty == false ? service! : "Подписка" }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try? c.decodeIfPresent(Int.self, forKey: .id)
        service = try? c.decodeIfPresent(String.self, forKey: .service)
        type = try? c.decodeIfPresent(String.self, forKey: .type)
        day = try? c.decodeIfPresent(Int.self, forKey: .day)
        active = try? c.decodeIfPresent(Bool.self, forKey: .active)
        note = try? c.decodeIfPresent(String.self, forKey: .note)
        if let v = try? c.decodeIfPresent(Double.self, forKey: .amount) { amount = v }
        else if let t = try? c.decodeIfPresent(String.self, forKey: .amount) { amount = Double(t.replacingOccurrences(of: ",", with: ".")) }
        else { amount = nil }
    }
}
