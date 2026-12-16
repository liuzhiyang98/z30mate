// 职责：零等待筛片状态（本地轨 ①）—— 逐张取 NEF 内嵌预览 + 单键星级/颜色标签，标签只内存。
// 纪律：[PHOTO-VERIFY] 内嵌预览可读性与速度须真实样本签字；取不到预览返回占位，不阻塞主流程。
import Foundation
import CoreGraphics
import Observation

@MainActor
@Observable
final class CullingViewModel {
    private(set) var assets: [PhotoAsset] = []
    private(set) var previews: [String: CGImage] = [:]
    private(set) var ratings: [String: PhotoRating] = [:]
    private(set) var listError: String?
    private(set) var isLoading = false

    private let photoLibrary: any PhotoLibraryService
    private let previewProvider: any EmbeddedPreviewProvider

    init(
        photoLibrary: any PhotoLibraryService,
        previewProvider: any EmbeddedPreviewProvider
    ) {
        self.photoLibrary = photoLibrary
        self.previewProvider = previewProvider
    }

    func loadAssets() async {
        guard !isLoading else { return }
        isLoading = true
        listError = nil
        defer { isLoading = false }
        do {
            assets = try await photoLibrary.fetchAssets(limit: 60, offset: 0)
            // 逐张内嵌预览：单张失败只留空占位，不影响其它张与评级操作。
            for asset in assets where previews[asset.localIdentifier] == nil {
                await loadPreview(for: asset)
            }
        } catch let error as Z30Error {
            listError = error.errorDescription ?? "读取照片失败"
        } catch {
            listError = "读取照片失败：\(error.localizedDescription)"
        }
    }

    private func loadPreview(for asset: PhotoAsset) async {
        do {
            let payload = try await photoLibrary.requestImageData(for: asset)
            if let cg = try await previewProvider.embeddedPreview(from: payload.data, maxPixelSize: 1024) {
                previews[asset.localIdentifier] = cg
            }
            // 取不到内嵌预览返回 nil 属预期，UI 显示占位图，不抛错、不重试。
        } catch {
            previews[asset.localIdentifier] = nil
        }
    }

    func rating(for assetID: String) -> PhotoRating {
        ratings[assetID] ?? PhotoRating(assetID: assetID)
    }

    /// 单键评级：重复点同一星取消（设为 0）；不清空颜色标签。
    func setStars(_ stars: Int, for assetID: String) {
        var rating = rating(for: assetID)
        rating.stars = (rating.stars == stars) ? 0 : max(0, min(5, stars))
        ratings[assetID] = rating
    }

    func setColor(_ color: PhotoRating.ColorLabel, for assetID: String) {
        var rating = rating(for: assetID)
        rating.color = rating.color == color ? .none : color
        ratings[assetID] = rating
    }

    func displayName(for asset: PhotoAsset) -> String {
        asset.creationDate.map { Self.dateFormatter.string(from: $0) } ?? "未标日期照片"
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter
    }()
}
