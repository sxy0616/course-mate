import Foundation

extension String {
    /// 将模型返回的 Markdown 行内标记（如 **加粗**、`code`）渲染为富文本，
    /// 避免 SwiftUI 的 Text 直接显示原始星号。
    var markdownAttributed: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        return (try? AttributedString(markdown: self, options: options)) ?? AttributedString(self)
    }

    /// 去除 Markdown 标记后的纯文本，用于语音朗读等场景。
    var markdownPlainText: String {
        String(markdownAttributed.characters)
    }
}
