import SwiftUI

struct IncomeView: View {
    @EnvironmentObject private var app: AppModel

    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var month = Calendar.current.component(.month, from: Date()) - 1
    @State private var tab = 1
    @State private var budget: BudgetYear?
    @State private var loading = false
    @State private var saving = false
    @State private var showExtra = false
    @State private var showExpense = false

    private let hourRate: Double = 425

    private static let monthNames = ["Январь", "Февраль", "Март", "Апрель", "Май", "Июнь",
                                     "Июль", "Август", "Сентябрь", "Октябрь", "Ноябрь", "Декабрь"]
    private static let extraSources = ["Подработка", "Фриланс", "Продажа", "Подарок",
                                       "Кэшбэк", "Инвестиции", "Аренда", "Прочее"]
    private static let expenseCategories = ["Заправка", "Сигареты", "Магазин", "Кафе", "Аптека",
                                            "Транспорт", "Развлечения", "Машина", "Автомойка", "Шины",
                                            "Ремонт авто", "Кредит", "Подписки", "Прочее"]
    private static let carCategories = ["Заправка", "Машина", "Автомойка", "Шины", "Ремонт авто"]

    private var monthStats: MonthStats { stats(month) }
    private var yearStats: MonthStats {
        var total = MonthStats()
        for m in 0..<12 {
            let s = stats(m)
            total.income += s.income
            total.expense += s.expense
            total.plan += s.plan
            total.factHours += s.factHours
            total.planHours += s.planHours
            total.extra += s.extra
            total.credits += s.credits
            total.subs += s.subs
            total.car += s.car
        }
        return total
    }

    private var monthDays: Int {
        let date = Calendar.current.date(from: DateComponents(year: year, month: month + 1, day: 1)) ?? Date()
        return Calendar.current.range(of: .day, in: .month, for: date)?.count ?? 31
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 14) {
                        tabBar
                        if tab == 0 {
                            yearNav
                            yearHero
                            yearTiles
                            monthGrid
                        } else {
                            monthNav
                            monthActions
                            hero
                            statsGrid
                            if !monthStats.extras.isEmpty { extraSection }
                            if !monthStats.categories.isEmpty { expenseSection }
                        }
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
                    Button { goToday() } label: { Text("Сегодня") }
                }
            }
            .sheet(isPresented: $showExtra) {
                ExtraIncomeForm(
                    sources: Self.extraSources,
                    daysInMonth: monthDays
                ) { day, source, amount, note in
                    Task { await addExtra(day: day, source: source, amount: amount, note: note) }
                }
                .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showExpense) {
                ExpenseForm(
                    categories: Self.expenseCategories,
                    daysInMonth: monthDays
                ) { day, category, amount in
                    Task { await addExpense(day: day, category: category, amount: amount) }
                }
                .presentationDetents([.medium, .large])
            }
        }
        .task { await load() }
    }

    // MARK: - Переключатель «Год / Месяц»

    private var tabBar: some View {
        HStack(spacing: 6) {
            tabButton(0, "Год", "calendar")
            tabButton(1, "Месяц", "calendar.badge.clock")
        }
        .padding(4)
        .background(C.card)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(C.border, lineWidth: 1))
    }

    private func tabButton(_ value: Int, _ title: String, _ icon: String) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.18)) { tab = value }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(title)
                    .font(F.body(14, .semibold))
            }
            .foregroundStyle(tab == value ? .white : C.muted)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(tab == value ? C.primary : .clear)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Навигация

    private var yearNav: some View {
        HStack(spacing: 8) {
            navButton("chevron.left") { shiftYear(-1) }
            Text(String(year))
                .font(F.body(17, .semibold))
                .foregroundStyle(C.text)
                .frame(maxWidth: .infinity)
            navButton("chevron.right") { shiftYear(1) }
        }
    }

    private var monthNav: some View {
        HStack(spacing: 8) {
            navButton("chevron.left") { shiftMonth(-1) }
            Text("\(Format.monthName(month).capitalized) \(String(year))")
                .font(F.body(17, .semibold))
                .foregroundStyle(C.text)
                .frame(maxWidth: .infinity)
            navButton("chevron.right") { shiftMonth(1) }
        }
    }

    private func navButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(C.text)
                .frame(width: 38, height: 38)
                .background(C.card)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Кнопки «Доп. доход» и «Расход»

    private var monthActions: some View {
        HStack(spacing: 10) {
            actionButton("Доп. доход", "plus.circle.fill", C.success, C.greenSoft) { showExtra = true }
            actionButton("Расход", "minus.circle.fill", C.danger, C.redSoft) { showExpense = true }
        }
    }

    private func actionButton(_ title: String, _ icon: String, _ color: Color, _ soft: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                Text(title)
                    .font(F.body(14, .semibold))
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(soft)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(saving)
    }

    // MARK: - Год

    private var yearHero: some View {
        let s = yearStats
        let profit = s.income - s.expense
        let margin = s.income > 0 ? (profit / s.income) * 100 : 0
        let maxBar = max(max(s.income, s.expense), max(s.plan, 1))
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [C.primary, C.primary2, C.violet], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(.white.opacity(0.1)).frame(width: 200, height: 200).offset(x: 180, y: -100)

            VStack(alignment: .leading, spacing: 8) {
                Text("Чистая прибыль за год")
                    .font(F.body(13))
                    .foregroundStyle(.white.opacity(0.9))
                Text((profit >= 0 ? "+" : "−") + Format.money(abs(profit)))
                    .font(F.head(30))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("маржа \(String(format: "%.1f", margin))% · доход \(Format.money(s.income)) · расход \(Format.money(s.expense))")
                    .font(F.body(11))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)

                barRow("Доход", s.income, maxBar, .white)
                barRow("Расход", s.expense, maxBar, .white.opacity(0.65))
                barRow("План зарплаты", s.plan, maxBar, .white.opacity(0.4))
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: C.primary.opacity(0.25), radius: 18, y: 10)
    }

    private var yearTiles: some View {
        let s = yearStats
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            stat("Доп. доход", Format.money(s.extra), s.income > 0 ? "\(Int(s.extra / s.income * 100))% от дохода" : "нет", C.primary, C.blueSoft)
            stat("Кредиты", Format.money(s.credits), "\((budget?.credits ?? []).filter { $0.active == true }.count) активных", C.violet, C.violetSoft)
            stat("Подписки", Format.money(s.subs), "\((budget?.subs ?? []).filter { $0.active == true }.count) активных", C.cyan, C.cyanSoft)
            stat("Машина", Format.money(s.car), "\(Format.money(s.car / 12))/мес", C.warning, C.yellowSoft)
        }
    }

    private var monthGrid: some View {
        let maxIncome = (0..<12).map { stats($0).income }.max() ?? 0
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(0..<12, id: \.self) { m in
                monthCard(m, maxIncome: maxIncome)
            }
        }
    }

    private func monthCard(_ m: Int, maxIncome: Double) -> some View {
        let s = stats(m)
        let profit = s.income - s.expense
        let pct = maxIncome > 0 ? min(1, s.income / maxIncome) : 0
        return Button {
            month = m
            withAnimation(.easeInOut(duration: 0.18)) { tab = 1 }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(Self.monthNames[m])
                    .font(F.body(14, .semibold))
                    .foregroundStyle(C.text)

                HStack {
                    Text("Доход")
                        .font(F.body(11))
                        .foregroundStyle(C.muted)
                    Spacer()
                    Text(Format.money(s.income))
                        .font(F.body(11, .medium))
                        .foregroundStyle(C.success)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                HStack {
                    Text("Расход")
                        .font(F.body(11))
                        .foregroundStyle(C.muted)
                    Spacer()
                    Text(Format.money(s.expense))
                        .font(F.body(11, .medium))
                        .foregroundStyle(C.danger)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                Rectangle().fill(C.border.opacity(0.6)).frame(height: 0.5)

                HStack {
                    Text("Прибыль")
                        .font(F.body(12, .medium))
                        .foregroundStyle(C.muted)
                    Spacer()
                    Text(Format.money(profit))
                        .font(F.body(13, .semibold))
                        .foregroundStyle(profit >= 0 ? C.success : C.danger)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(C.surface)
                        Capsule()
                            .fill(profit >= 0 ? C.success : C.danger)
                            .frame(width: max(0, pct) * geo.size.width)
                    }
                }
                .frame(height: 4)
                .padding(.top, 2)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(C.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Месяц

    private var hero: some View {
        let s = monthStats
        let profit = s.income - s.expense
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [C.primary, C.primary2, C.violet], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(.white.opacity(0.1)).frame(width: 200, height: 200).offset(x: 180, y: -100)

            VStack(alignment: .leading, spacing: 8) {
                Text("Прибыль за месяц")
                    .font(F.body(13))
                    .foregroundStyle(.white.opacity(0.9))
                Text(Format.money(profit))
                    .font(F.head(34))
                    .foregroundStyle(.white)

                barRow("Доход", s.income, max(s.income, s.expense), .white)
                barRow("Расход", s.expense, max(s.income, s.expense), .white.opacity(0.65))

                HStack {
                    Text("план \(Format.money(s.plan))")
                    Spacer()
                    Text("факт \(fmt(s.factHours)) ч")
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

    private var statsGrid: some View {
        let s = monthStats
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            stat("План", Format.money(s.plan), "\(fmt(s.planHours)) ч", C.violet, C.violetSoft)
            stat("Факт", Format.money(s.factHours * hourRate), "\(fmt(s.factHours)) ч", C.success, C.greenSoft)
            stat("Доп. доход", Format.money(s.extra), s.extras.isEmpty ? "нет" : "\(s.extras.count)", C.primary, C.blueSoft)
            stat("Расход", Format.money(s.expense), s.categories.isEmpty ? "нет" : "\(s.categories.count) кат.", C.danger, C.redSoft)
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
        let items = monthStats.extras
        return VStack(spacing: 8) {
            SectionTitle(text: "Дополнительные доходы", trailing: Format.money(monthStats.extra))
            GlassCard(padding: 6) {
                VStack(spacing: 0) {
                    ForEach(Array(items.prefix(10).enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 16))
                                .foregroundStyle(C.success)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(F.body(14))
                                    .foregroundStyle(C.text)
                                    .lineLimit(1)
                                if !item.subtitle.isEmpty {
                                    Text(item.subtitle)
                                        .font(F.body(11))
                                        .foregroundStyle(C.dim)
                                }
                            }
                            Spacer()
                            Text(Format.money(item.amount))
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
        let items = monthStats.categories
        return VStack(spacing: 8) {
            SectionTitle(text: "Расходы по категориям", trailing: Format.money(monthStats.expense))
            GlassCard(padding: 12) {
                VStack(spacing: 8) {
                    ForEach(Array(items.prefix(8).enumerated()), id: \.offset) { index, item in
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
                        if index < min(8, items.count) - 1 {
                            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Данные

    private struct ExtraEntry {
        let title: String
        let amount: Double
        let subtitle: String
    }

    private struct MonthStats {
        var income = 0.0
        var expense = 0.0
        var plan = 0.0
        var factHours = 0.0
        var planHours = 0.0
        var extra = 0.0
        var credits = 0.0
        var subs = 0.0
        var car = 0.0
        var categories: [(String, Double)] = []
        var extras: [ExtraEntry] = []
    }

    private func stats(_ m: Int) -> MonthStats {
        var out = MonthStats()
        let mo = budget?.month(year, m) ?? BudgetMonth()

        out.planHours = (mo.plan ?? [:]).values.reduce(0) { $0 + ($1.hours ?? 0) }
        out.plan = out.planHours * hourRate

        out.factHours = (mo.days ?? [:]).values.reduce(0) { sum, day in
            day.urgent == true ? sum : sum + (day.worked ?? 0)
        }

        out.extra = (mo.extra ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
        out.extra += (mo.days ?? [:]).values.reduce(0) { sum, day in
            sum + (day.extra ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
        }

        var catMap: [String: Double] = [:]
        for (key, day) in mo.days ?? [:] {
            for item in day.expenses ?? [] {
                let cat = (item.cat?.isEmpty == false ? item.cat! : "Прочее")
                let amount = item.amount ?? 0
                catMap[cat, default: 0] += amount
                if Self.carCategories.contains(cat) { out.car += amount }
            }
            for item in day.extra ?? [] {
                out.extras.append(ExtraEntry(
                    title: item.src ?? item.note ?? "Доп. доход",
                    amount: item.amount ?? 0,
                    subtitle: "\(key) \(Format.monthShort(m))"
                ))
            }
        }
        for item in mo.extra ?? [] {
            let date = item.date ?? ""
            out.extras.append(ExtraEntry(
                title: item.src ?? item.note ?? "Доп. доход",
                amount: item.amount ?? 0,
                subtitle: date.isEmpty ? "" : "\(date) \(Format.monthShort(m))"
            ))
        }
        out.extras.sort { $0.amount > $1.amount }
        out.categories = catMap.sorted { $0.value > $1.value }

        out.credits = (budget?.credits ?? []).filter { $0.active == true }.reduce(0) { $0 + ($1.amount ?? 0) }
        out.subs = (budget?.subs ?? []).filter { $0.active == true }.reduce(0) { $0 + ($1.amount ?? 0) }

        out.income = out.factHours * hourRate + out.extra
        out.expense = out.categories.reduce(0) { $0 + $1.1 } + out.credits + out.subs
        return out
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        budget = try? await app.api.budget(year: year)
        loading = false
    }

    private func goToday() {
        let now = Date()
        year = Calendar.current.component(.year, from: now)
        month = Calendar.current.component(.month, from: now) - 1
        tab = 1
        Task { await load() }
    }

    private func shiftYear(_ delta: Int) {
        year += delta
        Task { await load() }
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

    private func addExtra(day: Int, source: String, amount: Double, note: String) async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        do {
            var raw = try await app.api.budgetRaw(year: year)
            var data = raw["data"] as? [String: Any] ?? [:]
            let months = budgetMonths(data[String(year)])
            var monthObj = months[String(month)] as? [String: Any] ?? [:]
            var extra = monthObj["extra"] as? [Any] ?? []
            var item: [String: Any] = ["date": day, "src": source, "amount": amount]
            if !note.isEmpty { item["note"] = note }
            extra.append(item)
            monthObj["extra"] = extra
            storeBudgetMonth(monthObj, into: &data, year: year, index: month)
            raw["data"] = data
            try await app.api.saveBudget(year: year, payload: raw)
            app.showToast("Доп. доход добавлен")
            await load()
        } catch {
            app.showToast("Не сохранилось: \(error.localizedDescription)")
        }
    }

    private func addExpense(day: Int, category: String, amount: Double) async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        do {
            var raw = try await app.api.budgetRaw(year: year)
            var data = raw["data"] as? [String: Any] ?? [:]
            let months = budgetMonths(data[String(year)])
            var monthObj = months[String(month)] as? [String: Any] ?? [:]
            let daysRaw = monthObj["days"]
            var days = dayMap(daysRaw)
            let key = String(day)
            var dayObj = days[key] as? [String: Any] ?? [:]
            var list = dayObj["expenses"] as? [Any] ?? []
            list.append(["cat": category, "amount": amount])
            dayObj["expenses"] = list
            if dayObj["extra"] == nil { dayObj["extra"] = [] }
            days[key] = dayObj
            monthObj["days"] = storeDayMap(days, original: daysRaw, daysInMonth: monthDays)
            storeBudgetMonth(monthObj, into: &data, year: year, index: month)
            raw["data"] = data
            try await app.api.saveBudget(year: year, payload: raw)
            app.showToast("Расход добавлен")
            await load()
        } catch {
            app.showToast("Не сохранилось: \(error.localizedDescription)")
        }
    }

    private func fmt(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}

// MARK: - Формы

private struct ExtraIncomeForm: View {
    let sources: [String]
    let daysInMonth: Int
    var onSave: (Int, String, Double, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var day: Int
    @State private var source: String
    @State private var amount = ""
    @State private var note = ""

    init(sources: [String], daysInMonth: Int, onSave: @escaping (Int, String, Double, String) -> Void) {
        self.sources = sources
        self.daysInMonth = daysInMonth
        self.onSave = onSave
        _day = State(initialValue: min(Calendar.current.component(.day, from: Date()), max(1, daysInMonth)))
        _source = State(initialValue: sources.first ?? "Прочее")
    }

    private var value: Double? {
        Double(amount.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 12) {
                        FormField(title: "День месяца") {
                            Menu {
                                ForEach(1...max(1, daysInMonth), id: \.self) { d in
                                    Button("\(d)") { day = d }
                                }
                            } label: {
                                menuLabel("\(day)")
                            }
                        }
                        FormField(title: "Источник") {
                            Menu {
                                ForEach(sources, id: \.self) { s in
                                    Button(s) { source = s }
                                }
                            } label: {
                                menuLabel(source)
                            }
                        }
                        FormField(title: "Сумма, ₽") {
                            amountField
                        }
                        FormField(title: "Комментарий") {
                            InputField(placeholder: "Необязательно", text: $note)
                        }

                        PrimaryButton(title: "Сохранить") {
                            if let value, value > 0 {
                                onSave(day, source, value, note.trimmingCharacters(in: .whitespaces))
                                dismiss()
                            }
                        }
                        .opacity((value ?? 0) > 0 ? 1 : 0.5)
                        .disabled((value ?? 0) <= 0)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Доп. доход")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private var amountField: some View {
        TextField("", text: $amount, prompt: Text("0").foregroundColor(C.dim))
            .font(F.body(16))
            .foregroundStyle(C.text)
            .keyboardType(.decimalPad)
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(C.input)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func menuLabel(_ text: String) -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(F.body(16, .medium))
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(C.primary)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 48)
        .background(C.input)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct ExpenseForm: View {
    let categories: [String]
    let daysInMonth: Int
    var onSave: (Int, String, Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var day: Int
    @State private var category: String
    @State private var amount = ""

    init(categories: [String], daysInMonth: Int, onSave: @escaping (Int, String, Double) -> Void) {
        self.categories = categories
        self.daysInMonth = daysInMonth
        self.onSave = onSave
        _day = State(initialValue: min(Calendar.current.component(.day, from: Date()), max(1, daysInMonth)))
        _category = State(initialValue: categories.first ?? "Прочее")
    }

    private var value: Double? {
        Double(amount.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 12) {
                        FormField(title: "День месяца") {
                            Menu {
                                ForEach(1...max(1, daysInMonth), id: \.self) { d in
                                    Button("\(d)") { day = d }
                                }
                            } label: {
                                menuLabel("\(day)")
                            }
                        }
                        FormField(title: "Категория") {
                            Menu {
                                ForEach(categories, id: \.self) { c in
                                    Button(c) { category = c }
                                }
                            } label: {
                                menuLabel(category)
                            }
                        }
                        FormField(title: "Сумма, ₽") {
                            amountField
                        }

                        PrimaryButton(title: "Сохранить") {
                            if let value, value > 0 {
                                onSave(day, category, value)
                                dismiss()
                            }
                        }
                        .opacity((value ?? 0) > 0 ? 1 : 0.5)
                        .disabled((value ?? 0) <= 0)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Расход")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private var amountField: some View {
        TextField("", text: $amount, prompt: Text("0").foregroundColor(C.dim))
            .font(F.body(16))
            .foregroundStyle(C.text)
            .keyboardType(.decimalPad)
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(C.input)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func menuLabel(_ text: String) -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(F.body(16, .medium))
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(C.primary)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 48)
        .background(C.input)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct FormField<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(F.body(12))
                .foregroundStyle(C.muted)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
