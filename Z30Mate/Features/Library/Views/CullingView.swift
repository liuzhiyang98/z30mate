// 职责：零等待筛片视图（本地轨 ①）—— 网格逐张内嵌预览 + 单键星级/颜色标签。
// 纪律：[PHOTO-VERIFY] UI 用「快速预览」不写「零等待」；取不到预览显示占位，不静默重试。
import SwiftUI

struct CullingView: View {
    @Bindable var viewModel: CullingViewModel
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.lg) {
                header
                if let error = viewModel.listError {
                    ErrorStateView(message: error, retryTitle: "重试") {
                        Task { await viewModel.loadAssets() }
                    }
                    .frame(maxHeight: 220)
                } else if viewModel.isLoading {
                    ProgressView("正在准备快速预览…")
                        .foregroundStyle(Z30Colors.muted)
                        .frame(maxWidth: .infinity)
                } else if viewModel.assets.isEmpty {
                    Text("相册暂无照片，筛片功能需要相册授权后有图片。")
                        .font(Z30Typography.body)
                        .foregroundStyle(Z30Colors.muted)
                } else {
                    grid
                }
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
        .task { await viewModel.loadAssets() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text("快速预览 · 逐张筛片")
                .font(Z30Typography.title)
                .foregroundStyle(Z30Colors.ink)
            Text("[PHOTO-VERIFY] NEF 内嵌预览可读性与速度未用真实样本签字；「零等待」是目标，不是承诺。星级与颜色标签先存内存，交接走标签文件。")
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.warning)
        }
    }

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: Z30Spacing.lg) {
            ForEach(viewModel.assets, id: \.localIdentifier) { asset in
                card(for: asset)
            }
        }
    }

    private func card(for asset: PhotoAsset) -> some View {
        let rating = viewModel.rating(for: asset.localIdentifier)
        return VStack(alignment: .leading, spacing: Z30Spacing.sm) {
            ZStack {
                if let cg = viewModel.previews[asset.localIdentifier] {
                    Image(uiImage: UIImage(cgImage: cg))
                        .resizable()
                        .scaledToFill()
                } else {
                    placeholder
                }
            }
            .frame(height: 140)
            .clipped()
            .background(Z30Colors.raised)
            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.sm, style: .continuous))

            Text(viewModel.displayName(for: asset))
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
                .lineLimit(1)

            PhotoRatingView(
                rating: rating,
                onStars: { viewModel.setStars($0, for: asset.localIdentifier) },
                onColor: { viewModel.setColor($0, for: asset.localIdentifier) }
            )
        }
        .padding(Z30Spacing.md)
        .background(Z30Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.lg, style: .continuous))
    }

    private var placeholder: some View {
        VStack(spacing: Z30Spacing.sm) {
            Image(systemName: IconSet.nefPlaceholder)
                .font(.system(size: 28))
                .foregroundStyle(Z30Colors.muted)
                .accessibilityHidden(true)
            Text("内嵌预览不可用")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
        }
        .frame(maxWidth: .infinity)
    }
}
