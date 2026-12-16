// 职责：场景参数向导状态 —— 选主体+效果 → 生成参数 → 推送相机 → 命名保存复用。
// 纪律：[未真机验证] 可写性未证；快门 0x500D 只读降级为「机身自调」；写后必回读，非 OK 原样显示。
import Foundation
import Observation

@MainActor
@Observable
final class SceneWizardViewModel {
    enum Subject: String, CaseIterable, Identifiable {
        case portrait = "人像", landscape = "风景", stillLife = "静物", action = "运动"
        var id: String { rawValue }
    }

    enum Effect: String, CaseIterable, Identifiable {
        case blurBackground = "背景虚化", deepFocus = "全景深", freezeMotion = "抓拍", normal = "常规"
        var id: String { rawValue }
    }

    private(set) var savedScenes: [NamedSceneConfig] = []
    private(set) var pushResults: [String] = []
    private(set) var lastError: String?
    private(set) var isPushing = false

    var subject: Subject = .portrait
    var effect: Effect = .blurBackground
    var sceneName = ""

    private let connection: any CameraConnection
    private let presets: [ScenePreset]

    init(connection: any CameraConnection, presets: [ScenePreset] = []) {
        self.connection = connection
        self.presets = presets
    }

    /// 主体+效果 → 参数（来自 ScenePreset 建议值或规则表，不猜机身写不进去的值）。
    func generatedConfig() -> NamedSceneConfig {
        let match = presets.first { $0.title.contains(subject.rawValue) }
        let (aperture, iso, mode) = parameters(for: subject, effect: effect, preset: match)
        return NamedSceneConfig(
            id: UUID(), name: sceneName.isEmpty ? "\(subject.rawValue)·\(effect.rawValue)" : sceneName,
            subject: subject.rawValue, effect: effect.rawValue, presetID: match?.id,
            aperture: aperture, iso: iso, exposureMode: mode,
            shutterSuggestion: shutterSuggestion(for: effect), createdAt: Date()
        )
    }

    /// 推送可写项；快门不推（本地只读拦截），非 OK 码原样显示，不吞成成功。
    func pushToCamera(_ config: NamedSceneConfig) async {
        guard !isPushing else { return }
        isPushing = true
        lastError = nil
        pushResults = []
        defer { isPushing = false }

        if let aperture = config.aperture {
            await write(.aperture, .aperture(aperture), label: "光圈 0x5007")
        }
        if let iso = config.iso {
            await write(.iso, .iso(iso), label: "ISO 0x500F")
        }
        if let modeText = config.exposureMode, let mode = exposureMode(from: modeText) {
            await write(.exposureMode, .exposureMode(mode), label: "挡位 0x500E")
        }
        pushResults.append("快门：请机身自调（0x500D 实测只读，本向导不写）")
    }

    /// 命名保存复用：同名覆盖前不静默，返回是否新增。
    @discardableResult
    func save(_ config: NamedSceneConfig) -> Bool {
        guard !config.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            lastError = "请先给场景起名再保存。"
            return false
        }
        if let index = savedScenes.firstIndex(where: { $0.name == config.name }) {
            savedScenes[index] = config
        } else {
            savedScenes.append(config)
        }
        return true
    }

    private func write(_ property: DeviceProperty, _ value: ParameterValue, label: String) async {
        do {
            let result = try await connection.writeProperty(property, value)
            switch result.outcome {
            case .written:
                let readbackState = result.verifiedByReadback ? "已写入并回读确认" : "已写入但回读未确认（不报成功）"
                pushResults.append("\(label)：\(readbackState)")
                if !result.verifiedByReadback {
                    lastError = "\(label) 回读未确认，状态未知；请以机身背屏为准。"
                }
            case .blockedReadOnly:
                pushResults.append("\(label)：本地只读拦截，未发包")
            case .rejectedByDevice(let rawCode):
                let code = String(format: "0x%04X", Int(rawCode))
                pushResults.append("\(label)：相机拒绝，原始码 \(code)（未吞成成功）")
                lastError = "\(label) 被拒绝：\(code)。请以机身背屏为准。"
            }
        } catch let error as Z30Error {
            let message = error.errorDescription ?? "写入失败"
            pushResults.append("\(label)：\(message)")
            lastError = message
        } catch {
            let message = "\(label) 系统错误：\(error.localizedDescription)"
            pushResults.append(message)
            lastError = message
        }
    }

    // MARK: - 纯参数规则（本地轨，不依赖网络）

    private func parameters(
        for subject: Subject, effect: Effect, preset: ScenePreset?
    ) -> (Double?, Int?, String?) {
        let aperture: Double? = preset?.aperture ?? (effect == .blurBackground ? 2.8 : effect == .deepFocus ? 8 : nil)
        let iso: Int? = preset?.iso ?? (effect == .freezeMotion ? 800 : 100)
        let mode: String? = preset?.recommendedMode.rawValue ?? (effect == .freezeMotion ? "S" : "A")
        return (aperture, iso, mode)
    }

    private func shutterSuggestion(for effect: Effect) -> String {
        switch effect {
        case .freezeMotion: return "建议 1/500s 或更快 · 请机身自调"
        case .blurBackground: return "建议 1/125s · 请机身自调"
        case .deepFocus: return "建议 1/60s · 请机身自调"
        case .normal: return "由机身自动决定"
        }
    }

    private func exposureMode(from text: String) -> ParameterValue.PTPExposureMode? {
        switch text.uppercased() {
        case "M": return .m
        case "A": return .a
        case "S": return .s
        case "P": return .p
        case "AUTO": return .auto
        default: return nil
        }
    }
}
