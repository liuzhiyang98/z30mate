// 职责：连接页（预留，不挂 Tab）—— 保留协议占位的可视化，供 V1.1 接 PTP/IP 时直接复用。
import SwiftUI

struct ConnectRootView: View {
    @Bindable var viewModel: ConnectViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                    Text("连接")
                        .font(Z30Typography.display)
                        .foregroundStyle(Z30Colors.ink)
                    Text("相机连接为实验性功能，尚未真机验证，可能不可用")
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.muted)
                }
                .padding(.top, Z30Spacing.sm)

                ConnectionStatusBadge(status: viewModel.status)

                if let message = viewModel.unsupportedMessage {
                    PlaceholderNoticeView(message: message)
                } else {
                    PlaceholderNoticeView()
                }
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
        .navigationTitle("连接")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.refreshStatus()
        }
    }
}
