// 职责：Wi-Fi 连接配置的纯值类型；password 仅内存态，不写 Keychain/UserDefaults。
import Foundation

struct ConnectionProfile: Codable, Sendable, Equatable {
    let id: String
    let ssid: String
    let password: String?
    let cameraModel: String
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id, ssid, password, cameraModel, createdAt
    }
}
