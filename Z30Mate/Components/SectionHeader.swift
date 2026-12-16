// 职责：跨功能通用区块标题 —— 22pt 标题 + 可选 13pt 次要副信息，统一左沿。
import SwiftUI

struct SectionHeader: View {
    private let title: String
    private let subtitle: String?

    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text(title)
                .font(Z30Typography.title)
                .foregroundStyle(Z30Colors.ink)
            if let subtitle {
                Text(subtitle)
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
