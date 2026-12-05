import SwiftUI

/// «ИИ — использование»: нативно, данные из /ai/api.php (те же, что у веб-страницы).
struct AIUsageView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var data: AIUsageResponse?
    @State private var loading = false

    private var total: Double { data?.balance?.total ?? data?.usage?.total ?? 0 }
    private var today: Double { data?.balance?.spentToday ?? data?.usage?.today ?? 0 }
    private var providers: [AIProvider] { data?.balance?.providers ?? data?.usage?.providers ?? [] }

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 14) {
                        summary
                        ForEach(providers) { provider in
                            providerCard(provider)
                        }
                        if providers.isEmpty && !loading {
                            Text("Данных пока нет")
                                .font(F.body(15))
                                .foregroundStyle(C.muted)
                                .padding(.top, 30)
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("ИИ — использование")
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
            LinearGradient(colors: [C.primary, C.violet], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 6) {
                Text("Общий баланс токенов")
                    .font(F.body(13))
                    .foregroundStyle(.white.opacity(0.9))
                Text(fmtTokens(total))
                    .font(F.head(30))
                    .foregroundStyle(.white)
                Text("Потрачено сегодня: \(fmtTokens(today))")
                    .font(F.body(12))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func providerCard(_ provider: AIProvider) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(provider.ok == false ? C.danger : C.success)
                        .frame(width: 8, height: 8)
                    Text(provider.title)
                        .font(F.body(15, .semibold))
                        .foregroundStyle(C.text)
                    Spacer()
                    if let requests = provider.requestsToday, requests > 0 {
                        Text("\(requests) запр.")
                            .font(F.body(11))
                            .foregroundStyle(C.dim)
                    }
                }
                HStack(spacing: 16) {
                    stat("Баланс", fmtTokens(provider.balance ?? 0))
                    stat("Сегодня", fmtTokens(provider.spentToday ?? 0))
                }
                if let models = provider.models, !models.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(topModels(models), id: \.0) { item in
                            HStack {
                                Text(item.0)
                                    .font(F.mono(11))
                                    .foregroundStyle(C.muted)
                                    .lineLimit(1)
                                Spacer()
                                Text(fmtTokens(item.1.tokens ?? 0))
                                    .font(F.mono(11))
                                    .foregroundStyle(C.dim)
                            }
                        }
                    }
                    .padding(.top, 2)
                }
                if let error = provider.error, !error.isEmpty {
                    Text(error)
                        .font(F.body(11))
                        .foregroundStyle(C.danger)
                }
            }
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(F.body(11))
                .foregroundStyle(C.dim)
            Text(value)
                .font(F.body(15, .semibold))
                .foregroundStyle(C.text)
        }
    }

    private func topModels(_ models: [String: AIModelStat]) -> [(String, AIModelStat)] {
        models
            .sorted { ($0.value.tokens ?? 0) > ($1.value.tokens ?? 0) }
            .prefix(4)
            .map { ($0.key, $0.value) }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        data = try? await app.api.aiUsage()
        loading = false
    }
}
