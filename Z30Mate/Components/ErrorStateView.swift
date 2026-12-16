// 职责：跨功能通用错误态 —— SF Symbol 图标 + 具体中文文案双信号，可选重试动作（保留已填数据）。
import SwiftUI

struct ErrorStateView: View {
    private let message: String
    private let retryTitle: String?
    private let onRetry: (() -> Void)?

    init(message: String, retryTitle: String? = nil, onRetry: (() -> Void)? = nil) {
        self.message = message
        self.retryTitle = retryTitle
        self.onRetry = onRetry
    }

    var body: some View {
        VStack(spacing: Z30Spacing.lg) {
            Image(systemName: IconSet.error)
                .font(.system(size: 28))
                .foregroundStyle(Z30Colors.danger)
                .accessibilityHidden(true)
            Text(message)
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.ink)
                .multilineTextAlignment(.center)
            if let onRetry, let retryTitle {
                Button(action: onRetry) {
                    Text(retryTitle)
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.onAccent)
                        .frame(height: 44)
                        .frame(maxWidth: .infinity)
                        .background(Z30Colors.accent)
                        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: 240)
                .padding(.top, Z30Spacing.sm)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Z30Spacing.xxl)
    }
}
