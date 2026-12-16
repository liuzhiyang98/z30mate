// 职责：内置 JSON 的唯一读取口；启动时一次性解码并校验 schemaVersion，配置错误大声失败。
import Foundation

protocol DataStore: Sendable {
    func loadCameraSpec() throws -> CameraSpec
    func loadScenePresets() throws -> [ScenePreset]
    func loadLearningCards() throws -> [LearningCard]
}

/// 三个 JSON 随 App 发版，加载失败必是打包错误：解码在 init 完成，失败即 fatalError。
struct BundleJSONDataStore: DataStore {
    private let cameraSpec: CameraSpec
    private let scenePresets: [ScenePreset]
    private let learningCards: [LearningCard]

    init(bundle: Bundle = .main) {
        let specs = Self.load("z30_specs", as: SpecsFile.self, bundle: bundle)
        Self.requireVersion(specs.schemaVersion, file: "z30_specs.json")
        let presets = Self.load("scene_presets", as: PresetsFile.self, bundle: bundle)
        Self.requireVersion(presets.schemaVersion, file: "scene_presets.json")
        let cards = Self.load("learning_cards", as: CardsFile.self, bundle: bundle)
        Self.requireVersion(cards.schemaVersion, file: "learning_cards.json")

        cameraSpec = specs.camera
        scenePresets = presets.presets
        learningCards = cards.cards
    }

    func loadCameraSpec() throws -> CameraSpec { cameraSpec }

    func loadScenePresets() throws -> [ScenePreset] { scenePresets }

    func loadLearningCards() throws -> [LearningCard] { learningCards }

    // MARK: - 加载与校验

    private static func requireVersion(_ actual: Int, file: String) {
        guard actual == 1 else {
            fatalError("[DataStore] \(file) 的 schemaVersion 不符：期望 1，实际 \(actual)。")
        }
    }

    private static func load<T: Decodable>(
        _ name: String, as type: T.Type, bundle: Bundle
    ) -> T {
        let fileName = name + ".json"
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            fatalError("[DataStore] \(fileName)：期望在 App Bundle 中找到该文件，实际未找到。")
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            fatalError("[DataStore] \(fileName)：期望可读的 UTF-8 数据，实际读取失败（\(url.path)）：\(error)")
        }

        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            fatalError(
                "[DataStore] \(fileName)：解码失败。期望符合 \(T.self) 结构，实际错误：\(describe(error))。路径：\(url.path)"
            )
        }
    }

    /// 把 DecodingError 摊平成「字段 + 期望 + 实际」，让打包错误一眼可定位。
    private static func describe(_ error: Error) -> String {
        guard let decoding = error as? DecodingError else { return "\(error)" }
        switch decoding {
        case .keyNotFound(let key, let context):
            return "字段 \(key.stringValue) 缺失，路径 \(path(context))，期望类型 \(String(describing: context))"
        case .typeMismatch(let expected, let context):
            return "字段 \(path(context)) 类型不符，期望 \(expected)，实际 \(context.debugDescription)"
        case .valueNotFound(let expected, let context):
            return "字段 \(path(context)) 为 null，期望 \(expected)"
        case .dataCorrupted(let context):
            return "数据损坏，路径 \(path(context))：\(context.debugDescription)"
        @unknown default:
            return "\(error)"
        }
    }

    private static func path(_ context: DecodingError.Context) -> String {
        context.codingPath.map { $0.stringValue }.joined(separator: ".")
    }

    private struct SpecsFile: Decodable {
        let schemaVersion: Int
        let camera: CameraSpec
    }

    private struct PresetsFile: Decodable {
        let schemaVersion: Int
        let presets: [ScenePreset]
    }

    private struct CardsFile: Decodable {
        let schemaVersion: Int
        let cards: [LearningCard]
    }
}
