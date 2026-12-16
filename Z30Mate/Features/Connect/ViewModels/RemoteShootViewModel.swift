// 职责：遥控拍照状态（挂辅助 Tab）—— 按快门 + 结果回显；无 LiveView、0 重试、写操作失败原样显示。
// 纪律：[未真机验证] 0x9207 来自公开调研；触发成功不等于拿到照片，必须如实区分。
import Foundation
import Observation

@MainActor
@Observable
final class RemoteShootViewModel {
    private(set) var isShooting = false
    private(set) var lastResult: String?
    private(set) var lastError: String?

    private let connection: any CameraConnection

    init(connection: any CameraConnection) {
        self.connection = connection
    }

    /// 0 次重试：一次触发一次结果；非 OK 码由服务层归一化为 Z30Error，原文显示不吞。
    func triggerCapture() async {
        guard !isShooting else { return }
        isShooting = true
        lastError = nil
        lastResult = nil
        defer { isShooting = false }
        do {
            try await connection.triggerCapture()
            // 只回 Response、无数据阶段属预期分支（HW-08 未跑），如实说明文件在卡上。
            lastResult = "已触发拍摄（0x9207）。文件是否在卡上、是否有数据阶段尚未真机验证；请用 SnapBridge 或读卡器确认。"
        } catch let error as Z30Error {
            lastError = Self.message(for: error)
        } catch {
            lastError = "系统错误：\(error.localizedDescription)"
        }
    }

    private static func message(for error: Z30Error) -> String {
        switch error {
        case .cameraUnsupported(let operation):
            return "\(operation) 需要真实相机连接；当前为 Stub 或能力不可用。"
        case .cameraNotConnected:
            return "相机尚未连接，请先在上方「相机连接」区连接。"
        case .cameraRejected(let reason):
            return "相机拒绝本次拍摄：\(reason)。请确认机身挡位（0x9435 进 app 控制失败时切到相应模式）。"
        case .cameraTimeout(let operation):
            return "\(operation) 等待应答超时；未重试。请确认 Wi-Fi 与相机是否休眠。"
        case .pairingRequired:
            return "相机要求配对（本轮未实现）；请先用 SnapBridge 配对。"
        default:
            return error.errorDescription ?? "拍摄失败（未知原因）"
        }
    }
}
