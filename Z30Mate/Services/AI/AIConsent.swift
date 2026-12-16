// 职责：AI 上传的逐次同意模型。默认关闭；每次上传前必须重新确认，不记住长期授权。
// 文案版本变更时旧同意自动失效，防止「同意了旧用途却被用于新用途」。
import Foundation

struct AIConsent: Sendable, Equatable {
    let operationID: UUID
    let confirmedAt: Date
    let purposeVersion: String
}

protocol AIConsentProviding: Sendable {
    func requestConsent(for operationID: UUID) async -> AIConsent?
}

/// 内存态同意簿：同一 operationID 只允许确认一次，用完即弃，进程退出即清空。
actor SessionConsentStore: AIConsentProviding {
    private var consumed: Set<UUID> = []
    private let purposeVersion: String

    init(purposeVersion: String = "1") {
        self.purposeVersion = purposeVersion
    }

    func requestConsent(for operationID: UUID) async -> AIConsent? {
        guard consumed.insert(operationID).inserted else { return nil }
        return AIConsent(operationID: operationID, confirmedAt: Date(), purposeVersion: purposeVersion)
    }
}
