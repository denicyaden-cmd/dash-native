import SwiftUI

struct SubsView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var budget: BudgetYear?
    @State private var loading = false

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
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .task { await load() }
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
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(sub.active == false ? C.surface : C.violetSoft)
                Text("\(sub.day ?? 0)")
                    .font(F.body(14, .semibold))
                    .foregroundStyle(sub.active == false ? C.dim : C.violet)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(sub.title)
                    .font(F.body(15))
                    .foregroundStyle(sub.active == false ? C.muted : C.text)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if let type = sub.type, !type.isEmpty {
                        Text(type)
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
    @State private var budget: BudgetYear?
    @State private var loading = false

    private var credits: [CreditItem] {
        (budget?.credits ?? []).sorted { ($0.day ?? 99) < ($1.day ?? 99) }
    }
    private var active: [CreditItem] { credits.filter { $0.active != false } }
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
                                if credits.isEmpty {
                                    Text("Кредитов нет")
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
        .task { await load() }
    }

    private var summary: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [C.danger, C.violet], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 6) {
                Text("Платежи по кредитам в месяц")
                    .font(F.body(13))
                    .foregroundStyle(.white.opacity(0.9))
                Text(Format.money(total))
                    .font(F.head(30))
                    .foregroundStyle(.white)
                Text("Активных: \(active.count) из \(credits.count)")
                    .font(F.body(12))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func row(_ credit: CreditItem) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(credit.active == false ? C.surface : C.redSoft)
                Text("\(credit.day ?? 0)")
                    .font(F.body(14, .semibold))
                    .foregroundStyle(credit.active == false ? C.dim : C.danger)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(credit.title)
                    .font(F.body(15))
                    .foregroundStyle(credit.active == false ? C.muted : C.text)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    if let type = credit.type, !type.isEmpty {
                        Text(type)
                    }
                    if let note = credit.note, !note.isEmpty {
                        Text("· \(note)")
                    }
                }
                .font(F.body(11))
                .foregroundStyle(C.dim)
                .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.money(credit.amount ?? 0))
                    .font(F.body(15, .semibold))
                    .foregroundStyle(credit.active == false ? C.dim : C.text)
                if credit.active == false {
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
