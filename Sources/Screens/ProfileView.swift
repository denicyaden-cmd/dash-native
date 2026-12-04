import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var app: AppModel
    @State private var tools: [ToolItem] = []
    @State private var loading = false

    private let themes: [(String, String)] = [("auto", "Авто"), ("light", "Светлая"), ("dark", "Тёмная")]

    var body: some View {
        ZStack {
            BackgroundGlow()
            ScrollView {
                VStack(spacing: 14) {
                    header

                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Оформление")
                                .font(F.body(13))
                                .foregroundStyle(C.muted)
                            HStack(spacing: 6) {
                                ForEach(themes, id: \.0) { mode, title in
                                    Button {
                                        Task { await app.setTheme(mode) }
                                    } label: {
                                        Text(title)
                                            .font(F.body(14, .medium))
                                            .foregroundStyle(app.themeMode == mode ? .white : C.text)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 38)
                                            .background(app.themeMode == mode ? C.primary : C.surface)
                                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    GlassCard(padding: 0) {
                        Toggle(isOn: Binding(
                            get: { app.faceIDEnabled },
                            set: { app.setFaceID($0) }
                        )) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Вход по Face ID")
                                    .font(F.body(16))
                                    .foregroundStyle(C.text)
                                Text("Запрашивать Face ID при запуске")
                                    .font(F.body(12))
                                    .foregroundStyle(C.muted)
                            }
                        }
                        .tint(C.primary)
                        .padding(16)
                    }

                    if !tools.isEmpty {
                        VStack(spacing: 8) {
                            SectionTitle(text: "Инструменты", trailing: "\(tools.count)")
                            GlassCard(padding: 6) {
                                VStack(spacing: 0) {
                                    ForEach(tools) { tool in
                                        Button {
                                            openTool(tool)
                                        } label: {
                                            HStack(spacing: 10) {
                                                Image(systemName: "square.grid.2x2")
                                                    .font(.system(size: 15))
                                                    .foregroundStyle(C.primary)
                                                    .frame(width: 34, height: 34)
                                                    .background(C.blueSoft)
                                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                                Text(tool.name)
                                                    .font(F.body(15))
                                                    .foregroundStyle(C.text)
                                                    .lineLimit(1)
                                                Spacer()
                                                Image(systemName: "arrow.up.right")
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundStyle(C.dim)
                                            }
                                            .padding(.horizontal, 10)
                                            .frame(height: 50)
                                        }
                                        .buttonStyle(.plain)
                                        .overlay(alignment: .bottom) {
                                            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5).padding(.leading, 54)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Button {
                        Task { await app.logout() }
                    } label: {
                        Text("Выйти")
                            .font(F.body(16, .medium))
                            .foregroundStyle(C.danger)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(C.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)

                    Text("Дашборд \(appVersion) · © ChDV")
                        .font(F.body(11))
                        .foregroundStyle(C.dim)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
        }
        .task { await loadTools() }
    }

    private var header: some View {
        VStack(spacing: 10) {
            AvatarView(user: app.user, size: 78)
            Text(app.user?.display ?? "Дашборд")
                .font(F.body(22, .semibold))
                .foregroundStyle(C.text)
            Text("@\(app.user?.username ?? "")")
                .font(F.body(14))
                .foregroundStyle(C.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .padding(.bottom, 4)
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private func loadTools() async {
        guard !loading else { return }
        loading = true
        tools = (try? await app.api.tools()) ?? []
        loading = false
    }

    private func openTool(_ tool: ToolItem) {
        let path = tool.path.hasPrefix("/") ? tool.path : "/" + tool.path
        guard let url = URL(string: path, relativeTo: DashAPI.base) else { return }
        UIApplication.shared.open(url)
    }
}
