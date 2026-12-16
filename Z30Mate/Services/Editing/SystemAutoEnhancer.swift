// 职责：唯一的自动增强实现——系统 autoAdjustmentFilters 打底 + 代码内场景风格轻调。
// 契约：SPEC_V1.1 §3A.1/§3A.3/§3A.4。不做人脸检测、不读 JSON、不做色温、不引第三方库。
import Foundation
import CoreGraphics
import CoreImage

struct SystemAutoEnhancer: AutoEnhanceService {
    func autoEnhance(
        _ image: CGImage, scene: ScenePreset?
    ) async throws -> AutoEnhanceResult {
        let style = SceneEnhanceStyle(category: scene?.category)
        var work = CIImage(cgImage: image)
        var applied: [String] = []
        var skipped: [String] = []

        // 系统打底：返回 [] 不算错误，跳过这层后仍套场景风格。
        for filter in work.autoAdjustmentFilters() {
            let name = filter.name
            filter.setValue(work, forKey: kCIInputImageKey)
            guard let output = filter.outputImage else {
                skipped.append(name)   // 保留上一帧，不假装生效
                continue
            }
            work = output
            applied.append(name)
        }

        // 场景风格：只调 vibrance/saturation/contrast/brightness 四项，全零则一步都不做。
        // 返回的是「最后一个成功帧」；某个滤镜失败只丢它自己，不回滚前面已生效的。
        work = Self.applySceneStyle(style, to: work, skipped: &skipped)

        // 全部滤镜跳过且 .neutral：按 §3A.4 返回原图（真 identity），不做多余 bake。
        if applied.isEmpty && style == .neutral {
            return AutoEnhanceResult(
                image: image,
                appliedSystemFilters: applied,
                appliedSceneStyle: style,
                skippedFilters: skipped
            )
        }

        let context = CIContext()
        guard let baked = context.createCGImage(work, from: work.extent.integral) else {
            throw Z30Error.system("CI 渲染返回空图像")
        }
        return AutoEnhanceResult(
            image: baked,
            appliedSystemFilters: applied,
            appliedSceneStyle: style,
            skippedFilters: skipped
        )
    }

    /// 风格滤镜失败只记名并保留上一帧，不抛错；返回最后一个成功帧。
    private static func applySceneStyle(
        _ style: SceneEnhanceStyle, to image: CIImage, skipped: inout [String]
    ) -> CIImage {
        guard style != .neutral else { return image }
        var work = image

        if style.vibranceDelta != 0 {
            if let filter = CIFilter(name: "CIVibrance") {
                filter.setValue(work, forKey: kCIInputImageKey)
                filter.setValue(
                    min(max(style.vibranceDelta, -1), 1), forKey: "inputAmount"
                )
                if let output = filter.outputImage {
                    work = output
                } else {
                    skipped.append("CIVibrance")
                }
            } else {
                skipped.append("CIVibrance")
            }
        }

        let saturation = min(max(1 + style.saturationDelta, 0), 3)
        let contrast = min(max(1 + style.contrastDelta, 0), 4)
        let brightness = min(max(style.brightnessDelta, -1), 1)
        guard saturation != 1 || contrast != 1 || brightness != 0 else { return work }

        if let controls = CIFilter(name: "CIColorControls") {
            controls.setValue(work, forKey: kCIInputImageKey)
            controls.setValue(saturation, forKey: kCIInputSaturationKey)
            controls.setValue(contrast, forKey: kCIInputContrastKey)
            controls.setValue(brightness, forKey: kCIInputBrightnessKey)
            if let adjusted = controls.outputImage {
                work = adjusted
            } else {
                skipped.append("CIColorControls")
            }
        } else {
            skipped.append("CIColorControls")
        }
        return work
    }
}
