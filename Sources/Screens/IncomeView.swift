import SwiftUI

struct IncomeView: View {
    @EnvironmentObject private var app: AppModel
    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var month = Calendar.current.component(.month, from: Date()) - 1
    @State private var budget: BudgetYear?
    @State private var loading = false

    private let hourRate: Double = 425

    private var currentMonth: BudgetMonth { budget?.month(year, month) ?? BudgetMonth() }

    private var planHours: Double {
        (currentMonth.plan ?? [:]).values.reduce(0) { $0 + ($1.hours ?? 0) }
    }

    private var factHours: Double {
        (currentMonth.days ?? [:]).values.reduce(0) { sum, day in
            guard day.urgent != true else { return sum }
            return sum + (day.worked ?? 0)
        }
    }

    private var monthExtra: Double {
        (currentMonth.extra ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
    }

    private var dayExtra: Double {
        (currentMonth.days ?? [:]).values.reduce(0) { sum, day in
            sum + (day.extra ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
        }
    }

    private var extraTotal: Double { monthExtra + dayExtra }
    private var income: Double { factHours * hourRate + extraTotal }
    private var expense: Double {
        (currentMonth.days ?? [:]).values.reduce(0) { sum, day in
            sum + (day.expenses ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
        }
    }
    private var profit: Double { income - expense }
    private var planAmount: Double { planHours * hourRate }

    private var expenseCategories: [(String, Double)] {
        var map: [String: Double] = [:]
        for day in (currentMonth.days ?? [:]).values {
            for item in day.expenses ?? [] {
                let key = (item.cat?.isEmpty == false ? item.cat! : "Прочее")
                map[key, default: 0] += item.amount ?? 0
            }
        }
        return map.sorted { $0.value > $1.value }
    }

    private var extras: [(String, Double, String)] {
        var out: [(String, Double, String)] = []
        for item in currentMonth.extra ?? [] {
            out.append((item.src ?? item.note ?? "Доп. доход", item.amount ?? 0, item.date ?? ""))
        }
        for (key, day) in currentMonth.days ?? [:] {
            for item in day.extra ?? [] {
                out.append((item.src ?? item.note ?? "Доп. доход", item.amount ?? 0, "\(key) \(Format.monthShort(month))"))
            }
        }
        return out.sorted { $0.1 > $1.1 }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 14) {
                        monthNav
                        hero
                        stats
                        if !extras.isEmpty { extraSection }
                        if !expenseCategories.isEmpty { expenseSection }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 30)
                }
                .refreshable { await load() }
            }
            .navigationTitle("Доходы")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        let now = Date()
                        year = Calendar.current.component(.year, from: now)
                        month = Calendar.current.component(.month, from: now) - 1
                        Task { await load() }
                    } label: {
                        Text("Сегодня")
                    }
                }
            }
        }
        .task { await load() }
    }

    private var monthNav: some View {
        HStack(spacing: 8) {
            Button { shiftMonth(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(C.text)
                    .frame(width: 38, height: 38)
                    .background(C.card)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Text("\(Format.monthName(month).capitalized) \(String(year))")
                .font(F.body(17, .semibold))
                .foregroundStyle(C.text)
                .frame(maxWidth: .infinity)

            Button { shiftMonth(1) } label: {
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

    private var hero: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [C.primary, C.primary2, C.violet], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(.white.opacity(0.1)).frame(width: 200, height: 200).offset(x: 180, y: -100)

            VStack(alignment: .leading, spacing: 8) {
                Text("Прибыль за месяц")
                    .font(F.body(13))
                    .foregroundStyle(.white.opacity(0.9))
                Text(Format.money(profit))
                    .font(F.head(34))
                    .foregroundStyle(.white)

                barRow("Доход", income, max(income, expense), .white)
                barRow("Расход", expense, max(income, expense), .white.opacity(0.65))

                HStack {
                    Text("план \(Format.money(planAmount))")
                    Spacer()
                    Text("факт \(fmt(factHours)) ч")
                }
                .font(F.body(12))
                .foregroundStyle(.white.opacity(0.9))
                .padding(.top, 4)
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: C.primary.opacity(0.25), radius: 18, y: 10)
    }

    private func barRow(_ title: String, _ value: Double, _ maxValue: Double, _ color: Color) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(F.body(12))
                    .foregroundStyle(.white.opacity(0.9))
                Spacer()
                Text(Format.money(value))
                    .font(F.body(12, .semibold))
                    .foregroundStyle(.white)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.22))
                    Capsule().fill(color)
                        .frame(width: maxValue > 0 ? max(0.02, min(1, value / maxValue)) * geo.size.width : 0)
                }
            }
            .frame(height: 6)
        }
    }

    private var stats: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            stat("План", Format.money(planAmount), "\(fmt(planHours)) ч", C.violet, C.violetSoft)
            stat("Факт", Format.money(factHours * hourRate), "\(fmt(factHours)) ч", C.success, C.greenSoft)
            stat("Доп. доход", Format.money(extraTotal), extras.isEmpty ? "нет" : "\(extras.count)", C.primary, C.blueSoft)
            stat("Расход", Format.money(expense), expenseCategories.isEmpty ? "нет" : "\(expenseCategories.count) кат.", C.danger, C.redSoft)
        }
    }

    private func stat(_ title: String, _ value: String, _ sub: String, _ color: Color, _ soft: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(F.body(12))
                .foregroundStyle(C.muted)
            Text(value)
                .font(F.body(17, .semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(F.body(11))
                .foregroundStyle(C.dim)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(soft)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var extraSection: some View {
        VStack(spacing: 8) {
            SectionTitle(text: "Дополнительные доходы", trailing: Format.money(extraTotal))
            GlassCard(padding: 6) {
                VStack(spacing: 0) {
                    ForEach(Array(extras.prefix(10).enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(C.success)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.0)
                                    .font(F.body(14))
                                    .foregroundStyle(C.text)
                                    .lineLimit(1)
                                if !item.2.isEmpty {
                                    Text(item.2)
                                        .font(F.body(11))
                                        .foregroundStyle(C.dim)
                                }
                            }
                            Spacer()
                            Text(Format.money(item.1))
                                .font(F.body(14, .semibold))
                                .foregroundStyle(C.success)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 48)
                    }
                }
            }
        }
    }

    private var expenseSection: some View {
        VStack(spacing: 8) {
            SectionTitle(text: "Расходы по категориям", trailing: Format.money(expense))
            GlassCard(padding: 12) {
                VStack(spacing: 8) {
                    ForEach(Array(expenseCategories.prefix(8).enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 10) {
                            Text(item.0)
                                .font(F.body(13))
                                .foregroundStyle(C.text)
                                .lineLimit(1)
                            Spacer()
                            Text(Format.money(item.1))
                                .font(F.body(13, .medium))
                                .foregroundStyle(C.muted)
                        }
                        if item.0 != (expenseCategories.prefix(8).last?.0 ?? "") {
                            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5)
                        }
                    }
                }
            }
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        budget = try? await app.api.budget(year: year)
        loading = false
    }

    private func shiftMonth(_ delta: Int) {
        var newMonth = month + delta
        var newYear = year
        if newMonth < 0 { newMonth = 11; newYear -= 1 }
        if newMonth > 11 { newMonth = 0; newYear += 1 }
        month = newMonth
        year = newYear
        Task { await load() }
    }

    private func fmt(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}
