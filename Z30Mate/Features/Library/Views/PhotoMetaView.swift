// 职责：EXIF 详情 —— 顶部四格 HUD（快门/光圈/ISO/焦距）+ 2 列字段表，按人的问题排序；
// 无数据源字段（白平衡）不展示；有数据源但缺失显示「—」；partial 提示「部分参数不可用」。
import SwiftUI

struct PhotoMetaView: View {
    @Bindable var viewModel: LibraryViewModel
    private let asset: PhotoAsset

    init(viewModel: LibraryViewModel, asset: PhotoAsset) {
        self.viewModel = viewModel
        self.asset = asset
    }

    var body: some View {
        Group {
            if let error = viewModel.detailError {
                ErrorStateView(
                    message: error.errorDescription ?? "这张照片的参数读不出来",
                    retryTitle: "重试"
                ) {
                    Task { await viewModel.openDetail(for: asset) }
                }
            } else if let meta = viewModel.selectedMeta {
                detail(meta)
            } else {
                ProgressView("正在读取拍摄参数…")
                    .foregroundStyle(Z30Colors.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Z30Colors.bg)
        .navigationTitle("拍摄参数")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.openDetail(for: asset)
        }
    }

    private func detail(_ meta: PhotoMeta) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                PhotoThumbnail(
                    image: viewModel.previews[asset.localIdentifier],
                    displayName: meta.fileName,
                    side: 120
                )

                // V1.1-A：把本次读到的 PhotoMeta 与预览位图直接交给编辑器，editor 不重读 EXIF、
                // 不重新请求相册——重读会丢失「原本缺哪些字段」的信息（SPEC §3.2）。
                NavigationLink {
                    PhotoEditorView(
                        asset: asset,
                        meta: meta,
                        image: viewModel.previews[asset.localIdentifier]
                    )
                } label: {
                    HStack(spacing: Z30Spacing.sm) {
                        Image(systemName: IconSet.editWatermark)
                            .font(.system(size: 20))
                            .foregroundStyle(Z30Colors.accent)
                            .accessibilityHidden(true)
                        Text("编辑并加水印")
                        Spacer()
                        Text("生成 JPEG 副本")
                            .font(Z30Typography.caption)
                            .foregroundStyle(Z30Colors.muted)
                        Image(systemName: IconSet.chevronRight)
                            .font(.system(size: 13))
                            .foregroundStyle(Z30Colors.muted)
                            .accessibilityHidden(true)
                    }
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.ink)
                    .padding(Z30Spacing.md)
                    .background(Z30Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                }
                .buttonStyle(.plain)
                .frame(minHeight: 44)
                .accessibilityLabel("编辑并加水印，生成不动原图的 JPEG 副本")

                if meta.partial {
                    HStack(spacing: Z30Spacing.sm) {
                        Image(systemName: IconSet.warning)
                            .font(.system(size: 13))
                            .foregroundStyle(Z30Colors.warning)
                            .accessibilityHidden(true)
                        Text("部分参数不可用")
                            .font(Z30Typography.caption)
                            .foregroundStyle(Z30Colors.warning)
                    }
                }

                Z30Card(surface: Z30Colors.raised) {
                    VStack(alignment: .leading, spacing: Z30Spacing.md) {
                        SectionHeader("拍摄参数", subtitle: meta.fileName)
                        FourNumberHUD(items: [
                            HUDItem("快门", shutterText(meta.exposureTimeSec),
                                    spoken: "快门 \(shutterText(meta.exposureTimeSec))"),
                            HUDItem("光圈", meta.aperture.map { "f/\(Z30Format.number($0))" } ?? "—",
                                    spoken: meta.aperture.map { "光圈 f \(Z30Format.number($0))" } ?? "光圈 无数据"),
                            HUDItem("ISO", meta.iso.map(String.init) ?? "—",
                                    spoken: meta.iso.map { "ISO \($0)" } ?? "ISO 无数据"),
                            HUDItem("焦距", meta.focalLengthMm.map { "\(Z30Format.number($0))mm" } ?? "—",
                                    spoken: meta.focalLengthMm.map { "焦距 \(Z30Format.number($0)) 毫米" } ?? "焦距 无数据")
                        ])
                    }
                }

                Z30Card {
                    VStack(spacing: 0) {
                        SectionHeader("文件与镜头")
                        MetaFieldRow(
                            label: "等效焦距(35mm)",
                            value: meta.focalLengthIn35mmMm.map { "\(Z30Format.number($0))mm" },
                            spoken: meta.focalLengthIn35mmMm.map { "等效 35 毫米焦距 \(Z30Format.number($0)) 毫米" }
                        )
                        MetaFieldRow(
                            label: "曝光补偿",
                            value: meta.exposureBiasEV.map { "\(Z30Format.number($0)) EV" },
                            spoken: meta.exposureBiasEV.map { "曝光补偿 \(Z30Format.number($0)) EV" }
                        )
                        MetaFieldRow(
                            label: "拍摄时间",
                            value: meta.dateTimeOriginal.map(Self.dateText),
                            spoken: meta.dateTimeOriginal.map { "拍摄时间 \(Self.dateText($0))" }
                        )
                        MetaFieldRow(label: "机型", value: meta.cameraModel, spoken: meta.cameraModel.map { "机型 \($0)" })
                        MetaFieldRow(label: "文件格式", value: Self.formatText(meta.fileFormat), spoken: "文件格式 \(Self.formatText(meta.fileFormat))")
                        MetaFieldRow(label: "镜头", value: meta.lensModel, spoken: meta.lensModel.map { "镜头 \($0)" })
                    }
                }

                VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                    Text("只读查看 · 不会修改或上传照片")
                        .font(Z30Typography.footnote)
                        .foregroundStyle(Z30Colors.muted)
                    Text("位置信息不显示")
                        .font(Z30Typography.footnote)
                        .foregroundStyle(Z30Colors.muted)
                }
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
    }

    private func shutterText(_ seconds: Double?) -> String {
        guard let seconds, seconds > 0 else { return "—" }
        if seconds >= 1 {
            return "\(Z30Format.number(seconds))s"
        }
        return "1/\(Int((1.0 / seconds).rounded()))"
    }

    private static func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: date)
    }

    private static func formatText(_ format: PhotoMeta.FileFormat) -> String {
        switch format {
        case .nef: return "NEF (RAW)"
        case .jpeg: return "JPEG"
        case .heic: return "HEIC"
        case .other: return "其他格式"
        }
    }
}
