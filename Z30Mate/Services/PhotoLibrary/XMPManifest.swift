// 职责：写 sidecar 前的纯清单模型；星级/颜色标签在内存与 sidecar 间传递，源文件零改动。
// [DESKTOP-VERIFY] LR/C1 的实际导入导出未实测，验证前不得宣称「无损交接」。
import Foundation

enum ColorLabel: String, Codable, Sendable, CaseIterable {
    case none, red, yellow, green, blue, purple

    var xmpValue: String {
        switch self {
        case .none: return ""
        case .red, .yellow, .green, .blue, .purple: return rawValue
        }
    }
}

struct XMPManifest: Codable, Sendable, Equatable {
    let assetID: String
    let stars: Int
    let color: ColorLabel
    let tags: [String]
    let sourceFileName: String?

    init(assetID: String, stars: Int, color: ColorLabel, tags: [String], sourceFileName: String? = nil) throws {
        guard !assetID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw Z30Error.invalidInput("assetID 不能为空")
        }
        guard (0...5).contains(stars) else {
            throw Z30Error.invalidInput("星级 stars 必须是 0...5，实际 \(stars)")
        }
        guard tags.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
            throw Z30Error.invalidInput("标签不能是空字符串")
        }
        self.assetID = assetID
        self.stars = stars
        self.color = color
        self.tags = tags
        self.sourceFileName = sourceFileName
    }
}

/// 与前端 PhotoRating（中文 rawValue）的桥接；写 sidecar 时用英文标签名，源文件零改动。
extension XMPManifest {
    init(rating: PhotoRating, tags: [String] = [], sourceFileName: String? = nil) throws {
        let label: ColorLabel
        switch rating.color {
        case .none: label = .none
        case .red: label = .red
        case .yellow: label = .yellow
        case .green: label = .green
        case .blue: label = .blue
        case .purple: label = .purple
        }
        try self.init(
            assetID: rating.assetID,
            stars: rating.stars,
            color: label,
            tags: tags,
            sourceFileName: sourceFileName
        )
    }
}
