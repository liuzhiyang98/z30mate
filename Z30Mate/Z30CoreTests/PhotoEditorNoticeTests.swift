// 职责：一键出片成功提示的文案回归（QA P2-02）。守 identity 不说谎这条 P0 级语义。
// PhotoEditorNotice.make 是 Foundation 纯函数，测试只需 CoreGraphics 造 1×1 占位 CGImage，
// 不引入 SwiftUI，也不改前端文件。Mac+Xcode 下执行；Windows 本轮只做静态核对。
import XCTest
import CoreGraphics
@testable import Z30Core

final class PhotoEditorNoticeTests: XCTestCase {
    func testIdentityWithoutWatermarkSaysNoAdjustment() throws {
        let notice = PhotoEditorNotice.make(
            for: try result(), watermarkOn: false
        )
        XCTAssertEqual(notice, "本次未做画面调整，已导出副本")
        XCTAssertFalse(notice.contains("已自动调整"))
    }

    func testIdentityWithWatermarkUsesDowngradeCopy() throws {
        let notice = PhotoEditorNotice.make(
            for: try result(), watermarkOn: true
        )
        XCTAssertEqual(notice, "未获取到自动增强建议，已按原图加参数水印")
    }

    func testSystemFilterAppliedSaysAutoAdjusted() throws {
        let notice = PhotoEditorNotice.make(
            for: try result(applied: ["CIExposureAdjust"]), watermarkOn: true
        )
        XCTAssertTrue(notice.contains("已自动调整明暗与色彩"))
        XCTAssertTrue(notice.hasSuffix("已加参数水印"))
    }

    func testSkippedFiltersAreReported() throws {
        let notice = PhotoEditorNotice.make(
            for: try result(
                applied: ["CIExposureAdjust"],
                skipped: ["CIVibrance"]
            ),
            watermarkOn: false
        )
        XCTAssertTrue(notice.contains("部分增强已跳过"))
        XCTAssertTrue(notice.contains("已自动调整明暗与色彩"))
    }

    func testSceneOnlyDoesNotClaimSystemAdjustment() throws {
        let notice = PhotoEditorNotice.make(
            for: try result(style: .landscape), watermarkOn: false
        )
        XCTAssertEqual(notice, "未获取到自动增强建议，已套用风光风格")
        XCTAssertFalse(notice.contains("已自动调整明暗与色彩"))
    }

    func testSystemAndSceneComposeInOrder() throws {
        let notice = PhotoEditorNotice.make(
            for: try result(applied: ["CIExposureAdjust"], style: .portrait),
            watermarkOn: false
        )
        XCTAssertEqual(notice, "已自动调整明暗与色彩 · 已套用人像风格")
    }

    // MARK: - 构造

    /// AutoEnhanceResult 是只 Sendable 的结果类型；测试只需一个合法占位 CGImage。
    private func result(
        applied: [String] = [],
        style: SceneEnhanceStyle = .neutral,
        skipped: [String] = []
    ) throws -> AutoEnhanceResult {
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: 1, height: 1, bitsPerComponent: 8,
                bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        let image = try XCTUnwrap(context.makeImage())
        return AutoEnhanceResult(
            image: image,
            appliedSystemFilters: applied,
            appliedSceneStyle: style,
            skippedFilters: skipped
        )
    }
}
