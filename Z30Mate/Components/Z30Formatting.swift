// 职责：跨功能数字格式化与四列 HUD 数据映射（只依赖 Models/Design，不含 SwiftUI 行为）。
// 放共享层而非某个 Feature View，避免速查/辅助/相册互相直连对方的 View 文件。
import Foundation

// 数字格式化集中处，避免各处 String(format:) 精度漂移。
enum Z30Format {
    static func number(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f", value)
            : String(format: "%.1f", value)
    }

    /// 景深计算结果专用：固定两位小数（AC-F2-1）。
    /// 参数读数（光圈 / 曝光）与场景 HUD 仍用 number(_:)，避免 f/1.80 这类伪精度。
    static func precise(_ value: Double) -> String {
        String(format: "%.2f", value)
    }
}

// 场景四列固定顺序：光圈 / 快门 / ISO / 焦距，缺值显示「—」；VoiceOver 读「无数据」。
extension ScenePreset {
    var hudItems: [HUDItem] {
        [
            HUDItem("光圈", aperture.map { "f/\(Z30Format.number($0))" } ?? "—",
                    spoken: aperture.map { "光圈 f \(Z30Format.number($0))" } ?? "光圈 无数据"),
            HUDItem("快门", shutter ?? "—", spoken: shutter.map { "快门 \($0) 秒" } ?? "快门 无数据"),
            HUDItem("ISO", iso.map(String.init) ?? "—", spoken: iso.map { "ISO \($0)" } ?? "ISO 无数据"),
            HUDItem("焦距", focalLengthMm.map { "\(Z30Format.number($0))mm" } ?? "—",
                    spoken: focalLengthMm.map { "焦距 \(Z30Format.number($0)) 毫米" } ?? "焦距 无数据")
        ]
    }
}
