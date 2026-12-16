// 职责：AI 精修的云端实现骨架；Provider 藏在 AIProviderTransport 后，默认未配置则大声失败。
// 纪律：本轮自用侧载，不接 StoreKit、不收费、不新增第三方 SDK；失败不扣额度、不留半成品。
// [未真机验证] 云端端点与返回格式未接入；默认实现抛 cameraUnsupported，不伪造成功结果。
import Foundation

protocol AIProviderTransport: Sendable {
    func send(_ payload: Data, op: AIOperation) async throws -> Data
}

struct UnconfiguredAIProvider: AIProviderTransport {
    func send(_ payload: Data, op: AIOperation) async throws -> Data {
        _ = (payload, op)
        throw Z30Error.cameraUnsupported("云端 AI 端点未配置；本轮不收费、不接第三方 SDK")
    }
}

actor CloudAIService: AIService {
    private static let maxLongEdge = 2048
    private static let consentLifetime: TimeInterval = 120
    private static let purposeVersion = "1"

    private let transport: any AIProviderTransport
    private let stripper: any ExifStripping

    init(
        transport: any AIProviderTransport = UnconfiguredAIProvider(),
        stripper: any ExifStripping = ExifStripper()
    ) {
        self.transport = transport
        self.stripper = stripper
    }

    /// 每次调用都必须带本次重新确认的同意；过期或文案版本不符直接拒绝，绝不上传。
    func refine(_ image: Data, op: AIOperation, consent: AIConsent) async throws -> Data {
        guard consent.purposeVersion == Self.purposeVersion else {
            throw Z30Error.invalidInput("AI 用途说明已更新，请重新确认后再上传")
        }
        let age = Date().timeIntervalSince(consent.confirmedAt)
        guard age >= 0, age <= Self.consentLifetime else {
            throw Z30Error.invalidInput("本次 AI 同意已过期，请重新确认后再上传")
        }
        let payload = try stripper.sanitizedJPEG(from: image, maxLongEdge: Self.maxLongEdge)
        do {
            try Task.checkCancellation()
        } catch {
            throw Z30Error.system("AI 任务已取消，未产生上传")
        }
        do {
            return try await transport.send(payload, op: op)
        } catch {
            throw asZ30Error(error)
        }
    }
}
