import SwiftUI
import SafariServices

struct HomeView: View {
    let onProfile: () -> Void
    var onSchedule: () -> Void = {}

    @EnvironmentObject private var app: AppModel
    @State private var income: IncomeResponse?
    @State private var shift: ShiftResponse?
    @State private var tasks: [TaskItem] = []
    @State private var widgets: Widgets?
    @State private var tools: [ToolItem] = []
    @State private var unread = 0
    @State private var loading = false
    @State private var newTask = ""
    @State private var showTasks = false
    @State private var showNotifications = false
    @State private var notifications: [NotificationItem] = []
    @State private var showIncome = false
    @State private var toolLink: ToolLink?
    @State private var nativeTool: NativeTool?

    private var activeTasks: [TaskItem] { tasks.filter { !$0.isDone } }
    private var dayOfMonth: Int { Calendar.current.component(.day, from: Date()) }
    private var daysInMonth: Int {
        Calendar.current.range(of: .day, in: .month, for: Date())?.count ?? 30
    }

    var body: some View {
        ZStack {
            BackgroundGlow()

            ScrollView {
                VStack(spacing: 14) {
                    header
                    hero
                    tiles
                    widgetsSection
                    toolsSection
                    tasksSection
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 110)
            }
            .refreshable { await load() }
        }
        .task { await load() }
        .sheet(isPresented: $showNotifications) {
            NotificationsView(items: $notifications)
        }
        .sheet(isPresented: $showIncome) {
            IncomeView()
                .environmentObject(app)
        }
        .sheet(item: $toolLink) { link in
            SafariView(url: link.url)
                .ignoresSafeArea()
        }
        .sheet(item: $nativeTool) { tool in
            switch tool {
            case .subs:
                SubsView().environmentObject(app)
            case .credits:
                CreditsView().environmentObject(app)
            case .income:
                IncomeView().environmentObject(app)
            case .notes:
                NotesView().environmentObject(app)
            case .buffer:
                BufferView().environmentObject(app)
            case .shop:
                ShopView().environmentObject(app)
            case .avto:
                AvtoView().environmentObject(app)
            case .communal:
                CommunalView().environmentObject(app)
            case .plan:
                PlanView().environmentObject(app)
            case .stories:
                StoriesView().environmentObject(app)
            case .search:
                SearchView().environmentObject(app)
            case .upload:
                UploadView().environmentObject(app)
            case .aiUsage:
                AIUsageView().environmentObject(app)
            }
        }
        .sheet(isPresented: $showTasks) {
            NavigationStack {
                ZStack {
                    BackgroundGlow()
                    ScrollView {
                        VStack(spacing: 10) {
                            GlassCard(padding: 6) {
                                VStack(spacing: 0) {
                                    ForEach(tasks) { task in
                                        taskRow(task)
                                    }
                                    HStack(spacing: 8) {
                                        TextField("", text: $newTask, prompt: Text("Новое дело…").foregroundColor(C.dim))
                                            .font(F.body(15))
                                            .foregroundStyle(C.text)
                                            .onSubmit { addTask() }
                                        Button {
                                            addTask()
                                        } label: {
                                            Image(systemName: "plus.circle.fill")
                                                .font(.system(size: 24))
                                                .foregroundStyle(C.primary)
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(newTask.trimmingCharacters(in: .whitespaces).isEmpty)
                                    }
                                    .padding(.horizontal, 12)
                                    .frame(height: 46)
                                }
                            }
                        }
                        .padding(16)
                    }
                }
                .navigationTitle("Мои дела")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Закрыть") { showTasks = false }
                    }
                }
            }
        }
    }

    // MARK: - Заголовок

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: onProfile) {
                AvatarView(user: app.user, size: 44)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(Format.greeting()), \(app.user?.display ?? "")")
                    .font(F.body(19, .semibold))
                    .foregroundStyle(C.text)
                    .lineLimit(1)
                Text("Ваш личный командный центр")
                    .font(F.body(12))
                    .foregroundStyle(C.muted)
            }

            Spacer()

            Button {
                Task { await loadNotifications() }
                showNotifications = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bell")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(C.text)
                        .frame(width: 42, height: 42)
                        .background(C.card)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(C.border, lineWidth: 1))
                    if unread > 0 {
                        Text("\(min(unread, 99))")
                            .font(F.body(10, .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 17, minHeight: 17)
                            .background(C.danger)
                            .clipShape(Capsule())
                            .offset(x: 2, y: -2)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 6)
    }

    // MARK: - Доход

    private var hero: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [C.primary, C.primary2, C.violet],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(.white.opacity(0.10))
                .frame(width: 220, height: 220)
                .offset(x: 180, y: -90)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Заработано за месяц", systemImage: "wallet.bifold.fill")
                        .font(F.body(13, .medium))
                        .foregroundStyle(.white.opacity(0.92))
                    Spacer()
                    Text(Format.monthName(Calendar.current.component(.month, from: Date()) - 1).capitalized)
                        .font(F.body(12, .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.22))
                        .clipShape(Capsule())
                }

                Text(income.map { Format.money($0.amount ?? 0) } ?? "—")
                    .font(F.head(34))
                    .foregroundStyle(.white)

                Text("Доходы и расходы · текущий месяц")
                    .font(F.body(12))
                    .foregroundStyle(.white.opacity(0.85))

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.28))
                        Capsule()
                            .fill(.white)
                            .frame(width: max(0, min(1, Double(dayOfMonth) / Double(max(1, daysInMonth)))) * geo.size.width)
                    }
                }
                .frame(height: 6)
                .padding(.top, 10)

                HStack {
                    Text("Прошло \(dayOfMonth) из \(daysInMonth) дней")
                        .font(F.body(12))
                        .foregroundStyle(.white.opacity(0.9))
                    Spacer()
                    Button {
                        showIncome = true
                    } label: {
                        HStack(spacing: 4) {
                            Text("Открыть")
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .font(F.body(13, .semibold))
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 6)
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: C.primary.opacity(0.28), radius: 18, y: 10)
    }

    // MARK: - Плитки

    private var tiles: some View {
        HStack(spacing: 10) {
            StatTile(
                icon: "calendar",
                iconColor: C.cyan,
                iconSoft: C.cyanSoft,
                title: "След. смена",
                value: shift?.text ?? "—",
                subtitle: shift?.sub
            )
            Button { showTasks = true } label: {
                StatTile(
                    icon: "checklist",
                    iconColor: C.violet,
                    iconSoft: C.violetSoft,
                    title: "Мои дела",
                    value: activeTasks.isEmpty ? "—" : "\(activeTasks.count)",
                    subtitle: activeTasks.first?.title
                )
            }
            .buttonStyle(.plain)
            StatTile(
                icon: "clock",
                iconColor: C.primary,
                iconSoft: C.blueSoft,
                title: "Сейчас",
                value: Format.time(),
                subtitle: "\(Format.dayMonth()) · \(Format.weekday())"
            )
        }
    }

    // MARK: - Виджеты

    @ViewBuilder private var widgetsSection: some View {
        if let widgets {
            if let weather = widgets.weather, weather.ok != false {
                weatherCard(weather)
            }
            HStack(spacing: 10) {
                if let server = widgets.server {
                    serverCard(server)
                }
                if let vps = widgets.vps {
                    vpsCard(vps)
                }
            }
            if let traffic = widgets.traffic, traffic.ok != false {
                trafficCard(traffic)
            }
        }
    }

    private func weatherCard(_ weather: WeatherWidget) -> some View {
        GlassCard {
            HStack(spacing: 14) {
                Image(systemName: weatherSymbol(weather.code))
                    .font(.system(size: 34))
                    .foregroundStyle(C.warning)
                    .frame(width: 52, height: 52)
                    .background(C.yellowSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(weather.temp ?? 0)°")
                        .font(F.head(28))
                        .foregroundStyle(C.text)
                    Text(weather.desc ?? "Погода")
                        .font(F.body(13))
                        .foregroundStyle(C.muted)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text("ощущается \(weather.feels ?? 0)°")
                    Text("\(weather.tmin ?? 0)°…\(weather.tmax ?? 0)°")
                    Text("ветер \(weather.wind ?? 0) м/с")
                }
                .font(F.body(11))
                .foregroundStyle(C.muted)
            }
        }
    }

    private func serverCard(_ server: ServerWidget) -> some View {
        GlassCard(padding: 13) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Circle().fill(levelColor(server.level)).frame(width: 8, height: 8)
                    Text("Сервер")
                        .font(F.body(13, .semibold))
                        .foregroundStyle(C.text)
                }
                Text("диск \(String(format: "%.0f", server.diskFreeGb ?? 0)) ГБ своб.")
                    .font(F.body(12))
                    .foregroundStyle(C.muted)
                Text("память \(server.memPct ?? 0)% · up \(String(format: "%.0f", server.uptimeDays ?? 0)) дн")
                    .font(F.body(11))
                    .foregroundStyle(C.dim)
                    .lineLimit(1)
            }
        }
    }

    private func vpsCard(_ vps: VPSWidget) -> some View {
        GlassCard(padding: 13) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Circle().fill(levelColor(vps.level)).frame(width: 8, height: 8)
                    Text("VPS")
                        .font(F.body(13, .semibold))
                        .foregroundStyle(C.text)
                }
                Text(vps.ip ?? "—")
                    .font(F.mono(12))
                    .foregroundStyle(C.muted)
                Text("синк: \(vps.syncAgo ?? "—")")
                    .font(F.body(11))
                    .foregroundStyle(C.dim)
                    .lineLimit(1)
            }
        }
    }

    private func trafficCard(_ traffic: TrafficWidget) -> some View {
        GlassCard(padding: 13) {
            HStack(spacing: 10) {
                Image(systemName: "car.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(C.primary)
                    .frame(width: 38, height: 38)
                    .background(C.blueSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Дорога")
                        .font(F.body(13, .semibold))
                        .foregroundStyle(C.text)
                    Text("\(shortName(traffic.fromName)) → \(shortName(traffic.toName))")
                        .font(F.body(11))
                        .foregroundStyle(C.muted)
                        .lineLimit(1)
                }
                Spacer()
                if let minutes = traffic.minutes {
                    Text("\(minutes) мин")
                        .font(F.body(15, .semibold))
                        .foregroundStyle(C.primary)
                }
            }
        }
    }

    // MARK: - Инструменты

    /// МИС, менеджер паролей и ИИ-ассистент в приложении не нужны (решение владельца 05.12.2026).
    private var visibleTools: [ToolItem] {
        tools.filter { tool in
            let name = tool.name.lowercased()
            let path = tool.path.lowercased()
            if name.contains("мис") || path.contains("/mis/") { return false }
            if name.contains("парол") || name.contains("chdvpm") || path.contains("chdvpm") { return false }
            if name.contains("ai агент") || name.contains("ии-ассистент") || name.contains("ии ассистент") || path.contains("ai.cherfam.ru") { return false }
            return true
        }
    }

    @ViewBuilder private var toolsSection: some View {
        if !visibleTools.isEmpty {
            VStack(spacing: 8) {
                SectionTitle(text: "Инструменты", trailing: "\(visibleTools.count)")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(visibleTools) { tool in
                        Button {
                            openTool(tool)
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 13, style: .continuous).fill(toolSoft(tool.color))
                                    Image(systemName: toolIcon(tool.icon))
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundStyle(toolInk(tool.color))
                                }
                                .frame(width: 44, height: 44)
                                Text(tool.name)
                                    .font(F.body(11))
                                    .foregroundStyle(C.text)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .frame(height: 30, alignment: .top)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(C.card)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(C.border, lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func openTool(_ tool: ToolItem) {
        let lower = tool.path.lowercased()
        if lower.contains("podpiski") { nativeTool = .subs; return }
        if lower.contains("kredity") { nativeTool = .credits; return }
        if lower.contains("dohod") { showIncome = true; return }
        if lower.contains("grafik") { onSchedule(); return }
        if lower.contains("zametki") { nativeTool = .notes; return }
        if lower.contains("bufer") { nativeTool = .buffer; return }
        if lower.contains("shop") { nativeTool = .shop; return }
        if lower.contains("avto") { nativeTool = .avto; return }
        if lower.contains("kom") { nativeTool = .communal; return }
        if lower.contains("plan") { nativeTool = .plan; return }
        if lower.contains("istorii") { nativeTool = .stories; return }
        if lower.contains("poisk") { nativeTool = .search; return }
        if lower.contains("zagruzka") { nativeTool = .upload; return }
        if lower.contains("/ai/") || lower.contains("ai/") || tool.name.contains("ИИ") { nativeTool = .aiUsage; return }

        let path = tool.path.hasPrefix("/") ? tool.path : "/" + tool.path
        guard let url = URL(string: path, relativeTo: DashAPI.base) else {
            app.showToast("Не удалось открыть \(tool.name)")
            return
        }
        toolLink = ToolLink(url: url)
    }

    private func toolIcon(_ name: String?) -> String {
        switch name {
        case "ph-currency-rub": return "rublesign.circle.fill"
        case "ph-drop": return "drop.fill"
        case "ph-chart-line-up": return "chart.line.uptrend.xyaxis"
        case "ph-shopping-cart": return "cart.fill"
        case "ph-book-open-text": return "book.fill"
        case "ph-note-pencil": return "square.and.pencil"
        case "ph-repeat": return "arrow.triangle.2.circlepath"
        case "ph-bank": return "building.columns.fill"
        case "ph-clipboard-text": return "doc.on.clipboard"
        case "ph-upload-simple": return "square.and.arrow.up"
        case "ph-magnifying-glass": return "magnifyingglass"
        case "ph-user": return "person.crop.circle.fill"
        case "ph-lock": return "lock.shield.fill"
        case "ph-hospital": return "cross.case.fill"
        case "ph-car": return "car.fill"
        case "ph-lock-key": return "key.fill"
        case "ph-heartbeat": return "heart.text.square.fill"
        case "ph-list-checks": return "checklist"
        default: return "square.grid.2x2.fill"
        }
    }

    private func toolSoft(_ color: String?) -> Color {
        switch color {
        case "green": return C.greenSoft
        case "cyan": return C.cyanSoft
        case "purple": return C.violetSoft
        case "yellow": return C.yellowSoft
        case "red": return C.redSoft
        case "pink": return C.pink.opacity(0.16)
        default: return C.blueSoft
        }
    }

    private func toolInk(_ color: String?) -> Color {
        switch color {
        case "green": return C.success
        case "cyan": return C.cyan
        case "purple": return C.violet
        case "yellow": return C.warning
        case "red": return C.danger
        case "pink": return C.pink
        case "blue": return C.primary
        case "#a371f7": return C.violet
        case "#f85149": return C.danger
        default: return C.primary
        }
    }

    // MARK: - Дела

    private var tasksSection: some View {
        VStack(spacing: 8) {
            SectionTitle(text: "Мои дела", trailing: activeTasks.isEmpty ? nil : "\(activeTasks.count) активных")

            GlassCard(padding: 6) {
                VStack(spacing: 0) {
                    ForEach(tasks.prefix(6)) { task in
                        taskRow(task)
                    }

                    HStack(spacing: 8) {
                        TextField("", text: $newTask, prompt: Text("Новое дело…").foregroundColor(C.dim))
                            .font(F.body(15))
                            .foregroundStyle(C.text)
                            .onSubmit { addTask() }
                        Button {
                            addTask()
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(C.primary)
                        }
                        .buttonStyle(.plain)
                        .disabled(newTask.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 46)
                }
            }
        }
    }

    private func taskRow(_ task: TaskItem) -> some View {
        HStack(spacing: 10) {
            Button {
                toggle(task)
            } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21))
                    .foregroundStyle(task.isDone ? C.success : C.dim)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                    .font(F.body(15))
                    .foregroundStyle(task.isDone ? C.muted : C.text)
                    .strikethrough(task.isDone)
                    .lineLimit(1)
                if let due = task.dueAt {
                    Text(Format.dateTime(due))
                        .font(F.body(11))
                        .foregroundStyle(C.dim)
                }
            }

            Spacer()

            Button {
                delete(task)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 14))
                    .foregroundStyle(C.dim)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .frame(height: 46)
        .overlay(alignment: .bottom) {
            Rectangle().fill(C.border.opacity(0.5)).frame(height: 0.5).padding(.leading, 40)
        }
    }

    // MARK: - Загрузка

    private func load() async {
        guard !loading else { return }
        loading = true
        do {
            async let incomeTask = app.api.income()
            async let shiftTask = app.api.nextShift()
            async let tasksTask = app.api.tasks()
            async let widgetsTask = app.api.widgets()
            async let notifTask = app.api.notifications()
            async let toolsTask = app.api.tools()

            income = try? await incomeTask
            shift = try? await shiftTask
            tasks = (try? await tasksTask) ?? []
            widgets = try? await widgetsTask
            tools = (try? await toolsTask) ?? []
            if let notif = try? await notifTask {
                unread = notif.unread ?? 0
            }
        }
        loading = false
    }

    private func loadNotifications() async {
        if let response = try? await app.api.notifications() {
            notifications = response.items ?? []
            unread = response.unread ?? 0
        }
    }

    private func addTask() {
        let title = newTask.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        newTask = ""
        Task {
            do {
                try await app.api.addTask(title)
                tasks = try await app.api.tasks()
            } catch { app.report(error) }
        }
    }

    private func toggle(_ task: TaskItem) {
        Task {
            do {
                try await app.api.toggleTask(task.id)
                tasks = try await app.api.tasks()
            } catch { app.report(error) }
        }
    }

    private func delete(_ task: TaskItem) {
        Task {
            do {
                try await app.api.deleteTask(task.id)
                tasks = try await app.api.tasks()
            } catch { app.report(error) }
        }
    }

    // MARK: - Мелочи

    private func levelColor(_ level: String?) -> Color {
        switch level {
        case "bad": return C.danger
        case "warn": return C.warning
        default: return C.success
        }
    }

    private func shortName(_ name: String?) -> String {
        guard let name, !name.isEmpty else { return "—" }
        return name.split(separator: ",").first.map(String.init) ?? name
    }

    private func weatherSymbol(_ code: Int?) -> String {
        guard let code else { return "cloud.sun.fill" }
        switch code {
        case 0: return "sun.max.fill"
        case 1...2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.sun.fill"
        }
    }
}

struct NotificationsView: View {
    @Binding var items: [NotificationItem]
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var app: AppModel

    var body: some View {
        NavigationStack {
            ZStack {
                C.bg.ignoresSafeArea()
                if items.isEmpty {
                    Text("Уведомлений нет")
                        .font(F.body(16))
                        .foregroundStyle(C.muted)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(items) { item in
                                GlassCard(padding: 13) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(item.title)
                                                .font(F.body(15, .semibold))
                                                .foregroundStyle(C.text)
                                            Spacer()
                                            if item.read != true {
                                                Circle().fill(C.primary).frame(width: 8, height: 8)
                                            }
                                        }
                                        if let body = item.body, !body.isEmpty {
                                            Text(body)
                                                .font(F.body(13))
                                                .foregroundStyle(C.muted)
                                                .lineLimit(3)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .navigationTitle("Уведомления")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .preferredColorScheme(app.colorScheme)
    }
}


enum NativeTool: String, Identifiable {
    case subs, credits, income, notes, buffer, shop, avto, communal, plan, stories, search, upload, aiUsage
    var id: String { rawValue }
}

struct ToolLink: Identifiable {
    let id = UUID()
    let url: URL
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.preferredControlTintColor = UIColor(C.primary)
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
