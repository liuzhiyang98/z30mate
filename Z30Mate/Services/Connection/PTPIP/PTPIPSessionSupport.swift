// 职责：探针会话的配置、超时、命令协议与纯工具。策略常量集中在此，会话文件只做收发编排。
// 纪律：不重试、不分级超时；所有错误归一化为 PTPIPError；Init 原始负载透传，不写死字段顺序。
import Foundation

// MARK: - 配置（V2_PROBE_SPEC §3.4：加载即大声失败，指名字段）

struct ProbeSessionConfig: Sendable, Equatable {
    let host: String
    let port: UInt16
    let ssid: String
    /// Init_Command_Request 原始负载；GUID/FriendlyName/Version 布局 TODO(HW-01)，原样透传。
    let initPayload: Data
}

enum ProbeTimeoutBudget {
    /// 3s / 10s / 15s 唯一定义处；收发逻辑只读这里，不得散落秒数字面量。
    static func resolve() -> (connect: TimeInterval, command: TimeInterval, response: TimeInterval) {
        (connect: 3, command: 10, response: 15)
    }
}

/// 前端 ProbeCommand 的最小契约；不要求继承 V1.1 任何类型，后两个成员有默认实现。
protocol ProbeCommandProtocol: Sendable {
    var code: UInt16 { get }
    var parameters: [UInt32] { get }
    var initPayload: Data? { get }
}

extension ProbeCommandProtocol {
    var parameters: [UInt32] { [] }
    var initPayload: Data? { nil }
}

// MARK: - 一次性闸门：超时回调与网络回调竞争时只 resume 一次

final class ContinuationGate: @unchecked Sendable {
    private let lock = NSLock()
    private var fired = false

    func fire(_ body: () -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !fired else { return }
        fired = true
        body()
    }
}

// MARK: - 错误归一化与帧解析

func normalizedPTPIPError(_ error: Error) -> PTPIPError {
    if let ptp = error as? PTPIPError { return ptp }
    if error is CancellationError { return .timeout("操作取消") }
    return .transferFailed("网络错误：\(String(describing: error))")
}

func frameLength(fromHeader header: Data) throws -> Int {
    guard header.count == PTPIPPacket.headerSize else {
        throw PTPIPError.malformedFrame("帧头长度 \(header.count) 不是 \(PTPIPPacket.headerSize)")
    }
    let bytes = [UInt8](header)
    let value = UInt32(bytes[0])
        | (UInt32(bytes[1]) << 8)
        | (UInt32(bytes[2]) << 16)
        | (UInt32(bytes[3]) << 24)
    return Int(value)
}

/// 人类可读解析：包类型名 + ResponseCode 含义 + 参数逐项。未知码只标未收录，不猜测。
func describePTPIPFrame(_ frame: PTPIPFrame) -> String {
    let typeName = String(describing: frame.type)
    guard frame.type == .response,
          let response = try? PTPIPPacket.decodeResponse(frame.payload) else {
        if frame.type == .probeResponse {
            return "包类型 14 \(typeName)；负载 \(frame.payload.count) 字节，探测应答（HW-10 延时由 UI 计时）"
        }
        return "包类型 \(frame.type.rawValue) \(typeName)；负载 \(frame.payload.count) 字节，探针不解析数据阶段"
    }
    let code = String(format: "0x%04X", response.rawCode)
    let meaning = responseCodeMeaning(response.rawCode)
    let parameters = response.parameters.enumerated()
        .map { "P\($0.offset)=0x\(String(format: "%08X", $0.element))" }
        .joined(separator: ", ")
    return "包类型 7 \(typeName)；ResponseCode \(code) \(meaning)；tid=\(response.transactionID)；参数[\(parameters)]"
}

private func responseCodeMeaning(_ code: UInt16) -> String {
    switch code {
    case 0x2001: return "OK"
    case 0x2002: return "General Error"
    case 0x2003: return "Invalid Parameter"
    case 0x2004: return "Invalid Handle"
    case 0x2005: return "Operation Not Supported"
    case 0x2006: return "Device Busy"
    default: return "未收录响应码"
    }
}
