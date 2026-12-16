// 职责：连接页状态（V1.1 预留、不挂 Tab）—— 读 Stub 状态；未实现能力统一转「该功能 V1.1 开放」。
import Foundation
import Observation

@MainActor
@Observable
final class ConnectViewModel {
    private(set) var status: CameraStatus = .idle
    private(set) var unsupportedMessage: String?

    private let connection: any CameraConnection

    // nonisolated：View.init 在非隔离上下文创建 VM，避免 main actor 隔离初始化报错。
    nonisolated init(connection: any CameraConnection) {
        self.connection = connection
    }

    func refreshStatus() async {
        status = await connection.status
    }

    func connect() async {
        let profile = ConnectionProfile(
            id: "z30-mvp-stub",
            ssid: "Z30-MVP",
            password: nil,
            cameraModel: "Z30",
            createdAt: Date()
        )
        do {
            try await connection.connect(profile: profile)
            await refreshStatus()
        } catch let error as Z30Error {
            unsupportedMessage = Self.notice(for: error)
        } catch {
            unsupportedMessage = Self.notice(for: .system(error.localizedDescription))
        }
    }

    /// 探测未实现能力：Stub 抛 .cameraUnsupported，UI 显示占位提示，无重试/无进度条。
    func probeUnsupportedFeature() async {
        do {
            _ = try await connection.listFiles(in: nil)
        } catch let error as Z30Error {
            unsupportedMessage = Self.notice(for: error)
        } catch {
            unsupportedMessage = Self.notice(for: .system(error.localizedDescription))
        }
    }

    private static func notice(for error: Z30Error) -> String? {
        switch error {
        case .cameraUnsupported:
            return "该功能 V1.1 开放"
        default:
            return error.errorDescription
        }
    }
}
