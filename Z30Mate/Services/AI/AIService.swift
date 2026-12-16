// 职责：AI 精修的对外契约；Provider 藏在协议后，名字不进 UI 文案。
// 纪律：默认关闭、逐次同意；一次只处理用户当次点选的一张，无批量、无后台自动上传。
import Foundation

enum AIOperation: String, Sendable, Equatable {
    case refine
}

protocol AIService: Sendable {
    /// - Parameter consent: 本次上传前重新取得的同意；不传或过期一律拒绝。
    func refine(_ image: Data, op: AIOperation, consent: AIConsent) async throws -> Data
}
