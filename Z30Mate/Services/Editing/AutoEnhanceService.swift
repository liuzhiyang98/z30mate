// 职责：自动增强的稳定契约与结果类型；把 CIFilter 细节挡在 ViewModel 之外。
// 契约：SPEC_V1.1 §3A.2。结果自带生效/跳过的滤镜名与场景风格，UI 按实际结果拼提示串。
import Foundation
import CoreGraphics

struct AutoEnhanceResult: Sendable {
    /// 增强后的 CGImage：尺寸不变、不含 EXIF、不含水印。
    let image: CGImage
    /// 实际生效的系统滤镜名；系统建议为空时是空数组，不抛错。
    let appliedSystemFilters: [String]
    /// .neutral 表示未套场景风格。
    let appliedSceneStyle: SceneEnhanceStyle
    /// outputImage 为 nil 被跳过的滤镜名；不静默丢弃，日志/UI 可查。
    let skippedFilters: [String]
}

protocol AutoEnhanceService: Sendable {
    /// 纯图像增强：不改尺寸、不写 EXIF、不合成水印。
    /// - image: 已完成 EXIF Orientation 校正 + 几何编辑（裁剪/旋转）的 CGImage
    /// - scene: nil 或未知 category → .neutral，只跑系统增强
    /// - Throws: Z30Error.system（CIContext.createCGImage 失败）
    func autoEnhance(_ image: CGImage,
                     scene: ScenePreset?) async throws -> AutoEnhanceResult
}
