// 职责：探针抓包日志。@MainActor 环形缓冲只留最近 500 条，导出只读不改状态（分享失败不静默清空）。
// 行格式固定：时间戳 | TX/RX | 通道 | 包类型码+名 | length | payload 十六进制 | 解析结果 | HW 编号标签。
import Foundation
import SwiftUI

struct ProbeLogEntry: Sendable, Equatable {
    enum Direction: String, Sendable { case tx = "TX", rx = "RX" }
    enum Channel: String, Sendable { case command = "命令", event = "事件" }

    let timestamp: Date
    let direction: Direction
    let channel: Channel
    let packetTypeCode: UInt32
    let packetTypeName: String
    let length: Int
    /// 完整帧原始字节（含 8 字节头）：HW-01 需用 length/type 与实收逐字节对照。
    let payload: Data
    let parsed: String
}

@MainActor
final class ProbeLogStore: ObservableObject {
    static let capacity = 500

    @Published private(set) var entries: [ProbeLogEntry] = []
    private var lines: [String] = []

    var count: Int { entries.count }

    /// 首条到末条的时间跨度；不足两条时为 0。
    var timeSpan: TimeInterval {
        guard let first = entries.first?.timestamp, let last = entries.last?.timestamp else { return 0 }
        return max(0, last.timeIntervalSince(first))
    }

    func append(_ entry: ProbeLogEntry, hwTag: String = "-") {
        lines.append(Self.format(entry, hwTag: hwTag))
        entries.append(entry)
        if lines.count > Self.capacity {
            let drop = lines.count - Self.capacity
            lines.removeFirst(drop)
            entries.removeFirst(drop)
        }
    }

    /// 只读导出：不修改缓冲；分享失败由调用方提示，绝不在这里清空。
    func exportText() -> String {
        lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
    }

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        formatter.timeZone = .current
        return formatter
    }()

    private static func format(_ entry: ProbeLogEntry, hwTag: String) -> String {
        let timestamp = timestampFormatter.string(from: entry.timestamp)
        let code = String(format: "0x%02X", entry.packetTypeCode)
        let hex = entry.payload.map { String(format: "%02X", $0) }.joined()
        return "\(timestamp) | \(entry.direction.rawValue) | \(entry.channel.rawValue) | \(code) \(entry.packetTypeName) | \(entry.length) | \(hex) | \(entry.parsed) | \(hwTag)"
    }
}
