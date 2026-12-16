// 职责：连接管理状态（挂现有辅助 Tab）—— 三态 + 未验证警示；只按 Z30Error 显示，不碰网络帧。
// 纪律：连接失败原样显示原因、不静默重试；四项直连一律标注 [未真机验证]。
import Foundation
import Observation

@MainActor
@Observable
final class CameraConnectionViewModel {
    private(set) var status: CameraStatus = .idle
    private(set) var lastError: String?
    private(set) var isBusy = false
    var ssidInput = ""   // 用户输入框，需可写以支持 View 的 $ 绑定

    private let connection: any CameraConnection

    init(connection: any CameraConnection) {
        self.connection = connection
    }

    var statusText: String {
        switch status {
        case .idle:      return "未连接"
        case .connecting: return "连接中"
        case .connected:  return "已连接（未真机验证）"
        case .simulated:  return "模拟连接（Stub，未真机验证）"
        case .failed:     return "连接失败"
        }
    }

    var isConnected: Bool {
        switch status {
        case .connected, .simulated: return true
        case .idle, .connecting, .failed: return false
        }
    }

    /// 非 OK / 超时一律大声失败：原始错误文案进 lastError，不吞成成功、不自动重试。
    func connect() async {
        guard !isBusy else { return }
        isBusy = true
        lastError = nil
        defer { isBusy = false }
        let trimmed = ssidInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            status = .failed("ssid 不能为空")
            lastError = "请填写相机热点 SSID（形如 Z30_xxxx）后再连接。"
            return
        }
        let profile = ConnectionProfile(
            id: "z30-v2-direct", ssid: trimmed, password: nil,
            cameraModel: "Z30", createdAt: Date()
        )
        do {
            try await connection.connect(profile: profile)
            status = await connection.status
        } catch let error as Z30Error {
            status = .failed(error.errorDescription ?? "连接失败")
            lastError = error.errorDescription ?? "连接失败（未知原因）"
        } catch {
            status = .failed("系统错误")
            lastError = "系统错误：\(error.localizedDescription)"
        }
    }

    func disconnect() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            try await connection.disconnect()
            status = await connection.status
            lastError = nil
        } catch let error as Z30Error {
            lastError = error.errorDescription ?? "断开失败"
        } catch {
            lastError = "断开失败：\(error.localizedDescription)"
        }
    }

    func refreshStatus() async {
        do {
            status = try await connection.fetchStatus()
        } catch let error as Z30Error {
            // Stub.fetchStatus 抛 cameraUnsupported 属预期，不覆盖已有连接态。
            if case .cameraUnsupported = error { return }
            lastError = error.errorDescription
        } catch {
            lastError = "状态查询失败：\(error.localizedDescription)"
        }
    }
}
