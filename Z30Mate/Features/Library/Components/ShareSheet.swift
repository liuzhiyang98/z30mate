// 职责：系统分享面板的 SwiftUI 包装器 —— 只分享沙盒副本 URL，不申请写相册权限。
// 从 PhotoEditorView 拆出：UIKit 表示层独立成文件，满足单文件 ≤300 行硬规则。
import SwiftUI
import UIKit

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
