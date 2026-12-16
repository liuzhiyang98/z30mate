// 职责：EXIF 读取的稳定契约；附带内部标签归一化器，两个适配器共用，保证兜底规则只有一份。
import Foundation

protocol EXIFService: Sendable {
    /// 从本地文件 URL 读取拍摄参数。不请求权限、不发网络请求。
    /// - Throws: Z30Error.unsupportedFormat / .exifParseFailed / .system
    func readMetadata(from url: URL) async throws -> PhotoMeta

    /// 从 PHAsset 的 imageData 读取。授权由调用方（PhotoLibraryService）负责前置。
    func readMetadata(
        from data: Data,
        uti: String,
        assetIdentifier: String,
        fileName: String
    ) async throws -> PhotoMeta
}

enum EXIFTagNormalizer {
    /// NEF 缺少 35mm 等效焦距时的换算系数，与 CameraSpec.sensor.cropFactor 一致。
    static let cropFactor = 1.5

    /// EXIF/TIFF 标签键。EXIFKit 返回键的精确拼写待 Mac+Xcode 核对后在此表对齐。
    enum Key {
        static let make = "Make"
        static let model = "Model"
        static let lensModel = "LensModel"
        static let focalLength = "FocalLength"
        static let focalLength35 = "FocalLengthIn35mmFilm"
        static let fnumber = "FNumber"
        static let exposureTime = "ExposureTime"
        static let iso = "ISO"
        static let exposureBias = "ExposureBiasValue"
        static let dateTimeOriginal = "DateTimeOriginal"
        static let flash = "Flash"
        static let orientation = "Orientation"
    }

    /// partial 只由这五个关键标签决定；等效焦距缺失只进 missingTags，不误报为部分可用。
    private static let criticalKeys = [
        Key.model, Key.focalLength, Key.fnumber, Key.exposureTime, Key.iso
    ]

    static func fileFormat(uti: String) -> PhotoMeta.FileFormat {
        let value = uti.lowercased()
        if value.contains("heic") || value.contains("heif") { return .heic }
        if value.contains("nef") || value.contains("nikon") || value.contains("raw-image") { return .nef }
        if value.contains("jpeg") || value.contains("jpg") { return .jpeg }
        return .other
    }

    static func number(_ value: Any?) -> Double? {
        guard let value else { return nil }
        if let n = value as? NSNumber { return n.doubleValue }
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let f = value as? Float { return Double(f) }
        if let s = value as? String { return Double(s) }
        return nil
    }

    static func integer(_ value: Any?) -> Int? {
        guard let number = number(value) else { return nil }
        return Int(number.rounded())
    }

    private static func text(_ value: Any?) -> String? {
        guard let string = value as? String, !string.isEmpty else { return nil }
        return string
    }

    /// EXIF 时间字符串是拍摄地墙上时间；按设备当前时区解释，不擅自平移到 UTC。
    static func date(_ value: Any?) -> Date? {
        if let date = value as? Date { return date }
        guard let string = value as? String, !string.isEmpty else { return nil }

        if string.contains("T") {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions.insert(.withFractionalSeconds)
            if let parsed = formatter.date(from: string) { return parsed }
            formatter.formatOptions.remove(.withFractionalSeconds)
            return formatter.date(from: string)
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        formatter.timeZone = .current
        return formatter.date(from: string)
    }

    static func normalize(
        assetIdentifier: String,
        fileName: String,
        rawUTI: String,
        pixelWidth: Int,
        pixelHeight: Int,
        tags: [String: Any]
    ) -> PhotoMeta {
        var missing: [String] = []

        let make = text(tags[Key.make])
        let model = text(tags[Key.model])
        if model == nil { missing.append(Key.model) }
        let lens = text(tags[Key.lensModel])

        let focal = number(tags[Key.focalLength])
        if focal == nil { missing.append(Key.focalLength) }
        let aperture = number(tags[Key.fnumber])
        if aperture == nil { missing.append(Key.fnumber) }
        let exposure = number(tags[Key.exposureTime])
        if exposure == nil { missing.append(Key.exposureTime) }
        let isoValue = integer(tags[Key.iso])
        if isoValue == nil { missing.append(Key.iso) }

        // NEF 坑：focalLengthIn35mmFilm 常缺失；用 f × 1.5 兜底并在 missingTags 标注。
        var focal35 = number(tags[Key.focalLength35])
        if focal35 == nil, let focal {
            focal35 = focal * cropFactor
            missing.append(Key.focalLength35)
        }

        let flash = integer(tags[Key.flash]).map { ($0 & 1) != 0 }
        let partial = missing.contains { criticalKeys.contains($0) }

        return PhotoMeta(
            assetLocalIdentifier: assetIdentifier,
            fileName: fileName,
            fileFormat: fileFormat(uti: rawUTI),
            rawUTI: rawUTI,
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight,
            cameraMake: make,
            cameraModel: model,
            lensModel: lens,
            focalLengthMm: focal,
            focalLengthIn35mmMm: focal35,
            aperture: aperture,
            exposureTimeSec: exposure,
            iso: isoValue,
            exposureBiasEV: number(tags[Key.exposureBias]),
            dateTimeOriginal: date(tags[Key.dateTimeOriginal]),
            flashFired: flash,
            orientation: integer(tags[Key.orientation]),
            partial: partial,
            missingTags: missing
        )
    }
}
