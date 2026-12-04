import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    enum Phase {
        case launching
        case login
        case ready
    }

    @Published var phase: Phase = .launching
    @Published var user: DashUser?
    @Published var isLocked = false
    @Published var faceIDEnabled = Keychain.faceIDEnabled
    @Published var toast: String?
    @Published var loginError: String?
    @Published var busy = false
    @Published var themeMode: String = "auto"

    let api = DashAPI()
    private var toastTask: Task<Void, Never>?
    private var unlocking = false

    var colorScheme: ColorScheme? {
        switch themeMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    func start() async {
        phase = .launching
        if let user = await api.me() {
            self.user = user
            themeMode = user.themeMode ?? "auto"
            finishLaunch()
            return
        }
        if let creds = Keychain.credentials,
           let user = try? await api.login(login: creds.login, password: creds.password) {
            self.user = user
            themeMode = user.themeMode ?? "auto"
            finishLaunch()
            return
        }
        phase = .login
    }

    private func finishLaunch() {
        phase = .ready
        if Keychain.faceIDEnabled, Biometrics.available {
            isLocked = true
        }
    }

    func login(login: String, password: String, remember: Bool) async {
        busy = true
        loginError = nil
        do {
            let user = try await api.login(login: login, password: password)
            self.user = user
            themeMode = user.themeMode ?? "auto"
            if remember {
                Keychain.credentials = .init(login: login, password: password)
                if Biometrics.available {
                    Keychain.faceIDEnabled = true
                    faceIDEnabled = true
                }
            } else {
                Keychain.credentials = nil
                Keychain.faceIDEnabled = false
                faceIDEnabled = false
            }
            phase = .ready
        } catch {
            loginError = error.localizedDescription
        }
        busy = false
    }

    func logout() async {
        await api.logout()
        Keychain.credentials = nil
        Keychain.faceIDEnabled = false
        faceIDEnabled = false
        user = nil
        phase = .login
    }

    func setTheme(_ mode: String) async {
        themeMode = mode
        if var user {
            user.themeMode = mode
            self.user = user
        }
        try? await api.setTheme(mode)
    }

    func lockIfNeeded() {
        guard phase == .ready, Keychain.faceIDEnabled, Biometrics.available else { return }
        isLocked = true
    }

    func unlock() async {
        guard !unlocking else { return }
        unlocking = true
        defer { unlocking = false }
        if await Biometrics.authenticate() {
            isLocked = false
        }
    }

    func setFaceID(_ on: Bool) {
        guard on else {
            faceIDEnabled = false
            Keychain.faceIDEnabled = false
            return
        }
        guard Keychain.credentials != nil else {
            showToast("Сначала войдите с «Запомнить меня»")
            return
        }
        faceIDEnabled = true
        Keychain.faceIDEnabled = true
    }

    func showToast(_ text: String) {
        toastTask?.cancel()
        toast = text
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run { self?.toast = nil }
        }
    }

    func report(_ error: Error) {
        showToast(error.localizedDescription)
    }
}
