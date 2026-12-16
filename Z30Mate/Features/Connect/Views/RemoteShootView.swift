// 职责：遥控拍照视图（挂辅助 Tab）—— 按快门 + 结果回显；无 LiveView，UI 明写限制。
// 纪律：[未真机验证]、无实时取景、0 重试，三项必须可见；图标只用 IconSet 的 SF Symbols。
import SwiftUI

struct RemoteShootView: View {
    @Bindable var viewModel: RemoteShootViewModel

    var body: some View {
        Z30Card(surface: Z30Colors.surface) {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("遥控拍照", subtitle: "0x9207 · 按快门 + 拍后查看")
                unverifiedNote

                Button {
                    Task { await viewModel.triggerCapture() }
                } label: {
                    HStack(spacing: Z30Spacing.sm) {
                        Image(systemName: IconSet.photoAccess)
                            .accessibilityHidden(true)
                        Text(viewModel.isShooting ? "触发中…" : "按快门")
                    }
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.onAccent)
                    .frame(height: 44)
                    .frame(maxWidth: .infinity)
                    .background(Z30Colors.accent)
                    .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isShooting)
                .accessibilityLabel("按快门触发拍摄")

                if let result = viewModel.lastResult {
                    resultBanner(result)
                }
                if let error = viewModel.lastError {
                    ErrorStateView(message: error)
                        .frame(maxHeight: 180)
                }
            }
        }
    }

    private var unverifiedNote: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text("[未真机验证] 0x9207 触发来自公开调研，Z30 未跑过；失败是预期可能结果。")
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.warning)
            Text("无实时取景：本功能只做「按快门 + 看结果」，拍后请到相册或机身查看。写操作 0 次重试。")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
        }
    }

    private func resultBanner(_ text: String) -> some View {
        HStack(alignment: .top, spacing: Z30Spacing.sm) {
            Image(systemName: IconSet.info)
                .foregroundStyle(Z30Colors.success)
                .accessibilityHidden(true)
            Text(text)
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.ink)
        }
        .padding(Z30Spacing.md)
        .background(Z30Colors.raised)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
    }
}
