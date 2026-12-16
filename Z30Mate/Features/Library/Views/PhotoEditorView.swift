// 职责：编辑主界面 —— 传入 EXIF 页已有的 PhotoMeta 与已校正方向的 CGImage，
// 提供裁剪/旋转、水印开关（fields == [] 为关）、底板与位置两个可选项、导出 JPEG 副本。
// 视觉：DESIGN_V1.1-watermark §5；无 emoji、只用 IconSet 的 SF Symbols、无位移动效。
import SwiftUI
import UIKit

struct PhotoEditorView: View {
    @State private var viewModel: PhotoEditorViewModel
    @State private var showShare = false
    // V2 AI opt-in（D19②）：coordinator 由 ContentView 经 environment 注入，逐次同意；默认关闭。
    @Environment(\.aiAssist) private var aiAssist: AIAssistViewModel?

    private let meta: PhotoMeta
    private let asset: PhotoAsset

    init(asset: PhotoAsset, meta: PhotoMeta, image: CGImage?) {
        self.meta = meta
        self.asset = asset
        _viewModel = State(initialValue: PhotoEditorViewModel(
            asset: asset, meta: meta, previewImage: image
        ))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                imagePreview
                watermarkCard
                if aiAssist != nil { aiAssistCard }
                privacyNote

                if viewModel.isLoadingImage {
                    loadingBanner
                }
                if viewModel.usesCompatiblePreview {
                    compatiblePreviewNote
                }

                if viewModel.failure != nil {
                    ErrorStateView(
                        message: viewModel.failureMessage,
                        retryTitle: viewModel.retryTitle
                    ) {
                        Task { await viewModel.retry() }
                    }
                    .frame(maxHeight: 260)
                }

                if let url = viewModel.exportedURL {
                    exportedBanner(url)
                    if let notice = viewModel.exportNotice {
                        Text(notice)
                            .font(Z30Typography.footnote)
                            .foregroundStyle(Z30Colors.muted)
                    }
                    // 功能⑤可解释化：一键出片成功后显示本次做了什么（纯本地）。
                    // decisions 只在一键出片时非空；手动导出已被 VM 清空，故此处自然不显示。
                    if !viewModel.decisions.isEmpty {
                        EnhanceDecisionNote(decisions: viewModel.decisions)
                    }
                }

                ExportActions(isBusy: viewModel.isRendering || viewModel.isLoadingImage) {
                    Task { await viewModel.export() }
                } onOneTap: {
                    Task { await viewModel.oneTapExport() }
                }
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
        .navigationTitle("编辑并加水印")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadPreviewStrip()
            await viewModel.prepare()
        }
        .onChange(of: viewModel.exportedURL) { _, newValue in
            if newValue != nil { showShare = true }
        }
        .sheet(isPresented: $showShare) {
            if let url = viewModel.exportedURL { ShareSheet(url: url) }
        }
        // AI 逐次同意页：只在用户点「AI 精修这一张」后由 coordinator 触发；取消/失败重开均重新同意。
        .sheet(
            isPresented: Binding(
                get: { aiAssist?.isPresentingConsent ?? false },
                set: { if !$0 { aiAssist?.decline() } }
            )
        ) {
            AIConsentSheet(
                onAgree: { aiAssist?.agree() },
                onDecline: { aiAssist?.decline() }
            )
        }
    }

    private var imagePreview: some View {
        Z30Card(surface: Z30Colors.raised) {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("预览", subtitle: meta.fileName)
                Group {
                    if let image = viewModel.image {
                        GeometryReader { geo in
                            Image(uiImage: UIImage(cgImage: image))
                                .resizable()
                                .scaledToFit()
                            if let rect = viewModel.session.cropRectNormalized {
                                cropFrame(in: geo.size, rect: rect)
                            }
                        }
                        .rotationEffect(.degrees(Double(viewModel.session.rotationQuarterTurns) * 90))
                        .frame(height: 260)
                        .clipped()
                    } else {
                        placeholder
                            .frame(height: 260)
                    }
                }
                .background(Z30Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: Z30Radius.sm, style: .continuous))

                HStack(spacing: Z30Spacing.sm) {
                    Button {
                        viewModel.rotateQuarterTurn()
                    } label: {
                        Label("顺时针 90°", systemImage: IconSet.editRotate)
                            .font(Z30Typography.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Z30Colors.accent)
                    .frame(minHeight: 44)

                    Spacer()

                    Text("已旋转 \(viewModel.session.rotationQuarterTurns) 次")
                        .font(Z30Typography.footnote)
                        .foregroundStyle(Z30Colors.muted)
                }

                HStack(spacing: Z30Spacing.xs) {
                    ForEach(PhotoEditorViewModel.CropPreset.allCases) { preset in
                        optionButton(
                            title: preset.rawValue,
                            value: preset,
                            selection: viewModel.selectedCrop
                        ) { _ in viewModel.applyCrop(preset) }
                    }
                }
            }
        }
    }

    private func cropFrame(in size: CGSize, rect: CGRectValue) -> some View {
        Path { path in
            path.addRect(CGRect(
                x: size.width * rect.x, y: size.height * rect.y,
                width: size.width * rect.width, height: size.height * rect.height
            ))
        }
        .stroke(Z30Colors.accent, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        .allowsHitTesting(false)
    }

    private var placeholder: some View {
        VStack(spacing: Z30Spacing.sm) {
            Image(systemName: IconSet.photoPlaceholder)
                .font(.system(size: 28)).foregroundStyle(Z30Colors.muted)
                .accessibilityHidden(true)
            Text("正在读取全尺寸原图…")
                .font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private var watermarkCard: some View {
        Z30Card(surface: Z30Colors.surface) {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("参数水印")

                // 无参数时给明确文案，但不锁死开关：用户须能关掉水印导出几何图
                // （fields == [] 是合法导出路径，否则无参数照片在编辑器里无出路）。
                Toggle("加参数水印", isOn: Binding(
                    get: { viewModel.isWatermarkOn },
                    set: { viewModel.setWatermark($0) }
                ))
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.ink)
                .frame(minHeight: 44)
                .accessibilityLabel("加参数水印")
                .accessibilityHint(
                    !viewModel.isWatermarkOn ? "当前未添加水印，开启后会烘焙拍摄参数"
                        : viewModel.isWatermarkAvailable ? "关闭后只导出裁剪旋转后的照片"
                        : "这张照片没有可写进水印的参数，关闭后仍可导出"
                )

                if viewModel.isWatermarkOn && !viewModel.isWatermarkAvailable {
                    HStack(spacing: Z30Spacing.sm) {
                        Image(systemName: IconSet.info).font(.system(size: 13))
                            .foregroundStyle(Z30Colors.warning).accessibilityHidden(true)
                        Text("这张照片没有可写进水印的参数")
                            .font(Z30Typography.caption).foregroundStyle(Z30Colors.warning)
                    }
                }

                Text(viewModel.fieldsSummary)
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.muted)

                Text("底板").font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
                HStack(spacing: Z30Spacing.xs) {
                    optionButton(title: "开", value: true, selection: viewModel.isPlateOn) { viewModel.setPlate($0) }
                    optionButton(title: "关", value: false, selection: viewModel.isPlateOn) { viewModel.setPlate($0) }
                }

                Text("位置").font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
                HStack(spacing: Z30Spacing.xs) {
                    optionButton(title: "左下", value: WatermarkSpec.Placement.bottomLeft,
                                 selection: viewModel.placement) { viewModel.setPlacement($0) }
                    optionButton(title: "右下", value: WatermarkSpec.Placement.bottomRight,
                                 selection: viewModel.placement) { viewModel.setPlacement($0) }
                }

                WatermarkPreview(
                    line: viewModel.previewLine, model: viewModel.previewModel,
                    spoken: viewModel.previewSpoken, emptyMessage: viewModel.previewEmptyMessage,
                    showPlate: viewModel.isPlateOn, isLoading: viewModel.isPreviewLoading
                )
            }
        }
    }

    @ViewBuilder
    private func optionButton<Value: Equatable>(
        title: String,
        value: Value,
        selection: Value,
        action: @escaping (Value) -> Void
    ) -> some View {
        let selected = value == selection
        Button { action(value) } label: {
            Text(title)
                .font(Z30Typography.caption)
                .foregroundStyle(selected ? Z30Colors.onAccent : Z30Colors.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(selected ? Z30Colors.accent : Z30Colors.surface)
                .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                .overlay {
                    if !selected {
                        RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous)
                            .stroke(Z30Colors.borderStrong, lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var loadingBanner: some View {
        HStack(spacing: Z30Spacing.sm) {
            ProgressView()
            Text("正在读取全尺寸原图，完成后才能导出副本")
                .font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
        }
        .accessibilityLabel("正在读取全尺寸原图")
    }

    private var compatiblePreviewNote: some View {
        HStack(spacing: Z30Spacing.sm) {
            Image(systemName: IconSet.info).font(.system(size: 13))
                .foregroundStyle(Z30Colors.warning).accessibilityHidden(true)
            Text("NEF 使用兼容预览，导出分辨率低于原图")
                .font(Z30Typography.footnote).foregroundStyle(Z30Colors.warning)
        }
    }

    /// AI 精修 opt-in 卡片：默认关闭，点按才弹逐次同意页；状态与错误来自 coordinator。
    private var aiAssistCard: some View {
        Z30Card(surface: Z30Colors.surface) {
            VStack(alignment: .leading, spacing: Z30Spacing.sm) {
                SectionHeader("AI 精修（可选）", subtitle: "默认关闭 · 每次需你同意后才上传这一张")
                Text("核心处理全部在本机；只有你在这里主动开启并确认后，才会上传当前这一张到云端做抠图/精修。")
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.muted)

                Button {
                    aiAssist?.requestRefine(for: asset)
                } label: {
                    Label("AI 精修这一张", systemImage: IconSet.oneTap)
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.accent)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("AI 精修这一张，需逐次同意后上传")

                if let assist = aiAssist, let message = assist.statusMessage {
                    Text(message)
                        .font(Z30Typography.footnote)
                        .foregroundStyle(assist.phase == .failed ? Z30Colors.warning : Z30Colors.muted)
                }

            }
        }
    }

    private var privacyNote: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text("原图未改动，保存为副本")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
            Text("副本写入本 App 的文件目录，位置信息不会写入；请从系统分享面板另存。")
                .font(Z30Typography.footnote)
                .foregroundStyle(Z30Colors.muted)
        }
    }

    private func exportedBanner(_ url: URL) -> some View {
        HStack(spacing: Z30Spacing.sm) {
            Image(systemName: IconSet.readDone)
                .font(.system(size: 16))
                .foregroundStyle(Z30Colors.success)
                .accessibilityHidden(true)
            Text("已保存副本：\(url.lastPathComponent)")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.ink)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Button("分享") { showShare = true }
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.accent)
        }
    }

}
