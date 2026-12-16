// 职责：连接管理视图（挂现有辅助 Tab 顶部）—— 三态 + 未验证警示条 + 失败原因，不新增 Tab。
// 纪律：连接/参数直连 [未真机验证]；失败原样显示并给降级动作，不静默重试。
import SwiftUI

struct CameraConnectionView: View {
    @Bindable var viewModel: CameraConnectionViewModel

    var body: some View {
        Z30Card(surface: Z30Colors.surface) {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("相机连接", subtitle: "Wi-Fi 直连 · 未真机验证")
                unverifiedWarning

                HStack(spacing: Z30Spacing.sm) {
                    Image(systemName: statusIcon)
                        .foregroundStyle(statusColor)
                        .accessibilityHidden(true)
                    Text(viewModel.statusText)
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.ink)
                }

                TextField("相机热点 SSID（形如 Z30_xxxx）", text: $viewModel.ssidInput)
                    .textFieldStyle(.roundedBorder)
                    .font(Z30Typography.body)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .frame(minHeight: 44)
                    .accessibilityLabel("相机热点 SSID")

                HStack(spacing: Z30Spacing.sm) {
                    Button {
                        Task { await viewModel.connect() }
                    } label: {
                        Text(viewModel.isBusy ? "连接中…" : "连接")
                            .font(Z30Typography.headline)
                            .foregroundStyle(Z30Colors.onAccent)
                            .frame(height: 44)
                            .frame(maxWidth: .infinity)
                            .background(Z30Colors.accent)
                            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isBusy)
                    .accessibilityLabel("连接相机")

                    Button {
                        Task { await viewModel.disconnect() }
                    } label: {
                        Text("断开")
                            .font(Z30Typography.headline)
                            .foregroundStyle(Z30Colors.ink)
                            .frame(height: 44)
                            .frame(maxWidth: .infinity)
                            .background(Z30Colors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous)
                                    .stroke(Z30Colors.borderStrong, lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isBusy || !viewModel.isConnected)
                    .accessibilityLabel("断开相机连接")
                }

                if let error = viewModel.lastError {
                    ErrorStateView(message: error)
                        .frame(maxHeight: 180)
                }

                Text("失败时停在连接页抓日志；可用保留的探针 target 做真机复验。本 App 不自动重试。")
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.muted)
            }
        }
        .task { await viewModel.refreshStatus() }
    }

    private var unverifiedWarning: some View {
        HStack(alignment: .top, spacing: Z30Spacing.sm) {
            Image(systemName: IconSet.warning)
                .foregroundStyle(Z30Colors.warning)
                .accessibilityHidden(true)
            Text("[未真机验证] 连接协议来自公开调研，Z30 真机未跑过；连接失败是预期可能结果，不是 bug。")
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.warning)
        }
    }

    private var statusIcon: String {
        switch viewModel.status {
        case .connected, .simulated: return IconSet.readDone
        case .connecting: return IconSet.clock
        case .failed: return IconSet.errorFilled
        case .idle: return IconSet.wifi
        }
    }

    private var statusColor: Color {
        switch viewModel.status {
        case .connected, .simulated: return Z30Colors.success
        case .connecting: return Z30Colors.warning
        case .failed: return Z30Colors.danger
        case .idle: return Z30Colors.muted
        }
    }
}
