// 职责：场景推荐参数的纯值类型；id 为稳定标识，不用数组下标。
import Foundation

struct ScenePreset: Codable, Sendable, Equatable, Identifiable {
    let id: String
    let title: String
    let category: String
    let recommendedMode: ExposureMode
    let focalLengthMm: Double?
    let aperture: Double?
    let shutter: String?
    let iso: Int?
    let focusDistanceM: Double?
    let tips: [String]
    let rationale: String

    enum CodingKeys: String, CodingKey {
        case id, title, category, recommendedMode, focalLengthMm, aperture
        case shutter, iso, focusDistanceM, tips, rationale
    }

    enum ExposureMode: String, Codable, Sendable { case M, A, S, P }
}
