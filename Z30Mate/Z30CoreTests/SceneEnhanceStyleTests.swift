// 职责：SPEC_V1.1 §3A.1/§3A.2 场景风格映射与系数表的纯函数断言；Mac+Xcode 下执行，
// 本轮 Windows 环境只做静态核对。系数是 App 审美 r0 初值，不是尼康事实。
import XCTest
@testable import Z30Core

final class SceneEnhanceStyleTests: XCTestCase {
    func testSixCategoriesMatchScenePresetJSONVerbatim() {
        XCTAssertEqual(SceneEnhanceStyle(category: "人像"), .portrait)
        XCTAssertEqual(SceneEnhanceStyle(category: "风光"), .landscape)
        XCTAssertEqual(SceneEnhanceStyle(category: "夜景"), .night)
        XCTAssertEqual(SceneEnhanceStyle(category: "运动"), .sports)
        XCTAssertEqual(SceneEnhanceStyle(category: "视频"), .video)
        XCTAssertEqual(SceneEnhanceStyle(category: "室内"), .indoor)
    }

    func testUnknownAndNilFallBackToNeutral() {
        XCTAssertEqual(SceneEnhanceStyle(category: nil), .neutral)
        XCTAssertEqual(SceneEnhanceStyle(category: "静物"), .neutral)
        XCTAssertEqual(SceneEnhanceStyle(category: "人像 "), .neutral)
    }

    func testNeutralHasNoAdjustment() {
        let style = SceneEnhanceStyle.neutral
        XCTAssertEqual(style.vibranceDelta, 0)
        XCTAssertEqual(style.saturationDelta, 0)
        XCTAssertEqual(style.contrastDelta, 0)
        XCTAssertEqual(style.brightnessDelta, 0)
    }

    func testCoefficientTableMatchesSpec() {
        assert(style: .portrait, v: 0.10, s: 0.00, c: 0.03, b: 0.02)
        assert(style: .landscape, v: 0.25, s: 0.08, c: 0.06, b: 0.00)
        assert(style: .night, v: 0.05, s: -0.05, c: 0.10, b: 0.03)
        assert(style: .sports, v: 0.15, s: 0.04, c: 0.08, b: 0.00)
        assert(style: .video, v: 0.05, s: -0.02, c: 0.02, b: 0.00)
        assert(style: .indoor, v: 0.12, s: 0.03, c: 0.04, b: 0.04)
    }

    func testAllDeltasStayInsideFilterLegalRanges() {
        for style in SceneEnhanceStyle.allCases {
            XCTAssertEqual(SceneEnhanceStyle.allCases.count, 7)
            XCTAssertGreaterThanOrEqual(style.vibranceDelta, -1)
            XCTAssertLessThanOrEqual(style.vibranceDelta, 1)
            // 断言系数表原值，不先 clamp 再断言——否则任何越界系数都会被夹回区间而恒真。
            let saturation = 1 + style.saturationDelta
            let contrast = 1 + style.contrastDelta
            let brightness = style.brightnessDelta
            XCTAssertGreaterThanOrEqual(saturation, 0)
            XCTAssertLessThanOrEqual(saturation, 3)
            XCTAssertGreaterThanOrEqual(contrast, 0)
            XCTAssertLessThanOrEqual(contrast, 4)
            XCTAssertGreaterThanOrEqual(brightness, -1)
            XCTAssertLessThanOrEqual(brightness, 1)
        }
    }

    private func assert(
        style: SceneEnhanceStyle, v: Double, s: Double, c: Double, b: Double,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(style.vibranceDelta, v, accuracy: 0.0001, file: file, line: line)
        XCTAssertEqual(style.saturationDelta, s, accuracy: 0.0001, file: file, line: line)
        XCTAssertEqual(style.contrastDelta, c, accuracy: 0.0001, file: file, line: line)
        XCTAssertEqual(style.brightnessDelta, b, accuracy: 0.0001, file: file, line: line)
    }
}
