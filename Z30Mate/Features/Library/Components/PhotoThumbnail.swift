// 职责：缩略图 —— 有预览显示 CGImage；NEF 失败走占位图 + 文件名，不留空白、不崩溃。
import SwiftUI
import UIKit

struct PhotoThumbnail: View {
    private let image: CGImage?
    private let displayName: String
    private let side: CGFloat

    init(image: CGImage?, displayName: String, side: CGFloat = 120) {
        self.image = image
        self.displayName = displayName
        self.side = side
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: UIImage(cgImage: image))
                    .resizable()
                    .scaledToFill()
            } else {
                VStack(spacing: Z30Spacing.sm) {
                    Image(systemName: IconSet.nefPlaceholder)
                        .font(.system(size: 28))
                        .foregroundStyle(Z30Colors.muted)
                        .accessibilityHidden(true)
                    Text(displayName)
                        .font(Z30Typography.footnote)
                        .foregroundStyle(Z30Colors.muted)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .padding(Z30Spacing.sm)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(displayName)，没有预览图，参数不受影响")
            }
        }
        .frame(width: side, height: side)
        .background(Z30Colors.raised)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.sm, style: .continuous))
    }
}
