import Foundation

struct QuizTopic: Identifiable, Hashable, Sendable {
    let id: String
    let topic: String
    let displayTitle: String
    let knowledgePoint: String
    let searchQuery: String
    let promptQuestion: String

    static let presets: [QuizTopic] = [
        QuizTopic(
            id: "slow-start",
            topic: "TCP Slow Start",
            displayTitle: "TCP 慢启动（Slow Start）",
            knowledgePoint: "Slow Start",
            searchQuery: "TCP 慢启动 Slow Start 拥塞窗口 cwnd",
            promptQuestion: "请结合课程资料讲解 TCP 慢启动阶段，为什么拥塞窗口会快速增长？"
        ),
        QuizTopic(
            id: "congestion-avoidance",
            topic: "Congestion Avoidance",
            displayTitle: "拥塞避免（Congestion Avoidance）",
            knowledgePoint: "Congestion Avoidance",
            searchQuery: "拥塞避免 Congestion Avoidance cwnd ssthresh",
            promptQuestion: "请结合课程资料讲解 TCP 拥塞避免阶段的窗口增长规则。"
        ),
        QuizTopic(
            id: "flow-control",
            topic: "Flow Control",
            displayTitle: "流量控制（Flow Control）",
            knowledgePoint: "Flow Control",
            searchQuery: "流量控制 接收窗口 rwnd Flow Control 发送窗口",
            promptQuestion: "请结合课程资料说明流量控制中接收窗口 rwnd 的作用，以及它和拥塞窗口的区别。"
        )
    ]

    static func promptQuestion(for knowledgePoint: String) -> String {
        if let preset = presets.first(where: {
            $0.knowledgePoint.caseInsensitiveCompare(knowledgePoint) == .orderedSame
        }) {
            return preset.promptQuestion
        }
        return "请结合课程资料讲解「\(knowledgePoint)」这个知识点，并说明资料中的依据。"
    }
}
