import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var app: AppModel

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


}
