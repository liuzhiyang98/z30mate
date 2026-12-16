// 职责：辅助页 —— 顶部 44pt 分段控件切景深/超焦距/曝光估算；工作区交给计算器；
// 底部一行灰字 Wi-Fi 占位提示（IA 裁决：无 Tab、无按钮、无假进度条、无重试）。
import SwiftUI

struct SceneGuideRootView: View {
    @Bindable var viewModel: SceneGuideViewModel
    // V2 直连接线：VM 由 ContentView 装配层注入；[未真机验证] 三块都自带警示条。
    @Bindable var connection: CameraConnectionViewModel
    @Bindable var remoteShoot: RemoteShootViewModel
    @Bindable var sceneWizard: SceneWizardViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
            VStack(spacing: 0) {
                // [未真机验证] 连接 / 遥控 / 场景推送：守 D09 不新增 Tab，挂辅助页顶部。
                VStack(alignment: .leading, spacing: Z30Spacing.lg) {
                    CameraConnectionView(viewModel: connection)
                    RemoteShootView(viewModel: remoteShoot)
                    SceneWizardView(viewModel: sceneWizard)
                }
                .padding(.horizontal, Z30Spacing.lg)
                .padding(.top, Z30Spacing.sm)

                Picker("工具", selection: $viewModel.selectedTool) {
                    ForEach(CalcTool.allCases) { tool in
                        Text(tool.rawValue).tag(tool)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Z30Spacing.lg)
                .padding(.top, Z30Spacing.lg)
                .onChange(of: viewModel.selectedTool) { _, _ in
                    viewModel.clearResult()
                }

                DOFCalculatorView(viewModel: viewModel)

                HStack(spacing: Z30Spacing.xs) {
                    Image(systemName: IconSet.wifi)
                        .font(.system(size: 13))
                        .foregroundStyle(Z30Colors.muted)
                        .accessibilityHidden(true)
                    Text("相机连接为实验性功能，未真机验证")
                        .font(Z30Typography.footnote)
                        .foregroundStyle(Z30Colors.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, Z30Spacing.sm)
            }
            }
            .navigationTitle("辅助")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
