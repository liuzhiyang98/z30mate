// 职责：唯一的编辑渲染实现——Core Image 做几何，WatermarkCompositor 合成文字，ImageIO 导出 JPEG 副本。
// 契约：SPEC_V1.1 §3.1/§3.2/§3.4。原图永不写入；GPS/MakerNote 默认不出现在导出图。
// UIKit/CoreImage 只在 Services/Editing/ 内出现，理由同 V1.0 的 PhotosLibraryAdapter。
import Foundation
import CoreGraphics
import CoreImage
import ImageIO

struct CoreImageEditingService: EditingService {
    /// 默认实参即显式依赖解析点：现有 `CoreImageEditingService()` 调用点无需改，单测可注入假增强器。
    private let enhancer: any AutoEnhanceService

    init(enhancer: any AutoEnhanceService = SystemAutoEnhancer()) {
        self.enhancer = enhancer
    }

    func render(session: EditSession, image: CGImage, meta: PhotoMeta) async throws -> Data {
        // 所有渲染步骤都是第一方同步 API；async 只为满足协议，没有回调桥接，
        // 因此不存在 continuation 重复 resume 的风险。不为「看起来异步」硬塞 continuation。
        try Self.validate(session)
        let segments = try Self.watermarkSegments(session: session, meta: meta)
        let baked = try Self.applyGeometry(session: session, image: image)
        let finalImage = try Self.composeWatermark(
            segments, onto: baked, spec: session.watermark
        )
        return try Self.encodeJPEG(
            finalImage, meta: meta, exportExif: session.watermark.exportExif
        )
    }

    /// 兼容入口：原签名与行为完全不变，现有前端调用点不破；元数据由 Detailed 版本承载。
    func oneTapExport(
        session: EditSession,
        image: CGImage,
        meta: PhotoMeta,
        scene: ScenePreset?
    ) async throws -> Data {
        let output = try await oneTapExportDetailed(
            session: session, image: image, meta: meta, scene: scene
        )
        return output.data
    }

    /// 一键出片：顺序由 §3A.3 锁死——validate → 几何 → 增强 → 水印 → JPEG。
    /// 先几何后增强，让系统分析最终构图，避免把会被裁掉的画面算进直方图。
    /// 返回 AutoEnhanceResult 让 UI 按实际生效项拼文案，identity 时不谎称已自动增强。
    func oneTapExportDetailed(
        session: EditSession,
        image: CGImage,
        meta: PhotoMeta,
        scene: ScenePreset?
    ) async throws -> (data: Data, result: AutoEnhanceResult) {
        try Self.validate(session)
        let baked = try Self.applyGeometry(session: session, image: image)
        let enhanced = try await enhancer.autoEnhance(baked, scene: scene)
        let segments = try Self.watermarkSegments(session: session, meta: meta)
        let finalImage = try Self.composeWatermark(
            segments, onto: enhanced.image, spec: session.watermark
        )
        let data = try Self.encodeJPEG(
            finalImage, meta: meta, exportExif: session.watermark.exportExif
        )
        return (data: data, result: enhanced)
    }

    // MARK: - 水印分支（render 与 oneTapExport 共用同一判定，避免两处语义漂移）

    /// fields = [] 是显式「关闭水印」，返回 nil 跳过合成；字段非空但一个都取不到才抛 .editingFailed。
    private static func watermarkSegments(
        session: EditSession, meta: PhotoMeta
    ) throws -> [WatermarkSegment]? {
        guard !session.watermark.fields.isEmpty else { return nil }
        let segments = WatermarkText.styledSegments(meta: meta, spec: session.watermark)
        guard !segments.isEmpty else {
            throw Z30Error.editingFailed("照片不含可用于水印的拍摄参数")
        }
        return segments
    }

    private static func composeWatermark(
        _ segments: [WatermarkSegment]?, onto image: CGImage, spec: WatermarkSpec
    ) throws -> CGImage {
        guard let segments else { return image }
        return try WatermarkCompositor.compose(image, segments: segments, spec: spec)
    }

    // MARK: - 入参边界（校验只在这里做，内部传递不再重复）

    private static func validate(_ session: EditSession) throws {
        let spec = session.watermark
        guard WatermarkSpec.fontPointSizeRange.contains(spec.fontPointSize) else {
            throw Z30Error.invalidInput("fontPointSize")
        }
        guard WatermarkSpec.opacityRange.contains(spec.opacity) else {
            throw Z30Error.invalidInput("opacity")
        }
        guard (0...3).contains(session.rotationQuarterTurns) else {
            throw Z30Error.invalidInput("rotationQuarterTurns")
        }
        if let rect = session.cropRectNormalized {
            let epsilon = 1e-6
            guard rect.x >= 0, rect.y >= 0, rect.width > 0, rect.height > 0,
                  rect.x + rect.width <= 1 + epsilon,
                  rect.y + rect.height <= 1 + epsilon else {
                throw Z30Error.invalidInput("cropRectNormalized")
            }
        }
    }

    // MARK: - Core Image 几何（非破坏性滤镜链）

    private static func applyGeometry(session: EditSession, image: CGImage) throws -> CGImage {
        var work = CIImage(cgImage: image)
        if let rect = session.cropRectNormalized {
            let width = CGFloat(image.width)
            let height = CGFloat(image.height)
            // 输入矩形是左上原点；Core Image 用左下原点，故 y 需要翻转。
            let pixelRect = CGRect(
                x: rect.x * width,
                y: (1 - rect.y - rect.height) * height,
                width: rect.width * width,
                height: rect.height * height
            ).integral.intersection(CGRect(x: 0, y: 0, width: width, height: height))
            work = work.cropped(to: pixelRect)
        }
        if session.rotationQuarterTurns != 0 {
            let angle = CGFloat(session.rotationQuarterTurns) * .pi / 2
            let center = CGPoint(x: work.extent.midX, y: work.extent.midY)
            let transform = CGAffineTransform(translationX: -center.x, y: -center.y)
                .rotated(by: angle)
                .translatedBy(x: center.x, y: center.y)
            guard let filter = CIFilter(name: "CITransformFilter") else {
                throw Z30Error.system("CI 旋转滤镜不可用")
            }
            filter.setValue(work, forKey: kCIInputImageKey)
            filter.setValue(NSValue(cgAffineTransform: transform), forKey: "inputTransform")
            guard let rotated = filter.outputImage else {
                throw Z30Error.system("CI 渲染返回空图像")
            }
            work = rotated
        }
        let context = CIContext()
        guard let baked = context.createCGImage(work, from: work.extent.integral) else {
            throw Z30Error.system("CI 渲染返回空图像")
        }
        return baked
    }

    // MARK: - ImageIO 导出（JPEG 副本，不写相册）

    private static func encodeJPEG(
        _ image: CGImage, meta: PhotoMeta, exportExif: Bool
    ) throws -> Data {
        let buffer = NSMutableData()
        // "public.jpeg" 就是 kUTTypeJPEG 的底层值，避免导入已废弃的 MobileCoreServices。
        guard let destination = CGImageDestinationCreateWithData(
            buffer as CFMutableData, "public.jpeg" as CFString, 1, nil
        ) else {
            throw Z30Error.system("创建 JPEG 导出目标失败")
        }
        var properties: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.92
        ]
        if exportExif {
            let metadata = exportedProperties(meta: meta)
            for (key, value) in metadata { properties[key] = value }
        }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw Z30Error.system("JPEG 编码失败")
        }
        return Data(referencing: buffer)
    }

    /// 从归一化 PhotoMeta 重建基础 EXIF，而不是从源 CGImageSource 复制：
    /// 协议入口只有 CGImage（无源 Data），重建可保证 GPS/MakerNote 绝不进入导出图。
    /// exportExif = false 时上层不调用本方法，导出纯像素图。
    private static func exportedProperties(meta: PhotoMeta) -> [CFString: Any] {
        var tiff: [CFString: Any] = [kCGImagePropertyTIFFOrientation: 1]
        if let make = meta.cameraMake { tiff[kCGImagePropertyTIFFMake] = make }
        if let model = meta.cameraModel { tiff[kCGImagePropertyTIFFModel] = model }

        var exif: [CFString: Any] = [kCGImagePropertyExifUserComment: "Z30Mate edited"]
        if let fNumber = meta.aperture { exif[kCGImagePropertyExifFNumber] = fNumber }
        if let seconds = meta.exposureTimeSec { exif[kCGImagePropertyExifExposureTime] = seconds }
        if let iso = meta.iso, iso > 0 { exif[kCGImagePropertyExifISOSpeedRatings] = [iso] }
        if let mm = meta.focalLengthMm { exif[kCGImagePropertyExifFocalLength] = mm }
        if let lens = meta.lensModel { exif[kCGImagePropertyExifLensModel] = lens }
        if let date = meta.dateTimeOriginal {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
            formatter.timeZone = .current
            exif[kCGImagePropertyExifDateTimeOriginal] = formatter.string(from: date)
        }
        // 明确不写 kCGImagePropertyGPSDictionary 与 MakerNote（尼康私有区）：隐私默认。
        // 软件标记 UserComment 标明这是副本，不冒充原片。
        return [
            kCGImagePropertyTIFFDictionary: tiff,
            kCGImagePropertyExifDictionary: exif
        ]
    }
}
