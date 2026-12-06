import SwiftUI

struct ScheduleView: View {
    @EnvironmentObject private var app: AppModel
    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var month = Calendar.current.component(.month, from: Date()) - 1
    @State private var budget: BudgetYear?
    @State private var loading = false
    @State private var selectedDay: Int?
    @State private var showFill = false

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

    private var shiftDays: [Int] {
        (currentMonth.plan ?? [:]).compactMap { key, value in
            guard value.hours != nil || value == .urgent else { return nil }
            return Int(key)
        }
    }

    private var daysInMonth: Int {
        Calendar.current.range(of: .day, in: .month, for: date(year, month))?.count ?? 30
    }

    private var firstWeekday: Int {
        // 1 = понедельник
        let weekday = Calendar.current.component(.weekday, from: date(year, month))
        return ((weekday + 5) % 7) + 1
    }

    var body: some View {
        ZStack {
            BackgroundGlow()
            ScrollView {
                VStack(spacing: 14) {
                    header
                    monthNav
                    metrics
                    calendarCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
            .refreshable { await load() }
        }
        .task { await load() }
        .sheet(item: Binding(
            get: { selectedDay.map { DayRef(id: $0) } },
            set: { if $0 == nil { selectedDay = nil } }
        )) { ref in
            DayDetailView(day: ref.id, month: currentMonth, year: year, monthIndex: month, hourRate: hourRate, onSaved: { Task { await load() } })
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showFill) {
            MonthFillView(
                year: year,
                monthIndex: month,
                daysInMonth: daysInMonth,
                plan: currentMonth.plan ?? [:],
                onSaved: { Task { await load() } }
            )
            .presentationDetents([.large])
        }
    }

    private var header: some View {
        HStack {
            Text("График смен")
                .font(F.head(24))
                .foregroundStyle(C.text)
            Spacer()
            Button { showFill = true } label: {
                Label("Заполнить", systemImage: "wand.and.stars")
                    .font(F.body(12, .medium))
                    .foregroundStyle(C.primary)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(C.card)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            AvatarView(user: app.user, size: 38)
        }
        .padding(.top, 8)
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

            Button {
                let now = Date()
                year = Calendar.current.component(.year, from: now)
                month = Calendar.current.component(.month, from: now) - 1
                Task { await load() }
            } label: {
                Text("Сегодня")
                    .font(F.body(13, .medium))
                    .foregroundStyle(C.primary)
                    .padding(.horizontal, 12)
                    .frame(height: 38)
                    .background(C.card)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var metrics: some View {
        HStack(spacing: 10) {
            metric("Смены", "\(shiftDays.count)", C.cyan, C.cyanSoft)
            metric("План", "\(fmt(planHours)) ч", C.violet, C.violetSoft)
            metric("Факт", "\(fmt(factHours)) ч", C.success, C.greenSoft)
            metric("Осталось", "\(fmt(max(0, planHours - factHours))) ч", C.warning, C.yellowSoft)
        }
    }

    private func metric(_ title: String, _ value: String, _ color: Color, _ soft: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(F.body(11))
                .foregroundStyle(C.muted)
            Text(value)
                .font(F.body(15, .semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(soft)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var calendarCard: some View {
        GlassCard(padding: 12) {
            VStack(spacing: 6) {
                HStack(spacing: 0) {
                    ForEach(["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"], id: \.self) { title in
                        Text(title)
                            .font(F.body(11, .medium))
                            .foregroundStyle(C.muted)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.bottom, 4)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(0..<(firstWeekday - 1), id: \.self) { _ in
                        Color.clear.frame(height: 56)
                    }
                    ForEach(1...daysInMonth, id: \.self) { day in
                        dayCell(day)
                    }
                }
            }
        }
    }

    private func dayCell(_ day: Int) -> some View {
        let plan = currentMonth.plan?[String(day)]
        let budgetDay = currentMonth.days?[String(day)]
        let worked = budgetDay?.worked ?? 0
        let isToday = isCurrentDay(day)
        let hasShift = plan?.hours != nil
        let isUrgent = plan == .urgent

        return Button {
            selectedDay = day
        } label: {
            VStack(spacing: 2) {
                Text("\(day)")
                    .font(F.body(12, .medium))
                    .foregroundStyle(C.text)

                if isUrgent {
                    Text("У")
                        .font(F.body(11, .bold))
                        .foregroundStyle(C.warning)
                } else if hasShift {
                    Text("\(fmt(plan?.hours ?? 0)) ч")
                        .font(F.body(10, .semibold))
                        .foregroundStyle(C.primary)
                } else {
                    Text("Вых")
                        .font(F.body(9))
                        .foregroundStyle(C.dim)
                }

                if worked > 0 && !isUrgent {
                    Text("✓ \(fmt(worked))")
                        .font(F.body(9, .medium))
                        .foregroundStyle(C.success)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(cellBackground(hasShift: hasShift, isUrgent: isUrgent, worked: worked))
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(isToday ? C.primary : C.border.opacity(0.6), lineWidth: isToday ? 1.6 : 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    private func cellBackground(hasShift: Bool, isUrgent: Bool, worked: Double) -> Color {
        if isUrgent { return C.yellowSoft }
        if worked > 0 { return C.greenSoft.opacity(0.7) }
        if hasShift { return C.blueSoft.opacity(0.7) }
        return C.surface.opacity(0.4)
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

    private func date(_ year: Int, _ month: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month + 1, day: 1)) ?? Date()
    }

    private func isCurrentDay(_ day: Int) -> Bool {
        let now = Date()
        return Calendar.current.component(.year, from: now) == year
            && Calendar.current.component(.month, from: now) - 1 == month
            && Calendar.current.component(.day, from: now) == day
    }

    private func fmt(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}

private struct DayRef: Identifiable {
    let id: Int
}

/// Редактор дня: план смены, отработанные часы, «У».
struct DayDetailView: View {
    let day: Int
    let month: BudgetMonth
    let year: Int
    let monthIndex: Int
    let hourRate: Double
    var onSaved: () -> Void

    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var planChoice = ""
    @State private var workedText = ""
    @State private var urgent = false
    @State private var saving = false
    @State private var error: String?

    init(day: Int, month: BudgetMonth, year: Int, monthIndex: Int, hourRate: Double, onSaved: @escaping () -> Void) {
        self.day = day
        self.month = month
        self.year = year
        self.monthIndex = monthIndex
        self.hourRate = hourRate
        self.onSaved = onSaved

        let plan = month.plan?[String(day)]
        let dayData = month.days?[String(day)]
        _planChoice = State(initialValue: plan?.hours.map(Self.hoursText) ?? "")
        _workedText = State(initialValue: (dayData?.worked ?? 0) > 0 ? Self.hoursText(dayData?.worked ?? 0) : "")
        _urgent = State(initialValue: dayData?.urgent == true || plan == .urgent)
    }

    private var monthDays: Int {
        let date = Calendar.current.date(from: DateComponents(year: year, month: monthIndex + 1, day: 1)) ?? Date()
        return Calendar.current.range(of: .day, in: .month, for: date)?.count ?? 31
    }

    private var expenses: Double {
        (month.days?[String(day)]?.expenses ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
    }

    private var extra: Double {
        (month.days?[String(day)]?.extra ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                C.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 12) {
                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("\(day) \(Format.monthName(monthIndex)) \(String(year))")
                                    .font(F.body(18, .semibold))
                                    .foregroundStyle(C.text)

                                Toggle(isOn: $urgent) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Уважительная причина («У»)")
                                            .font(F.body(15))
                                            .foregroundStyle(C.text)
                                        Text("Смена не засчитывается, часы не считаются")
                                            .font(F.body(11))
                                            .foregroundStyle(C.muted)
                                    }
                                }
                                .tint(C.warning)
                            }
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                planPicker
                                field("Отработано, часов", text: $workedText)

                                HStack {
                                    Text("Доход за день")
                                        .font(F.body(14))
                                        .foregroundStyle(C.muted)
                                    Spacer()
                                    Text(Format.money(estimatedIncome))
                                        .font(F.body(15, .semibold))
                                        .foregroundStyle(C.success)
                                }
                            }
                        }

                        if expenses > 0 || extra > 0 {
                            GlassCard {
                                VStack(alignment: .leading, spacing: 10) {
                                    if expenses > 0 { row("Расходы", Format.money(expenses)) }
                                    if extra > 0 { row("Доп. доход", Format.money(extra)) }
                                }
                            }
                        }

                        if let error {
                            Text(error)
                                .font(F.body(13))
                                .foregroundStyle(C.danger)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 4)
                        }

                        PrimaryButton(title: saving ? "Сохраняю…" : "Сохранить", busy: saving) {
                            save()
                        }
                        .disabled(saving)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Смена")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private var planPicker: some View {
        HStack {
            Text("План смены")
                .font(F.body(16))
                .foregroundStyle(C.text)
            Spacer()
            Menu {
                Button("Выходной") { planChoice = "" }
                ForEach([8, 12, 24], id: \.self) { hours in
                    Button("\(hours) ч") { planChoice = "\(hours)" }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(planChoice.isEmpty ? "Выходной" : "\(planChoice) ч")
                        .font(F.body(16, .semibold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(C.primary)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(C.input)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
    }

    private var estimatedIncome: Double {
        let hours = Double(workedText.replacingOccurrences(of: ",", with: ".")) ?? 0
        return urgent ? 0 : hours * hourRate + extra
    }

    private func field(_ placeholder: String, text: Binding<String>) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundColor(C.dim))
            .font(F.body(16))
            .foregroundStyle(C.text)
            .keyboardType(.decimalPad)
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(C.input)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(F.body(14))
                .foregroundStyle(C.muted)
            Spacer()
            Text(value)
                .font(F.body(15, .medium))
                .foregroundStyle(C.text)
        }
    }

    private func save() {
        error = nil
        let planValue = parse(planChoice)
        let workedValue = parse(workedText)
        saving = true
        Task {
            do {
                var raw = try await app.api.budgetRaw(year: year)
                var data = raw["data"] as? [String: Any] ?? [:]
                let months = budgetMonths(data[String(year)])
                var monthObj = months[String(monthIndex)] as? [String: Any] ?? [:]
                let planRaw = monthObj["plan"]
                let daysRaw = monthObj["days"]
                var plan = dayMap(planRaw)
                var days = dayMap(daysRaw)
                let key = String(day)

                if urgent {
                    plan[key] = "У"
                } else if let planValue, planValue > 0 {
                    plan[key] = planValue
                } else {
                    plan.removeValue(forKey: key)
                }

                var dayObj = days[key] as? [String: Any] ?? [:]
                dayObj["urgent"] = urgent
                if urgent {
                    dayObj["worked"] = 0
                } else if let workedValue, workedValue > 0 {
                    dayObj["worked"] = workedValue
                } else {
                    dayObj["worked"] = ""
                }
                if dayObj["expenses"] == nil { dayObj["expenses"] = [] }
                if dayObj["extra"] == nil { dayObj["extra"] = [] }
                days[key] = dayObj

                monthObj["plan"] = storeDayMap(plan, original: planRaw, daysInMonth: monthDays)
                monthObj["days"] = storeDayMap(days, original: daysRaw, daysInMonth: monthDays)
                storeBudgetMonth(monthObj, into: &data, year: year, index: monthIndex)
                raw["data"] = data

                try await app.api.saveBudget(year: year, payload: raw)
                app.showToast("Смена сохранена")
                onSaved()
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
            saving = false
        }
    }

    private func parse(_ text: String) -> Double? {
        Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }

    private static func hoursText(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}

/// «Заполнить месяц»: план смен на каждый день — выпадающий список 8/12/24.
struct MonthFillView: View {
    let year: Int
    let monthIndex: Int
    let daysInMonth: Int
    let plan: [String: PlanValue]
    var onSaved: () -> Void

    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var choices: [Int: String] = [:]
    @State private var saving = false
    @State private var error: String?

    init(year: Int, monthIndex: Int, daysInMonth: Int, plan: [String: PlanValue], onSaved: @escaping () -> Void) {
        self.year = year
        self.monthIndex = monthIndex
        self.daysInMonth = daysInMonth
        self.plan = plan
        self.onSaved = onSaved
        var initial: [Int: String] = [:]
        for day in 1...max(1, daysInMonth) {
            if let hours = plan[String(day)]?.hours {
                initial[day] = Self.text(hours)
            }
        }
        _choices = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                C.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 8) {
                        Text("Пусто — выходной. «У» в плане не меняется.")
                            .font(F.body(12))
                            .foregroundStyle(C.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.bottom, 4)

                        ForEach(1...max(1, daysInMonth), id: \.self) { day in
                            row(day)
                        }

                        if let error {
                            Text(error)
                                .font(F.body(12))
                                .foregroundStyle(C.danger)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        PrimaryButton(title: saving ? "Сохраняю…" : "Сохранить месяц", busy: saving) {
                            save()
                        }
                        .disabled(saving)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Заполнить месяц")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private func row(_ day: Int) -> some View {
        HStack {
            Text("\(day)")
                .font(F.body(15, .medium))
                .foregroundStyle(C.text)
                .frame(width: 34, alignment: .leading)
            Text(weekday(day))
                .font(F.body(12))
                .foregroundStyle(C.muted)
            Spacer()
            Menu {
                Button("Выходной") { choices[day] = "" }
                ForEach([8, 12, 24], id: \.self) { hours in
                    Button("\(hours) ч") { choices[day] = "\(hours)" }
                }
            } label: {
                HStack(spacing: 5) {
                    Text((choices[day] ?? "").isEmpty ? "Выходной" : "\(choices[day]!) ч")
                        .font(F.body(14, .semibold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(C.primary)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(C.input)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 48)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func weekday(_ day: Int) -> String {
        var components = DateComponents()
        components.year = year
        components.month = monthIndex + 1
        components.day = day
        guard let date = Calendar.current.date(from: components) else { return "" }
        let names = ["Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"]
        return names[Calendar.current.component(.weekday, from: date) - 1]
    }

    private func save() {
        saving = true
        error = nil
        Task {
            do {
                var raw = try await app.api.budgetRaw(year: year)
                var data = raw["data"] as? [String: Any] ?? [:]
                let months = budgetMonths(data[String(year)])
                var monthObj = months[String(monthIndex)] as? [String: Any] ?? [:]
                let planRaw = monthObj["plan"]
                var planDict = dayMap(planRaw)

                for day in 1...max(1, daysInMonth) {
                    let key = String(day)
                    if (planDict[key] as? String) == "У" { continue }
                    if let value = Double(choices[day] ?? ""), value > 0 {
                        planDict[key] = value
                    } else {
                        planDict.removeValue(forKey: key)
                    }
                }

                monthObj["plan"] = storeDayMap(planDict, original: planRaw, daysInMonth: daysInMonth)
                storeBudgetMonth(monthObj, into: &data, year: year, index: monthIndex)
                raw["data"] = data

                try await app.api.saveBudget(year: year, payload: raw)
                app.showToast("План месяца сохранён")
                onSaved()
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
            saving = false
        }
    }

    private static func text(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }
}

/// Месяцы в ответе «Доходов» бывают и словарём, и массивом из 12 элементов.
private func budgetMonths(_ value: Any?) -> [String: Any] {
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
private func storeBudgetMonth(_ monthObj: [String: Any], into data: inout [String: Any], year: Int, index: Int) {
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
private func dayMap(_ value: Any?) -> [String: Any] {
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
private func storeDayMap(_ map: [String: Any], original: Any?, daysInMonth: Int) -> Any {
    guard let list = original as? [Any] else { return map }
    if map.isEmpty, list.isEmpty { return list }
    let lastDay = max(daysInMonth, list.count - 1, 1)
    var out: [Any] = [NSNull()]
    for day in 1...lastDay {
        out.append(map[String(day)] ?? NSNull())
    }
    return out
}
