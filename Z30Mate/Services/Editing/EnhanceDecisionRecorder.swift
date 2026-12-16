// 职责：把 AutoEnhanceResult 翻译成逐条可解释决策，供 UI 展示「本次一键出片做了什么」。
// 数据源只有 D15 AutoEnhanceService 的实际生效/跳过列表与 SceneEnhanceStyle 的公开增量，绝不编造滤镜。
import Foundation

actor EnhanceDecisionRecorder {
    private(set) var decisions: [EnhanceDecision] = []

    /// 记录本次增强并覆盖旧结果；返回的数组与 decisions 一致，方便 ViewModel 直接用。
    func record(_ result: AutoEnhanceResult, scene: ScenePreset?) -> [EnhanceDecision] {
        let style = result.appliedSceneStyle
        let basis = scene?.rationale ?? ""
        var output: [EnhanceDecision] = []

        for name in result.appliedSystemFilters {
            output.append(decision(forSystemFilter: name, style: style, basis: basis))
        }
        if style != .neutral {
            output.append(EnhanceDecision(
                id: UUID(),
                filterName: "场景风格 · \(scene?.title ?? style.rawValue)",
                beforeValue: "无场景风格",
                afterValue: style.rawValue,
                reason: basis.isEmpty ? "按场景类别套用对应系数，未改尺寸与 EXIF。" : "场景依据：\(basis)",
                source: "场景向导"
            ))
        }
        for name in result.skippedFilters {
            output.append(EnhanceDecision(
                id: UUID(),
                filterName: name,
                beforeValue: "系统建议值",
                afterValue: "未应用",
                reason: "该滤镜输出为空，保留上一帧原值，不假装生效。",
                source: "系统自动增强 · 跳过"
            ))
        }

        decisions = output
        return output
    }

    private func decision(
        forSystemFilter name: String,
        style: SceneEnhanceStyle,
        basis: String
    ) -> EnhanceDecision {
        let detail: (before: String, after: String, reason: String)
        switch name {
        case "CIVibrance":
            let amount = String(format: "%+.2f", style.vibranceDelta)
            detail = (
                "鲜艳度 0.00",
                "鲜艳度 \(amount)",
                basis.isEmpty
                    ? "提高自然饱和度，避免肤色过艳而背景发灰。"
                    : "按场景调整自然饱和度；场景依据：\(basis)"
            )
        case "CIColorControls":
            let saturation = String(format: "%.2f", 1 + style.saturationDelta)
            let contrast = String(format: "%.2f", 1 + style.contrastDelta)
            detail = (
                "饱和 1.00 / 对比 1.00",
                "饱和 \(saturation) / 对比 \(contrast)",
                basis.isEmpty
                    ? "微调饱和与对比，保留高光层次，不拉爆暗部。"
                    : "按场景微调饱和与对比；场景依据：\(basis)"
            )
        default:
            detail = (
                "系统建议值",
                "已应用",
                basis.isEmpty
                    ? "系统自动识别该区域需要局部调整（\(name)）。"
                    : "系统自动识别该区域需要调整（\(name)）；场景依据：\(basis)"
            )
        }
        return EnhanceDecision(
            id: UUID(),
            filterName: name,
            beforeValue: detail.before,
            afterValue: detail.after,
            reason: detail.reason,
            source: "系统自动增强"
        )
    }
}
