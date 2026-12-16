// 职责：相机端远程文件的描述；V1.1 才使用，MVP 不存在下载实例。
import Foundation

struct RemoteFile: Codable, Sendable, Equatable {
    let path: String
    let name: String
    let sizeBytes: Int64
    let modifiedAt: Date?

    enum CodingKeys: String, CodingKey {
        case path, name, sizeBytes, modifiedAt
    }
}
