// 职责：相册页根容器 —— 按授权四态分流：未定/拒绝/受限进 PermissionGateView；授权/有限进网格。
// 权限只影响本 Tab；速查/辅助/学习始终可用（IA 裁决）。
import SwiftUI

struct LibraryRootView: View {
    @Bindable var viewModel: LibraryViewModel

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.authState {
                case .notDetermined, .denied, .restricted:
                    PermissionGateView(
                        state: viewModel.authState,
                        onRequest: { await viewModel.requestAuthorization() }
                    )
                case .authorized, .limited:
                    PhotoGridView(viewModel: viewModel)
                }
            }
            .navigationTitle("相册")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
