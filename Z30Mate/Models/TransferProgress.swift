// 职责：下载进度与幂等键来源（SPEC_V1.1 §2.2 / §4.6）；纯值类型，无网络与落盘副作用。
// 幂等键三元组来自 §4.6：(objectHandle, sizeBytes, modifiedAt)。
// TODO(HW-VERIFY HW-07)：modifiedAt 在 PTP 事件中的精确字段/时区含义待真机抓包确认，本层原样承载。
import Foundation

struct TransferProgress: Codable, Sendable, Equatable {
    /// 幂等键逐字段可哈希；禁止用拼接字符串，避免分隔符与数值碰撞。
    struct IdempotencyKey: Codable, Sendable, Equatable, Hashable {
        let objectHandle: UInt32
        let sizeBytes: Int64
        let modifiedAt: UInt64
    }

    enum Phase: String, Codable, Sendable, Equatable {
        case queued
        case downloading
        case verifying
        case completed
        case failed
    }

    let objectHandle: UInt32
    let bytesReceived: Int64
    let totalBytes: Int64
    let modifiedAt: UInt64
    let phase: Phase

    var idempotencyKey: IdempotencyKey {
        IdempotencyKey(objectHandle: objectHandle, sizeBytes: totalBytes, modifiedAt: modifiedAt)
    }

    /// totalBytes ≤ 0 视为未知总长，返回 0；不产生 NaN/inf，供 UI 进度节流直接使用。
    var fraction: Double {
        guard totalBytes > 0, bytesReceived > 0 else { return 0 }
        return min(Double(bytesReceived) / Double(totalBytes), 1)
    }
}
