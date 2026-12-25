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
                return providerConfigured ? AppTheme.teal : AppTheme.amber
            case .failed:
                return AppTheme.amber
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
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    modeSection(container)
                    backendSection
                    dataSection
                    aboutSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .appBackground()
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

    // MARK: - AI 模式

    private func modeSection(_ container: AppContainer) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "AI 模式", subtitle: "课堂演示建议使用演示模式，无需网络")
            ForEach(AIMode.allCases) { mode in
                modeCard(mode, selected: container.aiMode == mode) {
                    container.aiMode = mode
                }
            }

            HStack(spacing: 8) {
                Image(systemName: container.aiMode.systemImage)
                    .font(.caption.weight(.semibold))
                Text("当前模式：\(container.aiMode.title)")
                    .font(.footnote.weight(.semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(container.aiMode.themeColor)
            .padding(.horizontal, 4)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("当前 AI 模式：\(container.aiMode.title)")
        }
    }

    private func modeCard(_ mode: AIMode, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                IconTile(systemName: mode.systemImage, tint: mode.themeColor, size: 40)
                VStack(alignment: .leading, spacing: 4) {
                    Text(mode.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(mode.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? mode.themeColor : Color.secondary.opacity(0.4))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                selected ? mode.themeColor.opacity(0.08) : AppTheme.card,
                in: RoundedRectangle(cornerRadius: AppTheme.corner, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.corner, style: .continuous)
                    .strokeBorder(selected ? mode.themeColor.opacity(0.55) : Color.primary.opacity(0.05), lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(mode.title)\(selected ? "，已选择" : "")")
    }

    // MARK: - 后端服务

    private var backendSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "后端服务", subtitle: "真实 AI 模式会请求本地 FastAPI")
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(backendState.color)
                        .frame(width: 8, height: 8)
                    Text("服务状态")
                        .font(.subheadline.weight(.medium))
                    Spacer(minLength: 8)
                    if backendState == .checking {
                        ProgressView()
                            .controlSize(.small)
                    }
                }

                Text(backendState.title)
                    .font(.footnote)
                    .foregroundStyle(backendState.color)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    Task { await checkBackend() }
                } label: {
                    Label("重新检测", systemImage: "arrow.clockwise")
                }
                .buttonStyle(OutlineActionButtonStyle(tint: AppTheme.accent))
                .disabled(backendState == .checking)

                Text("请在 backend/.env 中配置 LLM 参数并启动服务后再使用真实 AI 模式。")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .appCard()
        }
    }

    // MARK: - 本地数据

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "本地数据", subtitle: "仅清除对话与测验记录，资料与设置保留")
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    showClearConfirmation = true
                } label: {
                    HStack(spacing: 10) {
                        IconTile(systemName: "trash.fill", tint: .red, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("清除本地学习记录")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.red)
                            Text("删除本机对话消息与测验记录")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)

                if let clearFeedbackMessage {
                    FeedbackBanner(
                        message: clearFeedbackMessage,
                        style: clearFeedbackFailed ? .error : .success
                    ) {
                        self.clearFeedbackMessage = nil
                    }
                }
            }
            .appCard()
        }
    }

    // MARK: - 关于

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "关于")
            VStack(spacing: 0) {
                aboutRow(title: "App 版本", value: appVersion)
                Divider().padding(.vertical, 10)
                aboutRow(title: "项目", value: "课伴 CourseMate")
                Divider().padding(.vertical, 10)
                aboutRow(title: "开发阶段", value: "Prompt 6 · 持久化与异常处理")
            }
            .appCard()
        }
    }

    private func aboutRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.trailing)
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
