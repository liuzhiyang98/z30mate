// 职责：导出区两个动作 —— 一键出片（主，实心强调）与手动导出（次，描边），
// 从 PhotoEditorView 拆出以满足单文件 ≤300 行；按钮文案保持具体、不夸大能力。
import SwiftUI

struct ExportActions: View {
    let isBusy: Bool
    let onExport: () -> Void
    let onOneTap: () -> Void

    var body: some View {
        VStack(spacing: Z30Spacing.sm) {
            button(
                title: isBusy ? "正在生成副本…" : "一键出片",
                symbol: IconSet.oneTap,
                isPrimary: true,
                action: onOneTap
            )
            button(
                title: "手动导出 JPEG 副本",
                symbol: IconSet.editExport,
                isPrimary: false,
                action: onExport
            )
        }
    }

    private func button(
        title: String,
        symbol: String,
        isPrimary: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Z30Spacing.sm) {
                Image(systemName: symbol)
                    .accessibilityHidden(true)
                Text(title)
            }
            .font(Z30Typography.headline)
            .foregroundStyle(isPrimary ? Z30Colors.onAccent : Z30Colors.ink)
            .frame(height: 44)
            .frame(maxWidth: .infinity)
            .background(isPrimary ? Z30Colors.accent : Z30Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
            .overlay {
                if !isPrimary {
                    RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous)
                        .stroke(Z30Colors.borderStrong, lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .accessibilityLabel(title)
    }
}
