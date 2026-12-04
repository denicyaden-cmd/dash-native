import SwiftUI

/// Заглушка раздела «График» — календарь смен будет в следующем обновлении.
struct ScheduleView: View {
    @EnvironmentObject private var app: AppModel
    @State private var shift: ShiftResponse?

    var body: some View {
        ZStack {
            BackgroundGlow()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Text("График смен")
                            .font(F.head(24))
                            .foregroundStyle(C.text)
                        Spacer()
                        AvatarView(user: app.user, size: 38)
                    }
                    .padding(.top, 8)

                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                Image(systemName: "calendar.badge.clock")
                                    .font(.system(size: 22))
                                    .foregroundStyle(C.cyan)
                                    .frame(width: 44, height: 44)
                                    .background(C.cyanSoft)
                                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Ближайшая смена")
                                        .font(F.body(13))
                                        .foregroundStyle(C.muted)
                                    Text(shift?.text ?? "—")
                                        .font(F.body(18, .semibold))
                                        .foregroundStyle(C.text)
                                }
                                Spacer()
                            }
                            if let sub = shift?.sub, !sub.isEmpty {
                                Text(sub)
                                    .font(F.body(13))
                                    .foregroundStyle(C.muted)
                            }
                        }
                    }

                    GlassCard {
                        VStack(spacing: 10) {
                            Image(systemName: "calendar")
                                .font(.system(size: 34))
                                .foregroundStyle(C.primary)
                            Text("Календарь смен")
                                .font(F.body(16, .semibold))
                                .foregroundStyle(C.text)
                            Text("Полный месяц со сменами, часами и отметками появится в следующем обновлении.")
                                .font(F.body(13))
                                .foregroundStyle(C.muted)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
        }
        .task {
            shift = try? await app.api.nextShift()
        }
    }
}
