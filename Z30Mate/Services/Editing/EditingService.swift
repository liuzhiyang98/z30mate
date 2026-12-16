// 职责：编辑/水印渲染的稳定契约；把渲染实现藏在协议后，将来换库只换适配器。
// 契约：SPEC_V1.1 §2.3 签名逐字对齐；CGImage 来自 CoreGraphics（第一方），Models 层不依赖它。
import Foundation
import CoreGraphics

protocol EditingService: Sendable {
    /// 输入：已按 EXIF Orientation 校正的位图 + 同一次 EXIFService.readMetadata 得到的 PhotoMeta。
    /// 禁止从输出图重新读 EXIF 当输入——会丢失「原本缺失哪些字段」的信息。
    /// 输出：烘焙水印后的 JPEG Data，不含写相册动作；调用方写沙盒 Documents/Edited/。
    /// - Throws: Z30Error.invalidInput / .editingFailed / .system
    func render(session: EditSession,
                image: CGImage,
                meta: PhotoMeta) async throws -> Data

    /// 一键出片：几何 → 自动增强+场景风格 → 水印 → JPEG 导出。
    /// Service 内编排；ViewModel 只调用本方法一次，不持有 CGImage/CIFilter。
    /// scene 由调用方显式 resolve；nil → .neutral，Service 不读全局配置猜场景。
    /// - Throws: Z30Error.invalidInput / .editingFailed / .system
    func oneTapExport(session: EditSession,
                      image: CGImage,
                      meta: PhotoMeta,
                      scene: ScenePreset?) async throws -> Data

    /// 一键出片的完整结果：除 JPEG Data 外带回自动增强元数据，供 UI 按实际生效项拼文案。
    /// identity 场景（无系统建议 + .neutral）appliedSystemFilters 为空，UI 不得写死「已应用自动增强」。
    /// - Throws: Z30Error.invalidInput / .editingFailed / .system
    func oneTapExportDetailed(
        session: EditSession,
        image: CGImage,
        meta: PhotoMeta,
        scene: ScenePreset?
    ) async throws -> (data: Data, result: AutoEnhanceResult)
}
