import SwiftUI

struct SubsView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var budget: BudgetYear?
    @State private var loading = false
    @State private var showAdd = false
    @State private var saving = false
    @State private var addName = ""
    @State private var addType = ""
    @State private var addDay = "1"
    @State private var addAmount = ""
    @State private var addNote = ""

    private var subs: [SubItem] {
        (budget?.subs ?? []).sorted { ($0.day ?? 99) < ($1.day ?? 99) }
    }
    private var active: [SubItem] { subs.filter { $0.active != false } }
    private var total: Double { active.reduce(0) { $0 + ($1.amount ?? 0) } }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 14) {
                        summary
                        GlassCard(padding: 6) {
                            VStack(spacing: 0) {
                                if subs.isEmpty {
                                    Text("Подписок пока нет")
                                        .font(F.body(15))
                                        .foregroundStyle(C.muted)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 30)
                                }
                                ForEach(subs) { sub in
                                    row(sub)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("Подписки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Добавить подписку")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showAdd) { addSheet }
        .task { await load() }
    }

    private var addSheet: some View {
        NavigationStack {
            Form {
                Section("Подписка") {
                    TextField("Название (Яндекс.Плюс)", text: $addName)
                    TextField("Тип (Музыка)", text: $addType)
                    TextField("День списания", text: $addDay).keyboardType(.numberPad)
                    TextField("Сумма, ₽", text: $addAmount).keyboardType(.decimalPad)
                    TextField("Заметка", text: $addNote)
                }
                Section {
                    Button(saving ? "Сохраняю…" : "Добавить") {
                        Task { await saveNew() }
                    }
                    .disabled(saving || addName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .navigationTitle("Новая подписка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Отмена") { showAdd = false } }
            }
        }
    }

    private func saveNew() async {
        let name = addName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        saving = true
        defer { saving = false }
        let year = Calendar.current.component(.year, from: Date())
        do {
            var raw = try await app.api.budgetRaw(year: year)
            var items = (raw["subs"] as? [[String: Any]]) ?? []
            items.append([
                "id": Int(Date().timeIntervalSince1970 * 1000),
                "service": name,
                "type": addType.trimmingCharacters(in: .whitespaces),
                "day": Int(addDay) ?? 1,
                "amount": Double(addAmount.replacingOccurrences(of: ",", with: ".")) ?? 0,
                "active": true,
                "note": addNote.trimmingCharacters(in: .whitespaces),
            ])
            raw["subs"] = items
            try await app.api.saveBudget(year: year, payload: raw)
            addName = ""; addType = ""; addDay = "1"; addAmount = ""; addNote = ""
            showAdd = false
            await load()
            app.showToast("Подписка добавлена")
        } catch {
            app.showToast("Не удалось добавить: \(error.localizedDescription)")
        }
    }

    private var summary: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [C.violet, C.primary], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 6) {
                Text("В месяц по подпискам")
                    .font(F.body(13))
                    .foregroundStyle(.white.opacity(0.9))
                Text(Format.money(total))
                    .font(F.head(30))
                    .foregroundStyle(.white)
                Text("Активных: \(active.count) из \(subs.count)")
                    .font(F.body(12))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func row(_ sub: SubItem) -> some View {
        HStack(spacing: 12) {
            if let slug = brandSlug(sub.title + " " + (sub.note ?? "")) {
                BrandIcon(slug: slug, size: 40)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(sub.active == false ? C.surface : C.violetSoft)
                    Text("\(sub.day ?? 0)")
                        .font(F.body(14, .semibold))
                        .foregroundStyle(sub.active == false ? C.dim : C.violet)
                }
                .frame(width: 40, height: 40)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(sub.title)
                    .font(F.body(15))
                    .foregroundStyle(sub.active == false ? C.muted : C.text)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if let type = sub.type, !type.isEmpty {
                        Text(type)
                    }
                    if let day = sub.day, day > 0 {
                        Text("· \(day) число")
                    }
                    if let note = sub.note, !note.isEmpty {
                        Text("· \(note)")
                    }
                }
                .font(F.body(11))
                .foregroundStyle(C.dim)
                .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.money(sub.amount ?? 0))
                    .font(F.body(15, .semibold))
                    .foregroundStyle(sub.active == false ? C.dim : C.text)
                if sub.active == false {
                    Text("выкл")
                        .font(F.body(10))
                        .foregroundStyle(C.dim)
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 58)
        .overlay(alignment: .bottom) {
            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5).padding(.leading, 52)
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        let year = Calendar.current.component(.year, from: Date())
        budget = try? await app.api.budget(year: year)
        loading = false
    }
}

struct CreditsView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var state: CreditsState?
    @State private var loading = false
    @State private var showAdd = false
    @State private var saving = false
    @State private var addBank = ""
    @State private var addTitle = ""
    @State private var addKind = "Кредит"
    @State private var addDebt = ""
    @State private var addMonthly = ""
    @State private var addDate = ""
    @State private var addNote = ""

    private var credits: [CreditFull] { state?.credits ?? [] }
    private var activeCredits: [CreditFull] { credits.filter { $0.active != false } }
    private var totalDebt: Double { state?.totals?.debt ?? activeCredits.reduce(0) { $0 + ($1.debt ?? 0) } }
    private var totalMonthly: Double { state?.totals?.monthly ?? activeCredits.reduce(0) { $0 + ($1.monthlyPayment ?? 0) } }
    private var totalOverdue: Double { state?.totals?.overdue ?? activeCredits.reduce(0) { $0 + ($1.overdue ?? 0) } }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 14) {
                        summary
                        GlassCard(padding: 6) {
                            VStack(spacing: 0) {
                                if credits.isEmpty {
                                    Text(loading ? "Загружаю…" : "Кредитов нет")
                                        .font(F.body(15))
                                        .foregroundStyle(C.muted)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 30)
                                }
                                ForEach(credits) { credit in
                                    row(credit)
                                }
                            }
                        }
                        PrimaryButton(title: "Добавить кредит") { showAdd = true }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("Кредиты")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showAdd) { addSheet }
        .task { await load() }
    }

    private var summary: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [C.danger, C.violet], startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Общий долг")
                        .font(F.body(13))
                        .foregroundStyle(.white.opacity(0.9))
                    Text(Format.money(totalDebt))
                        .font(F.head(28))
                        .foregroundStyle(.white)
                    Text("Активных: \(activeCredits.count)")
                        .font(F.body(12))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .padding(16)
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            HStack(spacing: 10) {
                statCard("Платежи в месяц", Format.money(totalMonthly), C.warning)
                statCard("Просрочено", Format.money(totalOverdue), totalOverdue > 0 ? C.danger : C.success)
            }
        }
    }

    private func statCard(_ title: String, _ value: String, _ color: Color) -> some View {
        GlassCard(padding: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(F.body(12))
                    .foregroundStyle(C.muted)
                Text(value)
                    .font(F.head(20))
                    .foregroundStyle(color)
            }
        }
    }

    private func row(_ credit: CreditFull) -> some View {
        HStack(spacing: 12) {
            logo(credit)

            VStack(alignment: .leading, spacing: 2) {
                Text(credit.display)
                    .font(F.body(15))
                    .foregroundStyle(credit.active == false ? C.muted : C.text)
                    .lineLimit(2)
                Text(subtitle(credit))
                    .font(F.body(11))
                    .foregroundStyle(C.dim)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 3) {
                Text(Format.money(credit.monthlyPayment ?? 0))
                    .font(F.body(15, .semibold))
                    .foregroundStyle(credit.active == false ? C.dim : C.text)
                if let label = paymentLabel(credit), let color = paymentColor(credit) {
                    Text(label)
                        .font(F.body(10, .semibold))
                        .foregroundStyle(color)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(color.opacity(0.14))
                        .clipShape(Capsule())
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) {
            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5).padding(.leading, 66)
        }
    }

    private func subtitle(_ c: CreditFull) -> String {
        var parts: [String] = []
        if let bank = c.bank, !bank.isEmpty { parts.append(bank) }
        if let kind = c.kind, !kind.isEmpty { parts.append(kind) }
        return parts.joined(separator: " · ")
    }

    private func paymentLabel(_ c: CreditFull) -> String? {
        if let overdue = c.overdue, overdue > 0 {
            return "просрочено \(Format.money(overdue))"
        }
        guard let raw = c.nextPaymentDate, let date = Self.parseDate(raw) else { return nil }
        let df = DateFormatter()
        df.locale = Locale(identifier: "ru_RU")
        df.dateFormat = "d MMMM"
        return df.string(from: date)
    }

    private func paymentColor(_ c: CreditFull) -> Color? {
        if let overdue = c.overdue, overdue > 0 { return C.danger }
        guard let raw = c.nextPaymentDate, let date = Self.parseDate(raw) else { return nil }
        return date < Date() ? C.danger : C.muted
    }

    private static func parseDate(_ raw: String) -> Date? {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd"
        return df.date(from: String(raw.prefix(10)))
    }

    @ViewBuilder private func logo(_ c: CreditFull) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(C.surface)
            if let slug = Self.logoSlug(c.bank),
               let url = URL(string: "https://dash.cherfam.ru/icons/\(slug).png") {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    default:
                        initialView(c)
                    }
                }
            } else {
                initialView(c)
            }
        }
        .frame(width: 46, height: 46)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func initialView(_ c: CreditFull) -> some View {
        Text(String((c.bank ?? c.display).trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
            .font(F.body(15, .semibold))
            .foregroundStyle(C.muted)
    }

    private static func logoSlug(_ bank: String?) -> String? {
        let s = (bank ?? "").lowercased()
        if s.contains("ozon") || s.contains("озон") { return "ozonbank" }
        if s.contains("alfa") || s.contains("альфа") { return "alfa" }
        if s.contains("vtb") || s.contains("втб") { return "vtb" }
        if s.contains("рнкб") || s.contains("rncb") || s.contains("rnkb") { return "rncb" }
        if s.contains("сбер") || s.contains("sber") { return "sber" }
        if s.contains("тинькофф") || s.contains("tinkoff") || s.contains("т-банк") || s.contains("тбанк") { return "tinkoff" }
        return nil
    }

    private var addSheet: some View {
        NavigationStack {
            Form {
                Section("Кредит") {
                    TextField("Банк (ВТБ)", text: $addBank)
                    TextField("Название (Кредитная карта ВТБ)", text: $addTitle)
                    TextField("Тип (Кредит, Рассрочка, Карта)", text: $addKind)
                    TextField("Долг, ₽", text: $addDebt).keyboardType(.decimalPad)
                    TextField("Платёж в месяц, ₽", text: $addMonthly).keyboardType(.decimalPad)
                    TextField("Ближайший платёж (2026-12-10)", text: $addDate).keyboardType(.numbersAndPunctuation)
                    TextField("Заметка", text: $addNote)
                }
                Section {
                    Button(saving ? "Сохраняю…" : "Добавить") {
                        Task { await saveNew() }
                    }
                    .disabled(saving || (addBank.trimmingCharacters(in: .whitespaces).isEmpty && addTitle.trimmingCharacters(in: .whitespaces).isEmpty))
                }
            }
            .navigationTitle("Новый кредит")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Отмена") { showAdd = false } }
            }
        }
    }

    private func saveNew() async {
        saving = true
        defer { saving = false }
        var credit: [String: Any] = [
            "bank": addBank.trimmingCharacters(in: .whitespaces),
            "title": addTitle.trimmingCharacters(in: .whitespaces),
            "kind": addKind.trimmingCharacters(in: .whitespaces),
            "debt": Double(addDebt.replacingOccurrences(of: ",", with: ".")) ?? 0,
            "monthly_payment": Double(addMonthly.replacingOccurrences(of: ",", with: ".")) ?? 0,
            "note": addNote.trimmingCharacters(in: .whitespaces),
            "active": true,
        ]
        let date = addDate.trimmingCharacters(in: .whitespaces)
        if !date.isEmpty { credit["next_payment_date"] = date }
        do {
            state = try await app.api.creditSave(credit)
            addBank = ""; addTitle = ""; addKind = "Кредит"
            addDebt = ""; addMonthly = ""; addDate = ""; addNote = ""
            showAdd = false
            app.showToast("Кредит добавлен")
        } catch {
            app.showToast("Не удалось добавить: \(error.localizedDescription)")
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        state = try? await app.api.creditList()
        loading = false
    }
}
