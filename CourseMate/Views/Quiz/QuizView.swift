import SwiftUI
import SwiftData

struct QuizView: View {
    let course: Course

    @Environment(\.modelContext) private var modelContext
    @Environment(AppContainer.self) private var container
    @State private var viewModel: QuizViewModel?

    var body: some View {
        Group {
            if let viewModel {
                content(viewModel)
            } else {
                ProgressView("正在准备练习…")
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("知识点练习")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel == nil {
                viewModel = QuizViewModel(paths: container.paths, indexer: container.indexer)
            }
        }
        .onDisappear {
            container.speechService.stop()
        }
    }

    private func content(_ viewModel: QuizViewModel) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    modeHeader
                    topicSection(viewModel)
                    generateButton(viewModel)
                    if let errorMessage = viewModel.errorMessage {
                        errorBanner(errorMessage, viewModel: viewModel)
                    }
                    if let speechError = container.speechService.errorMessage {
                        FeedbackBanner(message: speechError, style: .warning) {
                            container.speechService.clearError()
                        }
                    }
                    if let quiz = viewModel.generatedQuiz {
                        quizSection(quiz, viewModel: viewModel)
                            .id("quiz-section")
                    }
                }
                .padding()
            }
            .onChange(of: viewModel.generatedQuiz?.id) { _, newValue in
                guard newValue != nil else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("quiz-section", anchor: .top)
                }
            }
        }
    }

    private var modeHeader: some View {
        HStack(spacing: 8) {
            AIModeBadge(mode: container.aiMode)
            Text(container.aiMode == .real ? "真实 AI · 根据本地检索片段出题" : "演示模式 · 使用固定题库")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
    }

    private func topicSection(_ viewModel: QuizViewModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("选择知识点")
                .font(.headline)
            Text("选择后生成 3 道单选题，题目只依据课程资料内容。")
                .font(.footnote)
                .foregroundStyle(.secondary)

            ForEach(QuizTopic.presets) { topic in
                let isSelected = viewModel.selectedTopic.id == topic.id
                Button {
                    viewModel.selectTopic(topic)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(topic.displayTitle)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            Text("知识点：\(topic.knowledgePoint)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        isSelected ? Color.accentColor.opacity(0.1) : Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
                    )
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isLoading)
                .accessibilityLabel("\(topic.displayTitle)\(isSelected ? "，已选择" : "")")
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func generateButton(_ viewModel: QuizViewModel) -> some View {
        Button {
            container.speechService.stop()
            container.speechService.clearError()
            Task {
                await viewModel.generateQuiz(
                    courseID: course.id,
                    mode: container.aiMode,
                    modelContext: modelContext
                )
            }
        } label: {
            HStack(spacing: 8) {
                if viewModel.isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "wand.and.stars")
                }
                Text(viewModel.isLoading ? (viewModel.loadingStage?.title ?? "正在生成…") : "生成 3 道题")
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .disabled(viewModel.isLoading)
    }

    private func errorBanner(_ message: String, viewModel: QuizViewModel) -> some View {
        let canRetry = viewModel.generatedQuiz == nil
        return FeedbackBanner(
            message: message,
            actionTitle: canRetry ? "重试" : nil,
            onAction: canRetry ? { regenerateQuiz(viewModel) } : nil,
            onDismiss: { viewModel.errorMessage = nil }
        )
    }

    private func regenerateQuiz(_ viewModel: QuizViewModel) {
        container.speechService.stop()
        container.speechService.clearError()
        Task {
            await viewModel.generateQuiz(
                courseID: course.id,
                mode: container.aiMode,
                modelContext: modelContext
            )
        }
    }

    @ViewBuilder
    private func quizSection(_ quiz: GeneratedQuiz, viewModel: QuizViewModel) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if viewModel.hasSubmitted, let result = viewModel.gradeResult {
                resultCard(result, saved: viewModel.savedAttemptSuccessfully)
            }

            ForEach(Array(quiz.questions.enumerated()), id: \.element.id) { index, question in
                questionCard(index: index, question: question, viewModel: viewModel)
            }

            submitArea(quiz, viewModel: viewModel)
        }
    }

    private func resultCard(_ result: QuizGradeResult, saved: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("测验完成", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(Color.accentColor)
                Spacer()
                Text("\(result.score) 分")
                    .font(.title.bold())
                    .foregroundStyle(Color.accentColor)
            }

            Text("答对 \(result.correctCount) / \(result.totalQuestions) 题")
                .font(.subheadline.weight(.medium))

            if result.incorrectKnowledgePoints.isEmpty {
                Label("本次没有答错知识点", systemImage: "checkmark.circle")
                    .font(.footnote)
                    .foregroundStyle(.green)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("需要复习")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(result.incorrectKnowledgePoints, id: \.self) { point in
                        Label(point, systemImage: "exclamationmark.circle.fill")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.orange)
                    }
                }
            }

            if saved {
                Text("测验记录已保存，可在「复习记录」查看薄弱点。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func questionCard(
        index: Int,
        question: QuizQuestion,
        viewModel: QuizViewModel
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("第 \(index + 1) 题")
                    .font(.headline)
                Spacer()
                Text(question.knowledgePoint)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
                    .foregroundStyle(Color.accentColor)
            }

            Text(question.question)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 8) {
                ForEach(question.options) { option in
                    optionRow(option, question: question, viewModel: viewModel)
                }
            }

            if viewModel.hasSubmitted,
               let result = viewModel.gradeResult,
               let record = result.records.first(where: { $0.question.id == question.id }) {
                feedbackSection(record, question: question)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func optionRow(
        _ option: QuizOption,
        question: QuizQuestion,
        viewModel: QuizViewModel
    ) -> some View {
        let isSelected = viewModel.selectedAnswers[question.id] == option.id
        let isSubmitted = viewModel.hasSubmitted
        let isCorrectOption = option.id == question.correctOptionID

        let borderColor: Color = {
            guard isSubmitted else { return isSelected ? Color.accentColor : Color.clear }
            if isCorrectOption { return Color.green }
            if isSelected { return Color.red }
            return Color.clear
        }()
        let backgroundColor: Color = {
            guard isSubmitted else { return isSelected ? Color.accentColor.opacity(0.1) : Color.clear }
            if isCorrectOption { return Color.green.opacity(0.1) }
            if isSelected { return Color.red.opacity(0.1) }
            return Color.clear
        }()
        let accessory: String = {
            guard isSubmitted else { return isSelected ? "checkmark.circle.fill" : "circle" }
            if isCorrectOption { return "checkmark.circle.fill" }
            if isSelected { return "xmark.circle.fill" }
            return "circle"
        }()
        let accessoryColor: Color = {
            guard isSubmitted else { return isSelected ? Color.accentColor : Color.secondary }
            if isCorrectOption { return Color.green }
            if isSelected { return Color.red }
            return Color.secondary.opacity(0.5)
        }()

        return Button {
            viewModel.selectAnswer(optionID: option.id, for: question)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text(option.id)
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 24, height: 24)
                    .background(accessoryColor.opacity(0.12), in: Circle())
                    .foregroundStyle(accessoryColor)
                Text(option.text)
                    .font(.subheadline)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(.primary)
                Image(systemName: accessory)
                    .foregroundStyle(accessoryColor)
                    .padding(.top, 2)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(backgroundColor, in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(borderColor, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isSubmitted || viewModel.isLoading)
        .accessibilityLabel("选项 \(option.id)：\(option.text)\(isSubmitted && isCorrectOption ? "，正确答案" : "")")
    }

    private func feedbackSection(_ record: QuizAnswerRecord, question: QuizQuestion) -> some View {
        let correctText = question.options.first(where: { $0.id == question.correctOptionID })?.text ?? ""
        let selectedText = record.selectedOptionID.flatMap { selectedID in
            question.options.first(where: { $0.id == selectedID })?.text
        }

        return VStack(alignment: .leading, spacing: 6) {
            Divider()
            Label(
                record.isCorrect ? "回答正确" : "回答错误",
                systemImage: record.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(record.isCorrect ? Color.green : Color.red)

            if let selected = record.selectedOptionID {
                Text("你的选择：\(selected). \(selectedText ?? "")")
                    .font(.footnote)
            } else {
                Text("你的选择：未作答")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Text("正确答案：\(question.correctOptionID). \(correctText)")
                .font(.footnote.weight(.medium))
            Text("解析：\(question.explanation)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("知识点：\(question.knowledgePoint)")
                .font(.caption)
                .foregroundStyle(.secondary)

            let speechID = "quiz-\(question.id)-\(record.selectedOptionID ?? "none")"
            let isSpeakingThis = container.speechService.isSpeaking(id: speechID)
            Button {
                container.speechService.toggleSpeaking(
                    id: speechID,
                    text: explanationSpeechText(question: question, record: record)
                )
            } label: {
                Label(
                    isSpeakingThis ? "停止朗读" : "朗读解析",
                    systemImage: isSpeakingThis ? "stop.circle.fill" : "speaker.wave.2.fill"
                )
                .font(.footnote.weight(.medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .accessibilityLabel(isSpeakingThis ? "停止朗读解析" : "朗读解析")
        }
    }

    private func explanationSpeechText(question: QuizQuestion, record: QuizAnswerRecord) -> String {
        let correctText = question.options.first(where: { $0.id == question.correctOptionID })?.text ?? ""
        let selectedText = record.selectedOptionID.flatMap { selectedID in
            question.options.first(where: { $0.id == selectedID })?.text
        }
        let resultText = record.isCorrect
            ? "回答正确。"
            : "回答错误。你的选择是：\(selectedText ?? "未作答")。"
        return "知识点：\(question.knowledgePoint)。题目：\(question.question)。\(resultText)正确答案：\(correctText)。解析：\(question.explanation)"
    }

    @ViewBuilder
    private func submitArea(_ quiz: GeneratedQuiz, viewModel: QuizViewModel) -> some View {
        if !viewModel.hasSubmitted {
            let remaining = quiz.questions.filter { viewModel.selectedAnswers[$0.id] == nil }.count
            VStack(spacing: 8) {
                Button {
                    viewModel.submit(courseID: course.id, modelContext: modelContext)
                } label: {
                    Label("提交答案", systemImage: "checkmark.circle")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!viewModel.isAllAnswered)

                if remaining > 0 {
                    Text("还有 \(remaining) 题未作答")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        } else {
            Button {
                container.speechService.stop()
                container.speechService.clearError()
                viewModel.resetQuiz()
            } label: {
                Label("再练一次", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.bordered)
        }
    }
}

#Preview {
    let container = AppContainer.preview()
    let context = container.modelContainer.mainContext
    let course = (try? context.fetch(FetchDescriptor<Course>()).first)
        ?? Course(title: "计算机网络", summary: "示例课程")
    return NavigationStack {
        QuizView(course: course)
    }
    .environment(container)
    .modelContainer(container.modelContainer)
}
