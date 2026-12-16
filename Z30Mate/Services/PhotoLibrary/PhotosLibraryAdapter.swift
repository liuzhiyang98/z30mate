// 职责：相册服务唯一实现文件；只有本文件 import Photos。UIKit 仅用于系统授权面板的承载控制器。
import Foundation
import CoreGraphics
import ImageIO
import Photos
// presentLimitedLibraryPicker(from:) 由 PhotosUI 的 PHPhotoLibrary(PhotosUISupport) category 提供；
// 只 import Photos 时 Swift 看不到该成员， compiler 报 no member 'presentLimitedLibraryPicker'。
import PhotosUI
import UIKit

struct PhotosLibraryAdapter: PhotoLibraryService {
    private static let defaultLimit = 60
    private static let maxLimit = 200

    func requestAuthorization() async -> PhotoAuthState {
        let current = Self.mapStatus(PHPhotoLibrary.authorizationStatus(for: .readWrite))
        // 幂等：只有未决定态才弹系统授权框。
        if current != .notDetermined { return current }
        let status = await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: status)
            }
        }
        return Self.mapStatus(status)
    }

    func currentAuthorization() -> PhotoAuthState {
        Self.mapStatus(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    func fetchAssets(limit: Int, offset: Int) async throws -> [PhotoAsset] {
        let auth = currentAuthorization()
        switch auth {
        case .authorized, .limited:
            break
        case .denied:
            throw Z30Error.photoLibraryDenied
        case .restricted, .notDetermined:
            // 未决定态不能直接弹窗，按受限处理，由 UI 引导用户主动触发 requestAuthorization。
            throw Z30Error.photoLibraryRestricted
        }

        let capped = min(max(limit, 1), Self.maxLimit)
        let start = max(offset, 0)
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let result = PHAsset.fetchAssets(with: .image, options: options)
        guard start < result.count else { return [] }

        let end = min(start + capped, result.count)
        var output: [PhotoAsset] = []
        output.reserveCapacity(end - start)
        for index in start..<end {
            let asset = result.object(at: index)
            output.append(PhotoAsset(
                localIdentifier: asset.localIdentifier,
                creationDate: asset.creationDate,
                isFavorite: asset.isFavorite
            ))
        }
        return output
    }

    func requestImageData(for asset: PhotoAsset) async throws -> (data: Data, uti: String) {
        let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [asset.localIdentifier], options: nil)
        guard let phAsset = fetch.firstObject else {
            throw Z30Error.assetMissing(asset.localIdentifier)
        }

        return try await withCheckedThrowingContinuation { continuation in
            var resumed = false
            let options = PHImageRequestOptions()
            options.isSynchronous = false
            options.deliveryMode = .highQualityFormat
            options.isNetworkAccessAllowed = false

            PHImageManager.default().requestImageDataAndOrientation(
                for: phAsset, options: options
            ) { data, uti, _, info in
                // resultHandler 可能在任意队列多次回调；只在 continuation 里 resume 一次。
                guard !resumed else { return }
                resumed = true
                guard let data else {
                    let underlying = info?[PHImageErrorKey] as? Error
                    let detail = underlying?.localizedDescription ?? "系统未返回数据"
                    continuation.resume(throwing: Z30Error.system(
                        "读取 \(asset.localIdentifier) 原始字节失败：\(detail)"
                    ))
                    return
                }
                continuation.resume(returning: (data, uti ?? ""))
            }
        }
    }

    func requestPreview(for asset: PhotoAsset, targetSize: CGSize) async throws -> CGImage? {
        let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [asset.localIdentifier], options: nil)
        guard let phAsset = fetch.firstObject else {
            throw Z30Error.assetMissing(asset.localIdentifier)
        }

        if let decoded = await Self.systemPreview(for: phAsset, targetSize: targetSize) {
            return decoded
        }
        // NEF 系统解码失败属预期路径：取内嵌 JPEG 缩略图；再失败返回 nil，UI 显示占位图 + 文件名。
        let original = try await requestImageData(for: asset)
        return Self.embeddedThumbnail(from: original.data)
    }

    func requestFullImage(for asset: PhotoAsset) async throws -> CGImage {
        let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [asset.localIdentifier], options: nil)
        guard let phAsset = fetch.firstObject else {
            throw Z30Error.assetMissing(asset.localIdentifier)
        }

        var decodeError: Z30Error? = nil
        var decoded: CGImage? = nil
        do {
            decoded = try await Self.correctedFullImage(
                for: phAsset, identifier: asset.localIdentifier
            )
            decodeError = nil
        } catch let error as Z30Error {
            decoded = nil
            decodeError = error
        } catch {
            decoded = nil
            decodeError = .system("读取 \(asset.localIdentifier) 全尺寸图失败：\(error.localizedDescription)")
        }

        if let decoded { return decoded }
        // NEF 系统解码失败属预期路径：内嵌 JPEG 缩略图（≤1024px），由调用方标注「兼容预览」。
        let original = try await requestImageData(for: asset)
        if let thumbnail = Self.embeddedThumbnail(from: original.data) {
            return thumbnail
        }
        throw decodeError ?? .system("无法读取 \(asset.localIdentifier) 的全尺寸图像，原图未被修改")
    }

    func presentLimitedLibraryPicker() {
        guard currentAuthorization() == .limited else { return }
        Task { @MainActor in
            guard let controller = Self.topViewController() else { return }
            PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: controller)
        }
    }

    // MARK: - 内部映射与降级

    /// 授权状态集中映射，禁止在 ViewModel 里散落 switch。
    private static func mapStatus(_ status: PHAuthorizationStatus) -> PhotoAuthState {
        switch status {
        case .notDetermined: return .notDetermined
        case .restricted: return .restricted
        case .denied: return .denied
        case .limited: return .limited
        case .authorized: return .authorized
        @unknown default: return .denied
        }
    }

    /// 导出专用全尺寸解码：highQualityFormat + PHImageManagerMaximumSize，
    /// 并把 UIImage 的方向烘进像素（SPEC §3.2 要求渲染输入已按 EXIF Orientation 校正）。
    private static func correctedFullImage(
        for asset: PHAsset, identifier: String
    ) async throws -> CGImage? {
        let image: UIImage = try await withCheckedThrowingContinuation { continuation in
            var resumed = false
            let options = PHImageRequestOptions()
            options.isSynchronous = false
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .none
            options.isNetworkAccessAllowed = false
            PHImageManager.default().requestImage(
                for: asset, targetSize: PHImageManagerMaximumSize,
                contentMode: .aspectFit, options: options
            ) { image, info in
                guard !resumed else { return }
                resumed = true
                guard let image else {
                    let underlying = info?[PHImageErrorKey] as? Error
                    let cancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
                    let detail = underlying?.localizedDescription
                        ?? (cancelled ? "系统已取消请求" : "系统未返回图像")
                    continuation.resume(throwing: Z30Error.system(
                        "读取 \(identifier) 全尺寸图失败：\(detail)"
                    ))
                    return
                }
                continuation.resume(returning: image)
            }
        }
        // 快路径：方向已是 .up，直接取 cgImage，不做多余的内存拷贝。
        if image.imageOrientation == .up { return image.cgImage }
        // 必须画原始 UIImage（不是 UIImage(cgImage:)），否则 imageOrientation 丢失等于没烘正。
        // scale = 1 与 WatermarkCompositor 同源：默认设备 scale 会把 6000×4000 放大到 18000×12000。
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let corrected = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return corrected.cgImage
    }

    private static func systemPreview(for asset: PHAsset, targetSize: CGSize) async -> CGImage? {
        await withCheckedContinuation { continuation in
            var resumed = false
            let options = PHImageRequestOptions()
            options.isSynchronous = false
            options.deliveryMode = .opportunistic
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = false

            PHImageManager.default().requestImage(
                for: asset, targetSize: targetSize, contentMode: .aspectFit, options: options
            ) { image, _ in
                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: image?.cgImage)
            }
        }
    }

    private static func embeddedThumbnail(from data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 1024,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        let count = CGImageSourceGetCount(source)
        for index in 0..<max(count, 1) {
            if let image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) {
                return image
            }
        }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    @MainActor
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
        let root = scenes.first?.windows.first(where: { $0.isKeyWindow })?.rootViewController
        return descend(from: root)
    }

    @MainActor
    private static func descend(from controller: UIViewController?) -> UIViewController? {
        if let navigation = controller as? UINavigationController {
            return descend(from: navigation.visibleViewController)
        }
        if let tab = controller as? UITabBarController {
            return descend(from: tab.selectedViewController)
        }
        if let presented = controller?.presentedViewController {
            return descend(from: presented)
        }
        return controller
    }
}
