import Foundation

struct QuizTopic: Identifiable, Hashable, Sendable {
    let id: String
    let topic: String
    let displayTitle: String
    let knowledgePoint: String
    let searchQuery: String
    let promptQuestion: String
    /// 限定只在该讲义中检索；为空时检索全部资料。
    let materialID: UUID?

    init(
        id: String,
        topic: String,
        displayTitle: String,
        knowledgePoint: String,
        searchQuery: String,
        promptQuestion: String,
        materialID: UUID? = nil
    ) {
        self.id = id
        self.topic = topic
        self.displayTitle = displayTitle
        self.knowledgePoint = knowledgePoint
        self.searchQuery = searchQuery
        self.promptQuestion = promptQuestion
        self.materialID = materialID
    }

    static func chapter(_ chapter: StudyMaterial) -> QuizTopic {
        let title = chapter.title.replacingOccurrences(of: "_", with: " ")
        let knowledgePoint = Self.knowledgePoint(fromChapterTitle: title)
        return QuizTopic(
            id: "chapter-\(chapter.id.uuidString)",
            topic: title,
            displayTitle: title,
            knowledgePoint: knowledgePoint,
            searchQuery: title,
            promptQuestion: "请结合课程资料讲解「\(knowledgePoint)」这一章的核心内容，并说明资料中的依据。",
            materialID: chapter.id
        )
    }

    /// 去掉「第06章」前缀，得到便于统计的知识点名称，例如「传输层」。
    private static func knowledgePoint(fromChapterTitle title: String) -> String {
        let stripped = title.replacingOccurrences(
            of: #"^第\s*\d+\s*章\s*"#,
            with: "",
            options: .regularExpression
        )
        let trimmed = stripped.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? title : trimmed
    }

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
        // 只保留知识点本身，避免“请结合课程资料讲解……”这类填充词稀释检索覆盖率。
        return "请说明\(knowledgePoint)"
    }
}
