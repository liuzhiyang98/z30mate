// 职责：屏③日志导出 —— 显示条数与时间跨度 + 系统分享面板导出（AirDrop / 拷贝）。
// 纪律：导出失败大声提示，不静默清空；日志只落本地，不上传。
import SwiftUI

struct LogExportView: View {
    @Bindable var viewModel: ProbeViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                statsSection
                exportSection
                ProbeErrorBanner(message: viewModel.lastError)
            }
            .padding(20)
        }
        .navigationTitle("日志导出")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("把完整抓包发回分析")
                .font(.title2.weight(.semibold))
            Text("导出前先看条数与时间跨度，确认为本次真机抓包。分享面板可选 AirDrop 或拷贝后粘贴。")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("本次日志概览").font(.headline)
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(viewModel.logCount)")
                        .font(.title.weight(.semibold))
                        .monospacedDigit()
                    Text("条日志记录")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.logCount == 0 ? "—" : viewModel.logTimeSpan)
                        .font(.body.weight(.semibold))
                    Text("时间跨度（首条 → 末条）")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .background(.quaternary.opacity(0.3), in: RoundedRectangle(cornerRadius: 12))

            if viewModel.logCount == 0 {
                Text("暂无日志。先到「连接状态」页点连接，再到「指令测试」页点几条指令。")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("导出方式").font(.headline)
            ShareLink(
                item: viewModel.exportLogs(),
                subject: Text("Z30Mate 真机探针日志"),
                message: Text("固件 \(viewModel.firmwareVersion) · \(viewModel.logCount) 条 · \(viewModel.logTimeSpan)")
            ) {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                    Text("分享日志（AirDrop / 拷贝）")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.logCount == 0)

            Text("每行格式：时间戳 | TX/RX | 通道 | 包类型码+名 | length | payload 十六进制 | 解析结果 | HW 编号标签。")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }
}
