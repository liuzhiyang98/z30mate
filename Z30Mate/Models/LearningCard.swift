// 职责：内置学习卡的纯值类型；order 由 JSON 显式给出，展示不依赖数组下标。
import Foundation

struct LearningCard: Codable, Sendable, Equatable, Identifiable {
    let id: String
    let title: String
    let category: String
    let summary: String
    let body: String
    let tags: [String]
    let readingMinutes: Int
    let order: Int

    enum CodingKeys: String, CodingKey {
        case id, title, category, summary, body, tags, readingMinutes, order
    }
}
