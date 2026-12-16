// 职责：照片网格 —— 3 列缩略图；limited 态给「选择更多照片」；空/加载/错误三态齐全。
import SwiftUI

struct PhotoGridView: View {
    @Bindable var viewModel: LibraryViewModel
    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        Group {
            if viewModel.isLoading {
                ProgressView("正在读取相册…")
                    .foregroundStyle(Z30Colors.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error = viewModel.listError {
                ErrorStateView(
                    message: error.errorDescription ?? "照片读取失败",
                    retryTitle: "重试"
                ) {
                    Task { await viewModel.retryList() }
                }
            } else if viewModel.assets.isEmpty {
                emptyView
            } else {
                grid
            }
        }
        .background(Z30Colors.bg)
    }

    private var grid: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.lg) {
                Text("选一张照片看参数")
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.muted)

                if viewModel.authState == .limited {
                    Button {
                        viewModel.presentMorePhotos()
                    } label: {
                        HStack(spacing: Z30Spacing.sm) {
                            Image(systemName: IconSet.limitedPicker)
                            Text("选择更多照片")
                            Spacer()
                            Text("仅显示你允许的照片")
                                .font(Z30Typography.caption)
                                .foregroundStyle(Z30Colors.muted)
                        }
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.accent)
                        .padding(Z30Spacing.md)
                        .background(Z30Colors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
                }

                LazyVGrid(columns: columns, spacing: Z30Spacing.sm) {
                    ForEach(viewModel.assets, id: \.localIdentifier) { asset in
                        NavigationLink {
                            PhotoMetaView(viewModel: viewModel, asset: asset)
                        } label: {
                            PhotoThumbnail(
                                image: viewModel.previews[asset.localIdentifier],
                                displayName: viewModel.displayName(for: asset),
                                side: 120
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("打开 \(viewModel.displayName(for: asset)) 的拍摄参数")
                    }
                }
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
    }

    private var emptyView: some View {
        VStack(spacing: Z30Spacing.lg) {
            Image(systemName: IconSet.photoPlaceholder)
                .font(.system(size: 36))
                .foregroundStyle(Z30Colors.muted)
                .accessibilityHidden(true)
            Text("相册里还没有照片")
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.ink)
            Text("拍一张照片后回来，就能看到拍摄参数。")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
                .multilineTextAlignment(.center)
            Button {
                Task { await viewModel.retryList() }
            } label: {
                Text("返回并刷新")
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.onAccent)
                    .frame(height: 44)
                    .padding(.horizontal, Z30Spacing.xxl)
                    .background(Z30Colors.accent)
                    .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Z30Spacing.xxl)
    }
}
