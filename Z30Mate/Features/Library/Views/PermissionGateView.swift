// 职责：授权引导 —— notDetermined 说明页 + 主动请求；denied/restricted 去设置深链；
// limited 的选择更多入口在网格页提供。拒绝后速查/辅助/学习仍可用，文案明确说明。
import SwiftUI
import UIKit

struct PermissionGateView: View {
    private let state: PhotoAuthState
    private let onRequest: () async -> Void

    init(state: PhotoAuthState, onRequest: @escaping () async -> Void) {
        self.state = state
        self.onRequest = onRequest
    }

    var body: some View {
        VStack(spacing: Z30Spacing.xxl) {
            Spacer(minLength: Z30Spacing.xxl)

            Image(systemName: IconSet.privacy)
                .font(.system(size: 44))
                .foregroundStyle(Z30Colors.accent)
                .accessibilityHidden(true)

            VStack(spacing: Z30Spacing.md) {
                Text(title)
                    .font(Z30Typography.display)
                    .foregroundStyle(Z30Colors.ink)
                    .multilineTextAlignment(.center)
                Text(message)
                    .font(Z30Typography.body)
                    .foregroundStyle(Z30Colors.muted)
                    .multilineTextAlignment(.center)
            }

            if state == .notDetermined {
                Button {
                    Task { await onRequest() }
                } label: {
                    Text("允许访问相册")
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.onAccent)
                        .frame(height: 44)
                        .frame(maxWidth: .infinity)
                        .background(Z30Colors.accent)
                        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                Button(action: openSettings) {
                    HStack(spacing: Z30Spacing.sm) {
                        Text("去设置")
                        Image(systemName: IconSet.openSettings)
                    }
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.onAccent)
                    .frame(height: 44)
                    .frame(maxWidth: .infinity)
                    .background(Z30Colors.accent)
                    .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            if state == .notDetermined {
                Text("仅读取你选择的照片拍摄参数，照片不会上传")
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.muted)
                    .multilineTextAlignment(.center)
            }

            Spacer(minLength: Z30Spacing.xxl)
        }
        .padding(Z30Spacing.xxl)
        .background(Z30Colors.bg)
    }

    private var title: String {
        switch state {
        case .notDetermined: return "读取照片拍摄参数"
        case .denied: return "相册访问被拒绝"
        case .restricted: return "系统限制访问相册"
        case .limited, .authorized: return "相册"
        }
    }

    private var message: String {
        switch state {
        case .notDetermined:
            return "Z30Mate 只读取照片里的快门、光圈、ISO 与焦距，用来回看当时怎么拍的。照片不会上传或离开你的设备。"
        case .denied:
            return "请在「设置 > 隐私与安全性 > 照片」中为 Z30Mate 开启读取权限。速查、辅助与学习仍可正常使用。"
        case .restricted:
            return "可能由屏幕使用时间或设备管理策略限制。速查、辅助与学习仍可正常使用。"
        case .limited, .authorized:
            return ""
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
