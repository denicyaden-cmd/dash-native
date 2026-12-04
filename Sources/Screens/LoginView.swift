import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var app: AppModel

    @State private var login = ""
    @State private var password = ""
    @State private var remember = true
    @State private var showPassword = false

    var body: some View {
        ZStack {
            BackgroundGlow()

            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 60)

                    Image(systemName: "rectangle.3.group.fill")
                        .font(.system(size: 54, weight: .semibold))
                        .foregroundStyle(
                            LinearGradient(colors: [C.primary, C.violet], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .padding(.bottom, 16)

                    Text("Мой Дашборд")
                        .font(F.head(28))
                        .foregroundStyle(C.text)

                    Text("Ваш личный командный центр")
                        .font(F.body(15))
                        .foregroundStyle(C.muted)
                        .padding(.top, 6)
                        .padding(.bottom, 30)

                    VStack(spacing: 12) {
                        InputField(placeholder: "Логин", text: $login)
                        ZStack(alignment: .trailing) {
                            if showPassword {
                                TextField("", text: $password, prompt: Text("Пароль").foregroundColor(C.dim))
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(F.body(16))
                                    .foregroundStyle(C.text)
                                    .padding(.horizontal, 14)
                                    .frame(height: 50)
                                    .background(C.input)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            } else {
                                InputField(placeholder: "Пароль", text: $password, secure: true)
                            }
                            Button {
                                showPassword.toggle()
                            } label: {
                                Image(systemName: showPassword ? "eye.slash" : "eye")
                                    .foregroundStyle(C.muted)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                        }

                        Toggle(isOn: $remember) {
                            Text("Запомнить меня")
                                .font(F.body(14))
                                .foregroundStyle(C.muted)
                        }
                        .tint(C.primary)
                        .padding(.horizontal, 4)
                    }
                    .padding(.horizontal, 20)

                    if let error = app.loginError {
                        Text(error)
                            .font(F.body(13))
                            .foregroundStyle(C.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 22)
                            .padding(.top, 10)
                    }

                    PrimaryButton(title: "Войти", busy: app.busy) {
                        submit()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)

                    if Keychain.credentials != nil, Biometrics.available {
                        Button {
                            Task {
                                if await Biometrics.authenticate(), let creds = Keychain.credentials {
                                    await app.login(login: creds.login, password: creds.password, remember: true)
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "faceid")
                                Text("Войти с Face ID")
                            }
                            .font(F.body(16, .medium))
                            .foregroundStyle(C.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                    }

                    Text("© ChDV")
                        .font(F.body(11))
                        .foregroundStyle(C.dim)
                        .padding(.top, 40)
                        .padding(.bottom, 30)
                }
            }
        }
        .onAppear {
            if let creds = Keychain.credentials {
                login = creds.login
                password = creds.password
            }
        }
    }

    private func submit() {
        let l = login.trimmingCharacters(in: .whitespaces)
        guard !l.isEmpty, !password.isEmpty else {
            app.loginError = "Введите логин и пароль"
            return
        }
        Task { await app.login(login: l, password: password, remember: remember) }
    }
}
