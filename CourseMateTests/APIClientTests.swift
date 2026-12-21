import XCTest
@testable import CourseMate

final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class APIClientTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        super.tearDown()
    }

    private func makeClient() -> APIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: configuration)
        return APIClient(
            baseURL: URL(string: "http://127.0.0.1:8000")!,
            session: session,
            timeout: 1
        )
    }

    private func makeRequest() -> ChatRequest {
        ChatRequest(
            question: "为什么慢启动阶段 cwnd 增长快？",
            context: [
                ChatRequest.ContextItem(
                    chunkID: "chunk-1",
                    materialTitle: "计算机网络示例讲义",
                    pageNumber: 3,
                    text: "慢启动阶段每个 ACK 使 cwnd 增加 1 个 MSS。"
                )
            ],
            history: []
        )
    }

    func testSendChatSuccess() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let data = Data(#"{"answer":"慢启动阶段 cwnd 快速增长。","insufficientEvidence":false}"#.utf8)
            return (response, data)
        }

        let response = try await makeClient().sendChat(makeRequest())

        XCTAssertEqual(response.answer, "慢启动阶段 cwnd 快速增长。")
        XCTAssertFalse(response.insufficientEvidence)
        XCTAssertEqual(capturedRequest?.httpMethod, "POST")
        XCTAssertEqual(capturedRequest?.url?.path, "/api/v1/chat")
        XCTAssertEqual(capturedRequest?.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    func testGenerateQuizSuccess() async throws {
        var capturedRequest: URLRequest?
        MockURLProtocol.requestHandler = { request in
            capturedRequest = request
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let data = Data(
                """
                {
                  "id": "quiz-001",
                  "topic": "TCP Slow Start",
                  "questions": [
                    {
                      "id": "q1",
                      "knowledgePoint": "Slow Start",
                      "question": "慢启动阶段 cwnd 如何增长？",
                      "options": [
                        {"id": "A", "text": "指数增长"},
                        {"id": "B", "text": "线性增长"},
                        {"id": "C", "text": "不变"},
                        {"id": "D", "text": "下降"}
                      ],
                      "correctOptionID": "A",
                      "explanation": "每 RTT 约翻倍。"
                    }
                  ]
                }
                """.utf8
            )
            return (response, data)
        }

        let quizRequest = QuizGenerateRequest(
            topic: "TCP Slow Start",
            questionCount: 3,
            difficulty: "normal",
            context: [
                ChatRequest.ContextItem(
                    chunkID: "chunk-1",
                    materialTitle: "测试讲义",
                    pageNumber: 1,
                    text: "慢启动阶段每 RTT 约翻倍。"
                )
            ]
        )
        let quiz = try await makeClient().generateQuiz(quizRequest)

        XCTAssertEqual(quiz.id, "quiz-001")
        XCTAssertEqual(quiz.topic, "TCP Slow Start")
        XCTAssertEqual(quiz.questions.count, 1)
        XCTAssertEqual(quiz.questions[0].options.count, 4)
        XCTAssertEqual(quiz.questions[0].correctOptionID, "A")
        XCTAssertEqual(capturedRequest?.httpMethod, "POST")
        XCTAssertEqual(capturedRequest?.url?.path, "/api/v1/quizzes/generate")
    }

    func testTimeoutThrowsExplicitTimeoutError() async {
        MockURLProtocol.requestHandler = { _ in
            throw URLError(.timedOut)
        }

        do {
            _ = try await makeClient().sendChat(makeRequest())
            XCTFail("超时应当抛出错误")
        } catch {
            XCTAssertEqual(error as? APIClientError, .timeout)
        }
    }

    func testNon2xxUsesServerErrorMessage() async {
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 502,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let data = Data(
                #"{"error":{"code":"MODEL_UNAVAILABLE","message":"AI 服务暂时不可用，请稍后重试。"}}"#.utf8
            )
            return (response, data)
        }

        do {
            _ = try await makeClient().sendChat(makeRequest())
            XCTFail("非 2xx 响应应当抛出错误")
        } catch {
            XCTAssertEqual(
                error as? APIClientError,
                .httpStatus(statusCode: 502, message: "AI 服务暂时不可用，请稍后重试。")
            )
        }
    }

    func testInvalidJSONThrowsDecodingFailed() async {
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, Data("not-json".utf8))
        }

        do {
            _ = try await makeClient().sendChat(makeRequest())
            XCTFail("无法解析的 JSON 应当抛出错误")
        } catch {
            XCTAssertEqual(error as? APIClientError, .decodingFailed)
        }
    }

    func testConnectionFailureProducesTransportError() async {
        MockURLProtocol.requestHandler = { _ in
            throw URLError(.cannotConnectToHost)
        }

        do {
            _ = try await makeClient().health()
            XCTFail("无法连接时应当抛出错误")
        } catch {
            guard case .transport = error as? APIClientError else {
                return XCTFail("应当为 transport 错误，实际为 \(error)")
            }
        }
    }
}
