// 职责：屏②指令测试 —— 每条指令一个按钮，下方显示十六进制原文 + 人类可读解析。
// 纪律：非 OK 码原样显示、不吞成成功；每个数字旁写清码与含义。
import SwiftUI

struct CommandTestView: View {
    @Bindable var viewModel: ProbeViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                commandList
                resultPanel
                ProbeErrorBanner(message: viewModel.lastError)
            }
            .padding(20)
        }
        .navigationTitle("指令测试")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("逐条点，每条都看 hex 与解析")
                .font(.title2.weight(.semibold))
            Text("三灯全绿后按 HW-01 → HW-02 → HW-08 顺序点。读参数时对照机身背屏逐项核对。")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var commandList: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("指令清单（点击发送一条）")
                .font(.headline)
            ForEach(ProbeCommand.allCases) { command in
                commandRow(command)
            }
        }
    }

    private func commandRow(_ command: ProbeCommand) -> some View {
        let iconName = command.usesConnectPath ? "handshake" : "paperplane" // 拆开三元，减轻类型推断
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                Task { await viewModel.runCommand(command) }
            } label: {
                HStack {
                    Image(systemName: iconName)
                    Text(command.title)
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
                .font(.body)
            }
            .buttonStyle(.bordered)
            // Init 按钮在握手失败时仍可点（HW-02 FAIL 要重连再抓包）；其余指令须等握手完成。
            .disabled(viewModel.isBusy || (!command.usesConnectPath && !viewModel.handshakeDone))

            Text(command.meaning)
                .font(.body)
                .foregroundStyle(.secondary)
            Text("发出参数：\(command.parameterHex) · HW 标签：\(command.hwTag)")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var resultPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("最近一次响应")
                .font(.headline)
            if let result = viewModel.lastResult {
                ResultDetailView(result: result)
            } else {
                Text("尚未发送指令。点上方任一按钮后，这里显示十六进制原文与逐项解析。")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
                    .padding(16)
                    .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }
}

/// 单次响应详情：原始 hex（可长按拷贝）+ 人类可读解析。数字旁全部带含义。
private struct ResultDetailView: View {
    let result: ProbeResult

    // 拆开三元，避免 SwiftUI 表达式类型推断超时（run#5 ProbeRootView 同类错误）
    private var statusIcon: String {
        result.frame.isOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
    }

    private var statusColor: Color {
        result.frame.isOK ? Color.green : Color.red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 状态行：OK / 非 OK 大声显示
            HStack(spacing: 8) {
                Image(systemName: statusIcon)
                    .foregroundStyle(statusColor)
                Text(result.statusLine)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(statusColor)
            }
            .textSelection(.enabled)

            detailBlock(title: "十六进制原文（完整帧，含 8 字节头）", body: result.rawHex)
            detailBlock(title: "人类可读解析（后端解码）", body: result.parsed)

            VStack(alignment: .leading, spacing: 6) {
                Text("帧结构自检").font(.headline)
                Text(result.frameLine)
                    .font(.body)
                    .textSelection(.enabled)
                Text("length 字段 = \(result.frame.lengthField)（帧声明的字节数）；实收 = \(result.frame.actualLength) 字节；两者必须相等（HW-01）。")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 12))
    }

    private func detailBlock(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(body)
                .font(.body.monospaced())
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
