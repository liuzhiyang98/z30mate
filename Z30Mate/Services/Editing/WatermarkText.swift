// 职责：把 PhotoMeta 的拍摄参数按 WatermarkSpec.fields 顺序格式化成文字；缺项省略，禁止显示 0 / 未知。
// 契约：SPEC_V1.1 §3.3。复用 Z30Format.number 的精度习惯（整数不带 .0，小数保留 1 位），
// 但不 import Components：Services 不反向依赖共享 View 层，格式化规则在此处同源实现。
import Foundation

/// 带样式语义的水印段：参数段按 T/590 渲染，机型段按 0.8×T/400 渲染。
/// 颜色两段同为纯白，弱化只靠字号与字重（DESIGN_V1.1-watermark §4）。
struct WatermarkSegment: Sendable, Equatable {
    enum Style: Sendable, Equatable {
        case parameter
        case cameraModel
    }

    let text: String
    let style: Style
}

enum WatermarkText {
    /// 视觉分隔符；VoiceOver 不读它，改用 spoken(_:spec:) 的空格拼接。
    static let separator = " · "

    /// 只返回可用字段，顺序与 spec.fields 一致；全缺返回空数组。
    static func segments(meta: PhotoMeta, spec: WatermarkSpec) -> [String] {
        styledSegments(meta: meta, spec: spec).map(\.text)
    }

    /// 带样式语义的段列表，供渲染器区分机型段（0.8×T / 400）。
    /// compactMap 先删缺项再拼接，天然不产生双分隔符或首尾分隔符。
    static func styledSegments(meta: PhotoMeta, spec: WatermarkSpec) -> [WatermarkSegment] {
        spec.fields.compactMap { field in
            segment(field, meta: meta).map {
                WatermarkSegment(
                    text: $0,
                    style: field == .cameraModel ? .cameraModel : .parameter
                )
            }
        }
    }

    /// 一行水印文本；无任何可用字段时返回 nil，由渲染器抛 .editingFailed，不静默返回空水印。
    static func line(meta: PhotoMeta, spec: WatermarkSpec) -> String? {
        let parts = segments(meta: meta, spec: spec)
        return parts.isEmpty ? nil : parts.joined(separator: separator)
    }

    /// 供 WatermarkPreview 的 accessibilityLabel 使用：读完整字段串，不读视觉分隔符。
    /// 两种无水印按 SPEC_V1.1 §3.3 注记分开：用户显式关闭读「未添加水印」，照片数据缺失读「无可用参数」。
    static func spoken(meta: PhotoMeta, spec: WatermarkSpec) -> String {
        let parts = segments(meta: meta, spec: spec)
        guard !parts.isEmpty else { return spec.fields.isEmpty ? "未添加水印" : "无可用参数" }
        return parts.joined(separator: " ")
    }

    static func segment(_ field: WatermarkSpec.Field, meta: PhotoMeta) -> String? {
        switch field {
        case .shutter:
            guard let seconds = meta.exposureTimeSec, seconds.isFinite, seconds > 0 else { return nil }
            if seconds >= 1 { return "\(number(seconds))s" }
            let denominator = Int((1.0 / seconds).rounded())
            return denominator > 0 ? "1/\(denominator)" : nil

        case .aperture:
            guard let fNumber = meta.aperture, fNumber.isFinite, fNumber > 0 else { return nil }
            return "f/\(number(fNumber))"

        case .iso:
            guard let iso = meta.iso, iso > 0 else { return nil }
            return "ISO \(iso)"

        case .focalLength:
            if let mm = meta.focalLengthMm, mm.isFinite, mm > 0 {
                return "\(number(mm))mm"
            }
            // 仅等效焦距有值时才用；且必须是 EXIF 层已在 missingTags 标注过的来源，不凭空推算。
            guard let equivalent = meta.focalLengthIn35mmMm,
                  equivalent.isFinite, equivalent > 0,
                  meta.missingTags.contains(EXIFTagNormalizer.Key.focalLength35)
            else { return nil }
            return "\(number(equivalent))mm(等效)"

        case .cameraModel:
            guard let model = meta.cameraModel, !model.isEmpty else { return nil }
            // 不加 Nikon 前缀：cameraMake 已携带厂商信息，避免重复。
            return model
        }
    }

    /// 与 Z30Format.number 同规则：整数 %.0f，其余 %.1f，避免 f/1.80 这类伪精度。
    private static func number(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f", value)
            : String(format: "%.1f", value)
    }
}
