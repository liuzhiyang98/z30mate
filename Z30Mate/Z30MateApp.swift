// 职责：App 入口 —— 只做装配（创建服务实例 + WindowGroup 根 Tab 注入），无业务逻辑。
import SwiftUI

@main
struct Z30MateApp: App {
    private let store: any DataStore
    private let exifService: any EXIFService
    private let photoLibrary: any PhotoLibraryService

    init() {
        store = BundleJSONDataStore()
        exifService = ExifKitAdapter()          // 主+兜底组合已在该适配器内部完成
        photoLibrary = PhotosLibraryAdapter()
        // StubCameraConnection 作为 V1.1 抽象占位保留在 Services；IA 裁决不给常驻 Tab 入口。
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store, exifService: exifService, photoLibrary: photoLibrary)
        }
    }
}
