import SwiftUI
import SwiftData

struct TutorChatView: View {
    let course: Course
    let initialQuestion: String?

    @Environment(\.modelContext) private var modelContext
    @Environment(AppContainer.self) private var container
    @Query private var messages: [ChatMessage]

    @State private var viewModel: TutorViewModel?
    @State private var inputText: String
    @FocusState private var isInputFocused: Bool

    private let suggestedQuestions = [
        "为什么 TCP 慢启动阶段的拥塞窗口会快速增长？",
        "拥塞窗口和接收窗口有什么区别？",
        "快速重传与超时重传有什么区别？",
        "这份资料是否解释了 TCP Vegas？"
    ]

    init(course: Course, initialQuestion: String? = nil) {
        self.course = course
        self.initialQuestion = initialQuestion
        _inputText = State(initialValue: initialQuestion ?? "")
        let courseID = course.id
        _messages = Query(
            filter: #Predicate<ChatMessage> { $0.courseID == courseID },
            sort: [SortDescriptor(\ChatMessage.createdAt, order: .forward)]
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            modeBanner
            Divider()
            if messages.isEmpty {
                emptyState
            } else {
                messageList
            }
        }
        .background(Color(.systemGroupedBackground))
        .safeAreaInset(edge: .bottom) {
            composer
        }
        .navigationTitle("AI 答疑")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    QuizView(course: course)
                } label: {
                    Label("生成练习", systemImage: "checklist")
                }
            }
        }
        .task {
            if viewModel == nil {
                viewModel = TutorViewModel(paths: container.paths, indexer: container.indexer)
            }
        }
        .onDisappear {
            container.speechService.stop()
        }
    }

    private var modeBanner: some View {
        HStack(spacing: 8) {
            AIModeBadge(mode: container.aiMode)
            Text(modeDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground))
    }

    private var modeDescription: String {
        container.aiMode == .real ? "真实 AI · 请求本地 FastAPI" : "演示模式 · 使用固定样例回答"
    }

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "bubble.left.and.text.bubble.right")
                    .font(.system(size: 42))
                    .foregroundStyle(Color.accentColor)
                    .padding(.top, 32)
                Text("向课程资料提问")
                    .font(.title3.bold())
                Text("回答只会参考本地检索到的 1–3 个资料片段，并标注来源材料和页码。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 10) {
                    Text("可以试着问：")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                    ForEach(suggestedQuestions, id: \.self) { question in
                        Button {
                            sendQuestion(question)
                        } label: {
                            HStack(alignment: .top, spacing: 8) {
                                Text(question)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 4)
                                Image(systemName: "arrow.up.right")
                                    .font(.caption)
                            }
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.bordered)
                        .disabled(viewModel?.isSending == true)
                    }
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(messages) { message in
                        messageRow(message)
                            .id(message.id)
                    }

                    if let viewModel, viewModel.isSending {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text(viewModel.loadingStage?.title ?? "正在处理…")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.secondarySystemGroupedBackground), in: Capsule())
                        .id("loading-indicator")
                    }

                    Color.clear
                        .frame(height: 1)
                        .id("bottom-anchor")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.count) { _, _ in
                scrollToBottom(proxy)
            }
            .onChange(of: viewModel?.isSending) { _, _ in
                scrollToBottom(proxy)
            }
            .task {
                scrollToBottom(proxy)
            }
        }
    }

    @ViewBuilder
    private func messageRow(_ message: ChatMessage) -> some View {
        if message.chatRole == .user {
            HStack {
                Spacer(minLength: 48)
                Text(message.content)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(.white)
                    .textSelection(.enabled)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.footnote)
                        .foregroundStyle(Color.accentColor)
                        .padding(.top, 4)
                        .accessibilityHidden(true)
                    Text(message.content)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }

                let messageID = message.id.uuidString
                let isSpeakingThis = container.speechService.isSpeaking(id: messageID)
                Button {
                    container.speechService.toggleSpeaking(id: messageID, text: message.content)
                } label: {
                    Label(
                        isSpeakingThis ? "停止朗读" : "朗读总结",
                        systemImage: isSpeakingThis ? "stop.circle.fill" : "speaker.wave.2.fill"
                    )
                    .font(.footnote.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel(isSpeakingThis ? "停止朗读总结" : "朗读总结")

                let sources = message.sources
                if !sources.isEmpty {
                    Divider()
                    Text("资料来源")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(sources) { source in
                        NavigationLink {
                            PDFReaderView(
                                title: source.materialTitle,
                                fileURL: container.paths.materialFileURL(
                                    named: "\(source.materialID.uuidString).pdf"
                                ),
                                initialPageNumber: source.pageNumber
                            )
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "doc.text")
                                Text("《\(source.materialTitle)》 · 第 \(source.pageNumber) 页")
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            .font(.footnote)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private var composer: some View {
        VStack(spacing: 8) {
            if let errorMessage = viewModel?.errorMessage {
                let canRetry = viewModel?.canRetryLastFailedPrompt == true
                FeedbackBanner(
                    message: errorMessage,
                    actionTitle: canRetry ? "重试" : nil,
                    onAction: canRetry ? { retryLastFailedQuestion() } : nil,
                    onDismiss: { viewModel?.errorMessage = nil }
                )
                .padding(.horizontal, 12)
            }

            if let speechError = container.speechService.errorMessage {
                FeedbackBanner(message: speechError, style: .warning) {
                    container.speechService.clearError()
                }
                .padding(.horizontal, 12)
            }

            HStack(alignment: .bottom, spacing: 8) {
                TextField("输入你的问题…", text: $inputText, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                    .focused($isInputFocused)
                    .disabled(viewModel?.isSending == true)
                    .onSubmit {
                        sendQuestion(inputText)
                    }
                    .accessibilityLabel("问题输入框")

                Button {
                    sendQuestion(inputText)
                } label: {
                    if viewModel?.isSending == true {
                        ProgressView()
                            .frame(width: 36, height: 36)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(
                                canSend ? Color.accentColor : Color.gray.opacity(0.4),
                                in: Circle()
                            )
                    }
                }
                .disabled(!canSend)
                .accessibilityLabel("发送")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(.bar)
    }

    private var canSend: Bool {
        viewModel != nil
            && viewModel?.isSending != true
            && !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func sendQuestion(_ rawText: String) {
        guard let viewModel else { return }
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !viewModel.isSending else { return }

        container.speechService.stop()
        container.speechService.clearError()
        inputText = ""
        isInputFocused = false
        let historySnapshot = messages
        let courseID = course.id
        let mode = container.aiMode
        let context = modelContext

        Task {
            await viewModel.send(
                question: trimmed,
                courseID: courseID,
                existingMessages: historySnapshot,
                mode: mode,
                modelContext: context
            )
        }
    }

    private func retryLastFailedQuestion() {
        guard let viewModel, viewModel.canRetryLastFailedPrompt else { return }
        container.speechService.stop()
        container.speechService.clearError()
        let mode = container.aiMode
        let context = modelContext
        Task {
            await viewModel.retryLastFailedPrompt(mode: mode, modelContext: context)
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.2)) {
                proxy.scrollTo("bottom-anchor", anchor: .bottom)
            }
        }
    }
}

#Preview {
    let container = AppContainer.preview()
    let context = container.modelContainer.mainContext
    let course = (try? context.fetch(FetchDescriptor<Course>()).first)
        ?? Course(title: "计算机网络", summary: "示例课程")
    return NavigationStack {
        TutorChatView(course: course)
    }
    .environment(container)
    .modelContainer(container.modelContainer)
}
