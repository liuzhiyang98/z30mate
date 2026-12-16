// 职责：TabView 串起三屏 + 常驻合规声明（P0：实验性探针 / 非官方 / 仅供验证）。
// 同时收纳跨屏复用的小组件（状态灯、错误提示条），保持单文件 ≤300 行。
import SwiftUI

struct ProbeRootView: View {
    @State private var viewModel = ProbeViewModel()

    var body: some View {
        VStack(spacing: 0) {
            complianceBanner
            TabView {
                NavigationStack { ConnectionStatusView(viewModel: viewModel) }
                    .tabItem {
                        Label("连接状态", systemImage: "wifi")
                    }
                NavigationStack { CommandTestView(viewModel: viewModel) }
                    .tabItem {
                        Label("指令测试", systemImage: "paperplane")
                    }
                NavigationStack { LogExportView(viewModel: viewModel) }
                    .tabItem {
                        Label("日志导出", systemImage: "square.and.arrow.up")
                    }
            }
        }
    }

    // 合规：协议为逆向事实，界面常驻声明；不宣称官方、不用 NIKON 做图标。
    private var complianceBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.shield")
                .foregroundStyle(.orange)
            Text("实验性探针 · 非官方 · 仅供验证")
                .font(.body.weight(.semibold))
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.orange.opacity(0.12))
        .accessibilityLabel("实验性探针，非官方，仅供验证")
    }
}

/// 三态状态灯：绿=通，红=断，灰=未知。只用 SF Symbols。
struct ProbeStatusLamp: View {
    let on: Bool
    let label: String
    let detail: String
    let hint: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "circle.fill")
                .foregroundStyle(on ? .green : .red)
                .font(.title3)
                .accessibilityLabel(on ? "已通" : "未通")
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.body.weight(.semibold))
                Text(detail)
                    .font(.body)
                    .textSelection(.enabled)
                Text(hint)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// 错误提示条：有错误大声显示（含原始码），无错误显示静默态。每屏必挂。
struct ProbeErrorBanner: View {
    let message: String?

    private var iconName: String {
        message == nil ? "checkmark.circle" : "exclamationmark.triangle.fill"
    }

    private var titleText: String {
        message == nil ? "当前无错误" : "错误（原样显示，未吞成成功）"
    }

    private var isError: Bool { message != nil }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: iconName)
                .foregroundStyle(isError ? Color.red : Color.gray)
            VStack(alignment: .leading, spacing: 4) {
                Text(titleText)
                    .font(.body.weight(.semibold))
                if let message {
                    Text(message)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                }
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            (isError ? Color.red : Color.gray).opacity(0.12),
            in: RoundedRectangle(cornerRadius: 12)
        )
        .accessibilityLabel(message ?? "当前无错误")
    }
}
