// 职责：屏①连接状态 —— 三个状态灯 + 固件版本读取 + 错误提示区。
// 纪律：只用 SF Symbols；每个数字旁写清码与含义；错误大声显示，不吞。
import SwiftUI

struct ConnectionStatusView: View {
    @Bindable var viewModel: ProbeViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                lampsSection
                configSection
                firmwareSection
                ProbeErrorBanner(message: viewModel.lastError)
            }
            .padding(20)
        }
        .navigationTitle("连接状态")
        .navigationBarTitleDisplayMode(.inline)
        .task { viewModel.refreshWiFiSSID() }
    }

    // 主角：一句话讲清这一屏要确认什么
    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("三盏灯全绿，再往下点指令")
                .font(.title2.weight(.semibold))
            Text("这里有红灯就停在本页抓日志，别进指令页。SSID 取不到属正常，请照相机屏幕手动确认。")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var lampsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("连接状态灯")
            ProbeStatusLamp(
                on: viewModel.wifiConfirmed,
                label: "WiFi 连到相机热点",
                detail: "SSID（实测值）：\(viewModel.wifiSSID)",
                hint: viewModel.wifiConfirmed
                    ? "已读到当前网络 SSID；请对照相机 MENU > Wi-Fi 显示的 Z30_xxxx"
                    : "取不到 SSID：iOS 不开放精确读取，请在「设置 > 无线局域网」手动确认是否连到 Z30_xxxx"
            )
            ProbeStatusLamp(
                on: viewModel.socketCommandUp && viewModel.socketEventUp,
                label: "socket 命令 / 事件通道",
                detail: "命令通道：\(viewModel.socketCommandUp ? "已通" : "未通") · 事件通道：\(viewModel.socketEventUp ? "已通" : "未通")（TCP 端口 15740）",
                hint: "15740 = PTP/IP 标准端口；命令通道发 Operation_Request(6)/收 Response(7)，事件通道预留"
            )
            ProbeStatusLamp(
                on: viewModel.handshakeDone,
                label: "Init 握手完成",
                detail: viewModel.handshakeDone ? "已收到 Init_Command_Ack（包类型 2）" : "尚未收到 Init_Command_Ack（包类型 2）",
                hint: "包类型 1 = Init_Command_Request，包类型 2 = Init_Command_Ack（HW-02）"
            )

            Button {
                Task { await viewModel.connect() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                    Text(viewModel.isBusy ? "连接中…" : "连接 / 重连相机")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.isBusy)
        }
    }

    private var configSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("连接参数（SSID 取不到时可手填）")
            TextField("相机热点 SSID（形如 Z30_xxxx）", text: $viewModel.wifiSSID)
                .textFieldStyle(.roundedBorder)
                .font(.body)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Text("SSID = 相机热点名；iOS 不开放精确读取，取不到就手填，留空则连接会报错停下（不静默兜底）。")
                .font(.body)
                .foregroundStyle(.secondary)
            TextField("相机 AP 网关地址（可改）", text: $viewModel.host)
                .textFieldStyle(.roundedBorder)
                .font(.body)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Text("host = TCP 连接目标；端口固定 15740（PTP/IP 标准），本探针不自动换端口。")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var firmwareSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("固件版本")
            HStack(spacing: 12) {
                Image(systemName: "gearshape.2")
                    .foregroundStyle(.secondary)
                Text(viewModel.firmwareVersion)
                    .font(.body)
                    .textSelection(.enabled)
            }
            Button {
                Task { await viewModel.readFirmwareVersion() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                    Text("读取固件（GetDeviceInfo 0x1001）")
                }
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.isBusy || !viewModel.handshakeDone)
            Text("0x1001 = GetDeviceInfo：固件版本由其响应参数解出；原始 hex 与解析见「指令」页。")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.primary)
    }
}
