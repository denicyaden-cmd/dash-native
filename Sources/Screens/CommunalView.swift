import SwiftUI

struct CommunalView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var data: CommunalResponse?
    @State private var loading = false
    @State private var selectedMonth: Int?

    private let services: [(key: String, title: String, unit: String, fixed: Bool)] = [
        ("light", "Свет", "₽/кВт", false),
        ("water", "Вода", "₽/м³", false),
        ("gas", "Газ", "₽/м³", false),
        ("zhku", "ЖКУ", "", true),
        ("kaprem", "Кап. ремонт", "", true),
        ("trash", "Мусор", "", true),
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 14) {
                        yearNav
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                            ForEach(0..<12, id: \.self) { month in
                                monthCell(month)
                            }
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("Коммунальные")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .sheet(item: Binding(
                get: { selectedMonth.map { MonthRef(id: $0) } },
                set: { if $0 == nil { selectedMonth = nil } }
            )) { ref in
                CommunalMonthView(month: ref.id, year: year, data: data, onSaved: { Task { await load() } })
                    .environmentObject(app)
                    .presentationDetents([.medium, .large])
            }
        }
        .task { await load() }
    }

    private var yearNav: some View {
        HStack(spacing: 8) {
            Button { year -= 1; Task { await load() } } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.text)
                    .frame(width: 38, height: 38)
                    .background(C.card)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Text(String(year))
                .font(F.body(17, .semibold))
                .foregroundStyle(C.text)
                .frame(maxWidth: .infinity)

            Button { year += 1; Task { await load() } } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.text)
                    .frame(width: 38, height: 38)
                    .background(C.card)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private func monthCell(_ month: Int) -> some View {
        let total = monthTotal(month)
        let hasData = data?.months?[String(month)] != nil
        return Button {
            selectedMonth = month
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(Format.monthShort(month))
                    .font(F.body(12))
                    .foregroundStyle(C.muted)
                Text(total > 0 ? Format.money(total) : "—")
                    .font(F.body(14, .semibold))
                    .foregroundStyle(total > 0 ? C.text : C.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if hasData {
                    Text("заполнен")
                        .font(F.body(9))
                        .foregroundStyle(C.success)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 74)
            .background(hasData ? C.card : C.surface.opacity(0.4))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(C.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func monthData(_ month: Int) -> CommunalMonth? {
        data?.months?[String(month)]
    }

    private func monthTotal(_ month: Int) -> Double {
        guard let md = monthData(month), let tariffs = data?.tariffs else { return 0 }
        var sum = 0.0
        for service in services {
            let tariff = tariffs[service.key] ?? 0
            if service.fixed {
                sum += tariff
            } else if let meter = meterValue(md, service.key), let now = meter.now, let was = meter.was {
                sum += max(0, now - was) * tariff
            }
        }
        return sum
    }

    private func meterValue(_ month: CommunalMonth, _ key: String) -> CommunalMeter? {
        switch key {
        case "light": return month.light
        case "water": return month.water
        case "gas": return month.gas
        default: return nil
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        data = try? await app.api.communal(year: year)
        loading = false
    }
}

private struct MonthRef: Identifiable { let id: Int }

struct CommunalMonthView: View {
    let month: Int
    let year: Int
    let data: CommunalResponse?
    var onSaved: () -> Void = {}

    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var lightWas = ""
    @State private var lightNow = ""
    @State private var waterWas = ""
    @State private var waterNow = ""
    @State private var gasWas = ""
    @State private var gasNow = ""
    @State private var saving = false
    @State private var errorText: String?

    private var monthData: CommunalMonth? { data?.months?[String(month)] }
    private var tariffs: [String: Double] { data?.tariffs ?? [:] }

    private func dbl(_ text: String) -> Double? {
        let cleaned = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? nil : Double(cleaned)
    }

    private func meterCost(_ was: String, _ now: String, _ tariff: Double) -> Double {
        guard let wasV = dbl(was), let nowV = dbl(now), nowV >= wasV else { return 0 }
        return (nowV - wasV) * tariff
    }

    private var total: Double {
        let light = meterCost(lightWas, lightNow, tariffs["light"] ?? 0)
        let water = meterCost(waterWas, waterNow, tariffs["water"] ?? 0)
        let gas = meterCost(gasWas, gasNow, tariffs["gas"] ?? 0)
        let fixed = (tariffs["zhku"] ?? 0) + (tariffs["kaprem"] ?? 0) + (tariffs["trash"] ?? 0)
        return light + water + gas + fixed
    }

    var body: some View {
        NavigationStack {
            ZStack {
                C.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 12) {
                        GlassCard {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(Format.monthName(month).capitalized) \(String(year))")
                                    .font(F.body(15, .semibold))
                                    .foregroundStyle(C.text)
                                Text(Format.money(total))
                                    .font(F.head(28))
                                    .foregroundStyle(C.primary)
                            }
                        }

                        meterCard("Свет", "кВт", $lightWas, $lightNow, tariffs["light"] ?? 0)
                        meterCard("Вода", "м³", $waterWas, $waterNow, tariffs["water"] ?? 0)
                        meterCard("Газ", "м³", $gasWas, $gasNow, tariffs["gas"] ?? 0)

                        GlassCard(padding: 6) {
                            VStack(spacing: 0) {
                                fixedRow("ЖКУ", tariffs["zhku"] ?? 0)
                                fixedRow("Кап. ремонт", tariffs["kaprem"] ?? 0)
                                fixedRow("Мусор", tariffs["trash"] ?? 0)
                            }
                        }

                        PrimaryButton(title: saving ? "Сохраняю…" : "Сохранить показания", busy: saving) {
                            Task { await save() }
                        }

                        if let errorText {
                            Text(errorText)
                                .font(F.body(12))
                                .foregroundStyle(C.danger)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Коммуналка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .task { fill() }
    }

    private func meterCard(_ title: String, _ unit: String, _ was: Binding<String>, _ now: Binding<String>, _ tariff: Double) -> some View {
        let cost = meterCost(was.wrappedValue, now.wrappedValue, tariff)
        return GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(F.body(15, .semibold))
                        .foregroundStyle(C.text)
                    Spacer()
                    Text(cost > 0 ? Format.money(cost) : "—")
                        .font(F.body(14, .semibold))
                        .foregroundStyle(cost > 0 ? C.text : C.dim)
                }
                HStack(spacing: 10) {
                    field("Было, \(unit)", was)
                    field("Стало, \(unit)", now)
                }
                Text("тариф \(fmt(tariff)) ₽/\(unit)")
                    .font(F.body(11))
                    .foregroundStyle(C.dim)
            }
        }
    }

    private func field(_ placeholder: String, _ text: Binding<String>) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundColor(C.dim))
            .font(F.body(15))
            .foregroundStyle(C.text)
            .keyboardType(.decimalPad)
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(C.input)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func fixedRow(_ title: String, _ amount: Double) -> some View {
        HStack {
            Text(title)
                .font(F.body(15))
                .foregroundStyle(C.text)
            Spacer()
            Text(Format.money(amount))
                .font(F.body(14, .semibold))
                .foregroundStyle(C.text)
        }
        .padding(.horizontal, 10)
        .frame(height: 46)
        .overlay(alignment: .bottom) {
            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5)
        }
    }

    private func fill() {
        lightWas = fmt(monthData?.light?.was ?? previousMeter(.light)?.now)
        lightNow = fmt(monthData?.light?.now)
        waterWas = fmt(monthData?.water?.was ?? previousMeter(.water)?.now)
        waterNow = fmt(monthData?.water?.now)
        gasWas = fmt(monthData?.gas?.was ?? previousMeter(.gas)?.now)
        gasNow = fmt(monthData?.gas?.now)
    }

    /// Показания «Стало» прошлого месяца — из них подставляем «Было» текущего.
    private enum Meter { case light, water, gas }

    private func previousMeter(_ meter: Meter) -> CommunalMeter? {
        // Берём последний заполненный месяц до текущего: если прошлый пропущен — предыдущий с показаниями.
        var index = month - 1
        while index >= 1 {
            if let prevMonth = data?.months?[String(index)] {
                let value: CommunalMeter?
                switch meter {
                case .light: value = prevMonth.light
                case .water: value = prevMonth.water
                case .gas: value = prevMonth.gas
                }
                if let value, value.now != nil { return value }
            }
            index -= 1
        }
        return nil
    }

    private func fmt(_ value: Double?) -> String {
        guard let value else { return "" }
        return value == value.rounded() ? String(Int(value)) : String(format: "%.2f", value).replacingOccurrences(of: ".", with: ",")
    }

    private func save() async {
        saving = true
        errorText = nil
        defer { saving = false }
        do {
            var raw = try await app.api.communalRaw(year: year)
            var months = (raw["months"] as? [String: Any]) ?? [:]
            var m = (months[String(month)] as? [String: Any]) ?? [:]
            m["light"] = ["was": dbl(lightWas) ?? 0, "now": dbl(lightNow) ?? 0]
            m["water"] = ["was": dbl(waterWas) ?? 0, "now": dbl(waterNow) ?? 0]
            m["gas"] = ["was": dbl(gasWas) ?? 0, "now": dbl(gasNow) ?? 0]
            months[String(month)] = m
            let payload: [String: Any] = ["tariffs": raw["tariffs"] ?? [:], "months": months]
            _ = try await app.api.communalSave(year: year, payload: payload)
            app.showToast("Показания сохранены")
            onSaved()
            dismiss()
        } catch {
            errorText = "Не удалось сохранить: \(error.localizedDescription)"
        }
    }
}
