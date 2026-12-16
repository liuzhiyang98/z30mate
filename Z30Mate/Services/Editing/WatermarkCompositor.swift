// 职责：参数水印的 UIKit 离屏合成，逐条落地 DESIGN_V1.1-watermark §1–§4。
// renderer.scale = 1，pt 数值等于像素；字体/底板/间距均为渲染像素比例，不是屏幕 pt。
// internal 实现，供 CoreImageEditingService 调用；UIKit 只在本文件与同目录内出现。
import Foundation
import CoreGraphics
import UIKit

enum WatermarkCompositor {
    // #141415 = {colors.bg}；#FFFFFF = {colors.number}；均来自 design-choice.json，无新色值。
    private static let plateColor = UIColor(red: 20/255, green: 20/255, blue: 21/255, alpha: 1)
    private static let textColor = UIColor.white
    // 590 = number 档字重；400 = regular（机型段）。
    private static let parameterWeight = UIFont.Weight(rawValue: 590)
    private static let modelWeight = UIFont.Weight(rawValue: 400)

    static func compose(
        _ base: CGImage, segments: [WatermarkSegment], spec: WatermarkSpec
    ) throws -> CGImage {
        let size = CGSize(width: base.width, height: base.height)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let output = renderer.image { context in
            UIImage(cgImage: base).draw(in: CGRect(origin: .zero, size: size))
            draw(segments: segments, spec: spec, in: size, context: context.cgContext)
        }
        guard let cg = output.cgImage else { throw Z30Error.system("水印合成返回空图像") }
        return cg
    }

    private static func attributes(
        _ style: WatermarkSegment.Style, _ size: CGFloat
    ) -> [NSAttributedString.Key: Any] {
        let isModel = style == .cameraModel
        return [
            // UIKit 无 SwiftUI 的 .monospacedDigit() 修饰器；monospacedSystemFont 本身即等宽数字。
            .font: UIFont.monospacedSystemFont(
                ofSize: isModel ? size * 0.8 : size,
                weight: isModel ? modelWeight : parameterWeight
            ),
            // 两段同为纯白；机型弱化只靠字号/字重，不降透明度。
            .foregroundColor: textColor
        ]
    }

    /// 段间只插一个 ` · `；缺项已在 WatermarkText 先删掉，无双分隔符/首尾分隔符。
    private static func line(
        _ segments: [WatermarkSegment], _ size: CGFloat
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for (index, segment) in segments.enumerated() {
            if index > 0 {
                result.append(NSAttributedString(
                    string: " · ", attributes: attributes(.parameter, size)
                ))
            }
            result.append(NSAttributedString(
                string: segment.text, attributes: attributes(segment.style, size)
            ))
        }
        return result
    }

    private static func bounds(_ text: NSAttributedString) -> CGRect {
        text.boundingRect(
            with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin], context: nil
        )
    }

    /// 三级护栏（DESIGN r1 §4）：原字号 → 一次 T₁=max(0.7×T,16) → 按段边界拆两行。
    /// 只缩一次；16px 是笔画下限，反复缩小会糊。禁止裁切/截断字符。
    private static func layout(
        segments: [WatermarkSegment], size: CGFloat, maxWidth: CGFloat
    ) -> (lines: [NSAttributedString], size: CGFloat) {
        if bounds(line(segments, size)).width <= maxWidth { return ([line(segments, size)], size) }
        let fitted = size > 16 ? max(size * 0.7, 16) : size
        if bounds(line(segments, fitted)).width <= maxWidth {
            return ([line(segments, fitted)], fitted)
        }
        // 接缝的 ` · ` 由分行自然丢弃；只在完整段之间拆，段内不截断。
        var first: [WatermarkSegment] = []
        var second: [WatermarkSegment] = []
        for segment in segments {
            if first.isEmpty || bounds(line(first + [segment], fitted)).width <= maxWidth {
                first.append(segment)
            } else {
                second.append(segment)
            }
        }
        guard !second.isEmpty else {
            // 单段在 16px 下仍超 maxW：按 SPEC §3.3 字段格式 + S≥320 不可达，
            // 单测守此不变量；此处不新增第三种布局、不放宽禁止截断。
            return ([line(first, fitted)], fitted)
        }
        return ([line(first, fitted), line(second, fitted)], fitted)
    }

    private static func draw(
        segments: [WatermarkSegment], spec: WatermarkSpec, in size: CGSize, context: CGContext
    ) {
        let shortSide = min(size.width, size.height)
        let longSide = max(size.width, size.height)
        let baseSize = min(max(shortSide * 0.04 * CGFloat(spec.fontPointSize) / 14, 16), 240)
        let margin = shortSide * 0.04
        let (lines, effectiveSize) = layout(
            segments: segments, size: baseSize, maxWidth: longSide - 2 * margin
        )
        // 两行同用 T₁，行距按 DESIGN r1 §4 也是 0.25×T₁（不再是原始 T）。
        let spacing = effectiveSize * 0.25
        let lineBoxes = lines.map { bounds($0) }
        let padX = effectiveSize * 0.5
        let padY = effectiveSize * 0.3
        let contentHeight = lineBoxes.reduce(0) { $0 + $1.height }
            + spacing * CGFloat(max(lines.count - 1, 0))
        let plateSize = CGSize(
            width: (lineBoxes.map(\.width).max() ?? 0) + 2 * padX,
            height: contentHeight + 2 * padY
        )
        let radius = effectiveSize * 0.2

        let preferredX: CGFloat
        let alignsRight: Bool
        switch spec.placement {
        case .bottomLeft, .topLeft:
            preferredX = margin
            alignsRight = false
        case .bottomRight, .topRight:
            preferredX = size.width - margin - plateSize.width
            alignsRight = true
        }
        let preferredY: CGFloat
        switch spec.placement {
        case .topLeft, .topRight: preferredY = margin
        case .bottomLeft, .bottomRight: preferredY = size.height - margin - plateSize.height
        }
        // 极小图护栏：盒子比画布大时夹回画布内，不改变字号公式。
        let plate = CGRect(
            x: min(max(preferredX, 0), max(size.width - plateSize.width, 0)),
            y: min(max(preferredY, 0), max(size.height - plateSize.height, 0)),
            width: plateSize.width, height: plateSize.height
        )

        context.saveGState()
        // alpha 只作用于底板；文字恒为纯白全不透明，机型弱化靠字号/字重。
        context.setAlpha(max(CGFloat(spec.opacity), 0.60))
        let path = CGPath(
            roundedRect: plate, cornerWidth: radius, cornerHeight: radius, transform: nil
        )
        if spec.background == .translucentBlack {
            context.setFillColor(plateColor.cgColor)
            context.addPath(path)
            context.fillPath()
        } else {
            // 底板关：规范给的是 0.1×T 中性描边，不是投影/发光。
            context.setStrokeColor(plateColor.cgColor)
            context.setLineWidth(max(effectiveSize * 0.1, 1))
            context.addPath(path)
            context.strokePath()
        }
        context.setAlpha(1)
        var cursorY = plate.origin.y + padY
        for (index, text) in lines.enumerated() {
            let x = alignsRight
                ? plate.maxX - padX - lineBoxes[index].width
                : plate.origin.x + padX
            text.draw(at: CGPoint(x: x, y: cursorY))
            cursorY += lineBoxes[index].height + spacing
        }
        context.restoreGState()
    }
}
