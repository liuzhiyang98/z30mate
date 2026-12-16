// 职责：代码内 6 类场景风格系数表；纯值类型，只 import Foundation。
// 契约：SPEC_V1.1 §3A.1/§3A.2。系数是 App 审美决定（r0 初值），不是尼康官方事实，
// 不读 JSON、不新增数据字段、不做色温 K 值；新增场景类别必须同步加 case，否则降级 .neutral。
import Foundation

enum SceneEnhanceStyle: String, Sendable, Equatable, CaseIterable {
    case portrait, landscape, night, sports, video, indoor, neutral

    /// 唯一映射入口：六个中文串与 scene_presets.json 的 category 逐字对齐。
    /// 未知或 nil 落 .neutral 是降级，不是错误；不做 trim、不做大小写归一。
    init(category: String?) {
        guard let category else {
            self = .neutral
            return
        }
        switch category {
        case "人像": self = .portrait
        case "风光": self = .landscape
        case "夜景": self = .night
        case "运动": self = .sports
        case "视频": self = .video
        case "室内": self = .indoor
        default: self = .neutral
        }
    }

    // MARK: - 四项系数（CIVibrance / CIColorControls）

    private struct Coefficients {
        let vibrance: Double
        let saturation: Double
        let contrast: Double
        let brightness: Double
    }

    private var coefficients: Coefficients {
        switch self {
        case .portrait:  return Coefficients(vibrance: 0.10, saturation: 0.00, contrast: 0.03, brightness: 0.02)
        case .landscape: return Coefficients(vibrance: 0.25, saturation: 0.08, contrast: 0.06, brightness: 0.00)
        case .night:     return Coefficients(vibrance: 0.05, saturation: -0.05, contrast: 0.10, brightness: 0.03)
        case .sports:    return Coefficients(vibrance: 0.15, saturation: 0.04, contrast: 0.08, brightness: 0.00)
        case .video:     return Coefficients(vibrance: 0.05, saturation: -0.02, contrast: 0.02, brightness: 0.00)
        case .indoor:    return Coefficients(vibrance: 0.12, saturation: 0.03, contrast: 0.04, brightness: 0.04)
        case .neutral:   return Coefficients(vibrance: 0, saturation: 0, contrast: 0, brightness: 0)
        }
    }

    /// CIVibrance.inputAmount += Δ，中性 0；合法范围 -1...1。
    var vibranceDelta: Double { coefficients.vibrance }

    /// kCIInputSaturationKey = clamp(1 + Δ, 0, 3)。
    var saturationDelta: Double { coefficients.saturation }

    /// kCIInputContrastKey = clamp(1 + Δ, 0, 4)。
    var contrastDelta: Double { coefficients.contrast }

    /// kCIInputBrightnessKey = clamp(Δ, -1, 1)。
    var brightnessDelta: Double { coefficients.brightness }
}
