// 职责：场景预设卡 —— 辅助页「按场景起手」入口，复用四列固定对齐 HUD。
import SwiftUI

struct PresetCard: View {
    private let preset: ScenePreset
    private let action: () -> Void

    init(preset: ScenePreset, action: @escaping () -> Void) {
        self.preset = preset
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Z30Spacing.sm) {
                HStack {
                    Text(preset.title)
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.ink)
                    Spacer()
                    Text("\(preset.category) · \(preset.recommendedMode.rawValue) 档")
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.muted)
                }
                FourNumberHUD(items: preset.hudItems)
                Text(preset.summaryLine)
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.muted)
                    .lineLimit(1)
            }
            .padding(Z30Spacing.md)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(Z30Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain)
    }
}

extension ScenePreset {
    var summaryLine: String {
        tips.first ?? rationale
    }
}
