// 职责：PTP/IP 公共值类型；字段与命名逐字对齐 SPEC_V1.1 §2.3。
// 字节序由 PTPIPPacket 集中处理；模型层不碰字节拼接。
// 来源：PROTOCOL_RESEARCH.md §2.3（端口/包类型）；事件码未核验 TODO(HW-VERIFY HW-07)。
import Foundation

struct PTPIPEndpoint: Codable, Sendable, Equatable {
    let name: String
    let host: String
    let port: UInt16          // 固定 15740（PROTOCOL_RESEARCH §2.3）
    let ssid: String?         // 相机 AP 直连时填写；STA 模式 Z30 不支持（官方兼容表）
}

enum PTPIPPacketType: UInt32, Codable, Sendable {
    case initCommandRequest = 1
    case initCommandAck      = 2
    case initEventRequest    = 3
    case initEventAck        = 4
    case operationRequest    = 6
    case response            = 7
    case startData           = 9
    case data                = 0x0A
    case endData             = 0x0C
    case probeRequest        = 0x0D
    case probeResponse       = 0x0E
}   // 来源：PROTOCOL_RESEARCH §2.3（gphoto + OpenZCine）

struct PTPIPCommand: Codable, Sendable, Equatable {
    let code: UInt16                 // 见 SPEC_V1.1 §4.2 操作码表，只用已核验来源
    let transactionID: UInt32
    let parameters: [UInt32]         // 最多 5 个，顺序小端；由 PTPIPPacket 编码时校验上限
}

struct PTPIPResponse: Codable, Sendable, Equatable {
    let rawCode: UInt16              // 原始响应码，不自行改写成 Bool
    let transactionID: UInt32
    let parameters: [UInt32]
}

enum PTPIPEvent: Codable, Sendable {
    case objectAdded(ObjectAddedInfo)   // 事件码未核验 TODO(HW-VERIFY HW-07)
    case unknown(code: UInt16, parameters: [UInt32])
}

struct ObjectAddedInfo: Codable, Sendable, Equatable {
    let objectHandle: UInt32
    let objectFormat: UInt16
}
