import SwiftUI

struct NotesView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var notes: [NoteItem] = []
    @State private var tags: [NoteTag] = []
    @State private var query = ""
    @State private var activeTag: String?
    @State private var loading = false
    @State private var editor: NoteEditor?
    @State private var confirmDelete: NoteItem?

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 10) {
                        searchField
                        if !tags.isEmpty { tagsRow }
                        if notes.isEmpty && !loading {
                            Text("Заметок нет")
                                .font(F.body(15))
                                .foregroundStyle(C.muted)
                                .padding(.top, 40)
                        }
                        LazyVStack(spacing: 8) {
                            ForEach(notes) { note in
                                noteCard(note)
                            }
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("Заметки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editor = NoteEditor(note: nil)
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(item: $editor) { item in
                NoteEditView(note: item.note) {
                    Task { await load() }
                }
            }
            .alert("Удалить заметку?", isPresented: Binding(
                get: { confirmDelete != nil },
                set: { if !$0 { confirmDelete = nil } }
            )) {
                Button("Удалить", role: .destructive) { deleteNote() }
                Button("Отмена", role: .cancel) { confirmDelete = nil }
            }
        }
        .task { await load() }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(C.muted)
            TextField("", text: $query, prompt: Text("Поиск по заметкам").foregroundColor(C.dim))
                .font(F.body(15))
                .foregroundStyle(C.text)
                .onSubmit { Task { await load() } }
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var tagsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                tagChip(nil, "Все")
                ForEach(tags) { item in
                    tagChip(item.tag, "#\(item.tag) \(item.n)")
                }
            }
        }
    }

    private func tagChip(_ tag: String?, _ title: String) -> some View {
        Button {
            activeTag = tag
            Task { await load() }
        } label: {
            Text(title)
                .font(F.body(12, .medium))
                .foregroundStyle(activeTag == tag ? .white : C.muted)
                .padding(.horizontal, 11)
                .frame(height: 30)
                .background(activeTag == tag ? C.primary : C.card)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func noteCard(_ note: NoteItem) -> some View {
        Button {
            editor = NoteEditor(note: note)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    if note.pinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(C.warning)
                    }
                    Text(note.title)
                        .font(F.body(15, .semibold))
                        .foregroundStyle(C.text)
                        .lineLimit(1)
                    Spacer()
                }
                if !note.body.isEmpty {
                    Text(note.body)
                        .font(F.body(13))
                        .foregroundStyle(C.muted)
                        .lineLimit(3)
                }
                if !note.tags.isEmpty {
                    Text(note.tags.map { "#\($0)" }.joined(separator: " "))
                        .font(F.body(11))
                        .foregroundStyle(C.primary)
                        .lineLimit(1)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(C.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(note.pinned ? "Открепить" : "Закрепить") {
                Task {
                    try? await app.api.notePin(id: note.id, pinned: !note.pinned)
                    await load()
                }
            }
            Button("Удалить", role: .destructive) { confirmDelete = note }
        }
    }

    private func deleteNote() {
        guard let note = confirmDelete else { return }
        confirmDelete = nil
        Task {
            try? await app.api.noteDelete(id: note.id)
            await load()
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        if let response = try? await app.api.notes(q: query, tag: activeTag ?? "") {
            notes = response.notes ?? []
            tags = response.tags ?? []
        }
        loading = false
    }
}

struct NoteEditor: Identifiable {
    let id = UUID()
    let note: NoteItem?
}

struct NoteEditView: View {
    let note: NoteItem?
    var onSaved: () -> Void

    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var body = ""
    @State private var tags = ""
    @State private var pinned = false
    @State private var saving = false
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            ZStack {
                C.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 10) {
                        TextField("", text: $title, prompt: Text("Заголовок").foregroundColor(C.dim))
                            .font(F.body(17, .semibold))
                            .foregroundStyle(C.text)
                            .padding(12)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        TextEditor(text: $body)
                            .font(F.body(15))
                            .foregroundStyle(C.text)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 220)
                            .padding(10)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        TextField("", text: $tags, prompt: Text("Теги через запятую").foregroundColor(C.dim))
                            .font(F.body(14))
                            .foregroundStyle(C.text)
                            .padding(12)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        Toggle(isOn: $pinned) {
                            Text("Закрепить")
                                .font(F.body(15))
                                .foregroundStyle(C.text)
                        }
                        .tint(C.primary)
                        .padding(.horizontal, 4)

                        PrimaryButton(title: saving ? "Сохраняю…" : "Сохранить", busy: saving) {
                            save()
                        }
                        .disabled(saving || (title.trimmingCharacters(in: .whitespaces).isEmpty && body.trimmingCharacters(in: .whitespaces).isEmpty))

                        if note != nil {
                            Button("Удалить заметку", role: .destructive) {
                                confirmDelete = true
                            }
                            .font(F.body(15))
                            .foregroundStyle(C.danger)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 6)
                        }
                    }
                    .padding(16)
                }
            }
            .navigationTitle(note == nil ? "Новая заметка" : "Заметка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .alert("Удалить заметку?", isPresented: $confirmDelete) {
                Button("Удалить", role: .destructive) {
                    guard let note else { return }
                    Task {
                        try? await app.api.noteDelete(id: note.id)
                        onSaved()
                        dismiss()
                    }
                }
                Button("Отмена", role: .cancel) {}
            }
        }
        .onAppear {
            title = note?.title ?? ""
            body = note?.body ?? ""
            tags = note?.tags.joined(separator: ", ") ?? ""
            pinned = note?.pinned ?? false
        }
    }

    private func save() {
        saving = true
        Task {
            do {
                try await app.api.noteSave(id: note?.id, title: title, body: body, tags: tags, pinned: pinned)
                onSaved()
                dismiss()
            } catch {
                app.report(error)
            }
            saving = false
        }
    }
}

// MARK: - Буфер обмена

struct BufferView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var items: [ClipItem] = []
    @State private var text = ""
    @State private var loading = false
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 10) {
                        addCard
                        if items.isEmpty && !loading {
                            Text("Буфер пуст")
                                .font(F.body(15))
                                .foregroundStyle(C.muted)
                                .padding(.top, 30)
                        }
                        ForEach(items) { item in
                            clipCard(item)
                        }
                    }
                    .padding(16)
                }
                .refreshable { await load() }
            }
            .navigationTitle("Буфер обмена")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Очистить") { confirmClear = true }
                        .disabled(items.isEmpty)
                }
            }
            .alert("Очистить буфер?", isPresented: $confirmClear) {
                Button("Очистить", role: .destructive) {
                    Task {
                        try? await app.api.clipClear()
                        await load()
                    }
                }
                Button("Отмена", role: .cancel) {}
            }
        }
        .task { await load() }
    }

    private var addCard: some View {
        HStack(spacing: 8) {
            TextField("", text: $text, prompt: Text("Текст для всех устройств").foregroundColor(C.dim), axis: .vertical)
                .font(F.body(15))
                .foregroundStyle(C.text)
                .lineLimit(1...4)
            Button {
                add()
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(C.primary)
            }
            .buttonStyle(.plain)
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(12)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func clipCard(_ item: ClipItem) -> some View {
        Button {
            UIPasteboard.general.string = item.body
            app.showToast("Скопировано")
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(item.body)
                    .font(F.body(14))
                    .foregroundStyle(C.text)
                    .lineLimit(5)
                Text(Format.dateTimeText(iso(item.createdAt)))
                    .font(F.body(10))
                    .foregroundStyle(C.dim)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(C.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Удалить", role: .destructive) {
                Task {
                    try? await app.api.clipDelete(id: item.id)
                    await load()
                }
            }
        }
    }

    private func add() {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        text = ""
        Task {
            try? await app.api.clipAdd(value)
            await load()
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        items = (try? await app.api.clips().items) ?? []
        loading = false
    }

    private func iso(_ raw: String?) -> String? {
        guard let raw else { return nil }
        return raw.replacingOccurrences(of: "T", with: " ").prefix(19).description
    }
}
