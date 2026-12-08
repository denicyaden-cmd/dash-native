import SwiftUI

@main
struct DashApp: App {
    @StateObject private var app = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                switch app.phase {
                case .launching:
                    LaunchView()
                case .login:
                    LoginView()
                case .ready:
                    RootView()
                        .overlay {
                            if app.isLocked {
                                LockView()
                            }
                        }
                }
            }
            .environmentObject(app)
            .preferredColorScheme(app.colorScheme)
            .task {
                if app.phase == .launching {
                    await app.start()
                }
            }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .background, .inactive:
                    app.lockIfNeeded()
                case .active:
                    if app.isLocked {
                        Task { await app.unlock() }
                    }
                default:
                    break
                }
            }
        }
    }
}

struct LaunchView: View {
    var body: some View {
        ZStack {
            C.bg.ignoresSafeArea()
            Image(systemName: "rectangle.3.group.fill")
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(colors: [C.primary, C.violet], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .opacity(0.9)
        }
    }
}

struct LockView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        if app.needsPasscode {
            PasscodeView()
        } else {
            lockScreen
        }
    }

    private var lockScreen: some View {
        ZStack {
            C.bg.ignoresSafeArea()
            VStack(spacing: 22) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(C.primary)
                Text("Дашборд заблокирован")
                    .font(F.body(17, .semibold))
                    .foregroundStyle(C.text)
                Button {
                    Task { await app.unlock() }
                } label: {
                    Text("Разблокировать")
                        .font(F.body(16, .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 13)
                        .background(C.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                Button {
                    app.needsPasscode = true
                } label: {
                    Text("Ввести код")
                        .font(F.body(15, .medium))
                        .foregroundStyle(C.primary)
                }
                .buttonStyle(.plain)
            }
        }
        .task {
            await app.unlock()
        }
    }
}

enum DashTab {
    case home, schedule, profile
}

struct RootView: View {
    @EnvironmentObject private var app: AppModel
    @State private var tab: DashTab = .home

    var body: some View {
        ZStack(alignment: .bottom) {
            C.bg.ignoresSafeArea()

            Group {
                switch tab {
                case .home:
                    HomeView(onProfile: { tab = .profile }, onSchedule: { tab = .schedule })
                case .schedule:
                    ScheduleView()
                case .profile:
                    ProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            BottomNav(tab: $tab)
        }
        .overlay(alignment: .bottom) {
            if let toast = app.toast {
                ToastView(text: toast)
                    .padding(.bottom, 92)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
    }
}
