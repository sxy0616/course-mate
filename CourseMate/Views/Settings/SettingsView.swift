import SwiftUI
import SwiftData

struct SettingsView: View {
    private enum BackendCheckState: Equatable {
        case idle
        case checking
        case reachable(providerConfigured: Bool)
        case failed(String)

        var title: String {
            switch self {
            case .idle:
                return "尚未检测"
            case .checking:
                return "正在检测…"
            case .reachable(let providerConfigured):
                return providerConfigured ? "可连接 · 模型参数已配置" : "可连接 · 未配置 LLM 参数"
            case .failed(let message):
                return message
            }
        }

        var color: Color {
            switch self {
            case .idle, .checking:
                return .secondary
            case .reachable(let providerConfigured):
                return providerConfigured ? .green : .orange
            case .failed:
                return .orange
            }
        }
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(AppContainer.self) private var container
    @State private var backendState: BackendCheckState = .idle
    @State private var showClearConfirmation = false
    @State private var clearFeedbackMessage: String?
    @State private var clearFeedbackFailed = false

    var body: some View {
        @Bindable var container = container

        NavigationStack {
            Form {
                Section {
                    Picker("AI 模式", selection: $container.aiMode) {
                        ForEach(AIMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.systemImage)
                                .tag(mode)
                        }
                    }
                    .pickerStyle(.inline)

                    HStack(spacing: 8) {
                        Image(systemName: container.aiMode.systemImage)
                            .accessibilityHidden(true)
                        Text("当前模式：\(container.aiMode.title)")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(container.aiMode == .real ? Color.accentColor : Color.orange)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("当前 AI 模式：\(container.aiMode.title)")

                    Text(container.aiMode.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("AI 模式")
                }

                Section("后端服务") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("服务状态")
                                .font(.subheadline)
                            Text(backendState.title)
                                .font(.footnote)
                                .foregroundStyle(backendState.color)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        if backendState == .checking {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Button("重新检测") {
                                Task { await checkBackend() }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }

                    Text("真实 AI 模式会请求本地 FastAPI 后端；请先在 backend/.env 中配置 LLM 参数并启动服务。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button(role: .destructive) {
                        showClearConfirmation = true
                    } label: {
                        Label("清除本地学习记录", systemImage: "trash")
                    }

                    if let clearFeedbackMessage {
                        FeedbackBanner(
                            message: clearFeedbackMessage,
                            style: clearFeedbackFailed ? .error : .success
                        ) {
                            self.clearFeedbackMessage = nil
                        }
                    }

                    Text("仅清除对话消息与测验记录；课程资料、PDF 文件和 AI 模式设置不会被删除。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("本地数据")
                }

                Section("关于") {
                    LabeledContent("App 版本", value: appVersion)
                    LabeledContent("项目", value: "课伴 CourseMate")
                    LabeledContent("开发阶段", value: "Prompt 6 · 持久化、异常处理与完整回归")
                }
            }
            .navigationTitle("设置")
            .task {
                await checkBackend()
            }
            .alert("清除本地学习记录？", isPresented: $showClearConfirmation) {
                Button("取消", role: .cancel) {}
                Button("确认清除", role: .destructive) {
                    clearStudyRecords()
                }
            } message: {
                Text("将删除本机保存的对话消息和测验记录，课程资料与 AI 模式设置不受影响。此操作不可撤销。")
            }
        }
    }

    private func checkBackend() async {
        backendState = .checking
        do {
            let health = try await APIClient().health()
            backendState = .reachable(providerConfigured: health.providerConfigured)
        } catch {
            backendState = .failed(error.localizedDescription)
        }
    }

    private func clearStudyRecords() {
        container.speechService.stop()
        container.speechService.clearError()
        do {
            let chats = try modelContext.fetch(FetchDescriptor<ChatMessage>())
            for chat in chats {
                modelContext.delete(chat)
            }
            let attempts = try modelContext.fetch(FetchDescriptor<QuizAttempt>())
            for attempt in attempts {
                modelContext.delete(attempt)
            }
            try modelContext.save()
            clearFeedbackFailed = false
            clearFeedbackMessage = "已清除对话消息与测验记录。"
        } catch {
            clearFeedbackFailed = true
            clearFeedbackMessage = "清除学习记录失败：\(error.localizedDescription)"
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

#Preview {
    let container = AppContainer.preview()
    SettingsView()
        .environment(container)
        .modelContainer(container.modelContainer)
}
