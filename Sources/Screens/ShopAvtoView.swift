import SwiftUI

struct ShopView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var items: [ShopItem] = []
    @State private var text = ""
    @State private var loading = false

    private var active: [ShopItem] { items.filter { $0.done != true } }
    private var done: [ShopItem] { items.filter { $0.done == true } }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 12) {
                        addCard
                        if !active.isEmpty {
                            section("Купить", active)
                        }
                        if !done.isEmpty {
                            section("Куплено", done)
                        }
                        if items.isEmpty && !loading {
                            Text("Список пуст")
                                .font(F.body(15))
                                .foregroundStyle(C.muted)
                                .padding(.top, 30)
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("Список покупок")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Убрать купленное") {
                        Task {
                            _ = try? await app.api.shopAction("clear")
                            await load()
                        }
                    }
                    .disabled(done.isEmpty)
                }
            }
        }
        .task { await load() }
    }

    private var addCard: some View {
        HStack(spacing: 8) {
            TextField("", text: $text, prompt: Text("Что купить").foregroundColor(C.dim))
                .font(F.body(15))
                .foregroundStyle(C.text)
                .onSubmit { add() }
            Button { add() } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(C.primary)
            }
            .buttonStyle(.plain)
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(12)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func section(_ title: String, _ list: [ShopItem]) -> some View {
        VStack(spacing: 8) {
            SectionTitle(text: title, trailing: "\(list.count)")
            GlassCard(padding: 6) {
                VStack(spacing: 0) {
                    ForEach(list) { item in
                        row(item)
                    }
                }
            }
        }
    }

    private func row(_ item: ShopItem) -> some View {
        HStack(spacing: 10) {
            Button {
                toggle(item)
            } label: {
                Image(systemName: item.done == true ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21))
                    .foregroundStyle(item.done == true ? C.success : C.dim)
            }
            .buttonStyle(.plain)

            if let slug = brandSlug((item.note ?? "") + " " + item.title) {
                BrandIcon(slug: slug, size: 30)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(F.body(15))
                    .foregroundStyle(item.done == true ? C.muted : C.text)
                    .strikethrough(item.done == true)
                if let note = item.note, !note.isEmpty {
                    Text(note)
                        .font(F.body(11))
                        .foregroundStyle(C.dim)
                        .lineLimit(1)
                }
            }
            Spacer()
            if let price = item.price, price > 0 {
                Text(Format.money(Double(price)))
                    .font(F.body(13, .medium))
                    .foregroundStyle(C.muted)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 48)
        .overlay(alignment: .bottom) {
            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5).padding(.leading, 40)
        }
        .contextMenu {
            Button("Удалить", role: .destructive) { remove(item) }
        }
    }

    private func add() {
        let title = text.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        text = ""
        Task {
            if let response = try? await app.api.shopAction("add", ["title": title, "note": ""]) {
                items = response.state?.items ?? items
            }
            await load()
        }
    }

    private func toggle(_ item: ShopItem) {
        Task {
            _ = try? await app.api.shopAction("set", ["title": item.title, "done": item.done != true])
            await load()
        }
    }

    private func remove(_ item: ShopItem) {
        Task {
            _ = try? await app.api.shopAction("del", ["title": item.title])
            await load()
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        items = (try? await app.api.shop().state?.items) ?? []
        loading = false
    }
}

// MARK: - Машина

struct AvtoView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var items: [AvtoItem] = []
    @State private var total: Double = 0
    @State private var loading = false
    @State private var showAdd = false
    @State private var confirmDelete: AvtoItem?

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 12) {
                        summary
                        GlassCard(padding: 6) {
                            VStack(spacing: 0) {
                                if items.isEmpty && !loading {
                                    Text("Записей нет")
                                        .font(F.body(15))
                                        .foregroundStyle(C.muted)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 30)
                                }
                                ForEach(items) { item in
                                    row(item)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("Машина")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showAdd) {
                AvtoAddView { await load() }
            }
            .alert("Удалить запись?", isPresented: Binding(
                get: { confirmDelete != nil },
                set: { if !$0 { confirmDelete = nil } }
            )) {
                Button("Удалить", role: .destructive) { remove() }
                Button("Отмена", role: .cancel) { confirmDelete = nil }
            }
        }
        .task { await load() }
    }

    private var summary: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [C.cyan, C.primary], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 6) {
                Text("Расходы на машину")
                    .font(F.body(13))
                    .foregroundStyle(.white.opacity(0.9))
                Text(Format.money(total))
                    .font(F.head(30))
                    .foregroundStyle(.white)
                Text("Записей: \(items.count)")
                    .font(F.body(12))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func row(_ item: AvtoItem) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(C.cyanSoft)
                Image(systemName: "car.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(C.cyan)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.kind ?? "Запись")
                    .font(F.body(15))
                    .foregroundStyle(C.text)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if let d = item.d, !d.isEmpty { Text(d) }
                    if let km = item.km { Text("· \(km) км") }
                    if let note = item.note, !note.isEmpty { Text("· \(note)") }
                }
                .font(F.body(11))
                .foregroundStyle(C.dim)
                .lineLimit(1)
            }

            Spacer()

            if let cost = item.cost, cost > 0 {
                Text(Format.money(cost))
                    .font(F.body(14, .semibold))
                    .foregroundStyle(C.text)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 52)
        .overlay(alignment: .bottom) {
            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5).padding(.leading, 46)
        }
        .contextMenu {
            if item.id > 0 {
                Button("Удалить", role: .destructive) { confirmDelete = item }
            }
        }
    }

    private func remove() {
        guard let item = confirmDelete else { return }
        confirmDelete = nil
        Task {
            try? await app.api.avtoDelete(id: item.id)
            await load()
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        var merged: [AvtoItem] = (try? await app.api.avto())?.items ?? []

        // Расходы на машину из «Доходов и расходов» (Заправка, мойка, шины…) — показываем вместе с журналом.
        let year = Calendar.current.component(.year, from: Date())
        if let budget = try? await app.api.budget(year: year) {
            for (monthKey, month) in budget.data?[String(year)]?.months ?? [:] {
                let monthNum = Int(monthKey) ?? 0
                for (dayKey, day) in month.days ?? [:] {
                    let dayNum = Int(dayKey) ?? 0
                    for (index, expense) in (day.expenses ?? []).enumerated() {
                        guard let cat = expense.cat, isCarExpense(cat),
                              let amount = expense.amount, amount > 0 else { continue }
                        let date = String(format: "%04d-%02d-%02d", year, monthNum + 1, dayNum)
                        merged.append(AvtoItem(
                            id: -(1_000_000 + monthNum * 10_000 + dayNum * 100 + index),
                            d: date,
                            km: nil,
                            kind: cat,
                            cost: amount,
                            note: "из бюджета"
                        ))
                    }
                }
            }
        }

        items = merged.sorted { ($0.d ?? "") > ($1.d ?? "") }
        total = merged.reduce(0) { $0 + ($1.cost ?? 0) }
        loading = false
    }

    private func isCarExpense(_ category: String) -> Bool {
        let s = category.lowercased()
        return ["заправ", "бензин", "топлив", "мойк", "шин", "авто", "машин", "парков", "штраф"].contains { s.contains($0) }
    }
}

struct AvtoAddView: View {
    var onSaved: () async -> Void

    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var kind = ""
    @State private var cost = ""
    @State private var km = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var saving = false

    var body: some View {
        NavigationStack {
            ZStack {
                C.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 10) {
                        field("Что сделано (ТО, заправка, шины…)", text: $kind)
                        field("Стоимость, ₽", text: $cost, decimal: true)
                        field("Пробег, км", text: $km, decimal: true)
                        DatePicker("Дата", selection: $date, displayedComponents: .date)
                            .font(F.body(15))
                            .tint(C.primary)
                            .padding(12)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        field("Заметка", text: $note)
                        PrimaryButton(title: saving ? "Сохраняю…" : "Добавить", busy: saving) {
                            save()
                        }
                        .disabled(saving || kind.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Новая запись")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private func field(_ placeholder: String, text: Binding<String>, decimal: Bool = false) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundColor(C.dim))
            .font(F.body(15))
            .foregroundStyle(C.text)
            .keyboardType(decimal ? .decimalPad : .default)
            .padding(12)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func save() {
        saving = true
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        Task {
            do {
                try await app.api.avtoAdd(
                    kind: kind.trimmingCharacters(in: .whitespaces),
                    cost: cost,
                    km: km,
                    date: formatter.string(from: date),
                    note: note
                )
                await onSaved()
                dismiss()
            } catch {
                app.report(error)
            }
            saving = false
        }
    }
}
