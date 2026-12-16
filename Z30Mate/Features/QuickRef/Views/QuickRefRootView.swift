// 职责：速查页 —— 四数字对齐场景清单为主角；场景详情走 NavigationStack；相机规格为二级入口。
// 场景列表与场景详情都在速查 Tab（IA 裁决），辅助 Tab 只放计算工具。
import SwiftUI

struct QuickRefRootView: View {
    @Bindable var viewModel: QuickRefViewModel

    var body: some View {
        NavigationStack {
            Group {
                if let error = viewModel.loadError {
                    ErrorStateView(
                        message: error.errorDescription ?? "速查数据加载失败",
                        retryTitle: "重试",
                        onRetry: nil
                    )
                } else {
                    content
                }
            }
            .navigationTitle("速查")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                header
                searchField
                if viewModel.query.isEmpty {
                    sceneList
                } else {
                    searchResults
                }
                specEntry
                footnote
            }
            .padding(.horizontal, Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text("速查")
                .font(Z30Typography.display)
                .foregroundStyle(Z30Colors.ink)
            Text("选场景，照着设")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
        }
        .padding(.top, Z30Spacing.sm)
    }

    private var searchField: some View {
        HStack(spacing: Z30Spacing.sm) {
            Image(systemName: IconSet.search)
                .foregroundStyle(Z30Colors.muted)
                .accessibilityHidden(true)
            TextField("搜索场景，如人像、风光", text: $viewModel.query)
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.ink)
            if !viewModel.query.isEmpty {
                Button {
                    viewModel.clearQuery()
                } label: {
                    Image(systemName: IconSet.clear)
                        .foregroundStyle(Z30Colors.muted)
                }
                .buttonStyle(.plain)
                .frame(width: 44, height: 44)
                .accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, Z30Spacing.md)
        .frame(height: 48)
        .background(Z30Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous)
                .stroke(Z30Colors.borderStrong.opacity(0.6), lineWidth: 1)
        )
    }

    private var sceneList: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.md) {
            if let hero = viewModel.presets.first {
                NavigationLink {
                    ScenePresetDetailView(
                        preset: hero,
                        isFavorite: viewModel.isFavorite(hero.id),
                        onToggleFavorite: { viewModel.toggleFavorite(hero.id) }
                    )
                } label: {
                    heroCard(hero)
                }
                .buttonStyle(.plain)
            }
            ForEach(viewModel.presets.dropFirst()) { preset in
                NavigationLink {
                    ScenePresetDetailView(
                        preset: preset,
                        isFavorite: viewModel.isFavorite(preset.id),
                        onToggleFavorite: { viewModel.toggleFavorite(preset.id) }
                    )
                } label: {
                    sceneRow(preset)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var searchResults: some View {
        Group {
            if viewModel.filteredPresets.isEmpty {
                VStack(spacing: Z30Spacing.md) {
                    Text("没找到这个场景")
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.ink)
                    Button("清空搜索") { viewModel.clearQuery() }
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.accent)
                        .frame(height: 44)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Z30Spacing.xxl)
            } else {
                VStack(spacing: Z30Spacing.md) {
                    ForEach(viewModel.filteredPresets) { preset in
                        NavigationLink {
                            ScenePresetDetailView(
                                preset: preset,
                                isFavorite: viewModel.isFavorite(preset.id),
                                onToggleFavorite: { viewModel.toggleFavorite(preset.id) }
                            )
                        } label: {
                            sceneRow(preset)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func heroCard(_ preset: ScenePreset) -> some View {
        VStack(alignment: .leading, spacing: Z30Spacing.sm) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                    Text(preset.title)
                        .font(Z30Typography.display)
                        .foregroundStyle(Z30Colors.number)
                    Text(modeText(preset)).font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
                }
                Spacer(minLength: Z30Spacing.sm)
                if let aperture = preset.aperture {
                    Text("f/\(formatNumber(aperture))")
                        .font(Z30Typography.number)
                        .foregroundStyle(Z30Colors.number)
                        .monospacedDigit()
                        .accessibilityLabel("光圈 f \(formatNumber(aperture))")
                }
            }
            FourNumberHUD(items: preset.hudItems)
        }
        .padding(Z30Spacing.lg)
        .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
        .background(Z30Colors.raised)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.lg, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private func sceneRow(_ preset: ScenePreset) -> some View {
        VStack(alignment: .leading, spacing: Z30Spacing.sm) {
            HStack {
                Text(preset.title)
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.ink)
                Spacer()
                Text(modeText(preset)).font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
                Image(systemName: IconSet.chevronRight)
                    .font(.system(size: 16))
                    .foregroundStyle(Z30Colors.muted)
                    .accessibilityHidden(true)
            }
            FourNumberHUD(items: preset.hudItems)
        }
        .padding(Z30Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(Z30Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        .accessibilityElement(children: .contain)
    }

    private var specEntry: some View {
        NavigationLink {
            CameraSpecListView(spec: viewModel.spec)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                    Text("Z30 完整规格")
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.ink)
                    Text("传感器 · ISO · 视频 · 快门 · 电池")
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.muted)
                }
                Spacer()
                Image(systemName: IconSet.chevronRight)
                    .font(.system(size: 20))
                    .foregroundStyle(Z30Colors.muted)
                    .accessibilityHidden(true)
            }
            .padding(Z30Spacing.md)
            .background(Z30Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(viewModel.spec == nil)
    }

    private var footnote: some View {
        HStack(spacing: Z30Spacing.xs) {
            Image(systemName: IconSet.warning)
                .font(.system(size: 13))
                .foregroundStyle(Z30Colors.warning)
                .accessibilityHidden(true)
            Text("起始参考，按现场光线调整")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.warning)
        }
    }

    private func modeText(_ preset: ScenePreset) -> String {
        "\(preset.category) · \(preset.recommendedMode.rawValue) 档"
    }

    private func formatNumber(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f", value)
            : String(format: "%.1f", value)
    }
}

