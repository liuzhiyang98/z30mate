// 职责：照片拍摄参数的归一化结果；所有拍摄参数可选，缺标签用 partial/missingTags 如实反映。
import Foundation

struct PhotoMeta: Codable, Sendable, Equatable {
    let assetLocalIdentifier: String
    let fileName: String
    let fileFormat: FileFormat
    let rawUTI: String
    let pixelWidth: Int
    let pixelHeight: Int
    let cameraMake: String?
    let cameraModel: String?
    let lensModel: String?
    let focalLengthMm: Double?
    let focalLengthIn35mmMm: Double?
    let aperture: Double?
    let exposureTimeSec: Double?
    let iso: Int?
    let exposureBiasEV: Double?
    let dateTimeOriginal: Date?
    let flashFired: Bool?
    let orientation: Int?
    let partial: Bool
    let missingTags: [String]

    enum CodingKeys: String, CodingKey {
        case assetLocalIdentifier, fileName, fileFormat, rawUTI, pixelWidth, pixelHeight
        case cameraMake, cameraModel, lensModel, focalLengthMm, focalLengthIn35mmMm
        case aperture, exposureTimeSec, iso, exposureBiasEV
        case dateTimeOriginal, flashFired
        case orientation = "Orientation"
        case partial, missingTags
    }

    enum FileFormat: Codable, Sendable, Equatable {
        case nef, jpeg, heic, other
    }
}
