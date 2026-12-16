// 职责：三屏共用的 @MainActor 状态机；只调会话三方法（connect/sendCommand/readResponse），View 不碰 socket。
// 纪律：错误大声失败（原始码/原文不吞）；SSID 取不到就停并指名字段；日志只走 ProbeLogStore。
import Foundation
import Observation
import NetworkExtension

@MainActor
@Observable
final class ProbeViewModel {
    // MARK: - 屏①连接状态
    /// 显示与配置共用值；默认「请手动确认」，可由 NEHotspotNetwork 自动填或用户手填。
    var wifiSSID = "请手动确认"
    private(set) var socketCommandUp = false
    private(set) var socketEventUp = false
    private(set) var handshakeDone = false
    private(set) var firmwareVersion = "未读取"

    /// SSID 未确认时连接页应报错停下，不静默兜底（V2_PROBE_SPEC §3.4）。
    var wifiConfirmed: Bool {
        let value = wifiSSID.trimmingCharacters(in: .whitespacesAndNewlines)
        return !value.isEmpty && !value.hasPrefix("请手动")
    }

    // MARK: - 屏②指令测试
    private(set) var lastResult: ProbeResult?
    private(set) var lastError: String?
    private(set) var isBusy = false

    // MARK: - 屏③日志导出
    private(set) var logRevision = 0   // 让 @Observable 感知环形缓冲变化（计数/跨度走计算属性）
    private var _logStore: ProbeLogStore?   // @MainActor 类型：必须在隔离上下文内构造
    private let logTagBox = LogTagBox()

    /// 惰性构造，避免在 nonisolated init 里调用 @MainActor 初始化器。
    private var store: ProbeLogStore {
        if _logStore == nil { _logStore = ProbeLogStore() }
        return _logStore!
    }

    var logCount: Int {
        _ = logRevision
        return store.count
    }

    var logTimeSpan: String {
        _ = logRevision
        guard store.count >= 2 else { return "不足两条" }
        return String(format: "%.1fs", store.timeSpan)
    }

    /// 相机 AP 网关。iOS 侧取不到默认网关，给常见值并允许手改（UI 标注「可改」）。
    var host = "192.168.10.1"

    private var session: PTPIPSession?

    nonisolated init() {}

    // MARK: - 启动时尝试读取 SSID（取不到保持「请手动确认」）

    func refreshWiFiSSID() {
        NEHotspotNetwork.fetchCurrent { [weak self] network in
            guard let ssid = network?.ssid, !ssid.isEmpty else { return }
            Task { @MainActor [weak self] in
                guard let self, !self.wifiConfirmed else { return }
                self.wifiSSID = ssid
            }
        }
    }

    // MARK: - 连接：双 TCP + Init；失败大声报错并点亮红灯

    func connect() async {
        guard !isBusy else { return }
        isBusy = true
        lastError = nil
        defer { isBusy = false }

        guard wifiConfirmed else {
            markDisconnected()
            let message = "SSID 为空：未能读取当前 Wi-Fi SSID。请在「连接状态」页手动填入相机热点名（形如 Z30_xxxx）后再连接。"
            lastError = message
            appendLocalError(message, hwTag: "HW-02")
            return
        }

        logTagBox.value = "HW-02"   // connect() 内部 Init TX / Ack RX 都归 HW-02
        do {
            let config = ProbeSessionConfig(
                host: host.trimmingCharacters(in: .whitespacesAndNewlines),
                port: 15740,           // PTP/IP 固定端口；不自动换端口
                ssid: wifiSSID.trimmingCharacters(in: .whitespacesAndNewlines),
                initPayload: Data()    // GUID/FriendlyName/Version 布局 TODO(HW-01)，不伪造
            )
            let store = self.store
            let box = logTagBox
            let newSession = try PTPIPSession(config: config, logSink: { entry in
                Task { @MainActor [weak self] in
                    store.append(entry, hwTag: box.value)
                    self?.logRevision &+= 1
                }
            })
            session = newSession
            try await newSession.connect()
            socketCommandUp = await newSession.isTransportReady
            socketEventUp = socketCommandUp
            handshakeDone = await newSession.isHandshakeDone
            if !handshakeDone {
                lastError = "Init 应答未收到（期望包类型 2）。socket 保持开启以便抓 HW-02 日志。"
            }
        } catch {
            if let active = session {
                socketCommandUp = await active.isTransportReady
                socketEventUp = socketCommandUp
                handshakeDone = await active.isHandshakeDone
            } else {
                markDisconnected()
            }
            let message = describe(error)
            lastError = message
            appendLocalError(message, hwTag: "HW-02")
        }
    }

    // MARK: - 指令：sendCommand + readResponse，记录 hex 与解析，非 OK 原样显示

    func runCommand(_ command: ProbeCommand) async {
        if command.usesConnectPath {   // 发起 Init 握手 = 重连并重做 Init
            await connect()
            return
        }
        guard !isBusy else { return }
        guard let session, handshakeDone else {
            lastError = "会话未连接：请先到「连接状态」页完成 Init 握手（包类型 2）后再发指令。"
            return
        }

        isBusy = true
        lastError = nil
        defer { isBusy = false }

        let startedAt = Date()
        do {
            logTagBox.value = command.hwTag
            try await session.sendCommand(command)
            let (raw, parsed) = try await session.readResponse()
            let elapsed = Date().timeIntervalSince(startedAt)
            let frame = ProbeFrameInfo.parse(raw)
            lastResult = ProbeResult(
                command: command, raw: raw, parsed: parsed,
                frame: frame, latency: elapsed, timestamp: Date()
            )

            // HW-10：探测包 <100ms 必须回答；超时/慢应答大声报错，不吞。
            if command == .probe && elapsed >= 0.1 {
                lastError = "HW-10 FAIL：探测应答耗时 \(String(format: "%.0f", elapsed * 1000))ms，要求 <100ms。"
            }
            // 非 OK 码：原样显示原始码与解析，不写成成功。
            if frame.typeCode == 7 && !frame.isOK {
                let rejection = "相机返回非 OK 码 \(frame.responseCodeHex ?? "未知")：未吞成成功。\(parsed)"
                lastError = lastError.map { $0 + "\n" + rejection } ?? rejection
            }
            if command == .getDeviceInfo {
                firmwareVersion = extractFirmware(from: raw)
            }
        } catch {
            let message = describe(error)
            lastError = message
            appendLocalError(message, hwTag: command.hwTag)
        }
    }

    /// 固件读取按钮复用 GetDeviceInfo 0x1001，日志与结果都由 runCommand 统一处理。
    func readFirmwareVersion() async {
        await runCommand(.getDeviceInfo)
    }

    // MARK: - 导出：只读取出文本，绝不在这里清空缓冲

    func exportLogs() -> String {
        let text = store.exportText()
        return text.isEmpty ? "（暂无日志）" : text
    }

    // MARK: - 私有

    private func markDisconnected() {
        socketCommandUp = false
        socketEventUp = false
        handshakeDone = false
    }

    /// 只在已收到的响应字节里找可读字段；找不到就明说，不猜固件版本。
    private func extractFirmware(from raw: Data) -> String {
        let bytes = [UInt8](raw)
        var token: [UInt8] = []
        var found: [String] = []
        for byte in bytes {
            if byte >= 0x20 && byte <= 0x7E {
                token.append(byte)
            } else {
                if token.count >= 3 { found.append(String(decoding: token, as: UTF8.self)) }
                token.removeAll()
            }
        }
        if token.count >= 3 { found.append(String(decoding: token, as: UTF8.self)) }
        let useful = found.filter { !$0.hasPrefix("0x") && !$0.hasPrefix("response") }
        if useful.isEmpty {
            return "已收到 0x1001 响应；固件字段未出现在已读帧（可能在数据阶段，本探针不解析）"
        }
        return "0x1001 可读字段：\(useful.joined(separator: " / "))（含义待 HW-01 核验）"
    }

    private func appendLocalError(_ message: String, hwTag: String) {
        let entry = ProbeLogEntry(
            timestamp: Date(), direction: .rx, channel: .command,
            packetTypeCode: 0, packetTypeName: "本地错误", length: 0,
            payload: Data(), parsed: message
        )
        store.append(entry, hwTag: hwTag)
        logRevision &+= 1
    }

    private func describe(_ error: Error) -> String {
        guard let ptp = error as? PTPIPError else {
            return "系统错误：\(String(describing: error))"
        }
        switch ptp {
        case .invalidInput(let reason):    return "配置/输入错误：\(reason)"
        case .malformedFrame(let reason):  return "帧格式错误（HW-01）：\(reason)"
        case .blockedReadOnly(let reason): return "只读拦截：\(reason)"
        case .cameraRejected(let rawCode): return "相机拒绝：原始码 \(String(format: "0x%04X", Int(rawCode)))，未改成成功"
        case .timeout(let reason):         return "超时（不重试）：\(reason)"
        case .pairRequired:                return "相机要求配对（本轮探针未实现，HW-03 观察项）"
        case .transferFailed(let reason):  return "传输/网络失败：\(reason)"
        case .unsupported(let reason):     return "不支持：\(reason)"
        }
    }
}

/// 日志 HW 标签的小盒子：logSink 在会话 actor 上读取，主线程在发指令前写值。
private final class LogTagBox: @unchecked Sendable {
    var value = "-"
}

/// 单次指令结果：原始帧 + 后端解析 + 最小帧自检，供屏②展示。
struct ProbeResult: Sendable {
    let command: ProbeCommand
    let raw: Data
    let parsed: String
    let frame: ProbeFrameInfo
    let latency: TimeInterval
    let timestamp: Date

    var latencyMs: String { String(format: "%.0f", latency * 1000) }

    var statusLine: String {
        if frame.typeCode == 7 {
            let code = frame.responseCodeHex ?? "未知"
            return frame.isOK
                ? "ResponseCode \(code) = OK（操作被接受）· 往返 \(latencyMs)ms"
                : "ResponseCode \(code) = 非 OK（原样显示，未吞成成功）· 往返 \(latencyMs)ms"
        }
        return "包类型 \(frame.typeCode) \(frame.typeName) · 往返 \(latencyMs)ms"
    }

    var frameLine: String {
        let code = frame.responseCodeHex.map { "ResponseCode \($0)" } ?? "非 Response 帧，无 ResponseCode"
        return "包类型 \(frame.typeCode) = \(frame.typeName)；\(code)；往返 \(latencyMs)ms（HW-10 探测要求 <100ms）"
    }

    var rawHex: String { ProbeCommand.hex(raw) }
}
