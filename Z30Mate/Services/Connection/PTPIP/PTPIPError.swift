// 职责：PTP/IP 内部错误类型；公共出口一律归一化为 Z30Error（V1.1 §4.9），视图层只见 Z30Error。
// additive：本文件独立，不改 Z30Error 任何已有 case。
// 响应码纪律：不把任意非 OK 码吞成成功；原始码只在此承载，OK 判定待真机 TODO(HW-VERIFY HW-01)。
import Foundation

enum PTPIPError: Error, Sendable, Equatable {
    case invalidInput(String)              // → Z30Error.invalidInput
    case malformedFrame(String)            // → Z30Error.dataCorrupted；帧头/负载长度非法
    case blockedReadOnly(String)           // → Z30Error.propertyReadOnly；发包前本地拦截
    case cameraRejected(rawCode: UInt16)   // → Z30Error.cameraRejected；原始码不改写
    case timeout(String)                   // → Z30Error.cameraTimeout
    case pairRequired                      // → Z30Error.pairingRequired；配对本轮未实现 TODO(HW-VERIFY HW-03)
    case transferFailed(String)            // → Z30Error.transferFailed
    case unsupported(String)               // → Z30Error.cameraUnsupported；未核验能力

    /// 归一化到公共错误类型；调用方只判断 Z30Error 一种。
    func asZ30Error() -> Z30Error {
        switch self {
        case .invalidInput(let field):
            return .invalidInput(field)
        case .malformedFrame(let reason):
            return .dataCorrupted("PTP 帧格式错误：\(reason)")
        case .blockedReadOnly(let property):
            return .propertyReadOnly(property)
        case .cameraRejected(let rawCode):
            return .cameraRejected(String(format: "0x%04X", rawCode))
        case .timeout(let operation):
            return .cameraTimeout(operation)
        case .pairRequired:
            return .pairingRequired
        case .transferFailed(let reason):
            return .transferFailed(reason)
        case .unsupported(let operation):
            return .cameraUnsupported(operation)
        }
    }
}
