// 职责：SPEC_V1.1 §4.4 参数值编码的字节/数值断言；无真机依赖。
// 编码值来自 PROTOCOL_RESEARCH.md §2.1 与 §4.4：挡位 1..5、光圈 f×100、快门 0.1ms、曝光补偿 s16。
// 本轮 Windows 环境只做静态核对，不声称已执行测试或真机验证。
import XCTest
@testable import Z30Core

final class PropertyCodecTests: XCTestCase {

    // MARK: - 挡位 0x500E

    func testExposureModeCodes() {
        XCTAssertEqual(PropertyCodec.encodeExposureMode(.m), 1)
        XCTAssertEqual(PropertyCodec.encodeExposureMode(.auto), 2)
        XCTAssertEqual(PropertyCodec.encodeExposureMode(.a), 3)
        XCTAssertEqual(PropertyCodec.encodeExposureMode(.s), 4)
        XCTAssertEqual(PropertyCodec.encodeExposureMode(.p), 5)
        XCTAssertEqual(PropertyCodec.decodeExposureMode(3), .a)
    }

    func testUnknownExposureModeReturnsNil() {
        XCTAssertNil(PropertyCodec.decodeExposureMode(0))
        XCTAssertNil(PropertyCodec.decodeExposureMode(6))
        XCTAssertNil(PropertyCodec.decodeExposureMode(0xFFFF_FFFF))
    }

    // MARK: - 光圈 0x5007：f×100

    func testApertureTimesHundred() throws {
        XCTAssertEqual(try PropertyCodec.encodeAperture(5.6), 560)
        XCTAssertEqual(try PropertyCodec.encodeAperture(2.8), 280)
        XCTAssertEqual(PropertyCodec.decodeAperture(560), 5.6, accuracy: 0.0001)
    }

    func testInvalidApertureIsRejected() {
        for value in [0.0, -1.0, Double.nan, Double.infinity] {
            XCTAssertThrowsError(try PropertyCodec.encodeAperture(value)) { error in
                guard case .invalidInput = error as? PTPIPError else {
                    return XCTFail("期望 invalidInput，实际 \(error)")
                }
            }
        }
    }

    // MARK: - ISO 0x500F

    func testISOIsNativeValue() throws {
        XCTAssertEqual(try PropertyCodec.encodeISO(400), 400)
        XCTAssertEqual(PropertyCodec.decodeISO(6400), 6400)
        XCTAssertThrowsError(try PropertyCodec.encodeISO(0))
    }

    // MARK: - 快门 0x500D：只读，本地拦截

    func testShutterDecodeFromTenthMilliseconds() {
        let value = PropertyCodec.decodeShutter(80)   // 80 × 0.1ms = 8ms ≈ 1/125
        XCTAssertEqual(value.rawTenthMs, 80)
        XCTAssertEqual(value.display, "1/125")
        XCTAssertEqual(PropertyCodec.decodeShutter(20_000).display, "2s")
    }

    func testShutterWriteIsBlockedLocallyBeforeAnyPacket() {
        let shutter = PropertyCodec.decodeShutter(80)
        XCTAssertThrowsError(
            try PropertyCodec.encodeForWrite(.shutter, .shutter(shutter))
        ) { error in
            XCTAssertEqual(error as? PTPIPError, .blockedReadOnly("0x500D"))
        }
        // 即使值类型不匹配，也先按属性码拦截——不进入编码、更不发包。
        XCTAssertThrowsError(
            try PropertyCodec.encodeForWrite(.shutter, .aperture(5.6))
        ) { error in
            XCTAssertEqual(error as? PTPIPError, .blockedReadOnly("0x500D"))
        }
    }

    // MARK: - 曝光补偿 0x5010：s16 符号扩展

    func testExposureCompensationSignExtension() {
        XCTAssertEqual(PropertyCodec.encodeExposureCompensation(-2), 0xFFFF_FFFE)
        XCTAssertEqual(PropertyCodec.encodeExposureCompensation(2), 2)
        XCTAssertEqual(PropertyCodec.decodeExposureCompensation(0xFFFF_FFFE), -2)
        XCTAssertEqual(PropertyCodec.decodeExposureCompensation(0x0000_7FFF), 32_767)
        XCTAssertEqual(PropertyCodec.decodeExposureCompensation(0xFFFF_8000), -32_768)
    }

    // MARK: - 写入统一入口

    func testWritablePropertiesEncode() throws {
        XCTAssertEqual(try PropertyCodec.encodeForWrite(.aperture, .aperture(5.6)), 560)
        XCTAssertEqual(try PropertyCodec.encodeForWrite(.exposureMode, .exposureMode(.a)), 3)
        XCTAssertEqual(try PropertyCodec.encodeForWrite(.iso, .iso(400)), 400)
        XCTAssertEqual(try PropertyCodec.encodeForWrite(.exposureCompensation, .exposureCompensation(-1)), 0xFFFF_FFFF)
    }

    func testMismatchedValueTypeIsRejected() {
        XCTAssertThrowsError(
            try PropertyCodec.encodeForWrite(.iso, .aperture(5.6))
        ) { error in
            guard case .invalidInput = error as? PTPIPError else {
                return XCTFail("期望 invalidInput，实际 \(error)")
            }
        }
    }

    func testInternalErrorNormalizesToPublicZ30Error() {
        XCTAssertEqual(
            PTPIPError.blockedReadOnly("0x500D").asZ30Error(),
            .propertyReadOnly("0x500D")
        )
        XCTAssertEqual(
            PTPIPError.cameraRejected(rawCode: 0x201C).asZ30Error(),
            .cameraRejected("0x201C")
        )
        XCTAssertEqual(PTPIPError.pairRequired.asZ30Error(), .pairingRequired)
    }
}
