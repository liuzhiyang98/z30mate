// 职责：主 App 的 PTP/IP 连接实现；把已编译会话层桥接到 CameraConnection 六方法并追加三项能力。
// [未真机验证] 四项直连指令码全部来自公开调研，Z30 真机未跑；失败按 V2_FULL_APP_INTEGRATION §2.2 降级。
// 纪律：错误归一到 Z30Error；写操作 0 重试；视图层不接触 Network/PTPIPSession。
import Foundation

/// 三项追加能力的真实契约。只由 PTPCameraConnection 遵循；Stub 不遵循，走 extension 默认值。
protocol PTPCameraCapability: Sendable {
    func triggerCapture() async throws
    func readProperty(_ property: DeviceProperty) async throws -> PropertyReadResult
    func writeProperty(_ property: DeviceProperty, _ value: ParameterValue) async throws -> PropertyWriteResult
    /// 读 0x9207 之后的数据阶段；只回 Response 时返回空 Data（文件在卡上）。[未真机验证]
    func readDataPhase() async throws -> Data
}

// 协议扩展方法是静态派发；通过 any CameraConnection 调用时需要显式转发到能力协议，
// 否则永远命中这里的默认值，真实实现会被静默跳过。
extension CameraConnection {
    func triggerCapture() async throws {
        guard let capability = self as? any PTPCameraCapability else {
            throw Z30Error.cameraUnsupported("triggerCapture（遥控拍照）")
        }
        try await capability.triggerCapture()
    }

    func readProperty(_ property: DeviceProperty) async throws -> PropertyReadResult {
        guard let capability = self as? any PTPCameraCapability else {
            throw Z30Error.cameraUnsupported("readProperty（读取相机参数）")
        }
        return try await capability.readProperty(property)
    }

    func writeProperty(_ property: DeviceProperty, _ value: ParameterValue) async throws -> PropertyWriteResult {
        guard let capability = self as? any PTPCameraCapability else {
            throw Z30Error.cameraUnsupported("writeProperty（推送相机参数）")
        }
        return try await capability.writeProperty(property, value)
    }
}

actor PTPCameraConnection: CameraConnection, PTPCameraCapability {
    /// [未真机验证] 相机 AP 网关默认值；可在构造时覆盖，UI 必须标注可改。
    static let defaultHost = "192.168.1.1"

    private let sessionFactory: @Sendable (ProbeSessionConfig) throws -> PTPIPSession
    private let host: String
    private var session: PTPIPSession?
    private var properties: DevicePropertyService?
    private var capturedBlob: Data?
    private var currentStatus: CameraStatus = .idle

    init(
        sessionFactory: @escaping @Sendable (ProbeSessionConfig) throws -> PTPIPSession = { try PTPIPSession(config: $0) },
        host: String = PTPCameraConnection.defaultHost
    ) {
        self.sessionFactory = sessionFactory
        self.host = host
    }

    var status: CameraStatus { currentStatus }

    // MARK: - CameraConnection 六方法

    func connect(profile: ConnectionProfile) async throws {
        currentStatus = .connecting
        let config = ProbeSessionConfig(host: host, port: 15740, ssid: profile.ssid, initPayload: Data())
        do {
            let active = try sessionFactory(config)
            try await active.connect()
            session = active
            properties = DevicePropertyService(transport: PTPPropertyTransport { code, parameters in
                let command = PTPOperationCommand(code: code, parameters: parameters)
                try await active.sendCommand(command)
                return try await active.readResponse().raw
            })
            currentStatus = .connected
        } catch {
            session = nil
            properties = nil
            currentStatus = .failed(asZ30Error(error).localizedDescription)
            throw asZ30Error(error)
        }
    }

    /// 会话层无显式 disconnect API；释放 actor 引用即释放两个 NWConnection。不假装已发送断开帧。
    func disconnect() async throws {
        session = nil
        properties = nil
        capturedBlob = nil
        currentStatus = .idle
    }

    func fetchStatus() async throws -> CameraStatus {
        guard let session else { throw Z30Error.cameraNotConnected }
        if await session.isHandshakeDone { return .connected }
        return .failed("协议握手未完成；帧布局尚未真机验证")
    }

    /// 文件枚举操作码未核验，按证据纪律禁止凭 PTP 常识写 0x1007；留待真机抓包后另立 ADR。
    func listFiles(in directory: String?) async throws -> [RemoteFile] {
        _ = directory
        throw Z30Error.cameraUnsupported("文件枚举（操作码未核验，需真机抓包后另立 ADR）")
    }

    /// 仅能落地已从 0x9207 数据阶段收到的字节；卡上文件请用读卡器或 SnapBridge。
    func downloadFile(
        _ file: RemoteFile,
        to destination: URL,
        progress: (@Sendable (Double) -> Void)?
    ) async throws -> URL {
        guard let blob = capturedBlob else {
            throw Z30Error.transferFailed("尚无相机推送的数据阶段字节；文件在卡上，请用读卡器导入")
        }
        do {
            try blob.write(to: destination, options: .atomic)
        } catch {
            throw Z30Error.transferFailed("写入 \(destination.lastPathComponent) 失败：\(error)")
        }
        progress?(1.0)
        return destination
    }

    // MARK: - PTPCameraCapability

    /// 0x9207 触发拍摄；0 次重试。是否推数据阶段由 readDataPhase 判定。[未真机验证]
    func triggerCapture() async throws {
        guard let session else { throw Z30Error.cameraNotConnected }
        do {
            try await session.sendCommand(PTPOperationCommand(code: 0x9207))
        } catch {
            throw asZ30Error(error)
        }
    }

    func readProperty(_ property: DeviceProperty) async throws -> PropertyReadResult {
        guard let properties else { throw Z30Error.cameraNotConnected }
        return try await properties.read(property)
    }

    func writeProperty(_ property: DeviceProperty, _ value: ParameterValue) async throws -> PropertyWriteResult {
        guard let properties else { throw Z30Error.cameraNotConnected }
        return try await properties.write(property, value)
    }

    /// 数据阶段读取：startData(9) 记总长，data(0x0A)/endData(0x0C) 取负载；只回 Response 返回空。[未真机验证]
    func readDataPhase() async throws -> Data {
        guard let session else { throw Z30Error.cameraNotConnected }
        var body = Data()
        var declaredLength: UInt64?
        while true {
            let raw: Data
            do {
                raw = try await session.readResponse().raw
            } catch {
                throw asZ30Error(error)
            }
            let frame: PTPIPFrame
            do {
                frame = try PTPIPPacket.decode(raw)
            } catch {
                throw asZ30Error(error)
            }
            switch frame.type {
            case .response:
                try requirePTPOK(decodePTPResponse(raw), operation: "0x9207 触发拍摄")
                return body
            case .startData:
                declaredLength = (try? PTPIPPacket.decodeStartData(frame.payload))?.totalLength
            case .data, .endData:
                let phase = try PTPIPPacket.decodeDataPhase(frame.payload)
                body.append(phase.body)
                if frame.type == .endData {
                    if let declaredLength, declaredLength != UInt64(body.count) {
                        capturedBlob = nil
                        throw Z30Error.transferFailed("数据阶段长度 \(body.count) 与声明 \(declaredLength) 不符")
                    }
                    capturedBlob = body
                    return body
                }
            default:
                throw Z30Error.dataCorrupted("数据阶段出现未预期包类型 \(frame.type.rawValue)")
            }
        }
    }
}
