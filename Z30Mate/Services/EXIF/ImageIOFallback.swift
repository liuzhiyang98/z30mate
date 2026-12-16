// 职责：EXIF 系统兜底通道；用 ImageIO 读 JPEG/HEIC/NEF 可读标签，标签缺失交给归一化器标注。
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

struct ImageIOFallback: EXIFService {
    /// NEF 在系统里没有统一公开 UTI，用此标识归一；Photos 返回的原始 UTI 原样保留在 rawUTI。
    static let nefUTI = "com.nikon.raw-image"

    func readMetadata(from url: URL) async throws -> PhotoMeta {
        let uti = Self.detectUTI(from: url)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw Z30Error.exifParseFailed("\(url.lastPathComponent): 无法创建图像源")
        }
        let raw = try Self.readTags(from: source, uti: uti)
        // 文件 URL 通道没有 PHAsset 标识，用绝对路径占位以维持 PhotoMeta 字段非空。
        return EXIFTagNormalizer.normalize(
            assetIdentifier: url.absoluteString,
            fileName: url.lastPathComponent,
            rawUTI: uti,
            pixelWidth: raw.width,
            pixelHeight: raw.height,
            tags: raw.tags
        )
    }

    func readMetadata(
        from data: Data,
        uti: String,
        assetIdentifier: String,
        fileName: String
    ) async throws -> PhotoMeta {
        guard !data.isEmpty else {
            throw Z30Error.exifParseFailed("\(fileName): 原始字节为空")
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw Z30Error.exifParseFailed("\(fileName): 无法从原始字节创建图像源")
        }
        let raw = try Self.readTags(from: source, uti: uti)
        return EXIFTagNormalizer.normalize(
            assetIdentifier: assetIdentifier,
            fileName: fileName,
            rawUTI: uti,
            pixelWidth: raw.width,
            pixelHeight: raw.height,
            tags: raw.tags
        )
    }

    static func detectUTI(from url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        if ext == "nef" { return nefUTI }
        if !ext.isEmpty, let type = UTType(filenameExtension: ext), type.identifier != "public.data" {
            return type.identifier
        }
        return ext.isEmpty ? "public.item" : ext
    }

    /// 只做 TIFF/EXIF 字典合并，不在此处写任何兜底公式；规则集中在 EXIFTagNormalizer。
    static func readTags(
        from source: CGImageSource,
        uti: String
    ) throws -> (tags: [String: Any], width: Int, height: Int) {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else {
            throw Z30Error.exifParseFailed("\(uti): 图像源第 0 帧没有属性字典")
        }

        let width = EXIFTagNormalizer.integer(
            properties[kCGImagePropertyPixelWidth as String]
        ) ?? 0
        let height = EXIFTagNormalizer.integer(
            properties[kCGImagePropertyPixelHeight as String]
        ) ?? 0

        var tags: [String: Any] = [:]
        if let tiff = properties[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            tags.merge(tiff) { _, newer in newer }
        }
        if let exif = properties[kCGImagePropertyExifDictionary as String] as? [String: Any] {
            tags.merge(exif) { _, newer in newer }
        }
        return (tags, width, height)
    }
}
