import SwiftUI

extension UIColor {
    convenience init(hex: UInt32, alpha: Double = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: CGFloat(alpha)
        )
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(uiColor: UIColor(hex: hex, alpha: alpha))
    }

    /// Динамический цвет: отдельные значения для светлой и тёмной темы.
    static func dyn(_ light: UInt32, _ dark: UInt32, lightAlpha: Double = 1, darkAlpha: Double = 1) -> Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(hex: dark, alpha: darkAlpha)
                : UIColor(hex: light, alpha: lightAlpha)
        })
    }
}

/// Токены дизайна дашборда — из core/style.css (светлая и тёмная темы).
enum C {
    static let bg = Color.dyn(0xF4F7F9, 0x0B1120)
    static let card = Color.dyn(0xFFFFFF, 0x1E293B, lightAlpha: 0.85, darkAlpha: 0.70)
    static let cardSolid = Color.dyn(0xFFFFFF, 0x1E293B)
    static let surface = Color.dyn(0xEAF0F5, 0x1E293B, lightAlpha: 1, darkAlpha: 0.55)
    static let input = Color.dyn(0xEDF2F7, 0x0F172A)
    static let border = Color.dyn(0xE2E8F0, 0x334155, lightAlpha: 0.8, darkAlpha: 0.8)

    static let text = Color.dyn(0x0F172A, 0xF8FAFC)
    static let muted = Color.dyn(0x64748B, 0x94A3B8)
    static let dim = Color.dyn(0x94A3B8, 0x64748B)

    static let primary = Color.dyn(0x0EA5E9, 0x38BDF8)
    static let primary2 = Color(hex: 0x3B82F6)
    static let success = Color.dyn(0x10B981, 0x34D399)
    static let danger = Color.dyn(0xF43F5E, 0xFB7185)
    static let warning = Color.dyn(0xF59E0B, 0xFBBF24)
    static let violet = Color.dyn(0x8B5CF6, 0xA78BFA)
    static let cyan = Color.dyn(0x06B6D4, 0x22D3EE)
    static let pink = Color.dyn(0xEC4899, 0xF472B6)

    static let blueSoft = Color.dyn(0xE0F2FE, 0x0EA5E9, lightAlpha: 1, darkAlpha: 0.16)
    static let greenSoft = Color.dyn(0xD1FAE5, 0x10B981, lightAlpha: 1, darkAlpha: 0.16)
    static let redSoft = Color.dyn(0xFFE4E6, 0xF43F5E, lightAlpha: 1, darkAlpha: 0.16)
    static let yellowSoft = Color.dyn(0xFEF3C7, 0xF59E0B, lightAlpha: 1, darkAlpha: 0.16)
    static let violetSoft = Color.dyn(0xEDE9FE, 0x8B5CF6, lightAlpha: 1, darkAlpha: 0.18)
    static let cyanSoft = Color.dyn(0xCFFAFE, 0x06B6D4, lightAlpha: 1, darkAlpha: 0.16)
}

enum F {
    static func head(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func body(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .monospaced) }
}

enum Format {
    static func money(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        formatter.maximumFractionDigits = 0
        let number = formatter.string(from: NSNumber(value: value)) ?? "\(Int(value))"
        return number + " ₽"
    }

    static let months = ["января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"]
    static let monthsShort = ["янв", "фев", "мар", "апр", "мая", "июн", "июл", "авг", "сен", "окт", "ноя", "дек"]

    static func monthName(_ index: Int) -> String { months[max(0, min(11, index))] }
    static func monthShort(_ index: Int) -> String { monthsShort[max(0, min(11, index))] }

    static func greeting() -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Доброе утро"
        case 12..<18: return "Добрый день"
        case 18..<23: return "Добрый вечер"
        default: return "Доброй ночи"
        }
    }

    static func time(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    static func dayMonth(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "dd.MM"
        return f.string(from: date)
    }

    static func weekday(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "EE"
        return f.string(from: date).lowercased()
    }

    static func dateTime(_ timestamp: Int?) -> String {
        guard let timestamp else { return "—" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "d MMM, HH:mm"
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(timestamp)))
    }
}
