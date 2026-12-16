// 职责：连接状态徽标 —— 状态既用色也用文字表达，不只靠颜色区分（预留模块，不挂 Tab）。
import SwiftUI

struct ConnectionStatusBadge: View {
    private let status: CameraStatus

    init(status: CameraStatus) {
        self.status = status
    }

    var body: some View {
        HStack(spacing: Z30Spacing.sm) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(text)
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.ink)
        }
        .accessibilityLabel("连接状态 \(text)")
    }

    private var color: Color {
        switch status {
        case .connected, .simulated: return Z30Colors.success
        case .connecting: return Z30Colors.warning
        case .failed: return Z30Colors.danger
        case .idle: return Z30Colors.muted
        }
    }

    private var text: String {
        switch status {
        case .idle: return "未连接"
        case .connecting: return "连接中"
        case .connected: return "已连接"
        case .simulated: return "演示状态"
        case .failed: return "连接失败"
        }
    }
}
