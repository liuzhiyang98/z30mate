// 职责：参数水印只读预览条 —— 展示与导出图同源的格式化串；纯布局，不写业务逻辑、不触碰 Service。
// 视觉：DESIGN_V1.1-watermark §5；颜色/字号/圆角/间距一律取 Design token，零 emoji、零渐变。
// 真正的烘焙文字由 Services/Editing/WatermarkText 生成并经 VM 传入，预览不自行拼接分隔符。
import SwiftUI

struct WatermarkPreview: View {
    private let line: String?
    private let model: String?
    private let spoken: String
    private let emptyMessage: String
    private let showPlate: Bool
    private let isLoading: Bool

    init(
        line: String?,
        model: String?,
        spoken: String,
        emptyMessage: String,
        showPlate: Bool,
        isLoading: Bool = false
    ) {
        self.line = line
        self.model = model
        self.spoken = spoken
        self.emptyMessage = emptyMessage
        self.showPlate = showPlate
        self.isLoading = isLoading
    }

    /// 串过长时的两行回退示意（DESIGN_V1.1 §4）：不裁切、不截断字符。
    private var twoLineFallback: Bool {
        guard let line else { return false }
        return line.count + (model?.count ?? 0) > 36
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            bar
            Text("实际大小随导出图尺寸缩放")
                .font(Z30Typography.footnote)
                .foregroundStyle(Z30Colors.muted)
                .accessibilityHidden(true)
        }
    }

    private var bar: some View {
        ZStack(alignment: .leading) {
            Z30Colors.raised
            if isLoading {
                skeleton
            } else if line == nil {
                emptyHint
            } else {
                plateContent
            }
        }
        .frame(height: 72)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLoading ? "水印预览加载中" : spoken)
    }

    private var skeleton: some View {
        RoundedRectangle(cornerRadius: Z30Radius.sm, style: .continuous)
            .fill(Z30Colors.borderStrong.opacity(0.35))
            .frame(width: 180, height: Z30Spacing.md)
            .padding(.horizontal, Z30Spacing.md)
    }

    /// 无水印文字时不画空底板：失败不只靠灰显，另有明确文案（VM 区分「主动关闭 / 数据缺失」）。
    private var emptyHint: some View {
        Text(emptyMessage)
            .font(Z30Typography.caption)
            .foregroundStyle(Z30Colors.muted)
            .padding(.horizontal, Z30Spacing.md)
    }

    @ViewBuilder
    private var plateContent: some View {
        if showPlate {
            watermarkText
                .padding(.horizontal, Z30Spacing.sm)
                .padding(.vertical, Z30Spacing.xs)
                .background(Z30Colors.bg.opacity(0.9))
                .clipShape(RoundedRectangle(cornerRadius: Z30Radius.sm, style: .continuous))
                .padding(.leading, Z30Spacing.md)
        } else {
            watermarkText
                .padding(.horizontal, Z30Spacing.md)
        }
    }

    @ViewBuilder
    private var watermarkText: some View {
        let value = Text(line ?? "")
            .font(Z30Typography.caption)
            .foregroundStyle(Z30Colors.number)
            .monospacedDigit()
        let suffix = model.map {
            Text($0)
                .font(Z30Typography.footnote)
                .foregroundStyle(Z30Colors.number)
        }
        if twoLineFallback {
            VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                value
                suffix
            }
        } else {
            HStack(spacing: Z30Spacing.sm) {
                value
                suffix
            }
        }
    }
}
