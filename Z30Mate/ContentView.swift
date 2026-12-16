// 职责：4 Tab 根容器（速查 / 辅助 / 相册 / 学习）—— IA 裁决不挂 Connect 常驻入口。
import SwiftUI

struct ContentView: View {
    @State private var quickRef: QuickRefViewModel
    @State private var guide: SceneGuideViewModel
    @State private var library: LibraryViewModel
    @State private var learn: LearnViewModel
    // V2 新增状态：依赖全部来自 App 装配层注入的 Sendable 协议，不在 View 内建 actor。
    @State private var cameraConnection: CameraConnectionViewModel
    @State private var remoteShoot: RemoteShootViewModel
    @State private var sceneWizard: SceneWizardViewModel
    @State private var culling: CullingViewModel
    @State private var aiAssist: AIAssistViewModel

    init(
        store: any DataStore,
        exifService: any EXIFService,
        photoLibrary: any PhotoLibraryService,
        cameraConnection: any CameraConnection,
        previewProvider: any EmbeddedPreviewProvider,
        consentStore: any AIConsentProviding,
        aiService: any AIService
    ) {
        _quickRef = State(initialValue: QuickRefViewModel(store: store))
        _guide = State(initialValue: SceneGuideViewModel(store: store))
        _library = State(initialValue: LibraryViewModel(exifService: exifService, photoLibrary: photoLibrary))
        _learn = State(initialValue: LearnViewModel(store: store))
        // 同一个 cameraConnection 实例注入三个 VM，连接状态单一真值。
        _cameraConnection = State(initialValue: CameraConnectionViewModel(connection: cameraConnection))
        _remoteShoot = State(initialValue: RemoteShootViewModel(connection: cameraConnection))
        let presets = (try? store.loadScenePresets()) ?? []
        _sceneWizard = State(initialValue: SceneWizardViewModel(connection: cameraConnection, presets: presets))
        _culling = State(initialValue: CullingViewModel(
            photoLibrary: photoLibrary, previewProvider: previewProvider))
        _aiAssist = State(initialValue: AIAssistViewModel(
            consentStore: consentStore, aiService: aiService, photoLibrary: photoLibrary))
    }

    var body: some View {
        TabView {
            QuickRefRootView(viewModel: quickRef)
                .tabItem { Label("速查", systemImage: IconSet.tabQuickRef) }
            SceneGuideRootView(
                viewModel: guide,
                connection: cameraConnection,
                remoteShoot: remoteShoot,
                sceneWizard: sceneWizard
            )
                .tabItem { Label("辅助", systemImage: IconSet.tabGuide) }
            LibraryRootView(viewModel: library, culling: culling)
                .tabItem { Label("相册", systemImage: IconSet.tabLibrary) }
            LearnRootView(viewModel: learn)
                .tabItem { Label("学习", systemImage: IconSet.tabLearn) }
        }
        .tint(Z30Colors.accent) // 当前 Tab 用琥珀强调；每屏仅此 + 主按钮两处
    }
}
