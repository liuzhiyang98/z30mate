// 职责：速查组件 —— 规格字段行（左 label 13pt、右值 17pt），供相机规格列表与传感器详情使用。
import SwiftUI

struct SpecRow: View {
    private let label: String
    private let value: String

    init(label: String, value: String) {
        self.label = label
        self.value = value
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text(label)
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
            Text(value)
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.ink)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Z30Spacing.sm)
        .accessibilityElement(children: .combine)
    }
}
