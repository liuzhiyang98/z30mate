// 职责：单键星级/颜色标签控件（本地轨 ①）—— 星级 1-5 + 6 色标签，44pt 触控目标。
// 纪律：只用 IconSet 的 SF Symbols；颜色标签除颜色外配文字，信息不只靠颜色传达。
import SwiftUI

struct PhotoRatingView: View {
    let rating: PhotoRating
    let onStars: (Int) -> Void
    let onColor: (PhotoRating.ColorLabel) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            HStack(spacing: Z30Spacing.sm) {
                ForEach(1...5, id: \.self) { star in
                    Button { onStars(star) } label: {
                        Image(systemName: star <= rating.stars ? IconSet.starFilled : IconSet.star)
                            .font(.system(size: 20))
                            .foregroundStyle(star <= rating.stars ? Z30Colors.accent : Z30Colors.borderStrong)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(star) 星")
                    .accessibilityAddTraits(star <= rating.stars ? [.isSelected] : [])
                }
            }

            HStack(spacing: Z30Spacing.xs) {
                ForEach(PhotoRating.ColorLabel.allCases) { label in
                    Button { onColor(label) } label: {
                        Text(label.rawValue)
                            .font(Z30Typography.caption)
                            .foregroundStyle(label == rating.color ? Z30Colors.onAccent : Z30Colors.ink)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(label == rating.color ? Z30Colors.accent : Z30Colors.raised)
                            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.sm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("颜色标签 \(label.rawValue)")
                    .accessibilityAddTraits(label == rating.color ? [.isSelected] : [])
                }
            }
        }
    }
}
