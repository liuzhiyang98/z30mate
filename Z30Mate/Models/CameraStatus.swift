// 职责：相机连接状态；失败态携带可读原因，状态枚举不做持久化。
import Foundation

enum CameraStatus: Sendable, Equatable {
    case idle, connecting, connected, simulated, failed(String)
}
