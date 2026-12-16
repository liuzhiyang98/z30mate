// 职责：XMP sidecar 写入契约。实现只生成旁车文件，绝不打开源文件写入。
// [DESKTOP-VERIFY] 与 Lightroom / Capture One 的往返一致性未实测。
import Foundation

protocol XMPSidecarWriter: Sendable {
    /// 在 sourceURL 同目录生成同名 .xmp；返回 sidecar 地址。
    /// - Throws: Z30Error.invalidInput / .system
    func writeSidecar(for manifest: XMPManifest, sourceURL: URL) async throws -> URL
}
