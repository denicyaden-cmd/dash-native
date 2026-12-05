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
                CommunalMonthView(month: ref.id, year: year, data: data)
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
    @Environment(\.dismiss) private var dismiss

    private let services: [(key: String, title: String, unit: String, fixed: Bool)] = [
        ("light", "Свет", "₽/кВт", false),
        ("water", "Вода", "₽/м³", false),
        ("gas", "Газ", "₽/м³", false),
        ("zhku", "ЖКУ", "", true),
        ("kaprem", "Кап. ремонт", "", true),
        ("trash", "Мусор", "", true),
    ]

    private var monthData: CommunalMonth? { data?.months?[String(month)] }

    private var total: Double {
        guard let md = monthData, let tariffs = data?.tariffs else { return 0 }
        var sum = 0.0
        for service in services {
            let tariff = tariffs[service.key] ?? 0
            if service.fixed {
                sum += tariff
            } else if let meter = meter(service.key), let now = meter.now, let was = meter.was {
                sum += max(0, now - was) * tariff
            }
        }
        return sum
    }

    var body: some View {
        NavigationStack {
            ZStack {
                C.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 10) {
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
                        GlassCard(padding: 6) {
                            VStack(spacing: 0) {
                                ForEach(Array(services.enumerated()), id: \.offset) { _, service in
                                    serviceRow(service)
                                }
                            }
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
    }

    private func serviceRow(_ service: (key: String, title: String, unit: String, fixed: Bool)) -> some View {
        let tariff = data?.tariffs?[service.key] ?? 0
        let meter = meter(service.key)
        let cost: Double
        if service.fixed {
            cost = tariff
        } else if let now = meter?.now, let was = meter?.was {
            cost = max(0, now - was) * tariff
        } else {
            cost = 0
        }
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(service.title)
                    .font(F.body(15))
                    .foregroundStyle(C.text)
                if service.fixed {
                    Text("тариф \(Format.money(tariff))")
                        .font(F.body(11))
                        .foregroundStyle(C.dim)
                } else if let now = meter?.now, let was = meter?.was {
                    Text("\(fmt(was)) → \(fmt(now)) · \(fmt(now - was)) × \(fmt(tariff))")
                        .font(F.body(11))
                        .foregroundStyle(C.dim)
                } else {
                    Text("нет показаний")
                        .font(F.body(11))
                        .foregroundStyle(C.dim)
                }
            }
            Spacer()
            Text(cost > 0 ? Format.money(cost) : "—")
                .font(F.body(14, .semibold))
                .foregroundStyle(cost > 0 ? C.text : C.dim)
        }
        .padding(.horizontal, 10)
        .frame(height: 52)
        .overlay(alignment: .bottom) {
            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5)
        }
    }

    private func meter(_ key: String) -> CommunalMeter? {
        switch key {
        case "light": return monthData?.light
        case "water": return monthData?.water
        case "gas": return monthData?.gas
        default: return nil
        }
    }

    private func fmt(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.2f", value).replacingOccurrences(of: ".", with: ",")
    }
}
