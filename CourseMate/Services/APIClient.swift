import Foundation

enum APIClientError: Error, LocalizedError, Equatable {
    case invalidURL
    case encodingFailed
    case timeout
    case transport(String)
    case invalidResponse
    case httpStatus(statusCode: Int, message: String?)
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "AI 服务地址无效。"
        case .encodingFailed:
            return "无法构造请求内容。"
        case .timeout:
            return "请求超时，请检查后端服务或网络连接后重试。"
        case .transport(let detail):
            return detail.isEmpty ? "网络请求失败，请确认本地后端已启动。" : "网络请求失败：\(detail)"
        case .invalidResponse:
            return "AI 服务返回了无效的响应。"
        case .httpStatus(let statusCode, let message):
            if let message, !message.isEmpty {
                return message
            }
            return "AI 服务返回错误（HTTP \(statusCode)），请稍后重试。"
        case .decodingFailed:
            return "无法解析 AI 服务返回的数据。"
        }
    }
}

struct APIClient: Sendable {
    let baseURL: URL
    let session: URLSession
    let timeout: TimeInterval

    static let defaultBaseURL = URL(string: "http://127.0.0.1:8000")!

    init(
        baseURL: URL = APIClient.defaultBaseURL,
        session: URLSession? = nil,
        timeout: TimeInterval = 30
    ) {
        self.baseURL = baseURL
        self.timeout = timeout
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.default
            configuration.timeoutIntervalForRequest = timeout
            configuration.timeoutIntervalForResource = timeout
            configuration.waitsForConnectivity = false
            self.session = URLSession(configuration: configuration)
        }
    }

    func health() async throws -> HealthResponse {
        try await get("/health", as: HealthResponse.self)
    }

    func sendChat(_ request: ChatRequest) async throws -> ChatResponse {
        try await post("/api/v1/chat", body: request, as: ChatResponse.self)
    }

    func generateQuiz(_ request: QuizGenerateRequest) async throws -> GeneratedQuiz {
        try await post("/api/v1/quizzes/generate", body: request, as: GeneratedQuiz.self)
    }

    private func get<Response: Decodable>(_ path: String, as type: Response.Type) async throws -> Response {
        guard let url = makeURL(path) else { throw APIClientError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return try await perform(request)
    }

    private func post<Body: Encodable, Response: Decodable>(
        _ path: String,
        body: Body,
        as type: Response.Type
    ) async throws -> Response {
        guard let url = makeURL(path) else { throw APIClientError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            throw APIClientError.encodingFailed
        }
        return try await perform(request)
    }

    private func perform<Response: Decodable>(_ request: URLRequest) async throws -> Response {
        let data: Data
        let urlResponse: URLResponse
        do {
            (data, urlResponse) = try await session.data(for: request)
        } catch let error as URLError {
            switch error.code {
            case .timedOut:
                throw APIClientError.timeout
            case .cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .notConnectedToInternet:
                throw APIClientError.transport("无法连接到本地后端服务，请确认 FastAPI 已启动")
            default:
                throw APIClientError.transport(error.localizedDescription)
            }
        } catch {
            throw APIClientError.transport(error.localizedDescription)
        }

        guard let httpResponse = urlResponse as? HTTPURLResponse else {
            throw APIClientError.invalidResponse
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data)
            let message = envelope?.error.message.trimmingCharacters(in: .whitespacesAndNewlines)
            throw APIClientError.httpStatus(
                statusCode: httpResponse.statusCode,
                message: (message?.isEmpty == false) ? message : nil
            )
        }

        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw APIClientError.decodingFailed
        }
    }

    private func makeURL(_ path: String) -> URL? {
        var base = baseURL.absoluteString
        while base.hasSuffix("/") {
            base.removeLast()
        }
        let suffix = path.hasPrefix("/") ? path : "/" + path
        return URL(string: base + suffix)
    }
}
