// 职责：App 入口 —— 只做装配（创建服务实例 + WindowGroup 根 Tab 注入），无业务逻辑。
import SwiftUI

@main
struct Z30MateApp: App {
    private let store: any DataStore
    private let exifService: any EXIFService
    private let photoLibrary: any PhotoLibraryService
    // V2 装配层：actor 只在本层创建一次，再以 Sendable 协议类型注入各 ViewModel（不在 View 内实例化 actor）。
    private let cameraConnection: any CameraConnection
    private let previewProvider: any EmbeddedPreviewProvider
    private let consentStore: any AIConsentProviding
    private let aiService: any AIService

    init() {
        store = BundleJSONDataStore()
        exifService = ExifKitAdapter()          // 主+兜底组合已在该适配器内部完成
        photoLibrary = PhotosLibraryAdapter()
        cameraConnection = PTPCameraConnection()   // [未真机验证] 默认网关 192.168.1.1
        previewProvider = ImageIOEmbeddedPreviewProvider()
        consentStore = SessionConsentStore()       // 逐次同意，进程内一次性
        aiService = CloudAIService()               // 默认 UnconfiguredAIProvider，大声失败不伪造
    }

    var body: some Scene {
        WindowGroup {
            ContentView(
                store: store,
                exifService: exifService,
                photoLibrary: photoLibrary,
                cameraConnection: cameraConnection,
                previewProvider: previewProvider,
                consentStore: consentStore,
                aiService: aiService
            )
        }
    }
}
