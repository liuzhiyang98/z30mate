// 职责：景深纯函数；CoC 与裁切系数由调用方从 CameraSpec 解析后传入，函数内不读全局配置。
import Foundation

enum DepthCalculator {
    /// 计算景深。超焦距 H = f²/(N·c)+f；s>=H 时远界为 nil（无穷远），禁止哨兵值。
    /// - Throws: Z30Error.invalidInput（光圈/焦距/对焦距离 ≤ 0）
    static func calculate(
        focalLengthMm: Double,
        aperture: Double,
        focusDistanceM: Double,
        cocMm: Double = 0.02,
        cropFactor: Double = 1.5
    ) throws -> DepthOfFieldResult {
        guard focalLengthMm > 0 else {
            throw Z30Error.invalidInput("focalLengthMm 必须大于 0，实际为 \(focalLengthMm)")
        }
        guard aperture > 0 else {
            throw Z30Error.invalidInput("aperture 必须大于 0，实际为 \(aperture)")
        }
        guard focusDistanceM > 0 else {
            throw Z30Error.invalidInput("focusDistanceM 必须大于 0，实际为 \(focusDistanceM)")
        }
        guard cocMm > 0 else {
            throw Z30Error.invalidInput("cocMm 必须大于 0，实际为 \(cocMm)")
        }

        let f = focalLengthMm
        let n = aperture
        let c = cocMm
        let sMm = focusDistanceM * 1000.0

        let hyperfocalMm = (f * f) / (n * c) + f
        let nearMm = sMm * (hyperfocalMm - f) / (hyperfocalMm + sMm - 2.0 * f)
        let farMm: Double? = sMm >= hyperfocalMm
            ? nil
            : sMm * (hyperfocalMm - f) / (hyperfocalMm - sMm)
        let totalM: Double? = farMm.map { ($0 - nearMm) / 1000.0 }

        return DepthOfFieldResult(
            hyperfocalDistanceM: hyperfocalMm / 1000.0,
            nearLimitM: nearMm / 1000.0,
            farLimitM: farMm.map { $0 / 1000.0 },
            totalDepthM: totalM,
            equivalentFocalLengthMm: f * cropFactor,
            equivalentAperture: n * cropFactor,
            focusDistanceM: focusDistanceM,
            aperture: n,
            focalLengthMm: f,
            cocMm: c
        )
    }
}
