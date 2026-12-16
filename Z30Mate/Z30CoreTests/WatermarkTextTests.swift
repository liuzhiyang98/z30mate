// 职责：SPEC_V1.1 §3.3 水印格式化的纯函数断言；无真机依赖，Mac+Xcode 下可直接跑。
// 本轮 Windows 环境只能静态核对，不声称已执行测试。
import XCTest
@testable import Z30Core

final class WatermarkTextTests: XCTestCase {
    /// 集中构造 PhotoMeta：只有被测字段可变，其余保持合法非 nil，避免测试间漂移。
    private func meta(
        cameraModel: String? = "Z30",
        aperture: Double? = 5.6,
        exposureTimeSec: Double? = 1.0 / 125,
        iso: Int? = 200,
        focalLengthMm: Double? = 35,
        focalLengthIn35mmMm: Double? = nil,
        missingTags: [String] = []
    ) -> PhotoMeta {
        PhotoMeta(
            assetLocalIdentifier: "test-asset",
            fileName: "DSC_0001.JPG",
            fileFormat: .jpeg,
            rawUTI: "public.jpeg",
            pixelWidth: 6000,
            pixelHeight: 4000,
            cameraMake: "NIKON CORPORATION",
            cameraModel: cameraModel,
            lensModel: nil,
            focalLengthMm: focalLengthMm,
            focalLengthIn35mmMm: focalLengthIn35mmMm,
            aperture: aperture,
            exposureTimeSec: exposureTimeSec,
            iso: iso,
            exposureBiasEV: nil,
            dateTimeOriginal: nil,
            flashFired: nil,
            orientation: 1,
            partial: false,
            missingTags: missingTags
        )
    }

    func testAllFiveFieldsFollowSpecOrder() {
        XCTAssertEqual(
            WatermarkText.line(meta: meta(), spec: .default),
            "1/125 · f/5.6 · ISO 200 · 35mm · Z30"
        )
    }

    func testShutterAtOrAboveOneSecondUsesSeconds() {
        let line = WatermarkText.line(meta: meta(exposureTimeSec: 2), spec: .default)
        XCTAssertEqual(line, "2s · f/5.6 · ISO 200 · 35mm · Z30")
    }

    func testMissingFieldsAreOmittedWithoutPlaceholders() {
        let line = WatermarkText.line(
            meta: meta(aperture: nil, iso: nil, focalLengthMm: nil, cameraModel: nil),
            spec: .default
        )
        XCTAssertEqual(line, "1/125")
    }

    func testEquivalentFocalLengthNeedsMissingTagAnnotation() {
        let annotated = meta(
            focalLengthMm: nil,
            focalLengthIn35mmMm: 52.5,
            missingTags: [EXIFTagNormalizer.Key.focalLength35]
        )
        XCTAssertEqual(WatermarkText.segment(.focalLength, meta: annotated), "52.5mm(等效)")

        let unannotated = meta(focalLengthMm: nil, focalLengthIn35mmMm: 52.5)
        XCTAssertNil(WatermarkText.segment(.focalLength, meta: unannotated))
    }

    func testNoUsableFieldReturnsNilAndSpokenFallback() {
        let empty = meta(
            cameraModel: nil, aperture: nil, exposureTimeSec: nil,
            iso: nil, focalLengthMm: nil
        )
        XCTAssertNil(WatermarkText.line(meta: empty, spec: .default))
        XCTAssertEqual(WatermarkText.spoken(meta: empty, spec: .default), "无可用参数")
    }

    func testFieldOrderFollowsSpecArray() {
        let spec = WatermarkSpec(fields: [.iso, .shutter])
        XCTAssertEqual(WatermarkText.line(meta: meta(), spec: spec), "ISO 200 · 1/125")
    }

    /// fields = [] 是调用方显式关闭水印的信号；渲染器据此跳过文字合成而不抛 .editingFailed。
    func testEmptyFieldsRepresentWatermarkOff() {
        let off = WatermarkSpec(fields: [])
        XCTAssertNil(WatermarkText.line(meta: meta(), spec: off))
        XCTAssertEqual(WatermarkText.spoken(meta: meta(), spec: off), "未添加水印")
    }

    /// DESIGN r1 §4 不变量：S≥320 时单段在 16px 下不可能超 maxW。
    /// 按设计 §2 的等宽步进 0.6×T 做纯算术守卫，测试层因此不需要引入 UIKit。
    func testSingleSegmentFitsAtSixteenPixelsOnSmallestImage() {
        let shortSide = 320.0
        let margin = shortSide * 0.04
        let maxWidth = shortSide - 2 * margin   // 最坏情况：正方图，长边=短边
        for sample in ["1/125", "f/5.6", "ISO 200", "35mm", "Z30"] {
            let estimatedWidth = Double(sample.count) * 0.6 * 16
            XCTAssertLessThanOrEqual(
                estimatedWidth, maxWidth, "\(sample) 在 16px 下应可容纳"
            )
        }
    }

    func testNonPositiveNumbersAreOmitted() {
        let invalid = meta(aperture: -1, exposureTimeSec: 0, iso: -5)
        XCTAssertNil(WatermarkText.segment(.aperture, meta: invalid))
        XCTAssertNil(WatermarkText.segment(.shutter, meta: invalid))
        XCTAssertNil(WatermarkText.segment(.iso, meta: invalid))
    }
}
