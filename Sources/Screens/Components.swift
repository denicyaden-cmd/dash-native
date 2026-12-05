import SwiftUI

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    let content: Content

    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(C.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(C.border, lineWidth: 1)
            )
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text)
                .font(F.body(17, .semibold))
                .foregroundStyle(C.text)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(F.body(12))
                    .foregroundStyle(C.muted)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
    }
}

struct AvatarView: View {
    let user: DashUser?
    var size: CGFloat = 42

    var body: some View {
        ZStack {
            LinearGradient(colors: [C.primary, C.violet], startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(user?.initials ?? "Д")
                .font(F.body(size * 0.38, .bold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

struct StatTile: View {
    let icon: String
    let iconColor: Color
    let iconSoft: Color
    let title: String
    let value: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous).fill(iconSoft)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(iconColor)
            }
            .frame(width: 34, height: 34)

            Text(title)
                .font(F.body(12))
                .foregroundStyle(C.muted)
                .lineLimit(1)

            Text(value)
                .font(F.body(16, .semibold))
                .foregroundStyle(C.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            if let subtitle {
                Text(subtitle)
                    .font(F.body(11))
                    .foregroundStyle(C.dim)
                    .lineLimit(1)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(C.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(C.border, lineWidth: 1)
        )
    }
}

struct ToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(F.body(14))
            .foregroundStyle(C.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(C.cardSolid)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(C.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.15), radius: 12, y: 6)
            .padding(.horizontal, 24)
    }
}

struct BottomNav: View {
    @Binding var tab: DashTab

    var body: some View {
        HStack(spacing: 6) {
            item(.home, "house.fill", "Главная")
            item(.schedule, "calendar", "График")
            item(.profile, "person.fill", "Профиль")
        }
        .padding(6)
        .background(.ultraThinMaterial)
        .background(C.card)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(C.border, lineWidth: 1))
        .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
        .padding(.bottom, 8)
    }

    private func item(_ value: DashTab, _ icon: String, _ title: String) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.18)) { tab = value }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                if tab == value {
                    Text(title)
                        .font(F.body(14, .semibold))
                }
            }
            .foregroundStyle(tab == value ? .white : C.muted)
            .padding(.horizontal, tab == value ? 16 : 12)
            .frame(height: 44)
            .background(tab == value ? C.primary : .clear)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct PrimaryButton: View {
    let title: String
    var busy = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy { ProgressView().tint(.white) }
                Text(title)
                    .font(F.body(17, .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(LinearGradient(colors: [C.primary, C.primary2], startPoint: .leading, endPoint: .trailing))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(busy)
        .opacity(busy ? 0.7 : 1)
    }
}

struct InputField: View {
    let placeholder: String
    @Binding var text: String
    var secure = false

    var body: some View {
        Group {
            if secure {
                SecureField("", text: $text, prompt: Text(placeholder).foregroundColor(C.dim))
            } else {
                TextField("", text: $text, prompt: Text(placeholder).foregroundColor(C.dim))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
        .font(F.body(16))
        .foregroundStyle(C.text)
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(C.input)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Мягкое свечение фона, как у сайта.
struct BackgroundGlow: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                C.bg
                Circle()
                    .fill(C.primary.opacity(0.10))
                    .frame(width: geo.size.width * 0.9)
                    .blur(radius: 90)
                    .offset(x: -geo.size.width * 0.35, y: -geo.size.height * 0.35)
                Circle()
                    .fill(C.violet.opacity(0.08))
                    .frame(width: geo.size.width * 0.8)
                    .blur(radius: 90)
                    .offset(x: geo.size.width * 0.4, y: -geo.size.height * 0.1)
            }
            .ignoresSafeArea()
        }
    }
}

/// Иконка бренда (банк, сервис, магазин): PNG с сервера /icons/<slug>.png.
struct BrandIcon: View {
    let slug: String?
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(C.surface)
            if let slug, let url = URL(string: "https://dash.cherfam.ru/icons/\(slug).png") {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit().padding(size * 0.10)
                    default:
                        EmptyView()
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
    }
}

/// Бренд по тексту (название, заметка, ссылка): wildberries → wb, ozon → ozon, …
func brandSlug(_ text: String?) -> String? {
    let s = (text ?? "").lowercased()
    if s.contains("wildberries") || s.contains("wb.ru") { return "wb" }
    if s.contains("mvideo") || s.contains("м.видео") || s.contains("мвидео") { return "mvideo" }
    if s.contains("ozon") || s.contains("озон") { return "ozon" }
    if s.contains("дом.ру") || s.contains("dom.ru") { return "domru" }
    if s.contains("яндекс") || s.contains("yandex") { return "yandex" }
    if s.contains("вконтакте") || s.contains("vk.com") { return "vk" }
    if s.contains("сбер") { return "sber" }
    if s.contains("альфа") { return "alfa" }
    if s.contains("втб") { return "vtb" }
    if s.contains("рнкб") { return "rncb" }
    if s.contains("тинькофф") || s.contains("tinkoff") || s.contains("т-банк") || s.contains("тбанк") { return "tinkoff" }
    return nil
}
