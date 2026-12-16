// 职责：学习状态 —— 内置卡片按 order 分组，已读 ID 集合本地持久化（UserDefaults 仅存 ID）。
import Foundation
import Observation

struct CardCategory: Identifiable, Sendable {
    let name: String
    let cards: [LearningCard]
    let readCount: Int

    var id: String { name }
    var isCompleted: Bool { !cards.isEmpty && readCount == cards.count }
}

@MainActor
@Observable
final class LearnViewModel {
    private(set) var cards: [LearningCard] = []
    private(set) var readIDs: Set<String>
    private(set) var loadError: Z30Error?

    private static let storageKey = "z30mate.learn.readIDs"

    // init 在 MainActor 上执行：SwiftUI 的 @State 初始化发生在主线程；
    // 若标 nonisolated，写 readIDs/cards/loadError 这些隔离属性会被 Swift 5.9 判为跨隔离域改动。
    init(store: any DataStore) {
        let saved = UserDefaults.standard.stringArray(forKey: Self.storageKey) ?? []
        readIDs = Set(saved)
        do {
            cards = try store.loadLearningCards().sorted { $0.order < $1.order }
        } catch let error as Z30Error {
            loadError = error
        } catch {
            loadError = .dataCorrupted("学习卡片加载失败")
        }
    }

    var categories: [CardCategory] {
        let grouped = Dictionary(grouping: cards, by: \.category)
        return grouped.keys.sorted().map { name in
            let categoryCards = grouped[name] ?? []
            return CardCategory(
                name: name,
                cards: categoryCards,
                readCount: categoryCards.filter { readIDs.contains($0.id) }.count
            )
        }
    }

    var readCount: Int {
        cards.filter { readIDs.contains($0.id) }.count
    }

    var progressText: String {
        if !cards.isEmpty && readCount == cards.count {
            return "全部读完 · 已读 \(readCount)/\(cards.count)"
        }
        return "已读 \(readCount)/\(cards.count)"
    }

    func isRead(_ card: LearningCard) -> Bool {
        readIDs.contains(card.id)
    }

    func cards(in category: String) -> [LearningCard] {
        cards.filter { $0.category == category }
    }

    func markRead(_ id: String) {
        guard !readIDs.contains(id) else { return }
        readIDs.insert(id)
        UserDefaults.standard.set(readIDs.sorted(), forKey: Self.storageKey)
    }

    func neighbors(of card: LearningCard) -> (previous: LearningCard?, next: LearningCard?) {
        let sameCategory = cards(in: card.category)
        guard let index = sameCategory.firstIndex(where: { $0.id == card.id }) else { return (nil, nil) }
        let previous = index > 0 ? sameCategory[index - 1] : nil
        let next = index + 1 < sameCategory.count ? sameCategory[index + 1] : nil
        return (previous, next)
    }
}
