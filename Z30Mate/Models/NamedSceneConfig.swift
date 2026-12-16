// 职责：命名保存的场景参数配置（D10 lowerCamelCase）；存 DataStore，复用时一键推送。
// 纪律：快门只读，不存可写值只存建议文本；参数值来自引导选择，不猜机身不支持的能力。
import Foundation

struct NamedSceneConfig: Codable, Sendable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let subject: String          // 主体：人像 / 风景 / 静物 / 运动
    let effect: String           // 效果：背景虚化 / 全景深 / 抓拍 / 常规
    let presetID: String?        // 复用的 ScenePreset.id（若有）
    let aperture: Double?        // 光圈 f 值，可写 [未真机验证]
    let iso: Int?                // ISO，可写 [未真机验证]
    let exposureMode: String?    // 挡位 M/A/S/P 文本，可写 [未真机验证]
    let shutterSuggestion: String? // 快门只建议，机身自调（0x500D 实测只读）
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id, name, subject, effect, presetID, aperture, iso, exposureMode
        case shutterSuggestion, createdAt
    }
}
