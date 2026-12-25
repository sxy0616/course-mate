import SwiftUI

/// 全局视觉样式：清爽学术蓝。所有页面共用同一套颜色、圆角与组件，避免各页样式漂移。
enum AppTheme {
    static let accent = Color(red: 0.13, green: 0.40, blue: 0.86)
    static let accentDeep = Color(red: 0.07, green: 0.24, blue: 0.62)
    static let indigo = Color(red: 0.36, green: 0.32, blue: 0.88)
    static let teal = Color(red: 0.09, green: 0.58, blue: 0.55)
    static let amber = Color(red: 0.92, green: 0.55, blue: 0.13)

    static let accentGradient = LinearGradient(
        colors: [
            Color(red: 0.16, green: 0.46, blue: 0.94),
            Color(red: 0.30, green: 0.33, blue: 0.86)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let corner: CGFloat = 18
    static let cardShadow = Color.black.opacity(0.05)
}

// MARK: - 卡片

private struct AppCardModifier: ViewModifier {
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: AppTheme.corner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.corner, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.05))
            )
            .shadow(color: AppTheme.cardShadow, radius: 12, x: 0, y: 6)
    }
}

extension View {
    func appCard(padding: CGFloat = 16) -> some View {
        modifier(AppCardModifier(padding: padding))
    }
}

// MARK: - 图标块

struct IconTile: View {
    let systemName: String
    var tint: Color = AppTheme.accent
    var size: CGFloat = 42
    var filled: Bool = false

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(filled ? Color.white : tint)
            .frame(width: size, height: size)
            .background {
                if filled {
                    RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                        .fill(tint)
                } else {
                    RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                        .fill(tint.opacity(0.12))
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - 标题

struct SectionHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            if let subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - 统计卡

struct StatCard: View {
    let title: String
    let value: String
    let systemImage: String
    var tint: Color = AppTheme.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            IconTile(systemName: systemImage, tint: tint, size: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(padding: 14)
    }
}

// MARK: - 评分环

struct ScoreRing: View {
    let score: Int
    var size: CGFloat = 84
    var lineWidth: CGFloat = 8
    var caption: String = "分"

    private var progress: Double {
        min(max(Double(score) / 100, 0), 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(AppTheme.accent.opacity(0.12), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(progress, 0.02))
                .stroke(
                    AppTheme.accentGradient,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text("\(score)")
                    .font(.system(size: size * 0.3, weight: .bold, design: .rounded))
                Text(caption)
                    .font(.system(size: size * 0.14, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("得分 \(score) 分")
    }
}

// MARK: - 标签

struct TagChip: View {
    let text: String
    var tint: Color = AppTheme.accent
    var systemImage: String?

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
            }
            Text(text)
                .lineLimit(1)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .foregroundStyle(tint)
        .background(tint.opacity(0.12), in: Capsule())
    }
}

// MARK: - 按钮样式

struct FilledActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                AppTheme.accentGradient,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .shadow(color: AppTheme.accent.opacity(0.28), radius: 10, x: 0, y: 6)
            .opacity(isEnabled ? (configuration.isPressed ? 0.86 : 1) : 0.45)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
    }
}

struct OutlineActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var tint: Color = AppTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(tint.opacity(0.35), lineWidth: 1)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
    }
}

// MARK: - 页面背景

struct AppBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(AppTheme.background.ignoresSafeArea())
    }
}

extension View {
    func appBackground() -> some View {
        modifier(AppBackground())
    }
}
