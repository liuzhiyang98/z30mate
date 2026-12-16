// 职责：参数水印的可序列化配置；纯值类型，只依赖 Foundation，不引入 UIKit/CoreGraphics。
// 契约：SPEC_V1.1 §2.3 字段与默认值 + §3.4 exportExif 开关（默认 true）。
import Foundation

struct WatermarkSpec: Codable, Sendable, Equatable {
    /// 有序字段列表：渲染顺序即数组顺序，不在渲染器里另排。
    enum Field: String, Codable, Sendable, CaseIterable {
        case shutter, aperture, iso, focalLength, cameraModel
    }

    enum Placement: String, Codable, Sendable, CaseIterable {
        case bottomLeft, bottomRight, topLeft, topRight
    }

    enum Background: String, Codable, Sendable, CaseIterable {
        case translucentBlack, none
    }

    var fields: [Field]
    var placement: Placement
    var background: Background
    var fontPointSize: Double
    var opacity: Double
    /// 全剥离开关：false 时导出纯像素图，不写任何 EXIF；默认 true（保留基础、剥离 GPS/MakerNote）。
    var exportExif: Bool

    /// 自定义 init 集中默认值，避免调用点各自拼参数导致默认值漂移。
    init(
        fields: [Field] = Field.allCases,
        placement: Placement = .bottomLeft,
        background: Background = .translucentBlack,
        fontPointSize: Double = 14,
        opacity: Double = 0.9,
        exportExif: Bool = true
    ) {
        self.fields = fields
        self.placement = placement
        self.background = background
        self.fontPointSize = fontPointSize
        self.opacity = opacity
        self.exportExif = exportExif
    }

    static let `default` = WatermarkSpec()

    /// 非法配置不在这里抛错：模型层保持纯数据，范围校验由 EditingService.render 统一做。
    static let fontPointSizeRange = 10.0...28.0
    static let opacityRange = 0.3...1.0
}
