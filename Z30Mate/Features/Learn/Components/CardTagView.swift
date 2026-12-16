// 职责：学习卡标签 —— 4pt 圆角小徽标；标签是内容分类，不是功能图标。
import SwiftUI

struct CardTagView: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(Z30Typography.caption)
            .foregroundStyle(Z30Colors.muted)
            .padding(.horizontal, Z30Spacing.sm)
            .padding(.vertical, Z30Spacing.xs)
            .background(Z30Colors.raised)
            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.sm, style: .continuous))
            .accessibilityLabel("标签 \(text)")
    }
}
