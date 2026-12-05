import Foundation

enum DashError: LocalizedError {
    case unauthorized
    case http(Int)
    case server(String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .unauthorized: return "Нужен вход в дашборд"
        case .http(let code): return "Сервер ответил HTTP \(code)"
        case .server(let message): return message
        case .badResponse: return "Сервер ответил не так"
        }
    }
}

/// Клиент дашборда: вход через /core/mobile.php, данные — /core/api.php.
final class DashAPI {
    static let base = URL(string: "https://dash.cherfam.ru")!

    private let session: URLSession
    private let decoder: JSONDecoder

    init() {
        let cfg = URLSessionConfiguration.default
        cfg.httpCookieStorage = HTTPCookieStorage.shared
        cfg.httpCookieAcceptPolicy = .always
        cfg.httpShouldSetCookies = true
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.timeoutIntervalForRequest = 30
        session = URLSession(configuration: cfg)
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        decoder = d
    }

    // MARK: - Вход

    private func url(_ path: String, _ query: [URLQueryItem] = []) -> URL? {
        var components = URLComponents(url: DashAPI.base.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.queryItems = query.isEmpty ? nil : query
        return components?.url
    }

    func login(login: String, password: String) async throws -> DashUser {
        guard let loginURL = url("/core/mobile.php", [URLQueryItem(name: "action", value: "login")]) else {
            throw DashError.badResponse
        }
        var request = URLRequest(url: loginURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["login": login, "password": password])
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            throw DashError.server("Неверный логин или пароль")
        }
        let result = try decoder.decode(MobileUserResponse.self, from: data)
        guard result.ok == true, let user = result.user else {
            throw DashError.server(message(for: result.error))
        }
        return user
    }

    func me() async -> DashUser? {
        guard let meURL = url("/core/mobile.php", [URLQueryItem(name: "action", value: "me")]) else { return nil }
        guard let (data, response) = try? await session.data(from: meURL) else { return nil }
        if let http = response as? HTTPURLResponse, http.statusCode == 401 { return nil }
        return (try? decoder.decode(MobileUserResponse.self, from: data))?.user
    }

    func logout() async {
        guard let logoutURL = url("/core/mobile.php", [URLQueryItem(name: "action", value: "logout")]) else { return }
        var request = URLRequest(url: logoutURL)
        request.httpMethod = "POST"
        _ = try? await session.data(for: request)
        if let cookies = HTTPCookieStorage.shared.cookies {
            for cookie in cookies where cookie.domain.contains("cherfam.ru") {
                HTTPCookieStorage.shared.deleteCookie(cookie)
            }
        }
    }

    // MARK: - API

    func get<T: Decodable>(_ action: String, _ params: [String: String] = [:]) async throws -> T {
        var components = URLComponents(url: DashAPI.base.appendingPathComponent("/core/api.php"), resolvingAgainstBaseURL: false)
        var items = [URLQueryItem(name: "action", value: action)]
        for (key, value) in params { items.append(URLQueryItem(name: key, value: value)) }
        components?.queryItems = items
        guard let url = components?.url else { throw DashError.badResponse }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        return try decode(data: data, response: response)
    }

    func post<T: Decodable>(_ action: String, _ body: [String: Any] = [:]) async throws -> T {
        guard let apiURL = url("/core/api.php", [URLQueryItem(name: "action", value: action)]) else {
            throw DashError.badResponse
        }
        var request = URLRequest(url: apiURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("1", forHTTPHeaderField: "X-Dash")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await session.data(for: request)
        return try decode(data: data, response: response)
    }

    private func decode<T: Decodable>(data: Data, response: URLResponse) throws -> T {
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 || http.statusCode == 403 { throw DashError.unauthorized }
            if http.statusCode >= 400 { throw DashError.http(http.statusCode) }
        }
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = object["error"] as? String, !error.isEmpty {
            throw DashError.server(message(for: error))
        }
        guard let value = try? decoder.decode(T.self, from: data) else { throw DashError.badResponse }
        return value
    }

    // MARK: - Главная

    func widgets() async throws -> Widgets {
        let response: WidgetsResponse = try await get("widgets.get")
        return response.widgets ?? Widgets()
    }

    func income() async throws -> IncomeResponse {
        try await get("income.month")
    }

    func nextShift() async throws -> ShiftResponse {
        try await get("shift.next")
    }

    func tasks() async throws -> [TaskItem] {
        let response: TasksResponse = try await get("tasks.list")
        return response.items ?? []
    }

    func addTask(_ title: String) async throws {
        struct Ack: Codable { var success: Bool? }
        let _: Ack = try await post("tasks.add", ["title": title])
    }

    func toggleTask(_ id: Int) async throws {
        struct Ack: Codable { var success: Bool? }
        let _: Ack = try await post("tasks.toggle", ["id": id])
    }

    func deleteTask(_ id: Int) async throws {
        struct Ack: Codable { var success: Bool? }
        let _: Ack = try await post("tasks.delete", ["id": id])
    }

    func tools() async throws -> [ToolItem] {
        let response: ToolsResponse = try await get("tools.list")
        return response.tools ?? []
    }

    func userInfo() async throws -> DashUser? {
        let response: UserInfoResponse = try await get("user.info")
        return response.user
    }

    func notifications() async throws -> NotificationsResponse {
        try await get("notifications.list")
    }

    func setTheme(_ mode: String) async throws {
        struct Ack: Codable { var success: Bool?; var mode: String? }
        let _: Ack = try await post("user.theme", ["mode": mode])
    }

    /// Данные «График/Доходы» за год (dohod/api.php?year=…).
    func budget(year: Int) async throws -> BudgetYear {
        let (data, response) = try await budgetRequest(year: year)
        return try decode(data: data, response: response)
    }

    /// Сырые данные года — чтобы менять только нужный день и не терять credits/subs.
    func budgetRaw(year: Int) async throws -> [String: Any] {
        let (data, response) = try await budgetRequest(year: year)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 || http.statusCode == 403 { throw DashError.unauthorized }
            if http.statusCode >= 400 { throw DashError.http(http.statusCode) }
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw DashError.badResponse
        }
        return object
    }

    private func budgetRequest(year: Int) async throws -> (Data, URLResponse) {
        var components = URLComponents(url: DashAPI.base.appendingPathComponent("/dohod/api.php"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "year", value: "\(year)")]
        guard let url = components?.url else { throw DashError.badResponse }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return try await session.data(for: request)
    }

    /// Сохранить год бюджета (как это делает веб-модуль «График»).
    func saveBudget(year: Int, payload: [String: Any]) async throws {
        guard let url = URL(string: "/dohod/api.php", relativeTo: DashAPI.base) else { throw DashError.badResponse }
        var body = payload
        body["year"] = year
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 || http.statusCode == 403 { throw DashError.unauthorized }
            if http.statusCode >= 400 { throw DashError.http(http.statusCode) }
        }
        if let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = object["error"] as? String {
            throw DashError.server(error)
        }
    }

    // MARK: - Коммуналка: сырые данные и сохранение

    func communalRaw(year: Int) async throws -> [String: Any] {
        var components = URLComponents(url: DashAPI.base.appendingPathComponent("/kom/api.php"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "year", value: "\(year)")]
        guard let url = components?.url else { throw DashError.badResponse }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 || http.statusCode == 403 { throw DashError.unauthorized }
            if http.statusCode >= 400 { throw DashError.http(http.statusCode) }
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw DashError.badResponse
        }
        return object
    }

    @discardableResult
    func communalSave(year: Int, payload: [String: Any]) async throws -> SimpleAck {
        var body = payload
        body["year"] = year
        return try await modulePost("/kom/api.php", action: "save", body)
    }

    // MARK: - ИИ — использование

    func aiUsage() async throws -> AIUsageResponse {
        try await moduleGet("/ai/api.php")
    }

    /// Сырой ответ ИИ-использования: разбираем без Codable, чтобы не зависеть от имён полей.
    func aiUsageRaw() async throws -> [String: Any] {
        guard let url = moduleURL("/ai/api.php") else { throw DashError.badResponse }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 || http.statusCode == 403 { throw DashError.unauthorized }
            if http.statusCode >= 400 { throw DashError.http(http.statusCode) }
        }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw DashError.badResponse
        }
        if let error = object["error"] as? String, !error.isEmpty {
            throw DashError.server(error)
        }
        return object
    }

    // MARK: - Кредиты (модуль /kredity)

    func creditList() async throws -> CreditsState {
        try await moduleGet("/kredity/api.php", [URLQueryItem(name: "action", value: "list")])
    }

    @discardableResult
    func creditSave(_ credit: [String: Any]) async throws -> CreditsState {
        try await modulePost("/kredity/api.php", action: "save", ["credit": credit])
    }

    // MARK: - Модули (заметки, буфер, покупки, машина, коммуналка, план, истории, поиск, загрузка)

    private func moduleURL(_ path: String, _ query: [URLQueryItem] = []) -> URL? {
        var components = URLComponents(url: DashAPI.base.appendingPathComponent(path), resolvingAgainstBaseURL: false)
        components?.queryItems = query.isEmpty ? nil : query
        return components?.url
    }

    private func moduleGet<T: Decodable>(_ path: String, _ query: [URLQueryItem] = []) async throws -> T {
        guard let url = moduleURL(path, query) else { throw DashError.badResponse }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        return try decode(data: data, response: response)
    }

    private func modulePost<T: Decodable>(_ path: String, action: String, _ body: [String: Any] = [:]) async throws -> T {
        guard let url = moduleURL(path, [URLQueryItem(name: "action", value: action)]) else {
            throw DashError.badResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("1", forHTTPHeaderField: "X-Dash")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await session.data(for: request)
        return try decode(data: data, response: response)
    }

    func notes(q: String = "", tag: String = "") async throws -> NotesResponse {
        var items = [URLQueryItem(name: "action", value: "list")]
        if !q.isEmpty { items.append(URLQueryItem(name: "q", value: q)) }
        if !tag.isEmpty { items.append(URLQueryItem(name: "tag", value: tag)) }
        return try await moduleGet("/zametki/api.php", items)
    }

    @discardableResult
    func noteSave(id: Int?, title: String, body: String, tags: String, pinned: Bool) async throws -> SimpleAck {
        var payload: [String: Any] = ["title": title, "body": body, "tags": tags, "pinned": pinned]
        if let id { payload["id"] = id }
        return try await modulePost("/zametki/api.php", action: "save", payload)
    }

    @discardableResult
    func noteDelete(id: Int) async throws -> SimpleAck {
        try await modulePost("/zametki/api.php", action: "delete", ["id": id])
    }

    @discardableResult
    func notePin(id: Int, pinned: Bool) async throws -> SimpleAck {
        try await modulePost("/zametki/api.php", action: "pin", ["id": id, "pinned": pinned])
    }

    func clips() async throws -> ClipsResponse {
        try await moduleGet("/bufer/api.php", [URLQueryItem(name: "action", value: "list")])
    }

    @discardableResult
    func clipAdd(_ text: String) async throws -> SimpleAck {
        try await modulePost("/bufer/api.php", action: "add", ["text": text])
    }

    @discardableResult
    func clipDelete(id: Int) async throws -> SimpleAck {
        try await modulePost("/bufer/api.php", action: "delete", ["id": id])
    }

    @discardableResult
    func clipClear() async throws -> SimpleAck {
        try await modulePost("/bufer/api.php", action: "clear")
    }

    func shop() async throws -> ShopResponse {
        try await moduleGet("/shop/api.php", [URLQueryItem(name: "action", value: "state")])
    }

    func shopAction(_ action: String, _ body: [String: Any] = [:]) async throws -> ShopResponse {
        try await modulePost("/shop/api.php", action: action, body)
    }

    func avto() async throws -> AvtoResponse {
        try await get("avto.list")
    }

    @discardableResult
    func avtoAdd(kind: String, cost: String, km: String, date: String, note: String) async throws -> SimpleAck {
        try await post("avto.add", ["kind": kind, "cost": cost, "km": km, "d": date, "note": note])
    }

    @discardableResult
    func avtoDelete(id: Int) async throws -> SimpleAck {
        try await post("avto.del", ["id": id])
    }

    func communal(year: Int) async throws -> CommunalResponse {
        try await moduleGet("/kom/api.php", [URLQueryItem(name: "year", value: "\(year)")])
    }

    func plan(month: Int) async throws -> PlanResponse {
        try await moduleGet("/plan/data.php", [URLQueryItem(name: "month", value: "\(month)")])
    }

    func stories(month: Int) async throws -> StoriesResponse {
        try await moduleGet("/istorii/data.php", [URLQueryItem(name: "month", value: "\(month)")])
    }

    func search(q: String) async throws -> SearchResponse {
        try await moduleGet("/poisk/api.php", [URLQueryItem(name: "q", value: q)])
    }

    @discardableResult
    func uploadChunk(id: String, index: Int, chunkSize: Int, data: Data) async throws -> SimpleAck {
        let items = [
            URLQueryItem(name: "action", value: "chunk"),
            URLQueryItem(name: "id", value: id),
            URLQueryItem(name: "index", value: "\(index)"),
            URLQueryItem(name: "cs", value: "\(chunkSize)"),
        ]
        guard let url = moduleURL("/zagruzka/api.php", items) else { throw DashError.badResponse }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("1", forHTTPHeaderField: "X-Dash")
        request.httpBody = data
        let (respData, response) = try await session.data(for: request)
        return try decode(data: respData, response: response)
    }

    @discardableResult
    func uploadFinish(id: String, name: String, size: Int) async throws -> SimpleAck {
        try await modulePost("/zagruzka/api.php", action: "finish", ["id": id, "name": name, "size": size])
    }

    func uploadRecent() async throws -> [SearchFile] {
        struct Recent: Codable { var success: Bool?; var files: [SearchFile]? }
        let response: Recent = try await moduleGet("/zagruzka/api.php", [URLQueryItem(name: "action", value: "recent")])
        return response.files ?? []
    }

    private func message(for code: String?) -> String {
        switch code {
        case "invalid_credentials", "credentials_required": return "Неверный логин или пароль"
        case "unauthorized": return "Нужен вход в дашборд"
        default: return "Ошибка дашборда"
        }
    }
}
