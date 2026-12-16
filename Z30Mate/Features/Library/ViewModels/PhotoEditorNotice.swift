// 职责：一键出片成功提示拼串 —— 只按 AutoEnhanceResult 的真实事实生成，禁止写死固定串。
// 契约：SPEC_V1.1 §3A.5；identity 分支必须说「未做调整」，不得谎称已增强。
import Foundation

enum PhotoEditorNotice {
    static func make(for result: AutoEnhanceResult, watermarkOn: Bool) -> String {
        let watermark = watermarkOn ? " · 已加参数水印" : ""
        let systemApplied = !result.appliedSystemFilters.isEmpty
        let styleApplied = result.appliedSceneStyle != .neutral

        if !systemApplied && !styleApplied {
            // 真 identity：全滤镜跳过且中性，原样返回。降级文案按 §3A.5。
            return watermarkOn
                ? "未获取到自动增强建议，已按原图加参数水印"
                : "本次未做画面调整，已导出副本"
        }

        let styleText = "已套用\(label(result.appliedSceneStyle))风格"
        var parts: [String] = []
        if systemApplied {
            parts.append("已自动调整明暗与色彩")
            if styleApplied { parts.append(styleText) }
        } else {
            // 系统无建议但场景风格生效：不谎称做过自动调整（§3A.4 降级提示）。
            parts.append("未获取到自动增强建议，\(styleText)")
        }
        if !result.skippedFilters.isEmpty { parts.append("部分增强已跳过") }
        return parts.joined(separator: " · ") + watermark
    }

    /// 六类风格中文名，与 scene_presets.json 的 category 逐字一致。
    private static func label(_ style: SceneEnhanceStyle) -> String {
        switch style {
        case .portrait: return "人像"
        case .landscape: return "风光"
        case .night: return "夜景"
        case .sports: return "运动"
        case .video: return "视频"
        case .indoor: return "室内"
        case .neutral: return ""
        }
    }
}
