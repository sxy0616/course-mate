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
            if messages.isEmpty {
                emptyState
            } else {
                messageList
            }
        }
        .appBackground()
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

    // MARK: - 模式条

    private var modeBanner: some View {
        HStack(spacing: 8) {
            AIModeBadge(mode: container.aiMode)
            Text(modeDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(AppTheme.card)
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var modeDescription: String {
        container.aiMode == .real ? "真实 AI · 请求本地 FastAPI" : "演示模式 · 使用固定样例回答"
    }

    // MARK: - 空状态

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 12) {
                    IconTile(systemName: "bubble.left.and.text.bubble.right.fill", tint: AppTheme.indigo, size: 64)
                    VStack(spacing: 6) {
                        Text("向课程资料提问")
                            .font(.title3.bold())
                        Text("回答只参考本地检索到的 1–3 个资料片段，并标注来源材料与页码。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 24)

                VStack(alignment: .leading, spacing: 10) {
                    Text("可以试着问")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ForEach(suggestedQuestions, id: \.self) { question in
                        Button {
                            sendQuestion(question)
                        } label: {
                            HStack(alignment: .center, spacing: 10) {
                                Text(question)
                                    .font(.subheadline)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "arrow.up.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AppTheme.accent)
                            }
                            .appCard(padding: 13)
                        }
                        .buttonStyle(.plain)
                        .disabled(viewModel?.isSending == true)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    // MARK: - 消息列表

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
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
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(AppTheme.card, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.06)))
                        .id("loading-indicator")
                    }

                    Color.clear
                        .frame(height: 1)
                        .id("bottom-anchor")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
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
                Spacer(minLength: 44)
                Text(message.content)
                    .font(.subheadline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        AppTheme.accentGradient,
                        in: UnevenRoundedRectangle(
                            topLeadingRadius: 18,
                            bottomLeadingRadius: 18,
                            bottomTrailingRadius: 6,
                            topTrailingRadius: 18,
                            style: .continuous
                        )
                    )
                    .foregroundStyle(.white)
                    .textSelection(.enabled)
            }
        } else {
            HStack(alignment: .top, spacing: 10) {
                IconTile(systemName: "sparkles", tint: AppTheme.indigo, size: 32, filled: true)

                VStack(alignment: .leading, spacing: 10) {
                    Text(message.content.markdownAttributed)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)

                    let messageID = message.id.uuidString
                    let isSpeakingThis = container.speechService.isSpeaking(id: messageID)
                    Button {
                        container.speechService.toggleSpeaking(
                            id: messageID,
                            text: message.content.markdownPlainText
                        )
                    } label: {
                        Label(
                            isSpeakingThis ? "停止朗读" : "朗读总结",
                            systemImage: isSpeakingThis ? "stop.circle.fill" : "speaker.wave.2.fill"
                        )
                        .font(.footnote.weight(.semibold))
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
                        VStack(spacing: 6) {
                            ForEach(sources) { source in
                                sourceRow(source)
                            }
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.05))
                )
            }
        }
    }

    private func sourceRow(_ source: ChatSourceReference) -> some View {
        NavigationLink {
            PDFReaderView(
                title: source.materialTitle,
                fileURL: container.paths.materialFileURL(
                    named: "\(source.materialID.uuidString).pdf"
                ),
                initialPageNumber: source.pageNumber
            )
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "doc.text.fill")
                    .font(.caption)
                    .foregroundStyle(AppTheme.accent)
                Text("《\(source.materialTitle)》")
                    .lineLimit(1)
                    .layoutPriority(1)
                Text("第 \(source.pageNumber) 页")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .font(.footnote)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                Color(uiColor: .tertiarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 输入区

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
                .padding(.horizontal, 16)
            }

            if let speechError = container.speechService.errorMessage {
                FeedbackBanner(message: speechError, style: .warning) {
                    container.speechService.clearError()
                }
                .padding(.horizontal, 16)
            }

            HStack(alignment: .bottom, spacing: 10) {
                TextField("输入你的问题…", text: $inputText, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(1...4)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.07))
                    )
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
                            .tint(.white)
                            .frame(width: 40, height: 40)
                            .background(AppTheme.accent.opacity(0.5), in: Circle())
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(
                                canSend ? AnyShapeStyle(AppTheme.accentGradient) : AnyShapeStyle(Color.gray.opacity(0.35)),
                                in: Circle()
                            )
                    }
                }
                .disabled(!canSend)
                .accessibilityLabel("发送")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(.regularMaterial)
        .overlay(alignment: .top) {
            Divider()
        }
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
