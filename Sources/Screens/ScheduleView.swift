import SwiftUI

struct ScheduleView: View {
    @EnvironmentObject private var app: AppModel
    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var month = Calendar.current.component(.month, from: Date()) - 1
    @State private var budget: BudgetYear?
    @State private var loading = false
    @State private var selectedDay: Int?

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
            DayDetailView(day: ref.id, month: currentMonth, year: year, monthIndex: month, hourRate: hourRate)
                .presentationDetents([.medium])
        }
    }

    private var header: some View {
        HStack {
            Text("График смен")
                .font(F.head(24))
                .foregroundStyle(C.text)
            Spacer()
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

struct DayDetailView: View {
    let day: Int
    let month: BudgetMonth
    let year: Int
    let monthIndex: Int
    let hourRate: Double
    @Environment(\.dismiss) private var dismiss

    private var plan: PlanValue? { month.plan?[String(day)] }
    private var budgetDay: BudgetDay? { month.days?[String(day)] }
    private var expenses: Double {
        (budgetDay?.expenses ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
    }
    private var extra: Double {
        (budgetDay?.extra ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                C.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 12) {
                        GlassCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("\(day) \(Format.monthName(monthIndex)) \(String(year))")
                                    .font(F.body(18, .semibold))
                                    .foregroundStyle(C.text)
                                row("По плану", planText)
                                row("Отработано", (budgetDay?.worked ?? 0) > 0 ? "\(fmt(budgetDay?.worked ?? 0)) ч" : "—")
                                row("Статус", statusText)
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
                    }
                    .padding(16)
                }
            }
            .navigationTitle("День")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private var planText: String {
        guard let plan else { return "выходной" }
        if case .urgent = plan { return "У" }
        return "\(fmt(plan.hours ?? 0)) ч"
    }

    private var statusText: String {
        if budgetDay?.urgent == true { return "Уважительная причина" }
        if (budgetDay?.worked ?? 0) > 0 { return "Отработана" }
        if plan != nil { return "Запланирована" }
        return "Выходной"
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

    private func fmt(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}
