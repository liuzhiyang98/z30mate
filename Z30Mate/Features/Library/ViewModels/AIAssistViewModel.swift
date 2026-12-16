// 职责：AI 精修接线层（D19② 逐次同意）—— 承接 AIConsentSheet 的 onAgree/onDecline，
// 把「本次 operationID → 重新取得同意 → 带同意调 refine」串起来；纯接线，不实现 AI 逻辑。
// 两个运行时陷阱（team-lead 转达 be-probe/fe-probe）：
//  1) operationID 一次性：SessionConsentStore 用 Set 去重，每次 agree 必须新建 UUID()；
//  2) 同意 120s 有效：过期错误必须重新弹同意页，绝不静默重试（静默重试绕过用户知情）。
import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class AIAssistViewModel {
    enum Phase: Sendable, Equatable { case idle, working, done, failed }

    private(set) var isPresentingConsent = false
    private(set) var phase: Phase = .idle
    private(set) var statusMessage: String?

    private let consentStore: any AIConsentProviding
    private let aiService: any AIService
    private let photoLibrary: any PhotoLibraryService
    private var pendingAsset: PhotoAsset?

    nonisolated init(
        consentStore: any AIConsentProviding,
        aiService: any AIService,
        photoLibrary: any PhotoLibraryService
    ) {
        self.consentStore = consentStore
        self.aiService = aiService
        self.photoLibrary = photoLibrary
    }

    /// 用户点「AI 精修这一张」：只记录目标并弹同意页；此刻不上传、不请求同意。
    func requestRefine(for asset: PhotoAsset) {
        pendingAsset = asset
        phase = .idle
        statusMessage = nil
        isPresentingConsent = true
    }

    func decline() {
        isPresentingConsent = false
        phase = .idle
        statusMessage = "已取消，照片未上传"
    }

    /// AIConsentSheet.onAgree 调用。每次调用都生成新的 operationID，绝不复用上一次的 id
    /// （取消后重试、refine 失败后再试都走这里，必须重新同意）。
    func agree() {
        guard let asset = pendingAsset else { return }
        isPresentingConsent = false
        phase = .working
        statusMessage = nil
        Task { await refine(asset: asset) }
    }

    private func refine(asset: PhotoAsset) async {
        let operationID = UUID()   // 陷阱 1：每次新建，SessionConsentStore 对同一 id 只认一次
        guard let consent = await consentStore.requestConsent(for: operationID) else {
            phase = .failed
            statusMessage = "本次同意未能确认，照片未上传；请重新点按 AI 精修"
            return
        }
        do {
            let payload = try await photoLibrary.requestImageData(for: asset)
            let refined = try await aiService.refine(payload.data, op: .refine, consent: consent)
            phase = .done
            statusMessage = "已生成精修副本（\(refined.count) 字节）；原图未改动"
        } catch let error as Z30Error {
            handle(error)
        } catch {
            phase = .failed
            statusMessage = "AI 精修失败：\(error.localizedDescription)"
        }
    }

    private func handle(_ error: Z30Error) {
        phase = .failed
        switch error {
        case .invalidInput(let message) where message.contains("同意"):
            // 陷阱 2：同意过期或用途版本变更 → 重新弹同意页让用户再确认，绝不静默重试。
            isPresentingConsent = true
            statusMessage = message
        default:
            statusMessage = error.errorDescription
        }
    }
}

// MARK: - 环境注入：避免为传 AI 依赖改动 PhotoGridView/PhotoMetaView 的 init 签名
private struct AIAssistKey: EnvironmentKey {
    static let defaultValue: AIAssistViewModel? = nil
}

extension EnvironmentValues {
    var aiAssist: AIAssistViewModel? {
        get { self[AIAssistKey.self] }
        set { self[AIAssistKey.self] = newValue }
    }
}
