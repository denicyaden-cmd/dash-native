import Foundation

/// Месяцы в ответе «Доходов» бывают и словарём, и массивом из 12 элементов.
func budgetMonths(_ value: Any?) -> [String: Any] {
    if let dict = value as? [String: Any] { return dict }
    if let list = value as? [Any] {
        var out: [String: Any] = [:]
        for (index, item) in list.enumerated() {
            if let month = item as? [String: Any] { out[String(index)] = month }
        }
        return out
    }
    return [:]
}

/// Записать месяц обратно в той же форме, в какой пришёл год.
func storeBudgetMonth(_ monthObj: [String: Any], into data: inout [String: Any], year: Int, index: Int) {
    let key = String(year)
    if var list = data[key] as? [Any] {
        while list.count < 12 { list.append([String: Any]()) }
        list[index] = monthObj
        data[key] = list
    } else {
        var months = data[key] as? [String: Any] ?? [:]
        months[String(index)] = monthObj
        data[key] = months
    }
}

/// План/дни месяца бывают словарём {"5": …} или массивом [null, …] с 1-го дня.
func dayMap(_ value: Any?) -> [String: Any] {
    if let dict = value as? [String: Any] { return dict }
    if let list = value as? [Any] {
        var out: [String: Any] = [:]
        for (index, item) in list.enumerated() where index > 0 {
            if item is NSNull { continue }
            out[String(index)] = item
        }
        return out
    }
    return [:]
}

/// Записать план/дни обратно в исходной форме (массив остаётся массивом).
func storeDayMap(_ map: [String: Any], original: Any?, daysInMonth: Int) -> Any {
    guard let list = original as? [Any] else { return map }
    if map.isEmpty, list.isEmpty { return list }
    let lastDay = max(daysInMonth, list.count - 1, 1)
    var out: [Any] = [NSNull()]
    for day in 1...lastDay {
        out.append(map[String(day)] ?? NSNull())
    }
    return out
}
