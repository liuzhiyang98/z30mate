// 职责：主 App 侧 PTP 指令值与响应解码的最小共享工具；复用已编译的会话层，不新写网络栈。
// [未真机验证] 所有操作码来自公开调研，Z30 真机未跑；响应码只认 0x2001，非 OK 一律不吞成成功。
import Foundation

/// 主 App 指令值；满足 ProbeCommandProtocol，不依赖探针 target 的 ProbeCommand enum。
struct PTPOperationCommand: ProbeCommandProtocol, Sendable, Equatable {
    let code: UInt16
    let parameters: [UInt32]
    let initPayload: Data?

    init(code: UInt16, parameters: [UInt32] = [], initPayload: Data? = nil) {
        self.code = code
        self.parameters = parameters
        self.initPayload = initPayload
    }
}

/// 属性读取操作码：曝光挡位用 GetDevicePropDesc，其余用 GetDevicePropValue。[未真机验证]
func readOperationCode(for property: DeviceProperty) -> UInt16 {
    property == .exposureMode ? 0x1014 : 0x1015
}

/// 属性写入 0x1016 SetDevicePropValue，参数布局 [属性码, 值]。[未真机验证] Z30 可写性未验证。
func writeOperationCode(for property: DeviceProperty) -> UInt16 {
    _ = property
    return 0x1016
}

/// 把任何底层错误归一化为视图层唯一可见的 Z30Error。
func asZ30Error(_ error: Error) -> Z30Error {
    if let z30 = error as? Z30Error { return z30 }
    if let ptp = error as? PTPIPError { return ptp.asZ30Error() }
    return .system(String(describing: error))
}

/// 从 readResponse 返回的整帧原始字节解出 Response；解不出一律 dataCorrupted，不猜字段。
func decodePTPResponse(_ raw: Data) throws -> PTPIPResponse {
    let frame: PTPIPFrame
    do {
        frame = try PTPIPPacket.decode(raw)
    } catch {
        throw asZ30Error(error)
    }
    guard frame.type == .response else {
        throw Z30Error.dataCorrupted("期望 Response(7)，实收包类型 \(frame.type.rawValue)")
    }
    do {
        return try PTPIPPacket.decodeResponse(frame.payload)
    } catch {
        throw asZ30Error(error)
    }
}

/// OK 码判定：非 0x2001 原样带出十六进制，不改写成成功。
func requirePTPOK(_ response: PTPIPResponse, operation: String) throws {
    guard response.rawCode == 0x2001 else {
        let code = String(format: "0x%04X", response.rawCode)
        throw Z30Error.cameraRejected("\(operation) 返回码 \(code)")
    }
}

/// 会话提供的发送通道：输入操作码与参数，返回整帧原始字节。由 PTPCameraConnection 注入。
struct PTPPropertyTransport: Sendable {
    let send: @Sendable (UInt16, [UInt32]) async throws -> Data
}
