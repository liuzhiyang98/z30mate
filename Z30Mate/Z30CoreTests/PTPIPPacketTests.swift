// 职责：SPEC_V1.1 §4.1/§4.2 帧结构的字节级往返与错误边界断言；无真机依赖。
// 操作码只用 PROTOCOL_RESEARCH.md §2.2 已核验值（GetDevicePropValue 0x1015、拒写码 0x201C）。
// 本轮 Windows 环境只做静态核对，不声称已执行测试或真机验证。
import XCTest
@testable import Z30Core

final class PTPIPPacketTests: XCTestCase {

    /// §4.1 字节样例：Operation_Request(code=0x1015, tid=1, params=[0x500E])。
    /// 期望：length=18(0x12) 小端 / type=6 小端 / code 15 10 / tid 01 00 00 00 / param 0E 50 00 00。
    private let operationBytes: [UInt8] = [
        0x12, 0x00, 0x00, 0x00,   // length = 8 + 10
        0x06, 0x00, 0x00, 0x00,   // type = 6 Operation_Request
        0x15, 0x10,               // code = 0x1015（小端）
        0x01, 0x00, 0x00, 0x00,   // transactionID = 1
        0x0E, 0x50, 0x00, 0x00    // parameter[0] = 0x500E（小端）
    ]

    func testOperationRequestEncodesExactSpecBytes() throws {
        let command = PTPIPCommand(code: 0x1015, transactionID: 1, parameters: [0x500E])
        let payload = try PTPIPPacket.encodeOperationRequest(command)
        let frame = PTPIPPacket.encode(type: .operationRequest, payload: payload)
        XCTAssertEqual([UInt8](frame), operationBytes)
    }

    func testFrameDecodeRoundTripsOperationRequest() throws {
        let frame = try PTPIPPacket.decode(Data(operationBytes))
        XCTAssertEqual(frame.type, .operationRequest)
        XCTAssertEqual(frame.payload.count, 10)
        let command = try PTPIPPacket.decodeOperationRequest(frame.payload)
        XCTAssertEqual(command.code, 0x1015)
        XCTAssertEqual(command.transactionID, 1)
        XCTAssertEqual(command.parameters, [0x500E])
    }

    func testLengthAndTypeAreLittleEndian() throws {
        let frame = Data(operationBytes)
        XCTAssertEqual(Array(frame[0..<4]), [0x12, 0x00, 0x00, 0x00])
        XCTAssertEqual(Array(frame[4..<8]), [0x06, 0x00, 0x00, 0x00])
    }

    func testResponsePayloadRoundTripsRejectCode() throws {
        let response = PTPIPResponse(rawCode: 0x201C, transactionID: 7, parameters: [0x500D])
        let payload = try PTPIPPacket.encodeResponse(response)
        let frame = PTPIPPacket.encode(type: .response, payload: payload)
        let decoded = try PTPIPPacket.decode(frame)
        XCTAssertEqual(decoded.type, .response)
        let result = try PTPIPPacket.decodeResponse(decoded.payload)
        XCTAssertEqual(result.rawCode, 0x201C)
        XCTAssertEqual(result.transactionID, 7)
        XCTAssertEqual(result.parameters, [0x500D])
    }

    func testProbeRequestAndResponseFrameShellRoundTrip() throws {
        for type in [PTPIPPacketType.probeRequest, .probeResponse] {
            let body = Data([0xAA, 0xBB])
            let frame = PTPIPPacket.encodeProbe(type: type, payload: body)
            let decoded = try PTPIPPacket.decode(frame)
            XCTAssertEqual(decoded.type, type)
            XCTAssertEqual(decoded.payload, body)
        }
    }

    func testStartDataUsesLittleEndianU64() throws {
        let payload = PTPIPPacket.encodeStartData(transactionID: 3, totalLength: 0x0000_0001_0000_0000)
        XCTAssertEqual(Array(payload), [0x03, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0])
        let decoded = try PTPIPPacket.decodeStartData(payload)
        XCTAssertEqual(decoded.transactionID, 3)
        XCTAssertEqual(decoded.totalLength, 0x0000_0001_0000_0000)
    }

    func testDataPhaseRoundTripsBody() throws {
        let body = Data([0x01, 0x02, 0x03])
        let payload = PTPIPPacket.encodeDataPhase(transactionID: 4, body: body)
        let decoded = try PTPIPPacket.decodeDataPhase(payload)
        XCTAssertEqual(decoded.transactionID, 4)
        XCTAssertEqual(decoded.body, body)
    }

    func testWrongLengthIsRejected() {
        var bad = operationBytes
        bad[0] = 0x13  // length=19 但实收 18 字节
        XCTAssertThrowsError(try PTPIPPacket.decode(Data(bad))) { error in
            guard case .malformedFrame = error as? PTPIPError else {
                return XCTFail("期望 malformedFrame，实际 \(error)")
            }
        }
    }

    func testUnknownPacketTypeIsRejected() {
        var bad = Array(operationBytes[0..<8])
        bad[4] = 0x05  // 类型 5 不属于已核验包类型
        XCTAssertThrowsError(try PTPIPPacket.decode(Data(bad))) { error in
            guard case .malformedFrame = error as? PTPIPError else {
                return XCTFail("期望 malformedFrame，实际 \(error)")
            }
        }
    }

    func testMoreThanFiveParametersIsRejected() {
        let command = PTPIPCommand(code: 0x1015, transactionID: 1, parameters: [1, 2, 3, 4, 5, 6])
        XCTAssertThrowsError(try PTPIPPacket.encodeOperationRequest(command)) { error in
            guard case .invalidInput = error as? PTPIPError else {
                return XCTFail("期望 invalidInput，实际 \(error)")
            }
        }
    }
}
