// 职责：4 Tab 根容器（速查 / 辅助 / 相册 / 学习）—— IA 裁决不挂 Connect 常驻入口。
import SwiftUI

struct ContentView: View {
    @State private var quickRef: QuickRefViewModel
    @State private var guide: SceneGuideViewModel
    @State private var library: LibraryViewModel
    @State private var learn: LearnViewModel

    init(store: any DataStore, exifService: any EXIFService, photoLibrary: any PhotoLibraryService) {
        _quickRef = State(initialValue: QuickRefViewModel(store: store))
        _guide = State(initialValue: SceneGuideViewModel(store: store))
        _library = State(initialValue: LibraryViewModel(exifService: exifService, photoLibrary: photoLibrary))
        _learn = State(initialValue: LearnViewModel(store: store))
    }

    var body: some View {
        TabView {
            QuickRefRootView(viewModel: quickRef)
                .tabItem { Label("速查", systemImage: IconSet.tabQuickRef) }
            SceneGuideRootView(viewModel: guide)
                .tabItem { Label("辅助", systemImage: IconSet.tabGuide) }
            LibraryRootView(viewModel: library)
                .tabItem { Label("相册", systemImage: IconSet.tabLibrary) }
            LearnRootView(viewModel: learn)
                .tabItem { Label("学习", systemImage: IconSet.tabLearn) }
        }
        .tint(Z30Colors.accent) // 当前 Tab 用琥珀强调；每屏仅此 + 主按钮两处
    }
}
