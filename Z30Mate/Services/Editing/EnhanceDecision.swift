// 职责：一键出片的可解释记录；每条写清改了什么、前后值、为什么、来自哪里。纯本地，零上传。
// 文案纪律：reason 必须具体到画面或场景依据，禁止「智能/体验升级」一类空话。
import Foundation

struct EnhanceDecision: Sendable, Identifiable {
    let id: UUID
    let filterName: String
    let beforeValue: String
    let afterValue: String
    let reason: String
    let source: String
}
