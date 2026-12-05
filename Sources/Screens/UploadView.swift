import SwiftUI
import UniformTypeIdentifiers

struct UploadView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var showPicker = false
    @State private var uploading = false
    @State private var progress: Double = 0
    @State private var currentName = ""
    @State private var error: String?
    @State private var recent: [SearchFile] = []
    @State private var loading = false

    private let chunkSize = 4 * 1024 * 1024

    var body: some View {
        NavigationStack {
            ZStack {
                BackgroundGlow()
                ScrollView {
                    VStack(spacing: 14) {
                        uploadCard
                        if let error {
                            Text(error)
                                .font(F.body(13))
                                .foregroundStyle(C.danger)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if !recent.isEmpty {
                            VStack(spacing: 8) {
                                SectionTitle(text: "Недавно загружено", trailing: "\(recent.count)")
                                GlassCard(padding: 6) {
                                    VStack(spacing: 0) {
                                        ForEach(Array(recent.enumerated()), id: \.offset) { _, file in
                                            HStack(spacing: 10) {
                                                Image(systemName: "doc.fill")
                                                    .font(.system(size: 15))
                                                    .foregroundStyle(C.primary)
                                                    .frame(width: 30)
                                                VStack(alignment: .leading, spacing: 1) {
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
                                                Spacer()
                                            }
                                            .padding(.horizontal, 10)
                                            .frame(height: 46)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .refreshable { await loadRecent() }
            }
            .navigationTitle("Загрузка файлов")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .fileImporter(isPresented: $showPicker, allowedContentTypes: [.item], allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first { upload(url) }
                case .failure(let err):
                    error = err.localizedDescription
                }
            }
        }
        .task { await loadRecent() }
    }

    private var uploadCard: some View {
        VStack(spacing: 12) {
            Image(systemName: "arrow.up.doc.fill")
                .font(.system(size: 40))
                .foregroundStyle(C.primary)
            Text(uploading ? currentName : "Выберите файл — он уйдёт в облако")
                .font(F.body(15))
                .foregroundStyle(C.text)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            if uploading {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(C.surface)
                        Capsule().fill(C.primary)
                            .frame(width: max(0.02, progress) * geo.size.width)
                    }
                }
                .frame(height: 8)
                Text("\(Int(progress * 100))%")
                    .font(F.mono(12))
                    .foregroundStyle(C.muted)
            } else {
                PrimaryButton(title: "Выбрать файл") {
                    showPicker = true
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(C.border, lineWidth: 1)
        )
    }

    private func upload(_ url: URL) {
        error = nil
        uploading = true
        progress = 0
        currentName = url.lastPathComponent
        Task {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            let tmp = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)
            do {
                try FileManager.default.copyItem(at: url, to: tmp)
                defer { try? FileManager.default.removeItem(at: tmp) }

                let attrs = try FileManager.default.attributesOfItem(atPath: tmp.path)
                let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
                let id = String((0..<24).map { _ in "0123456789abcdef".randomElement()! })
                let total = max(1, (size + chunkSize - 1) / chunkSize)
                let handle = try FileHandle(forReadingFrom: tmp)
                defer { try? handle.close() }

                for index in 0..<total {
                    let chunk = try handle.read(upToCount: chunkSize) ?? Data()
                    try await app.api.uploadChunk(id: id, index: index, chunkSize: chunkSize, data: chunk)
                    progress = Double(index + 1) / Double(total)
                }
                try await app.api.uploadFinish(id: id, name: url.lastPathComponent, size: size)
                app.showToast("Загружено: \(url.lastPathComponent)")
                uploading = false
                await loadRecent()
            } catch {
                self.error = error.localizedDescription
                uploading = false
            }
        }
    }

    private func loadRecent() async {
        guard !loading else { return }
        loading = true
        recent = (try? await app.api.uploadRecent()) ?? []
        loading = false
    }
}
