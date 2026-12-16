// 职责：筛片评级值类型（本地轨 ①）—— 星级 + 颜色标签，只内存 + DataStore，交接走 XMP sidecar。
// 纪律：[PHOTO-VERIFY] NEF 内嵌预览可读性未签字；「零等待」是目标非承诺，UI 用「快速预览」。
import Foundation

struct PhotoRating: Codable, Sendable, Equatable, Identifiable {
    let assetID: String
    var stars: Int          // 0...5，0 = 未评级
    var color: ColorLabel

    var id: String { assetID }   // Identifiable：以照片本地标识为稳定 id

    enum ColorLabel: String, Codable, Sendable, CaseIterable, Identifiable {
        case none = "无标签"
        case red = "红"
        case yellow = "黄"
        case green = "绿"
        case blue = "蓝"
        case purple = "紫"

        var id: String { rawValue }
    }

    init(assetID: String, stars: Int = 0, color: ColorLabel = .none) {
        self.assetID = assetID
        self.stars = max(0, min(5, stars))
        self.color = color
    }
}
