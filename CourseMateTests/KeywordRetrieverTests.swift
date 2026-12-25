import XCTest
@testable import CourseMate

final class KeywordRetrieverTests: XCTestCase {
    private let materialID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!

    private func makeChunk(id: String, pageNumber: Int, content: String, title: String = "测试讲义") -> TextChunk {
        TextChunk(
            id: id,
            materialID: materialID,
            materialTitle: title,
            pageNumber: pageNumber,
            content: content
        )
    }

    private func sampleChunks() -> [TextChunk] {
        [
            makeChunk(
                id: "p1",
                pageNumber: 1,
                content: "第 1 章 TCP 拥塞控制概述。TCP 通过拥塞窗口 cwnd 控制发送速率。"
            ),
            makeChunk(
                id: "p2",
                pageNumber: 2,
                content: "第 2 章 慢启动 Slow Start。TCP 慢启动阶段拥塞窗口快速增长，每个 ACK 使 cwnd 增加 1 个 MSS，每经过一个 RTT 大约翻倍。"
            ),
            makeChunk(
                id: "p3",
                pageNumber: 3,
                content: "第 3 章 流量控制与接收窗口。接收窗口 rwnd 限制发送窗口；发送窗口受拥塞窗口 cwnd 与接收窗口 rwnd 共同限制，取 min(cwnd, rwnd)。"
            ),
            makeChunk(
                id: "p4",
                pageNumber: 4,
                content: "第 4 章 拥塞避免。cwnd 达到 ssthresh 后每个 RTT 大约只增加 1 个 MSS，呈线性增长。"
            ),
            makeChunk(
                id: "p5",
                pageNumber: 5,
                content: "第 5 章 快速重传与快速恢复。收到 3 个重复 ACK 触发快速重传；超时重传则需要等待 RTO 超时并重新慢启动。"
            )
        ]
    }

    func testRelevantQuestionHitsCorrectPageForSlowStart() {
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(
            query: "为什么 TCP 慢启动阶段的拥塞窗口会快速增长？",
            from: sampleChunks()
        )

        XCTAssertFalse(results.isEmpty)
        XCTAssertLessThanOrEqual(results.count, 3)
        XCTAssertEqual(results.first?.pageNumber, 2)
        XCTAssertTrue(results.first?.content.contains("翻倍") ?? false)
    }

    func testRelevantQuestionHitsCorrectPageForWindowDifference() {
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(
            query: "拥塞窗口和接收窗口有什么区别？",
            from: sampleChunks()
        )

        XCTAssertFalse(results.isEmpty)
        XCTAssertEqual(results.first?.pageNumber, 3)
        XCTAssertEqual(results.first?.materialTitle, "测试讲义")
        XCTAssertEqual(results.first?.materialID, materialID)
    }

    func testRelevantQuestionHitsCorrectPageForRetransmission() {
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(
            query: "快速重传与超时重传有什么区别？",
            from: sampleChunks()
        )

        XCTAssertEqual(results.first?.pageNumber, 5)
    }

    func testUnrelatedQuestionReturnsNoResults() {
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(query: "今天天气怎么样？", from: sampleChunks())

        XCTAssertTrue(results.isEmpty)
    }

    func testQuestionAboutMissingTopicDoesNotReturnPartialTcpMatches() {
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(
            query: "这份资料是否解释了 TCP Vegas？",
            from: sampleChunks()
        )

        XCTAssertTrue(results.isEmpty)
    }

    func testQuestionWithOnlyStopWordsReturnsNoResults() {
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(query: "请问是什么？", from: sampleChunks())

        XCTAssertTrue(results.isEmpty)
    }

    func testParaphrasedChineseWordingStillMatches() {
        let chunks = [
            makeChunk(
                id: "ch06-p24",
                pageNumber: 24,
                content: "TCP 慢启动阶段 cwnd 随时间指数增长。每收到 1 个新 ACK，窗口大小就 +1 MSS，目标是为了快速爬升 cwnd。"
            )
        ]
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(
            query: "为什么 TCP 慢启动阶段的拥塞窗口会快速增长？",
            from: chunks
        )

        XCTAssertEqual(results.first?.pageNumber, 24)
    }

    func testEnglishAbbreviationAndCaseWhitespaceNormalization() {
        let chunks = [
            makeChunk(id: "p1", pageNumber: 1, content: "Slow\nStart increases  cwnd each RTT."),
            makeChunk(id: "p2", pageNumber: 2, content: "Flow control uses the receive window rwnd.")
        ]
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(query: "  SLOW   START  ", from: chunks)

        XCTAssertFalse(results.isEmpty)
        XCTAssertEqual(results.first?.pageNumber, 1)
    }

    func testExactEnglishPhraseRanksAboveSeparatedWords() {
        let chunks = [
            makeChunk(id: "phrase", pageNumber: 1, content: "Slow Start doubles cwnd every RTT."),
            makeChunk(
                id: "separate",
                pageNumber: 2,
                content: "The word slow appears first, and the word start appears much later in this paragraph."
            )
        ]
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(query: "What is Slow Start?", from: chunks)

        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results.first?.pageNumber, 1)
        XCTAssertGreaterThan(results[0].score, results[1].score)
    }

    func testReturnsAtMostThreeResultsSortedByScoreDescending() {
        let chunks = (1...5).map { page in
            makeChunk(
                id: "p\(page)",
                pageNumber: page,
                content: String(repeating: "TCP congestion control cwnd. ", count: page)
            )
        }
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(query: "TCP congestion control", from: chunks)

        XCTAssertEqual(results.count, 3)
        XCTAssertEqual(results.map(\.score), results.map(\.score).sorted(by: >))
    }

    func testEmptyCorpusReturnsNoResults() {
        let retriever = KeywordRetriever()

        XCTAssertTrue(retriever.retrieve(query: "慢启动", from: []).isEmpty)
    }

    func testFocusedWeakPointPromptHitsTargetPage() {
        let chunks = [
            makeChunk(
                id: "phy-2",
                pageNumber: 2,
                content: "PHY Layer · 物理层。物理层负责在传输介质上传输比特流，并处理比特差错。"
            ),
            makeChunk(
                id: "phy-3",
                pageNumber: 3,
                content: "信道带宽与数据速率，调制类型与 BPSK、QAM。"
            )
        ]
        let retriever = KeywordRetriever()

        let results = retriever.retrieve(
            query: QuizTopic.promptQuestion(for: "物理层与比特差错"),
            from: chunks
        )

        XCTAssertEqual(results.first?.pageNumber, 2)
    }
}
