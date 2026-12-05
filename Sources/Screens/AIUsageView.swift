import SwiftUI

/// «ИИ — использование»: нативно, данные из /ai/api.php (те же, что у веб-страницы).
struct AIUsageView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var total: Double = 0
    @State private var today: Double = 0
    @State private var providers: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 14) {
                        summary
                        ForEach(Array(providers.enumerated()), id: \.offset) { _, provider in
                            providerCard(provider)
                        }
                        if providers.isEmpty && !loading {
                            Text(errorText ?? "Данных пока нет")
                                .font(F.body(15))
                                .foregroundStyle(errorText == nil ? C.muted : C.warning)
                                .multilineTextAlignment(.center)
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

    private func providerCard(_ provider: [String: Any]) -> some View {
        let ok = provider["ok"] as? Bool ?? true
        let title = (provider["name"] as? String) ?? (provider["key"] as? String) ?? "Провайдер"
        let balance = number(provider["balance"])
        let spentToday = number(provider["spent_today"]) ?? number(provider["today"])
        let requests = (provider["requests_today"] as? Int) ?? (provider["requests"] as? Int) ?? 0
        let models = (provider["models"] as? [String: Any]) ?? [:]
        let error = (provider["error"] as? String) ?? ""
        let modelRows = models
            .map { (key: $0.key, tokens: number(($0.value as? [String: Any])?["tokens"]) ?? 0) }
            .sorted { $0.tokens > $1.tokens }
            .prefix(4)

        return GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(ok ? C.success : C.danger)
                        .frame(width: 8, height: 8)
                    Text(title)
                        .font(F.body(15, .semibold))
                        .foregroundStyle(C.text)
                    Spacer()
                    if requests > 0 {
                        Text("\(requests) запр.")
                            .font(F.body(11))
                            .foregroundStyle(C.dim)
                    }
                }
                HStack(spacing: 16) {
                    stat("Баланс", fmtTokens(balance ?? 0))
                    stat("Сегодня", fmtTokens(spentToday ?? 0))
                }
                if !modelRows.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(modelRows.enumerated()), id: \.offset) { _, item in
                            HStack {
                                Text(item.key)
                                    .font(F.mono(11))
                                    .foregroundStyle(C.muted)
                                    .lineLimit(1)
                                Spacer()
                                Text(fmtTokens(item.tokens))
                                    .font(F.mono(11))
                                    .foregroundStyle(C.dim)
                            }
                        }
                    }
                    .padding(.top, 2)
                }
                if !error.isEmpty {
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

    private func number(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s.replacingOccurrences(of: ",", with: ".")) }
        return nil
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        errorText = nil
        defer { loading = false }
        do {
            let raw = try await app.api.aiUsageRaw()
            let balance = (raw["balance"] as? [String: Any]) ?? [:]
            let usage = (raw["usage"] as? [String: Any]) ?? [:]
            total = number(balance["total"]) ?? number(usage["total"]) ?? 0
            today = number(balance["spent_today"]) ?? number(usage["today"]) ?? 0
            providers = (balance["providers"] as? [[String: Any]])
                ?? (usage["providers"] as? [[String: Any]])
                ?? []
        } catch {
            errorText = "Не удалось загрузить: \(error.localizedDescription)"
        }
    }
}
