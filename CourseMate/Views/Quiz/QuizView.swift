import SwiftUI
import SwiftData

struct QuizView: View {
    let course: Course

    @Environment(\.modelContext) private var modelContext
    @Environment(AppContainer.self) private var container
    @Query private var materials: [StudyMaterial]
    @State private var viewModel: QuizViewModel?
    @State private var selectedMaterialID: UUID?

    init(course: Course) {
        self.course = course
        let courseID = course.id
        _materials = Query(
            filter: #Predicate<StudyMaterial> { $0.courseID == courseID },
            sort: [SortDescriptor(\StudyMaterial.title)]
        )
    }

    var body: some View {
        Group {
            if let viewModel {
                content(viewModel)
            } else {
                ProgressView("正在准备练习…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .appBackground()
        .navigationTitle("知识点练习")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: materials.count) {
            if viewModel == nil {
                viewModel = QuizViewModel(paths: container.paths, indexer: container.indexer)
            }
            prepareChapters()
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
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 28)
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
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    // MARK: - 章节选择

    private var currentChapter: StudyMaterial? {
        if let selectedMaterialID {
            return materials.first { $0.id == selectedMaterialID }
        }
        return materials.first
    }

    private func topicSection(_ viewModel: QuizViewModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "选择章节", subtitle: "按章出题，题目只依据该章讲义内容")
            if materials.isEmpty {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在准备课程资料…")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .appCard(padding: 14)
            } else {
                chapterChips
                if let chapter = currentChapter {
                    chapterCard(chapter)
                }
            }
        }
    }

    private var chapterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(materials) { chapter in
                    let isSelected = chapter.id == currentChapter?.id
                    Button {
                        selectChapter(chapter)
                    } label: {
                        Text(chapter.title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .background(
                                isSelected
                                    ? AnyShapeStyle(AppTheme.accentGradient)
                                    : AnyShapeStyle(AppTheme.card),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        isSelected ? Color.clear : Color.primary.opacity(0.06)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(chapter.title)\(isSelected ? "，已选择" : "")")
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func chapterCard(_ chapter: StudyMaterial) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconTile(systemName: "doc.richtext.fill", tint: AppTheme.accent, size: 42)
                VStack(alignment: .leading, spacing: 4) {
                    Text(chapter.title)
                        .font(.subheadline.weight(.semibold))
                    Text("共 \(chapter.pageCount) 页 · \(chapter.status == .ready ? "已建立可检索索引" : "索引准备中")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            Divider()

            NavigationLink {
                PDFReaderView(
                    title: chapter.title,
                    fileURL: container.paths.materialFileURL(named: chapter.storedFileName),
                    initialPageCount: chapter.pageCount
                )
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "book")
                    Text("查看本章资料")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppTheme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    AppTheme.accent.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }
            .buttonStyle(.plain)
        }
        .appCard(padding: 14)
    }

    private func selectChapter(_ chapter: StudyMaterial) {
        guard chapter.id != currentChapter?.id else { return }
        selectedMaterialID = chapter.id
        viewModel?.selectChapter(chapter)
    }

    private func prepareChapters() {
        guard !materials.isEmpty else { return }
        if selectedMaterialID == nil {
            selectedMaterialID = (materials.first { $0.title.contains("传输层") } ?? materials.first)?.id
        }
        if let chapter = currentChapter, viewModel?.selectedTopic.materialID != chapter.id {
            viewModel?.selectChapter(chapter)
        }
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
        }
        .buttonStyle(FilledActionButtonStyle())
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

    // MARK: - 题目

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
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                ScoreRing(score: result.score, size: 92, lineWidth: 9)

                VStack(alignment: .leading, spacing: 6) {
                    Label("测验完成", systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                    Text("答对 \(result.correctCount) / \(result.totalQuestions) 题")
                        .font(.headline)

                    if result.incorrectKnowledgePoints.isEmpty {
                        TagChip(text: "本次没有答错知识点", tint: AppTheme.teal, systemImage: "checkmark.circle.fill")
                    } else {
                        Text("需要复习")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(result.incorrectKnowledgePoints, id: \.self) { point in
                                TagChip(text: point, tint: AppTheme.amber, systemImage: "exclamationmark.circle.fill")
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }

            if saved {
                HStack(spacing: 6) {
                    Image(systemName: "externaldrive.fill.badge.checkmark")
                        .font(.caption)
                    Text("测验记录已保存，可在「复习记录」查看薄弱点。")
                        .font(.footnote)
                }
                .foregroundStyle(.secondary)
            }
        }
        .appCard()
    }

    private func questionCard(
        index: Int,
        question: QuizQuestion,
        viewModel: QuizViewModel
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text("第 \(index + 1) 题")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(AppTheme.accent.opacity(0.12), in: Capsule())
                Spacer(minLength: 4)
                TagChip(text: question.knowledgePoint, tint: AppTheme.indigo)
            }

            Text(question.question.markdownAttributed)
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
        .appCard()
    }

    private func optionRow(
        _ option: QuizOption,
        question: QuizQuestion,
        viewModel: QuizViewModel
    ) -> some View {
        let isSelected = viewModel.selectedAnswers[question.id] == option.id
        let isSubmitted = viewModel.hasSubmitted
        let isCorrectOption = option.id == question.correctOptionID

        let accentColor: Color = {
            guard isSubmitted else { return isSelected ? AppTheme.accent : Color.secondary }
            if isCorrectOption { return .green }
            if isSelected { return .red }
            return Color.secondary.opacity(0.6)
        }()
        let backgroundColor: Color = {
            guard isSubmitted else {
                return isSelected ? AppTheme.accent.opacity(0.08) : Color(uiColor: .tertiarySystemGroupedBackground)
            }
            if isCorrectOption { return Color.green.opacity(0.1) }
            if isSelected { return Color.red.opacity(0.1) }
            return Color(uiColor: .tertiarySystemGroupedBackground)
        }()
        let borderColor: Color = {
            guard isSubmitted else { return isSelected ? AppTheme.accent.opacity(0.6) : Color.clear }
            if isCorrectOption { return Color.green.opacity(0.7) }
            if isSelected { return Color.red.opacity(0.7) }
            return Color.clear
        }()
        let accessory: String = {
            guard isSubmitted else { return isSelected ? "checkmark.circle.fill" : "circle" }
            if isCorrectOption { return "checkmark.circle.fill" }
            if isSelected { return "xmark.circle.fill" }
            return "circle"
        }()

        return Button {
            viewModel.selectAnswer(optionID: option.id, for: question)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text(option.id)
                    .font(.caption.weight(.bold))
                    .frame(width: 26, height: 26)
                    .background(accentColor.opacity(0.12), in: Circle())
                    .foregroundStyle(accentColor)
                Text(option.text)
                    .font(.subheadline)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(.primary)
                Image(systemName: accessory)
                    .font(.subheadline)
                    .foregroundStyle(accentColor)
                    .padding(.top, 3)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(backgroundColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1.5)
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

        return VStack(alignment: .leading, spacing: 8) {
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

            VStack(alignment: .leading, spacing: 4) {
                Text("解析")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(question.explanation.markdownAttributed)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color(uiColor: .tertiarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )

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
                .font(.footnote.weight(.semibold))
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
        let speech = "知识点：\(question.knowledgePoint)。题目：\(question.question)。\(resultText)正确答案：\(correctText)。解析：\(question.explanation)"
        return speech.markdownPlainText
    }

    @ViewBuilder
    private func submitArea(_ quiz: GeneratedQuiz, viewModel: QuizViewModel) -> some View {
        if !viewModel.hasSubmitted {
            let remaining = quiz.questions.filter { viewModel.selectedAnswers[$0.id] == nil }.count
            VStack(spacing: 8) {
                Button {
                    viewModel.submit(courseID: course.id, modelContext: modelContext)
                } label: {
                    Label("提交答案", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(FilledActionButtonStyle())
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
            }
            .buttonStyle(OutlineActionButtonStyle())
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
