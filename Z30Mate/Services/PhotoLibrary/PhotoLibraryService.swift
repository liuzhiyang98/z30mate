// 职责：相册访问契约；授权在此层完成，EXIFService 不接触 Photos，也不请求权限。
import Foundation
import CoreGraphics

protocol PhotoLibraryService: Sendable {
    /// 请求读取授权。幂等：已授权态直接返回当前状态，不重复弹窗。
    func requestAuthorization() async -> PhotoAuthState
    func currentAuthorization() -> PhotoAuthState

    /// 拉取资源（仅图片）。limited 态返回用户授权的子集。limit ≤ 200。
    /// - Throws: Z30Error.photoLibraryDenied / .photoLibraryRestricted
    func fetchAssets(limit: Int, offset: Int) async throws -> [PhotoAsset]

    /// 获取原始文件字节（NEF/JPEG/HEIC），用于 EXIF 读取。
    /// - Throws: Z30Error.assetMissing / .system
    func requestImageData(for asset: PhotoAsset) async throws -> (data: Data, uti: String)

    /// 系统解码预览；NEF 失败时降级到内嵌缩略图，仍失败返回 nil 由 UI 显示占位图。
    func requestPreview(for asset: PhotoAsset, targetSize: CGSize) async throws -> CGImage?

    /// 导出专用：按 EXIF Orientation 校正的全尺寸位图，进入编辑器后只取一次。
    /// requestPreview 用 opportunistic/fast，不保证全尺寸，不能用于导出。
    /// NEF 等系统解不出的格式降级到内嵌缩略图（≤1024px），调用方需据尺寸标注「兼容预览」。
    /// - Throws: Z30Error.assetMissing / .system
    func requestFullImage(for asset: PhotoAsset) async throws -> CGImage

    /// limited 态下唤起系统「选择更多照片」面板。
    func presentLimitedLibraryPicker()
}

struct PhotoAsset: Sendable, Equatable {
    let localIdentifier: String
    let creationDate: Date?
    let isFavorite: Bool
}
