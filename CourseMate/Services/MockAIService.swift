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
