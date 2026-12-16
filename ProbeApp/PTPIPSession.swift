// 职责：V2.0 探针网络会话层。双 TCP 到 15740（命令 + 事件），只暴露 connect/sendCommand/readResponse。
// 纪律：不重试、不监听事件、不分级超时、不做大数据传送；所有等待都有 deadline，错误统一 PTPIPError。
import Foundation
import Network

actor PTPIPSession {
    private enum State: Equatable { case idle, connecting, connected, failed }

    private static let cameraPort: UInt16 = 15740
    private static let maxFrameBytes = 1_048_576

    private let config: ProbeSessionConfig
    private let logSink: (@Sendable (ProbeLogEntry) -> Void)?
    private let queue = DispatchQueue(label: "z30mate.probe.ptpip", qos: .userInitiated)

    private var state: State = .idle
    private var commandConnection: NWConnection?
    private var eventConnection: NWConnection?
    private var nextTransactionID: UInt32 = 1

    /// 配置错误在构造时抛错并指名字段（§3.4）；logSink 为 nil 时会话静默，由调用方用返回值记录日志。
    init(config: ProbeSessionConfig, logSink: (@Sendable (ProbeLogEntry) -> Void)? = nil) throws {
        guard !config.ssid.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PTPIPError.invalidInput("ssid 不能为空")
        }
        guard !config.host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PTPIPError.invalidInput("host 不能为空")
        }
        guard config.port == Self.cameraPort else {
            throw PTPIPError.invalidInput("port 必须为 15740，当前 \(config.port)")
        }
        self.config = config
        self.logSink = logSink
    }

    /// 命令/事件两条 TCP 是否都已 ready（连接状态页 socket 灯）。
    var isTransportReady: Bool {
        commandConnection?.state == .ready && eventConnection?.state == .ready
    }

    /// Init Ack 是否收到（连接状态页握手灯）。connect() 成功返回即等价于 true。
    var isHandshakeDone: Bool { state == .connected }

    // MARK: - 1. connect：双 TCP + Init + Ack，整体 3s

    func connect() async throws {
        guard state == .idle || state == .failed else { return }
        if state == .failed { closeConnections() } // 用户再次点击才清理上次残留，不做自动重试
        state = .connecting
        let deadline = Date().addingTimeInterval(ProbeTimeoutBudget.resolve().connect)
        var transportReady = false
        do {
            let command = try await establish(deadline: deadline)
            let event = try await establish(deadline: deadline)
            commandConnection = command
            eventConnection = event // 仅保活；事件监听属 §3.3 不实现范围
            transportReady = true

            let initFrame = PTPIPPacket.encode(type: .initCommandRequest, payload: config.initPayload)
            try await sendFrame(initFrame, on: command, deadline: deadline)
            emit(direction: .tx, type: .initCommandRequest, raw: initFrame,
                 parsed: "Init_Command_Request，原始负载透传（字段布局 TODO(HW-01)）")

            let (raw, frame) = try await receiveFrame(on: command, deadline: deadline)
            emit(direction: .rx, type: frame.type, raw: raw, parsed: describePTPIPFrame(frame))
            guard frame.type == .initCommandAck else {
                throw PTPIPError.invalidInput("Init 应答包类型 \(frame.type.rawValue)，期望 2")
            }
            state = .connected
        } catch {
            state = .failed
            // 建链失败关掉所有 socket；握手失败保留 socket，让 UI 显示「socket 通 / 握手红」便于抓 HW-02 日志。
            if !transportReady { closeConnections() }
            throw normalizedPTPIPError(error)
        }
    }

    // MARK: - 2. sendCommand：单调递增 tid，10s，不重试

    func sendCommand(_ command: any ProbeCommandProtocol) async throws {
        guard state == .connected, let connection = commandConnection else {
            throw PTPIPError.invalidInput("会话未连接，先调用 connect()")
        }
        let deadline = Date().addingTimeInterval(ProbeTimeoutBudget.resolve().command)

        // 0x0D 是传输层探测「包类型」而非 Operation Code；按帧外壳发 Probe_Request，负载不伪造（HW-10）。
        if command.code == 0x000D {
            let frame = PTPIPPacket.encodeProbe(type: .probeRequest, payload: Data())
            try await sendFrame(frame, on: connection, deadline: deadline)
            emit(direction: .tx, type: .probeRequest, raw: frame,
                 parsed: "Probe_Request 类型 13（0x0D），负载原样透传（GUID/版本未核验，不伪造）")
            return
        }

        // initPayload 非 nil = 前端「发起 Init 握手」按钮：原始负载透传，不组 Operation_Request。
        if let initPayload = command.initPayload {
            let frame = PTPIPPacket.encode(type: .initCommandRequest, payload: initPayload)
            try await sendFrame(frame, on: connection, deadline: deadline)
            emit(direction: .tx, type: .initCommandRequest, raw: frame,
                 parsed: "Init_Command_Request，原始负载透传（字段布局 TODO(HW-01)）")
            return
        }

        let transactionID = nextTransactionID
        let request = PTPIPCommand(code: command.code, transactionID: transactionID, parameters: command.parameters)
        let payload = try PTPIPPacket.encodeOperationRequest(request)
        let frame = PTPIPPacket.encode(type: .operationRequest, payload: payload)
        try await sendFrame(frame, on: connection, deadline: deadline)
        nextTransactionID = transactionID &+ 1
        let parameters = request.parameters.map { String(format: "0x%08X", $0) }.joined(separator: ",")
        emit(direction: .tx, type: .operationRequest, raw: frame,
             parsed: "Operation_Request code=0x\(String(format: "%04X", command.code)) tid=\(transactionID) params=[\(parameters)]")
    }

    // MARK: - 3. readResponse：读一帧 + 解析，15s，不重试

    func readResponse() async throws -> (raw: Data, parsed: String) {
        guard state == .connected, let connection = commandConnection else {
            throw PTPIPError.invalidInput("会话未连接，先调用 connect()")
        }
        let deadline = Date().addingTimeInterval(ProbeTimeoutBudget.resolve().response)
        let (raw, frame) = try await receiveFrame(on: connection, deadline: deadline)
        let parsed = describePTPIPFrame(frame)
        emit(direction: .rx, type: frame.type, raw: raw, parsed: parsed)
        return (raw, parsed)
    }

    // MARK: - 私有：连接生命周期

    private func establish(deadline: Date) async throws -> NWConnection {
        // 先在 actor 内取出标量，避免 @Sendable continuation 闭包跨 actor 边界读属性。
        let host = config.host
        let portValue = config.port
        let connectionQueue = queue
        guard let port = NWEndpoint.Port(rawValue: portValue) else {
            throw PTPIPError.invalidInput("port \(portValue) 无法转换为 NWEndpoint.Port")
        }
        let connection = NWConnection(host: NWEndpoint.Host(host), port: port, using: .tcp)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<NWConnection, Error>) in
            let gate = ContinuationGate()
            let remaining = deadline.timeIntervalSinceNow
            guard remaining > 0 else {
                continuation.resume(throwing: PTPIPError.timeout("建立 TCP 连接超时"))
                return
            }
            connection.state_update_handler = { state in
                switch state {
                case .ready:
                    gate.fire {
                        connection.state_update_handler = nil // 断开回调自持有环
                        continuation.resume(returning: connection)
                    }
                case .failed(let error):
                    gate.fire {
                        connection.state_update_handler = nil
                        continuation.resume(throwing: normalizedPTPIPError(error))
                    }
                case .cancelled:
                    gate.fire {
                        connection.state_update_handler = nil
                        continuation.resume(throwing: PTPIPError.invalidInput("TCP 连接被取消"))
                    }
                default:
                    break
                }
            }
            connection.start(queue: connectionQueue)
            DispatchQueue.global().asyncAfter(deadline: .now() + remaining) {
                gate.fire {
                    connection.state_update_handler = nil
                    connection.cancel()
                    continuation.resume(throwing: PTPIPError.timeout("建立 TCP 连接超时"))
                }
            }
        }
    }

    private func closeConnections() {
        eventConnection?.cancel()
        commandConnection?.cancel()
        eventConnection = nil
        commandConnection = nil
    }

    // MARK: - 私有：帧收发（超时与回调竞争时 gate 保证只 resume 一次）

    private func sendFrame(_ frame: Data, on connection: NWConnection, deadline: Date) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let gate = ContinuationGate()
            let remaining = deadline.timeIntervalSinceNow
            guard remaining > 0 else {
                continuation.resume(throwing: PTPIPError.timeout("发送超时"))
                return
            }
            connection.send(content: frame, completion: .contentProcessed { error in
                gate.fire {
                    if let error = error {
                        continuation.resume(throwing: normalizedPTPIPError(error))
                    } else {
                        continuation.resume()
                    }
                }
            })
            DispatchQueue.global().asyncAfter(deadline: .now() + remaining) {
                gate.fire { continuation.resume(throwing: PTPIPError.timeout("发送超时")) }
            }
        }
    }

    private func receiveFrame(on connection: NWConnection, deadline: Date) async throws -> (raw: Data, frame: PTPIPFrame) {
        let header = try await receiveExactly(count: PTPIPPacket.headerSize, on: connection, deadline: deadline)
        let length = try frameLength(fromHeader: header)
        guard length >= PTPIPPacket.headerSize, length <= Self.maxFrameBytes else {
            throw PTPIPError.malformedFrame("帧 length=\(length) 超出合法范围")
        }
        let body = try await receiveExactly(count: length - PTPIPPacket.headerSize, on: connection, deadline: deadline)
        var raw = header
        raw.append(body)
        return (raw, try PTPIPPacket.decode(raw))
    }

    private func receiveExactly(count: Int, on connection: NWConnection, deadline: Date) async throws -> Data {
        var buffer = Data()
        buffer.reserveCapacity(count)
        while buffer.count < count {
            let want = count - buffer.count
            let chunk: Data? = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data?, Error>) in
                let gate = ContinuationGate()
                let remaining = deadline.timeIntervalSinceNow
                guard remaining > 0 else {
                    continuation.resume(throwing: PTPIPError.timeout("收包超时"))
                    return
                }
                connection.receive(minimumIncompleteLength: 1, maximumLength: want) { content, _, isComplete, error in
                    gate.fire {
                        if let error = error {
                            continuation.resume(throwing: normalizedPTPIPError(error))
                        } else if isComplete && (content?.isEmpty ?? true) {
                            continuation.resume(throwing: PTPIPError.invalidInput("连接被对端关闭"))
                        } else {
                            continuation.resume(returning: content)
                        }
                    }
                }
                DispatchQueue.global().asyncAfter(deadline: .now() + remaining) {
                    gate.fire { continuation.resume(throwing: PTPIPError.timeout("收包超时")) }
                }
            }
            guard let chunk = chunk, !chunk.isEmpty else {
                throw PTPIPError.malformedFrame("收包为空但连接未标记关闭")
            }
            buffer.append(chunk)
        }
        return buffer
    }

    // MARK: - 私有：日志（TX/RX 整帧原始字节交给 logSink，HW 标签由调用方 append 时补）

    private func emit(direction: ProbeLogEntry.Direction, type: PTPIPPacketType, raw: Data, parsed: String) {
        logSink?(ProbeLogEntry(
            timestamp: Date(),
            direction: direction,
            channel: .command,
            packetTypeCode: type.rawValue,
            packetTypeName: String(describing: type),
            length: raw.count,
            payload: raw,
            parsed: parsed
        ))
    }
}
