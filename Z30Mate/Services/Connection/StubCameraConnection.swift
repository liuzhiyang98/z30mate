// 职责：MVP 连接占位；只切状态不发网络，未实现能力一律抛 cameraUnsupported 给 UI 显示 V1.1 提示。
import Foundation

actor StubCameraConnection: CameraConnection {
    private var currentStatus: CameraStatus = .idle

    var status: CameraStatus { currentStatus }

    func connect(profile: ConnectionProfile) async throws {
        // 不发起网络。ssid 仅用于状态演示；password 只在内存态，绝不落 Keychain/UserDefaults。
        _ = profile.ssid
        currentStatus = .simulated
    }

    func disconnect() async throws {
        currentStatus = .idle
    }

    func fetchStatus() async throws -> CameraStatus {
        throw Z30Error.cameraUnsupported("fetchStatus（相机状态查询）")
    }

    func listFiles(in directory: String?) async throws -> [RemoteFile] {
        throw Z30Error.cameraUnsupported("listFiles（远程文件列表，directory: \(directory ?? "根目录")）")
    }

    func downloadFile(
        _ file: RemoteFile,
        to destination: URL,
        progress: (@Sendable (Double) -> Void)?
    ) async throws -> URL {
        _ = (file, destination, progress)
        throw Z30Error.cameraUnsupported("downloadFile（远程照片下载）")
    }
}
