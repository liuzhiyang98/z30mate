// 职责：辅助页状态 —— 管理景深输入/校验/结果，CoC 与裁切系数从 CameraSpec 解析后传入计算层。
import Foundation
import Observation

enum CalcTool: String, CaseIterable, Identifiable {
    case depthOfField = "景深"
    case hyperfocal = "超焦距"
    case exposure = "曝光估算"

    var id: String { rawValue }
}

enum CalcField: String {
    case focalLength, aperture, focusDistance, iso
}

@MainActor
@Observable
final class SceneGuideViewModel {
    var selectedTool: CalcTool = .depthOfField // 绑定分段控件，需可写
    private(set) var cocMm = 0.02
    private(set) var cropFactor = 1.5
    private(set) var result: DepthOfFieldResult?
    private(set) var fieldErrors: [CalcField: String] = [:]
    private(set) var showErrors = false

    var focalLengthText = ""
    var apertureText = ""
    var focusDistanceText = ""
    var isoText = "100"
    var lightLevel: LightLevel = .sunny16

    // init 在 MainActor 上执行：cocMm/cropFactor/fieldErrors 是隔离属性，
    // 在 nonisolated init 里赋值会被 Swift 5.9 判为跨隔离域改动。
    init(store: any DataStore) {
        do {
            let spec = try store.loadCameraSpec()
            cocMm = spec.sensor.cocMm
            cropFactor = spec.sensor.cropFactor
        } catch let error as Z30Error {
            fieldErrors[.focalLength] = error.errorDescription ?? "相机规格不可用"
        } catch {
            fieldErrors[.focalLength] = "相机规格不可用，景深计算使用 DX 默认值"
        }
    }

    func selectTool(_ tool: CalcTool) {
        selectedTool = tool
        showErrors = false
    }

    func markTouched(_ field: CalcField) {
        validate(field)
    }

    func calculate() {
        showErrors = true
        validateAll()
        guard fieldErrors.isEmpty else {
            result = nil
            return
        }
        guard let f = Double(focalLengthText),
              let n = Double(apertureText),
              let s = Double(focusDistanceText) else {
            result = nil
            return
        }
        do {
            result = try DepthCalculator.calculate(
                focalLengthMm: f,
                aperture: n,
                focusDistanceM: s,
                cocMm: cocMm,
                cropFactor: cropFactor
            )
        } catch let error as Z30Error {
            fieldErrors[.focusDistance] = error.errorDescription ?? "计算失败"
        } catch {
            fieldErrors[.focusDistance] = "计算失败：\(error.localizedDescription)"
        }
    }

    private func validateAll() {
        fieldErrors.removeAll()
        validate(.focalLength)
        validate(.aperture)
        validate(.focusDistance)
        if selectedTool == .exposure {
            validate(.iso)
        }
    }

    private func validate(_ field: CalcField) {
        switch field {
        case .focalLength:
            fieldErrors[field] = positive(field, text: focalLengthText, label: "焦距")
        case .aperture:
            fieldErrors[field] = positive(field, text: apertureText, label: "光圈")
        case .focusDistance:
            fieldErrors[field] = positive(field, text: focusDistanceText, label: "对焦距离")
        case .iso:
            fieldErrors[field] = positive(field, text: isoText, label: "ISO")
        }
    }

    // 非数字 / ≤0 / 空都就地报错；不清空已填内容（AC-F2-3）。
    private func positive(_ field: CalcField, text: String, label: String) -> String? {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else {
            return "请填写\(label)"
        }
        guard let value = Double(text), value > 0 else {
            return "\(label)必须大于 0"
        }
        return nil
    }

    func clearResult() {
        result = nil
        showErrors = false
    }
}

enum LightLevel: String, CaseIterable, Identifiable {
    case sunny16 = "晴天 · 阳光16"
    case cloudy = "多云"
    case overcast = "阴天"
    case indoor = "室内窗边"

    var id: String { rawValue }

    // 阳光16法则基准光圈：晴天 f/16、多云 f/11、阴天 f/8、室内窗边 f/4。
    var baseAperture: Double {
        switch self {
        case .sunny16: return 16
        case .cloudy: return 11
        case .overcast: return 8
        case .indoor: return 4
        }
    }

    var shutterDenominator: Double {
        switch self {
        case .sunny16: return 125
        case .cloudy: return 60
        case .overcast: return 30
        case .indoor: return 15
        }
    }
}
