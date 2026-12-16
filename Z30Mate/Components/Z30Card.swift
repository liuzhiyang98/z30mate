// 职责：跨功能通用卡片容器 —— surface 平面面 + 12pt 圆角 + 0 阴影，靠明度台阶分层。
import SwiftUI

struct Z30Card<Content: View>: View {
    private let content: Content
    private let surface: Color

    init(surface: Color = Z30Colors.surface, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.surface = surface
    }

    var body: some View {
        content
            .padding(Z30Spacing.lg)
            .background(surface)
            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.lg, style: .continuous))
    }
}

// 一个数字格：label 13pt 在上、值 24pt 等宽在下；spoken 为 VoiceOver 完整语义。
struct HUDItem {
    let label: String
    let value: String
    let spoken: String

    init(_ label: String, _ value: String, spoken: String? = nil) {
        self.label = label
        self.value = value
        self.spoken = spoken ?? "\(label) \(value)"
    }
}

// 跨功能通用四数字 HUD：列序由调用方给定（速查=光圈/快门/ISO/焦距，相册=快门/光圈/ISO/焦距）。
// 四列等宽固定 x 位置，24pt 等宽数字；超过 XXL 动态字体折为两列，数字最小缩放 0.8。
struct FourNumberHUD: View {
    let items: [HUDItem]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible()), GridItem(.flexible())]
            : Array(repeating: GridItem(.flexible()), count: 4)
    }

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: Z30Spacing.sm) {
            ForEach(items, id: \.label) { item in
                VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                    Text(item.label)
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.muted)
                    Text(item.value)
                        .font(Z30Typography.number)
                        .foregroundStyle(Z30Colors.number)
                        .monospacedDigit()
                        .minimumScaleFactor(0.8)
                        .lineLimit(1)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(item.spoken)
            }
        }
    }
}
