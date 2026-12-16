// 职责：相册状态 —— 授权四态、资源分页、预览降级与 EXIF 读取；View 不直连 PhotoLibrary/EXIF 服务。
import Foundation
import CoreGraphics
import Observation

@MainActor
@Observable
final class LibraryViewModel {
    private(set) var authState: PhotoAuthState
    private(set) var assets: [PhotoAsset] = []
    private(set) var previews: [String: CGImage] = [:]
    private(set) var selectedMeta: PhotoMeta?
    private(set) var isLoading = false
    private(set) var listError: Z30Error?
    private(set) var detailError: Z30Error?

    private let photoLibrary: any PhotoLibraryService
    private let exifService: any EXIFService

    // init 在 MainActor 上执行：authState 是隔离属性，nonisolated init 里赋值会被 Swift 5.9 报错。
    init(exifService: any EXIFService, photoLibrary: any PhotoLibraryService) {
        self.exifService = exifService
        self.photoLibrary = photoLibrary
        authState = photoLibrary.currentAuthorization()
    }

    /// 仅在用户点「允许访问相册」后调用，不主动弹窗。
    func requestAuthorization() async {
        authState = await photoLibrary.requestAuthorization()
        if authState == .authorized || authState == .limited {
            await loadAssets()
        }
    }

    func loadAssets() async {
        guard authState == .authorized || authState == .limited else { return }
        isLoading = true
        listError = nil
        do {
            assets = try await photoLibrary.fetchAssets(limit: 60, offset: 0)
            isLoading = false
            await loadPreviews()
        } catch let error as Z30Error {
            isLoading = false
            listError = error
        } catch {
            isLoading = false
            listError = .system("读取相册列表失败：\(error.localizedDescription)")
        }
    }

    private func loadPreviews() async {
        for asset in assets where previews[asset.localIdentifier] == nil {
            let size = CGSize(width: 240, height: 240)
            if let image = try? await photoLibrary.requestPreview(for: asset, targetSize: size) {
                previews[asset.localIdentifier] = image
            }
            // 预览失败不阻塞主流程：PhotoThumbnail 显示占位图 + 文件名，参数读取不受影响。
        }
    }

    func openDetail(for asset: PhotoAsset) async {
        detailError = nil
        selectedMeta = nil
        do {
            let payload = try await photoLibrary.requestImageData(for: asset)
            let name = displayName(for: asset)
            selectedMeta = try await exifService.readMetadata(
                from: payload.data,
                uti: payload.uti,
                assetIdentifier: asset.localIdentifier,
                fileName: name
            )
        } catch let error as Z30Error {
            detailError = error
        } catch {
            detailError = .system("读取照片参数失败：\(error.localizedDescription)")
        }
    }

    func closeDetail() {
        selectedMeta = nil
        detailError = nil
    }

    func presentMorePhotos() {
        photoLibrary.presentLimitedLibraryPicker()
    }

    /// 网格占位名：PhotoAsset 没有 fileName 字段，用「照片 · 日期 · 标识尾段」诚实降级。
    /// 详情页另用 PhotoMeta.fileName（由 readMetadata 传入 displayName），不暴露技术词。
    func displayName(for asset: PhotoAsset) -> String {
        let tail = String(asset.localIdentifier.suffix(4))
        if let date = asset.creationDate {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd HH:mm"
            return "照片 · \(formatter.string(from: date)) · \(tail)"
        }
        return "照片 · \(tail)"
    }

    func retryList() async {
        await loadAssets()
    }
}
