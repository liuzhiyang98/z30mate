// 职责：非破坏性编辑状态——只存参数，不存像素；原 PHAsset 永不写入。
// 契约：SPEC_V1.1 §0.3 术语「非破坏性编辑」+ §2.3 类型签名。
import Foundation

struct EditSession: Codable, Sendable, Equatable {
    let assetLocalIdentifier: String
    /// nil 表示不裁剪；归一化坐标以左上角为原点，x/y/width/height 均在 0...1。
    var cropRectNormalized: CGRectValue?
    /// 顺时针 90° 的圈数，取值 0...3；渲染器按 quarterTurns × π/2 旋转。
    var rotationQuarterTurns: Int
    var watermark: WatermarkSpec

    init(
        assetLocalIdentifier: String,
        cropRectNormalized: CGRectValue? = nil,
        rotationQuarterTurns: Int = 0,
        watermark: WatermarkSpec = .default
    ) {
        self.assetLocalIdentifier = assetLocalIdentifier
        self.cropRectNormalized = cropRectNormalized
        self.rotationQuarterTurns = rotationQuarterTurns
        self.watermark = watermark
    }
}

/// 自研纯值矩形，避免 Models 层 import CoreGraphics；坐标系与 UIKit 一致（左上原点、y 向下）。
struct CGRectValue: Codable, Sendable, Equatable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    /// 默认整幅图，便于只改水印时构造会话。
    init(x: Double = 0, y: Double = 0, width: Double = 1, height: Double = 1) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}
