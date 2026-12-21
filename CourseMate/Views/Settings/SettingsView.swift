import SwiftUI

struct SettingsView: View {
    @Environment(AppContainer.self) private var container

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
                        Text("当前模式：\(container.aiMode.title)")
                            .font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(container.aiMode == .real ? Color.accentColor : Color.orange)

                    Text(container.aiMode.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("AI 模式")
                }

                Section("后端服务") {
                    LabeledContent("服务状态", value: "尚未检测")
                    Text("真实 AI 模式会请求本地 FastAPI 后端；请先在 backend/.env 中配置 LLM 参数并启动服务。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("关于") {
                    LabeledContent("App 版本", value: appVersion)
                    LabeledContent("项目", value: "课伴 CourseMate")
                    LabeledContent("开发阶段", value: "Prompt 3 · 检索与 AI 答疑")
                }
            }
            .navigationTitle("设置")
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
