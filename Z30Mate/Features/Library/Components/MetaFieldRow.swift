// 职责：EXIF 字段行 —— 左 label 13pt muted、右值 16pt ink；有数据源但缺失显示「—」，行间发丝线。
import SwiftUI

struct MetaFieldRow: View {
    private let label: String
    private let value: String?
    private let spoken: String?

    init(label: String, value: String?, spoken: String? = nil) {
        self.label = label
        self.value = value
        self.spoken = spoken
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Z30Spacing.md) {
            Text(label)
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
                .frame(width: 96, alignment: .leading)
            Spacer(minLength: Z30Spacing.sm)
            Text(value ?? "—")
                .font(Z30Typography.headline)
                .foregroundStyle(value == nil ? Z30Colors.muted : Z30Colors.ink)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken ?? "\(label) \(value == nil ? "无数据" : value!)")
    }
}
