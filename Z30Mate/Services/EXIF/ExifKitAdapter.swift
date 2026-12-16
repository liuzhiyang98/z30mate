// 职责：EXIF 读取主适配器；本项目唯一允许 import EXIFKit 的文件，库差异不得泄漏到 EXIFService 契约。
import Foundation
import CoreGraphics
import ImageIO
#if canImport(EXIFKit)
import EXIFKit // v0.1.0：经 GitHub API 核验的唯一 tag（SHA 32fff5b7）
#endif

struct ExifKitAdapter: EXIFService {
    /// NEF 标签读取需要对齐的字段清单。Mac+Xcode 打开 EXIFKit v0.1.0 源码后，
    /// 把其实际 tag key 映射到 EXIFTagNormalizer.Key 的同名常量，不要在 ViewModel 里散落映射。
    private static let nefTagKeys = [
        EXIFTagNormalizer.Key.make,
        EXIFTagNormalizer.Key.model,
        EXIFTagNormalizer.Key.lensModel,
        EXIFTagNormalizer.Key.focalLength,
        EXIFTagNormalizer.Key.focalLength35,
        EXIFTagNormalizer.Key.fnumber,
        EXIFTagNormalizer.Key.exposureTime,
        EXIFTagNormalizer.Key.iso,
        EXIFTagNormalizer.Key.exposureBias,
        EXIFTagNormalizer.Key.dateTimeOriginal,
        EXIFTagNormalizer.Key.flash,
        EXIFTagNormalizer.Key.orientation
    ]

    func readMetadata(from url: URL) async throws -> PhotoMeta {
        let uti = ImageIOFallback.detectUTI(from: url)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw Z30Error.exifParseFailed("\(url.lastPathComponent): 无法创建图像源")
        }
        let raw = try ImageIOFallback.readTags(from: source, uti: uti)
        let tags = Self.enrichNEFTags(raw.tags, uti: uti)
        return EXIFTagNormalizer.normalize(
            assetIdentifier: url.absoluteString,
            fileName: url.lastPathComponent,
            rawUTI: uti,
            pixelWidth: raw.width,
            pixelHeight: raw.height,
            tags: tags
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
        let raw = try ImageIOFallback.readTags(from: source, uti: uti)
        let tags = Self.enrichNEFTags(raw.tags, uti: uti)
        return EXIFTagNormalizer.normalize(
            assetIdentifier: assetIdentifier,
            fileName: fileName,
            rawUTI: uti,
            pixelWidth: raw.width,
            pixelHeight: raw.height,
            tags: tags
        )
    }

    /// TODO(Mac+Xcode): EXIFKit v0.1.0 的精确 API 签名待核对——读取器类型名、初始化方式、
    /// NEF 标签容器类型与返回键都未在本环境验证。核对后在此函数内把 EXIFKit 抽出的标签
    /// 按 nefTagKeys 合并进 tags（同名以 EXIFKit 为准），再交给归一化器。
    /// 当前行为：不调用未验证的 API，返回 ImageIO 已读到的标签；缺失值由归一化器兜底并标注
    /// missingTags / partial，NEF 不会出现伪造的 0 或空串。EXIFService 签名不得因接入库而改变。
    private static func enrichNEFTags(_ tags: [String: Any], uti: String) -> [String: Any] {
        _ = (uti, nefTagKeys)
        return tags
    }
}
