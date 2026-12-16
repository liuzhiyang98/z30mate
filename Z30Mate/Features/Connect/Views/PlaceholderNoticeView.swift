// 职责：Wi-Fi 占位说明 —— 显示「该功能 V1.1 开放」；无重试按钮、无假进度条（SPEC §5.4 UI 契约）。
import SwiftUI

struct PlaceholderNoticeView: View {
    private let message: String

    init(message: String = "该功能 V1.1 开放") {
        self.message = message
    }

    var body: some View {
        VStack(spacing: Z30Spacing.md) {
            Image(systemName: IconSet.wifi)
                .font(.system(size: 28))
                .foregroundStyle(Z30Colors.muted)
                .accessibilityHidden(true)
            Text(message)
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.ink)
            Text("Wi-Fi 传图需要相机真机验证，当前版本只提供离线速查与参数读取。")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(Z30Spacing.xxl)
        .background(Z30Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.lg, style: .continuous))
    }
}
