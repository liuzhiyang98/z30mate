// 职责：编辑器状态 —— 接收 EXIF 页传入的 PhotoMeta（永不重读 EXIF），进入后一次性预取全尺寸
// 且已校正方向的位图用于导出；管理 EditSession、250ms 预览节流与副本落盘；错误只暴露 Z30Error。
// 分层：View → ViewModel → EditingService / PhotoLibraryService；fields == [] 是水印关闭唯一真值源。
import Foundation
import CoreGraphics
import Observation

@MainActor
@Observable
final class PhotoEditorViewModel {
    enum Phase: Sendable, Equatable {
        case loading      // 进入编辑器后预取全尺寸图
        case editing
        case rendering
        case exported(URL)
        case failed(Z30Error)
    }

    /// 只做居中画幅预设；归一化矩形由本 VM 按 PhotoMeta 的像素尺寸算出，渲染器不猜画幅。
    enum CropPreset: String, CaseIterable, Sendable, Identifiable {
        case original = "原图"
        case square = "1:1"
        case fourByThree = "4:3"
        case sixteenByNine = "16:9"
        var id: String { rawValue }
    }

    private(set) var phase: Phase = .loading
    private(set) var session: EditSession
    /// 预览条专用 spec：用户改动 250ms 后才映入，避免逐帧重渲染（DESIGN_V1.1 §5）。
    private(set) var previewSpec: WatermarkSpec
    private(set) var isPreviewLoading = true
    private(set) var selectedCrop: CropPreset = .original
    /// 导出位图：预取成功后由全尺寸图替换列表传来的 240×240 预览。
    private(set) var image: CGImage?
    /// NEF 等系统不可解时走内嵌缩略图，分辨率低于原图，必须诚实标注。
    private(set) var usesCompatiblePreview = false
    /// 一键出片成功说明：由 PhotoEditorNotice 按 AutoEnhanceResult 事实拼出，绝不写死。
    private(set) var exportNotice: String?
    /// 功能⑤可解释化：一键出片实际生效/跳过的增强决策，供 EnhanceDecisionNote 展示。
    /// 空数组 = 尚未做过一键出片，或本次是手动导出（无增强），不是占位数据。
    private(set) var decisions: [EnhanceDecision] = []
    private var isLoadFailure = true

    let asset: PhotoAsset
    let meta: PhotoMeta

    private let editingService: any EditingService
    private let photoLibrary: any PhotoLibraryService
    private var debounceTask: Task<Void, Never>?
    private static let debounceNanoseconds: UInt64 = 250_000_000
    private static let skeletonNanoseconds: UInt64 = 120_000_000

    // init 在 MainActor 上执行：image/session/previewSpec 是隔离属性，nonisolated init 里赋值会报错。
    // EXIF 页传入的 meta 不再重读；240 预览只作即时占位，导出前预取全尺寸图。
    init(
        asset: PhotoAsset,
        meta: PhotoMeta,
        previewImage: CGImage?,
        editingService: any EditingService = CoreImageEditingService(),
        photoLibrary: any PhotoLibraryService = PhotosLibraryAdapter()
    ) {
        self.asset = asset
        self.meta = meta
        self.image = previewImage
        self.editingService = editingService
        self.photoLibrary = photoLibrary
        let session = EditSession(assetLocalIdentifier: asset.localIdentifier)
        self.session = session
        self.previewSpec = session.watermark
    }

    var isRendering: Bool { if case .rendering = phase { return true }; return false }
    var isLoadingImage: Bool { if case .loading = phase { return true }; return false }

    var exportedURL: URL? { if case .exported(let url) = phase { return url }; return nil }
    var failure: Z30Error? { if case .failed(let error) = phase { return error }; return nil }

    /// 错误文案按失败阶段区分，避免把「读取失败」说成「导出失败」。
    var failureMessage: String {
        guard let failure else { return "" }
        return isLoadFailure
            ? "全尺寸原图读取失败，原图未改动。可重试；列表里的 240 预览不会被当成导出图。"
            : (failure.errorDescription ?? "导出失败，原图未改动")
    }

    var retryTitle: String { isLoadFailure ? "重试读取" : "重试导出" }

    /// fields 非空 = 开；fields == [] = 用户主动关闭。不另设 enabled 布尔值。
    var isWatermarkOn: Bool { !session.watermark.fields.isEmpty }

    /// 照片是否含可写进水印的参数；false 时 UI 给明确文案，但开关保持可切换，
    /// 否则无参数照片无法关掉水印走几何导出这条路（fields == [] 是合法导出）。
    var isWatermarkAvailable: Bool {
        !session.watermark.fields.isEmpty && !WatermarkText.segments(meta: meta, spec: session.watermark).isEmpty
    }

    var fieldsSummary: String {
        isWatermarkOn ? "包含：快门·光圈·ISO·焦距·机型" : "包含：无（水印已关闭）"
    }

    func setWatermark(_ on: Bool) {
        session.watermark.fields = on ? WatermarkSpec.Field.allCases : []
        schedulePreviewUpdate()
    }

    var isPlateOn: Bool { session.watermark.background == .translucentBlack }

    func setPlate(_ on: Bool) {
        session.watermark.background = on ? .translucentBlack : .none
        schedulePreviewUpdate()
    }

    var placement: WatermarkSpec.Placement { session.watermark.placement }

    func setPlacement(_ value: WatermarkSpec.Placement) {
        guard value == .bottomLeft || value == .bottomRight else { return }
        session.watermark.placement = value
        schedulePreviewUpdate()
    }

    var previewLine: String? {
        guard !previewSpec.fields.isEmpty else { return nil }
        var withoutModel = previewSpec
        withoutModel.fields = previewSpec.fields.filter { $0 != .cameraModel }
        return WatermarkText.line(meta: meta, spec: withoutModel)
    }

    var previewModel: String? {
        guard previewSpec.fields.contains(.cameraModel) else { return nil }
        return WatermarkText.segment(.cameraModel, meta: meta)
    }

    var previewSpoken: String {
        if session.watermark.fields.isEmpty { return "未添加水印" }
        if WatermarkText.segments(meta: meta, spec: previewSpec).isEmpty { return "无可用参数" }
        return WatermarkText.spoken(meta: meta, spec: previewSpec)
    }

    var previewEmptyMessage: String { session.watermark.fields.isEmpty ? "未添加水印" : "这张照片没有可写进水印的参数" }

    func rotateQuarterTurn() {
        session.rotationQuarterTurns = (session.rotationQuarterTurns + 1) % 4
    }

    func applyCrop(_ preset: CropPreset) {
        selectedCrop = preset
        session.cropRectNormalized = preset.normalizedRect(
            pixelWidth: meta.pixelWidth, pixelHeight: meta.pixelHeight)
    }

    func loadPreviewStrip() async {
        isPreviewLoading = true
        try? await Task.sleep(nanoseconds: Self.skeletonNanoseconds)
        isPreviewLoading = false
    }

    /// 进入编辑器后只取一次全尺寸图；失败不静默退回 240 预览，而是走错误态 + 重试。
    func prepare() async {
        phase = .loading
        do {
            let full = try await photoLibrary.requestFullImage(for: asset)
            image = full
            let sourceShort = min(meta.pixelWidth, meta.pixelHeight)
            let decodedShort = min(full.width, full.height)
            usesCompatiblePreview = sourceShort > 0 && decodedShort < sourceShort
            phase = .editing
        } catch let error as Z30Error {
            isLoadFailure = true
            phase = .failed(error)
        } catch {
            isLoadFailure = true
            phase = .failed(.system("读取全尺寸原图失败：\(error.localizedDescription)"))
        }
    }

    /// 失败态统一重试入口：区分「预取失败」与「导出失败」，避免重试错动作。
    func retry() async {
        if isLoadFailure { await prepare() } else { await export() }
    }

    /// 手动导出：只跑几何 + 水印，不增强；清掉上一次一键出片的决策，避免张冠李戴。
    func export() async {
        decisions = []
        await exportVia({
            guard let image = self.image else { throw Z30Error.system("图像未就绪") }
            let data = try await self.editingService.render(
                session: self.session, image: image, meta: self.meta)
            return (data, nil)
        })
    }

    /// 一键出片：Service 内部编排几何 → 系统增强 → 水印 → JPEG（§3A）。
    /// scene 传 nil → .neutral；本入口从 EXIF 页进来，没有场景选择上下文。
    func oneTapExport() async {
        decisions = []   // 失败不留上一次的决策，避免误导
        await exportVia({
            guard let image = self.image else { throw Z30Error.system("图像未就绪") }
            let output = try await self.editingService.oneTapExportDetailed(
                session: self.session, image: image, meta: self.meta, scene: nil)
            // 功能⑤：把真实 AutoEnhanceResult 翻成逐条决策；recorder 是 actor，须 await。
            // 本 VM 从 EXIF 页进来，没有场景选择上下文 → scene 传 nil（style 仍由 result 携带）。
            let recorder = EnhanceDecisionRecorder()
            let decisions = await recorder.record(output.result, scene: nil)
            self.decisions = decisions
            return (output.data, PhotoEditorNotice.make(
                for: output.result, watermarkOn: self.isWatermarkOn))
        })
    }

    /// 两条导出路径共用的落盘/分享/错误处理；临时名 → rename 原子替换，原图永不改动。
    private func exportVia(_ produce: () async throws -> (data: Data, notice: String?)) async {
        guard image != nil else {
            isLoadFailure = false
            phase = .failed(.system("全尺寸图像尚未就绪，无法生成副本"))
            return
        }
        phase = .rendering
        debounceTask?.cancel()
        previewSpec = session.watermark
        do {
            let output = try await produce()
            let url = try Self.writeCopy(data: output.data, assetIdentifier: asset.localIdentifier)
            exportNotice = output.notice
            phase = .exported(url)
        } catch let error as Z30Error {
            isLoadFailure = false
            phase = .failed(error)
        } catch {
            isLoadFailure = false
            phase = .failed(.system("导出 JPEG 副本失败：\(error.localizedDescription)"))
        }
    }

    private func schedulePreviewUpdate() {
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.debounceNanoseconds)
            guard !Task.isCancelled else { return }
            self?.previewSpec = self?.session.watermark ?? .default
        }
    }

    private static func writeCopy(data: Data, assetIdentifier: String) throws -> URL {
        let fileManager = FileManager.default
        let documents = try fileManager.url(
            for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        let directory = documents.appendingPathComponent("Edited", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        // PHAsset 本地标识含 "/"，直接当文件名会建出子路径——先换成安全 token。
        let token = assetIdentifier
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        let stamp = ISO8601DateFormatter().string(from: Date())
            .replacingOccurrences(of: ":", with: "-")
        let name = "\(token)-\(stamp).jpg"
        let finalURL = directory.appendingPathComponent(name)
        let tempURL = directory.appendingPathComponent(".\(name).tmp")

        try data.write(to: tempURL, options: .atomic)
        if fileManager.fileExists(atPath: finalURL.path) {
            try fileManager.removeItem(at: finalURL)
        }
        try fileManager.moveItem(at: tempURL, to: finalURL)
        return finalURL
    }
}

// 画幅预设 → 归一化中心裁剪矩形；坐标系左上原点，由渲染器按像素翻转到 Core Image 坐标。
extension PhotoEditorViewModel.CropPreset {
    func normalizedRect(pixelWidth: Int, pixelHeight: Int) -> CGRectValue? {
        guard self != .original else { return nil }
        let width = Double(max(pixelWidth, 1))
        let height = Double(max(pixelHeight, 1))
        let target: Double
        switch self {
        case .square: target = 1
        case .fourByThree: target = 4.0 / 3.0
        case .sixteenByNine: target = 16.0 / 9.0
        case .original: return nil
        }
        let imageAspect = width / height
        if imageAspect > target {
            let normalizedWidth = target / imageAspect
            return CGRectValue(x: (1 - normalizedWidth) / 2, y: 0,
                               width: normalizedWidth, height: 1)
        }
        let normalizedHeight = imageAspect / target
        return CGRectValue(x: 0, y: (1 - normalizedHeight) / 2,
                           width: 1, height: normalizedHeight)
    }
}
