// 职责：辅助页 —— 顶部 44pt 分段控件切景深/超焦距/曝光估算；工作区交给计算器；
// 底部一行灰字 Wi-Fi 占位提示（IA 裁决：无 Tab、无按钮、无假进度条、无重试）。
import SwiftUI

struct SceneGuideRootView: View {
    @Bindable var viewModel: SceneGuideViewModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("工具", selection: $viewModel.selectedTool) {
                    ForEach(CalcTool.allCases) { tool in
                        Text(tool.rawValue).tag(tool)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Z30Spacing.lg)
                .padding(.top, Z30Spacing.sm)
                .onChange(of: viewModel.selectedTool) { _, _ in
                    viewModel.clearResult()
                }

                DOFCalculatorView(viewModel: viewModel)

                HStack(spacing: Z30Spacing.xs) {
                    Image(systemName: IconSet.wifi)
                        .font(.system(size: 13))
                        .foregroundStyle(Z30Colors.muted)
                        .accessibilityHidden(true)
                    Text("Wi-Fi 传图将在 V1.1 开放")
                        .font(Z30Typography.footnote)
                        .foregroundStyle(Z30Colors.muted)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, Z30Spacing.sm)
            }
            .navigationTitle("辅助")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
