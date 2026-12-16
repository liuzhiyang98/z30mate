// 职责：从 NEF/JPEG 内嵌缩略图取预览，不解码完整 RAW，供筛片网格快速显示。
// [PHOTO-VERIFY] NEF 内嵌预览可读性与速度须用真实样本签字；「零等待」是目标不是承诺。
// 纪律：服务层只依赖 Foundation/CoreGraphics/ImageIO，不碰 Photos/UIKit；取不到返回 nil 由 UI 占位。
import Foundation
import CoreGraphics
import ImageIO

protocol EmbeddedPreviewProvider: Sendable {
    func embeddedPreview(from imageData: Data, maxPixelSize: Int) async throws -> CGImage?
}

struct ImageIOEmbeddedPreviewProvider: EmbeddedPreviewProvider {
    func embeddedPreview(from imageData: Data, maxPixelSize: Int) async throws -> CGImage? {
        guard maxPixelSize > 0 else {
            throw Z30Error.invalidInput("内嵌预览边长必须为正，实际 \(maxPixelSize)")
        }
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageIfAbsent: false,
            kCGImageSourceCreateThumbnailFromImageAlways: false,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return thumbnail
    }
}
