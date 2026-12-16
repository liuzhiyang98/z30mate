// 职责：属性码、编码方式、读写结果类型；签名逐字对齐 SPEC_V1.1 §2.3。
// 属性码全部来自 PROTOCOL_RESEARCH.md §2.1；未核验机型行为以 TODO(HW-VERIFY) 标注。
import Foundation

enum DeviceProperty: UInt16, Codable, Sendable, CaseIterable {
    case whiteBalance        = 0x5005
    case aperture            = 0x5007   // f×100，可写
    case focalLength         = 0x5008   // 只读
    case shutter             = 0x500D   // 实测只读（D13）；Z30 同样只读待 TODO(HW-VERIFY HW-05)
    case exposureMode        = 0x500E   // 可写
    case iso                 = 0x500F   // 可写
    case exposureCompensation = 0x5010
}   // 全部来自 PROTOCOL_RESEARCH §2.1

enum PropertyEncoding: Codable, Sendable {
    case exposureModeCode   // 1=M 2=AUTO 3=A 4=S 5=P
    case apertureTimes100   // UInt32(round(f × 100))
    case nativeISO          // 原生值
    case shutterTenthMs     // 0.1ms 单位；只读
    case signed16           // 曝光补偿
    case nikonEnum          // 白平衡；具体枚举值未核验 TODO(HW-VERIFY HW-05)
}

struct PropertyReadResult: Codable, Sendable, Equatable {
    let property: DeviceProperty
    let raw: UInt32
    let decoded: ParameterValue?
    let waitMilliseconds: UInt64   // 写入后回读等待；Z50II ≈450ms，Z30 待 TODO(HW-VERIFY HW-04)
}

struct PropertyWriteResult: Codable, Sendable, Equatable {
    let property: DeviceProperty
    let outcome: WriteOutcome
    let verifiedByReadback: Bool

    enum WriteOutcome: Codable, Sendable, Equatable {
        case written
        case rejectedByDevice(rawCode: UInt16)   // 例：D13 中 Z50II 的拒写码，Z30 待 TODO(HW-VERIFY HW-05)
        case blockedReadOnly                     // 本地拦截，未发包
    }
}
