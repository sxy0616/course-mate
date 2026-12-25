import Foundation

struct MockAIService: AIService {
    func chat(request: ChatRequest) async throws -> ChatResponse {
        guard !request.context.isEmpty else {
            return ChatResponse(
                answer: "当前课程资料没有提供足够依据。请先导入相关课程资料，或换一个更具体的问题。",
                insufficientEvidence: true
            )
        }

        try? await Task.sleep(nanoseconds: 250_000_000)

        let normalizedQuestion = request.question
            .folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "zh_CN"))
            .lowercased()
        let sourceLabel = sourceSummary(from: request.context)

        let answer: String
        if containsAny(normalizedQuestion, keywords: ["慢启动", "slow start"]) {
            answer = """
            资料内容：
            慢启动阶段，发送方从较小的拥塞窗口开始；每收到一个 ACK，cwnd 增加 1 个 MSS，因此每经过一个 RTT，cwnd 大约翻倍，呈指数增长。这样做的目的是尽快探测网络路径的可用带宽，使发送速率快速逼近网络容量；当 cwnd 达到慢启动阈值 ssthresh 后进入拥塞避免阶段。

            解释性说明：
            可以把它理解为“先用较小的发送额度试探网络，每得到确认就成倍放宽额度”，因此增长快是 ACK 时钟驱动和慢启动目标共同造成的。

            来源：\(sourceLabel)
            """
        } else if containsAny(normalizedQuestion, keywords: ["接收窗口", "rwnd", "流量控制"]) {
            answer = """
            资料内容：
            拥塞窗口 cwnd 由发送方维护，反映网络路径的拥塞程度；接收窗口 rwnd 由接收方在 TCP 首部中通告，反映接收缓冲区的可用空间。发送方实际可用的发送窗口取两者较小值：发送窗口 = min(cwnd, rwnd)。流量控制针对接收方处理能力，拥塞控制针对网络路径承载能力。

            解释性说明：
            cwnd 管的是“网络能不能承受”，rwnd 管的是“接收方来不来得及收”；当 rwnd 为 0 时，发送方暂停发送并通过窗口探测询问接收方是否恢复。

            来源：\(sourceLabel)
            """
        } else if containsAny(normalizedQuestion, keywords: ["快速重传", "超时重传", "快速恢复", "fast retransmit"]) {
            answer = """
            资料内容：
            快速重传由连续收到 3 个重复 ACK 触发，发送方立即重传丢失的报文段，并通常配合快速恢复把 ssthresh 设为当前 cwnd 的一半、cwnd 减半后继续传输；超时重传由 RTO 超时触发，会把 ssthresh 设为 cwnd 的一半、cwnd 重置为 1 个 MSS 并重新进入慢启动。

            解释性说明：
            快速重传不需要等待较长的超时时间，恢复更快；超时重传通常意味着更严重的拥塞或长时间未确认，因此窗口下降更明显。

            来源：\(sourceLabel)
            """
        } else if containsAny(normalizedQuestion, keywords: ["拥塞避免", "congestion avoidance", "ssthresh"]) {
            answer = """
            资料内容：
            当 cwnd 达到或超过慢启动阈值 ssthresh 后进入拥塞避免阶段：每经过一个 RTT，cwnd 大约只增加 1 个 MSS，呈线性增长。TCP 整体遵循加性增大、乘性减小（AIMD）的思路。

            解释性说明：
            拥塞避免并不是窗口不增长，而是从“指数探测”改为“缓慢线性探测”，在吞吐量和避免拥塞之间取得平衡。

            来源：\(sourceLabel)
            """
        } else {
            answer = genericAnswer(from: request.context, sourceLabel: sourceLabel)
        }

        return ChatResponse(answer: answer, insufficientEvidence: false)
    }

    func generateQuiz(request: QuizGenerateRequest) async throws -> GeneratedQuiz {
        guard !request.context.isEmpty else {
            throw QuizGenerationError.insufficientMaterial
        }

        try? await Task.sleep(nanoseconds: 250_000_000)

        let normalizedTopic = request.topic
            .folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "zh_CN"))
            .lowercased()

        let key: String
        let questions: [QuizQuestion]
        if containsAny(normalizedTopic, keywords: ["slow start", "慢启动", "slow-start"]) {
            key = "slow-start"
            questions = slowStartQuestions()
        } else if containsAny(normalizedTopic, keywords: ["congestion avoidance", "拥塞避免"]) {
            key = "congestion-avoidance"
            questions = congestionAvoidanceQuestions()
        } else if containsAny(normalizedTopic, keywords: ["flow control", "流量控制", "接收窗口"]) {
            key = "flow-control"
            questions = flowControlQuestions()
        } else if containsAny(normalizedTopic, keywords: ["第06章", "传输层"]) {
            // 第 06 章「传输层」使用慢启动固定题库，保证离线演示可用。
            key = "slow-start"
            questions = slowStartQuestions()
        } else {
            throw QuizGenerationError.unsupportedTopic
        }

        let count = max(1, min(request.questionCount, questions.count))
        return GeneratedQuiz(
            id: "mock-quiz-\(key)",
            topic: request.topic,
            questions: Array(questions.prefix(count))
        )
    }

    private func makeQuestion(
        id: String,
        knowledgePoint: String,
        question: String,
        options: [(String, String)],
        correctOptionID: String,
        explanation: String
    ) -> QuizQuestion {
        QuizQuestion(
            id: id,
            knowledgePoint: knowledgePoint,
            question: question,
            options: options.map { QuizOption(id: $0.0, text: $0.1) },
            correctOptionID: correctOptionID,
            explanation: explanation
        )
    }

    private func slowStartQuestions() -> [QuizQuestion] {
        [
            makeQuestion(
                id: "mock-slow-start-q1",
                knowledgePoint: "Slow Start",
                question: "TCP 慢启动阶段，每收到一个新 ACK，拥塞窗口 cwnd 通常如何变化？",
                options: [
                    ("A", "增加 1 个 MSS"),
                    ("B", "增加 1/cwnd 个 MSS"),
                    ("C", "立即减半"),
                    ("D", "保持不变")
                ],
                correctOptionID: "A",
                explanation: "资料指出，慢启动阶段每收到一个 ACK，cwnd 增加 1 个 MSS，因此每经过一个 RTT 大约翻倍。"
            ),
            makeQuestion(
                id: "mock-slow-start-q2",
                knowledgePoint: "Slow Start",
                question: "TCP 慢启动阶段拥塞窗口随时间的变化最接近哪种增长方式？",
                options: [
                    ("A", "线性增长"),
                    ("B", "指数增长"),
                    ("C", "保持不变"),
                    ("D", "对数下降")
                ],
                correctOptionID: "B",
                explanation: "慢启动阶段 cwnd 每经过一个 RTT 大约翻倍，因此呈指数增长。"
            ),
            makeQuestion(
                id: "mock-slow-start-q3",
                knowledgePoint: "Slow Start",
                question: "慢启动阶段通常在什么条件下结束并进入拥塞避免？",
                options: [
                    ("A", "cwnd 达到或超过慢启动阈值 ssthresh"),
                    ("B", "收到第一个 ACK"),
                    ("C", "接收窗口 rwnd 变为 0"),
                    ("D", "连接建立完成")
                ],
                correctOptionID: "A",
                explanation: "资料说明，当 cwnd 达到或超过慢启动阈值 ssthresh 时，慢启动结束并进入拥塞避免阶段。"
            )
        ]
    }

    private func congestionAvoidanceQuestions() -> [QuizQuestion] {
        [
            makeQuestion(
                id: "mock-ca-q1",
                knowledgePoint: "Congestion Avoidance",
                question: "TCP 进入拥塞避免阶段后，cwnd 大约呈现哪种变化？",
                options: [
                    ("A", "每经过一个 RTT 增加约 1 个 MSS，呈线性增长"),
                    ("B", "每经过一个 RTT 翻倍"),
                    ("C", "每个 ACK 增加 1 个 MSS，持续指数增长"),
                    ("D", "始终保持不变")
                ],
                correctOptionID: "A",
                explanation: "拥塞避免阶段 cwnd 每经过一个 RTT 大约只增加 1 个 MSS，呈线性增长。"
            ),
            makeQuestion(
                id: "mock-ca-q2",
                knowledgePoint: "Congestion Avoidance",
                question: "拥塞避免阶段每收到一个新 ACK，cwnd 通常增加多少？",
                options: [
                    ("A", "1 个 MSS"),
                    ("B", "1/cwnd 个报文段"),
                    ("C", "cwnd/2 个报文段"),
                    ("D", "2 个 MSS")
                ],
                correctOptionID: "B",
                explanation: "拥塞避免阶段每收到一个新 ACK，cwnd 增加 1/cwnd 个报文段，累计一个 RTT 约增加 1 个 MSS。"
            ),
            makeQuestion(
                id: "mock-ca-q3",
                knowledgePoint: "Congestion Avoidance",
                question: "AIMD 的含义是什么？",
                options: [
                    ("A", "加性增大、乘性减小"),
                    ("B", "乘性增大、加性减小"),
                    ("C", "固定窗口大小"),
                    ("D", "随机调整窗口大小")
                ],
                correctOptionID: "A",
                explanation: "TCP 拥塞控制遵循 AIMD，即加性增大（Additive Increase）、乘性减小（Multiplicative Decrease）。"
            )
        ]
    }

    private func flowControlQuestions() -> [QuizQuestion] {
        [
            makeQuestion(
                id: "mock-flow-q1",
                knowledgePoint: "Flow Control",
                question: "接收窗口 rwnd 是由哪一方通告的？",
                options: [
                    ("A", "发送方根据网络拥塞估算"),
                    ("B", "接收方在 TCP 首部中通告"),
                    ("C", "路由器在转发时修改"),
                    ("D", "由应用层随机指定")
                ],
                correctOptionID: "B",
                explanation: "接收窗口 rwnd 由接收方在 TCP 首部中通告，反映接收缓冲区的可用空间。"
            ),
            makeQuestion(
                id: "mock-flow-q2",
                knowledgePoint: "Flow Control",
                question: "发送方可用的发送窗口通常等于什么？",
                options: [
                    ("A", "cwnd + rwnd"),
                    ("B", "max(cwnd, rwnd)"),
                    ("C", "min(cwnd, rwnd)"),
                    ("D", "固定为 1 个 MSS")
                ],
                correctOptionID: "C",
                explanation: "发送窗口受拥塞窗口和接收窗口共同限制，取两者较小值：min(cwnd, rwnd)。"
            ),
            makeQuestion(
                id: "mock-flow-q3",
                knowledgePoint: "Flow Control",
                question: "当接收方通告 rwnd = 0 时，发送方通常会采取什么措施？",
                options: [
                    ("A", "继续全速发送数据"),
                    ("B", "暂停发送并进行窗口探测"),
                    ("C", "立即断开连接"),
                    ("D", "把 cwnd 设为 0 并退出连接")
                ],
                correctOptionID: "B",
                explanation: "当 rwnd 为 0 时，发送方暂停发送，并通过窗口探测询问接收方缓冲区是否恢复。"
            )
        ]
    }

    private func genericAnswer(from context: [ChatRequest.ContextItem], sourceLabel: String) -> String {
        let excerpts = context.prefix(2).map { chunk -> String in
            let cleaned = chunk.text
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\n", with: " ")
            let limit = 240
            let snippet = cleaned.count > limit ? String(cleaned.prefix(limit)) + "…" : cleaned
            return "《\(chunk.materialTitle)》第 \(chunk.pageNumber) 页：\(snippet)"
        }.joined(separator: "\n")

        return """
        资料内容：
        \(excerpts)

        解释性说明：
        以上是演示模式根据本地检索片段生成的固定样例回答；如需更完整的解释，请结合来源页码阅读原文。

        来源：\(sourceLabel)
        """
    }

    private func sourceSummary(from context: [ChatRequest.ContextItem]) -> String {
        var seen = Set<String>()
        var labels: [String] = []
        for chunk in context {
            let label = "《\(chunk.materialTitle)》第 \(chunk.pageNumber) 页"
            if seen.insert(label).inserted {
                labels.append(label)
            }
            if labels.count >= 3 { break }
        }
        return labels.joined(separator: "、")
    }

    private func containsAny(_ text: String, keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }
}
