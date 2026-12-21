import Foundation

enum AIMode: String, CaseIterable, Identifiable {
    case real
    case demo

    var id: String { rawValue }

    var title: String {
        switch self {
        case .real:
            return "真实 AI"
        case .demo:
            return "演示模式"
        }
    }

    var systemImage: String {
        switch self {
        case .real:
            return "sparkles"
        case .demo:
            return "play.rectangle.on.rectangle"
        }
    }

    var detail: String {
        switch self {
        case .real:
            return "通过本地 FastAPI 后端调用真实大模型，默认服务地址为 http://127.0.0.1:8000。"
        case .demo:
            return "使用固定的本地样例回答与题库，无需网络，适合课堂演示。"
        }
    }
}
