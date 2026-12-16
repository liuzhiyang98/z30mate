// 职责：相册页根容器 —— 按授权四态分流：未定/拒绝/受限进 PermissionGateView；授权/有限进网格。
// 权限只影响本 Tab；速查/辅助/学习始终可用（IA 裁决）。
import SwiftUI

struct LibraryRootView: View {
    @Bindable var viewModel: LibraryViewModel
    // V2 本地轨 ①：筛片 VM 由装配层注入；[PHOTO-VERIFY] 内嵌预览须真实样本签字。
    @Bindable var culling: CullingViewModel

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
                    // 筛片作为独立入口挂在相册页顶部；原有网格/详情/编辑流程不动。
                    VStack(spacing: 0) {
                        NavigationLink {
                            CullingView(viewModel: culling)
                        } label: {
                            HStack(spacing: Z30Spacing.sm) {
                                Image(systemName: IconSet.star)
                                    .font(.system(size: 20))
                                    .foregroundStyle(Z30Colors.accent)
                                    .accessibilityHidden(true)
                                Text("快速筛片（预览速度待实测）")
                                    .font(Z30Typography.headline)
                                    .foregroundStyle(Z30Colors.ink)
                                Spacer()
                                Image(systemName: IconSet.chevronRight)
                                    .foregroundStyle(Z30Colors.muted)
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: 44)
                            .padding(.horizontal, Z30Spacing.lg)
                            .padding(.vertical, Z30Spacing.sm)
                        }
                        PhotoGridView(viewModel: viewModel)
                    }
                }
            }
            .navigationTitle("相册")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
