// 职责：SPEC §5.3 两条景深向量的 XCTest 断言；Mac+Xcode 下执行，Windows 环境仅静态核对。
import XCTest
@testable import Z30Core

final class DepthCalculatorTests: XCTestCase {
    /// f=50mm, N=1.8, s=2m, c=0.02mm → H≈69.49m, Dn≈1.95m, Df≈2.06m。
    func testPortraitVectorWithinHalfPercent() throws {
        let result = try DepthCalculator.calculate(
            focalLengthMm: 50,
            aperture: 1.8,
            focusDistanceM: 2.0,
            cocMm: 0.02
        )
        XCTAssertEqual(result.hyperfocalDistanceM, 69.49, accuracy: 69.49 * 0.005)
        XCTAssertEqual(result.nearLimitM, 1.945, accuracy: 1.945 * 0.005)
        XCTAssertEqual(result.farLimitM ?? -1, 2.058, accuracy: 2.058 * 0.005)
        XCTAssertNotNil(result.farLimitM)
        XCTAssertEqual(result.equivalentFocalLengthMm, 75, accuracy: 0.001)
        XCTAssertEqual(result.equivalentAperture, 2.7, accuracy: 0.001)
        XCTAssertEqual(result.cocMm, 0.02, accuracy: 0.0001)
    }

    /// f=24mm, N=8, s=3.624m → s 等于超焦距，远界必须是 nil 而不是哨兵值。
    func testHyperfocalVectorFarLimitIsNil() throws {
        let result = try DepthCalculator.calculate(
            focalLengthMm: 24,
            aperture: 8,
            focusDistanceM: 3.624,
            cocMm: 0.02
        )
        XCTAssertEqual(result.hyperfocalDistanceM, 3.624, accuracy: 3.624 * 0.005)
        XCTAssertEqual(result.nearLimitM, 1.812, accuracy: 1.812 * 0.005)
        XCTAssertNil(result.farLimitM)
        XCTAssertNil(result.totalDepthM)
    }

    func testInvalidInputNamesField() {
        XCTAssertThrowsError(
            try DepthCalculator.calculate(
                focalLengthMm: 0,
                aperture: 1.8,
                focusDistanceM: 2.0
            )
        ) { error in
            guard case Z30Error.invalidInput(let field) = error else {
                return XCTFail("期望 Z30Error.invalidInput，实际 \(error)")
            }
            XCTAssertTrue(field.contains("focalLengthMm"))
        }
    }
}
