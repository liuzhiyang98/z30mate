// 职责：速查状态 —— 从 DataStore 读规格与场景，管理搜索/收藏；View 不直连任何 Service。
import Foundation
import Observation

@MainActor
@Observable
final class QuickRefViewModel {
    private(set) var spec: CameraSpec?
    private(set) var presets: [ScenePreset] = []
    var query = "" // 绑定搜索框，需可写；筛选逻辑仍由 filteredPresets 统一收口
    private(set) var favorites: Set<String>
    private(set) var loadError: Z30Error?

    private static let favoritesKey = "z30mate.favoriteScenes"

    // init 在 MainActor 上执行：favorites/spec/presets/loadError 都是隔离属性，
    // 在 nonisolated init 里赋值会被 Swift 5.9 判为跨隔离域改动。
    init(store: any DataStore) {
        favorites = Set(UserDefaults.standard.stringArray(forKey: Self.favoritesKey) ?? [])
        do {
            spec = try store.loadCameraSpec()
            presets = try store.loadScenePresets()
        } catch let error as Z30Error {
            loadError = error
        } catch {
            loadError = .dataCorrupted("速查数据加载失败")
        }
    }

    var filteredPresets: [ScenePreset] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return presets }
        return presets.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.category.localizedCaseInsensitiveContains(q)
        }
    }

    func clearQuery() {
        query = ""
    }

    func isFavorite(_ id: String) -> Bool {
        favorites.contains(id)
    }

    func toggleFavorite(_ id: String) {
        if favorites.contains(id) {
            favorites.remove(id)
        } else {
            favorites.insert(id)
        }
        UserDefaults.standard.set(favorites.sorted(), forKey: Self.favoritesKey)
    }
}
