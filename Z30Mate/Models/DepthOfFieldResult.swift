// 职责：景深计算结果；纯计算产物不持久化，故不 Codable。nil 远界统一表示无穷远。
import Foundation

struct DepthOfFieldResult: Sendable, Equatable {
    let hyperfocalDistanceM: Double
    let nearLimitM: Double
    let farLimitM: Double?
    let totalDepthM: Double?
    let equivalentFocalLengthMm: Double
    let equivalentAperture: Double
    let focusDistanceM: Double
    let aperture: Double
    let focalLengthMm: Double
    let cocMm: Double
}
