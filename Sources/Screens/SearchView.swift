import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var data: SearchResponse?
    @State private var loading = false
    @State private var task: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 12) {
                        searchField
                        if let data, (data.total ?? 0) == 0, !query.isEmpty, !loading {
                            Text("Ничего не найдено")
                                .font(F.body(15))
                                .foregroundStyle(C.muted)
                                .padding(.top, 30)
                        }
                        if let notes = data?.notes, !notes.isEmpty {
                            group("Заметки") {
                                ForEach(notes, id: \.id) { note in
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(note.title)
                                            .font(F.body(15, .medium))
                                            .foregroundStyle(C.text)
                                        if let snippet = note.snippet, !snippet.isEmpty {
                                            Text(snippet)
                                                .font(F.body(12))
                                                .foregroundStyle(C.muted)
                                                .lineLimit(2)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                }
                            }
                        }
                        if let subs = data?.subs, !subs.isEmpty {
                            group("Подписки") {
                                ForEach(Array(subs.enumerated()), id: \.offset) { _, sub in
                                    HStack {
                                        Text(sub.title)
                                            .font(F.body(15))
                                            .foregroundStyle(C.text)
                                        Spacer()
                                        Text(Format.money(sub.amount ?? 0))
                                            .font(F.body(14, .medium))
                                            .foregroundStyle(C.muted)
                                    }
                                    .padding(.horizontal, 10)
                                    .frame(height: 42)
                                }
                            }
                        }
                        if let clips = data?.clips, !clips.isEmpty {
                            group("Буфер") {
                                ForEach(clips, id: \.id) { clip in
                                    Text(clip.text)
                                        .font(F.body(13))
                                        .foregroundStyle(C.muted)
                                        .lineLimit(3)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                }
                            }
                        }
                        if let tools = data?.tools, !tools.isEmpty {
                            group("Инструменты") {
                                ForEach(tools) { tool in
                                    Button {
                                        let path = tool.path.hasPrefix("/") ? tool.path : "/" + tool.path
                                        if let url = URL(string: path, relativeTo: DashAPI.base) {
                                            UIApplication.shared.open(url)
                                        }
                                    } label: {
                                        HStack {
                                            Text(tool.name)
                                                .font(F.body(15))
                                                .foregroundStyle(C.text)
                                            Spacer()
                                            Image(systemName: "arrow.up.right")
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(C.dim)
                                        }
                                        .padding(.horizontal, 10)
                                        .frame(height: 42)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        if let files = data?.files, !files.isEmpty {
                            group("Файлы облака") {
                                ForEach(Array(files.enumerated()), id: \.offset) { _, file in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(file.name ?? "—")
                                            .font(F.body(14))
                                            .foregroundStyle(C.text)
                                            .lineLimit(1)
                                        if let path = file.path, !path.isEmpty {
                                            Text(path)
                                                .font(F.body(10))
                                                .foregroundStyle(C.dim)
                                                .lineLimit(1)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Поиск")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .onDisappear { task?.cancel() }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(C.muted)
            TextField("", text: $query, prompt: Text("Заметки, подписки, буфер, файлы…").foregroundColor(C.dim))
                .font(F.body(15))
                .foregroundStyle(C.text)
                .autocorrectionDisabled()
                .onChange(of: query) { _, value in schedule(value) }
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 6) {
            SectionTitle(text: title)
            GlassCard(padding: 6) {
                VStack(spacing: 0) { content() }
            }
        }
    }

    private func schedule(_ value: String) {
        task?.cancel()
        let text = value.trimmingCharacters(in: .whitespaces)
        guard text.count >= 2 else {
            data = nil
            return
        }
        task = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            await run(text)
        }
    }

    private func run(_ text: String) async {
        loading = true
        data = try? await app.api.search(q: text)
        loading = false
    }
}
