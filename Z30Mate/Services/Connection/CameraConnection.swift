// 职责：相机连接抽象；MVP 只有 Stub 实现，V1.1 才替换为 PTP/IP 实现，UI 契约不变。
// V1.1 占位路径：Services/Connection/PTPIPCameraConnection.swift（本轮不实现，需 Z30 真机验证）。
import Foundation

protocol CameraConnection: Sendable {
    var status: CameraStatus { get async }
    func connect(profile: ConnectionProfile) async throws
    func disconnect() async throws
    func fetchStatus() async throws -> CameraStatus
    func listFiles(in directory: String?) async throws -> [RemoteFile]
    func downloadFile(
        _ file: RemoteFile,
        to destination: URL,
        progress: (@Sendable (Double) -> Void)?
    ) async throws -> URL
}
