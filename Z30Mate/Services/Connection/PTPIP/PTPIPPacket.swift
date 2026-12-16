// 职责：PTP/IP 帧编解码纯函数；字节序与长度边界只在本文处理（SPEC_V1.1 §4.1/§4.2）。
// 事实来源：PROTOCOL_RESEARCH.md §2.3（gphoto PTP-IP + OpenZCine）。
// TODO(HW-VERIFY HW-01)：Init 阶段 GUID/FriendlyName/ProtocolVersion 字段布局未在调研文档核验，
// 本文只做「类型+原始负载」的帧外壳，探测/Init 负载的具体字段留待真机抓包确认，不写死字段顺序。
import Foundation

/// 解码后的帧：包类型 + 原始负载（不含 8 字节头）。
struct PTPIPFrame: Sendable, Equatable {
    let type: PTPIPPacketType
    let payload: Data
}

enum PTPIPPacket {
    static let headerSize = 8
    static let maxParameters = 5

    // MARK: - 帧层（纯函数）

    /// 长度字段 = 8 字节头 + payload；length 与 type 均为小端 u32。
    static func encode(type: PTPIPPacketType, payload: Data) -> Data {
        var out = Data()
        appendLE32(UInt32(headerSize + payload.count), to: &out)
        appendLE32(type.rawValue, to: &out)
        out.append(payload)
        return out
    }

    /// 解码一帧；length 必须与实际字节数一致，未知类型拒绝——不猜补、不吞异常。
    static func decode(_ frame: Data) throws -> PTPIPFrame {
        let bytes = [UInt8](frame)
        guard bytes.count >= headerSize else {
            throw PTPIPError.malformedFrame("帧长 \(bytes.count) 小于 8 字节头")
        }
        let length = readLE32(bytes, at: 0)
        guard length == UInt32(bytes.count) else {
            throw PTPIPError.malformedFrame("length=\(length) 与实收 \(bytes.count) 字节不符")
        }
        let rawType = readLE32(bytes, at: 4)
        guard let type = PTPIPPacketType(rawValue: rawType) else {
            throw PTPIPError.malformedFrame("未知包类型 \(rawType)")
        }
        return PTPIPFrame(type: type, payload: Data(bytes[headerSize...]))
    }

    // MARK: - Operation_Request / Response 负载（§4.1：code u16 + tid u32 + 参数 u32[]）

    static func encodeOperationRequest(_ command: PTPIPCommand) throws -> Data {
        guard command.parameters.count <= maxParameters else {
            throw PTPIPError.invalidInput("Operation_Request 参数超过 5 个")
        }
        var out = Data()
        appendLE16(command.code, to: &out)
        appendLE32(command.transactionID, to: &out)
        for parameter in command.parameters { appendLE32(parameter, to: &out) }
        return out
    }

    static func decodeOperationRequest(_ payload: Data) throws -> PTPIPCommand {
        let bytes = [UInt8](payload)
        guard bytes.count >= 6 else { throw PTPIPError.malformedFrame("操作请求负载短于 6 字节") }
        let code = readLE16(bytes, at: 0)
        let transactionID = readLE32(bytes, at: 2)
        let rest = bytes.count - 6
        guard rest % 4 == 0 else { throw PTPIPError.malformedFrame("参数区不是 4 字节倍数") }
        let count = rest / 4
        guard count <= maxParameters else { throw PTPIPError.invalidInput("参数超过 5 个") }
        var parameters: [UInt32] = []
        parameters.reserveCapacity(count)
        for index in 0..<count { parameters.append(readLE32(bytes, at: 6 + index * 4)) }
        return PTPIPCommand(code: code, transactionID: transactionID, parameters: parameters)
    }

    /// Response 负载与 Operation_Request 同形：code u16 + tid u32 + 参数 u32[]。
    static func encodeResponse(_ response: PTPIPResponse) throws -> Data {
        guard response.parameters.count <= maxParameters else {
            throw PTPIPError.invalidInput("Response 参数超过 5 个")
        }
        var out = Data()
        appendLE16(response.rawCode, to: &out)
        appendLE32(response.transactionID, to: &out)
        for parameter in response.parameters { appendLE32(parameter, to: &out) }
        return out
    }

    static func decodeResponse(_ payload: Data) throws -> PTPIPResponse {
        let command = try decodeOperationRequest(payload)
        return PTPIPResponse(
            rawCode: command.code,
            transactionID: command.transactionID,
            parameters: command.parameters
        )
    }

    // MARK: - 数据阶段（类型 9 / 0x0A / 0x0C，来自 PROTOCOL_RESEARCH §2.3）

    /// Start_Data 负载 = 事务号 u32 + 总长 u64（gphoto PTP/IP 基线）。
    /// TODO(HW-VERIFY HW-01)：该字段布局未在调研文档核验，真机抓包后再定稿；此处只保证小端编码正确。
    static func encodeStartData(transactionID: UInt32, totalLength: UInt64) -> Data {
        var out = Data()
        appendLE32(transactionID, to: &out)
        appendLE64(totalLength, to: &out)
        return out
    }

    static func decodeStartData(_ payload: Data) throws -> (transactionID: UInt32, totalLength: UInt64) {
        let bytes = [UInt8](payload)
        guard bytes.count == 12 else { throw PTPIPError.malformedFrame("Start_Data 负载应为 12 字节") }
        return (readLE32(bytes, at: 0), readLE64(bytes, at: 4))
    }

    /// Data/End_Data 负载：前 4 字节为事务号，其后为原始字节。
    static func encodeDataPhase(transactionID: UInt32, body: Data) -> Data {
        var out = Data()
        appendLE32(transactionID, to: &out)
        out.append(body)
        return out
    }

    static func decodeDataPhase(_ payload: Data) throws -> (transactionID: UInt32, body: Data) {
        let bytes = [UInt8](payload)
        guard bytes.count >= 4 else { throw PTPIPError.malformedFrame("数据阶段负载短于 4 字节事务号") }
        return (readLE32(bytes, at: 0), Data(bytes[4...]))
    }

    // MARK: - 探测包（0x0D/0x0E，必须应答，否则相机判主机失联）

    /// 探测包只做帧外壳；负载内容（GUID/版本）未核验，原样透传，不解析、不伪造字段。
    static func encodeProbe(type: PTPIPPacketType, payload: Data) -> Data {
        encode(type: type, payload: payload)
    }

    // MARK: - 小端原语（私有，逐字节拼装，避免平台字节序假设）

    private static func appendLE16(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(truncatingIfNeeded: value))
        data.append(UInt8(truncatingIfNeeded: value >> 8))
    }

    private static func appendLE32(_ value: UInt32, to data: inout Data) {
        for index in 0..<4 { data.append(UInt8(truncatingIfNeeded: value >> UInt32(index * 8))) }
    }

    private static func appendLE64(_ value: UInt64, to data: inout Data) {
        for index in 0..<8 { data.append(UInt8(truncatingIfNeeded: value >> UInt64(index * 8))) }
    }

    private static func readLE16(_ bytes: [UInt8], at offset: Int) -> UInt16 {
        UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }

    private static func readLE32(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        var value: UInt32 = 0
        for index in 0..<4 { value |= UInt32(bytes[offset + index]) << UInt32(index * 8) }
        return value
    }

    private static func readLE64(_ bytes: [UInt8], at offset: Int) -> UInt64 {
        var value: UInt64 = 0
        for index in 0..<8 { value |= UInt64(bytes[offset + index]) << UInt64(index * 8) }
        return value
    }
}
