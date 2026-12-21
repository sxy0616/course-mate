import SwiftUI

extension AIMode {
    var themeColor: Color {
        self == .real ? Color.accentColor : Color.orange
    }
}

/// 统一的 AI 模式标签，避免首页、答疑、练习与设置页重复实现徽章样式。
struct AIModeBadge: View {
    let mode: AIMode

    var body: some View {
        Label(mode.title, systemImage: mode.systemImage)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(mode.themeColor.opacity(0.15), in: Capsule())
            .foregroundStyle(mode.themeColor)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("当前 AI 模式：\(mode.title)")
    }
}

#Preview {
    HStack {
        AIModeBadge(mode: .demo)
        AIModeBadge(mode: .real)
    }
    .padding()
}
