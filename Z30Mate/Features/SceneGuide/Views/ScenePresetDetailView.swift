// 职责：场景详情 —— 2×2 起始参数建议卡（焦距/光圈/快门/ISO）+ 理由 + tips；由速查 Tab 栈式推入。
import SwiftUI

struct ScenePresetDetailView: View {
    private let preset: ScenePreset
    private let isFavorite: Bool
    private let onToggleFavorite: () -> Void

    init(preset: ScenePreset, isFavorite: Bool = false, onToggleFavorite: @escaping () -> Void = {}) {
        self.preset = preset
        self.isFavorite = isFavorite
        self.onToggleFavorite = onToggleFavorite
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                    Text(preset.title)
                        .font(Z30Typography.display)
                        .foregroundStyle(Z30Colors.ink)
                    Text("\(preset.category) · 推荐 \(preset.recommendedMode.rawValue) 档")
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.muted)
                }
                .padding(.top, Z30Spacing.sm)

                parameterCard
                tipsSection
                favoriteButton
                footnote
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
        .navigationTitle("场景详情")
        .navigationBarTitleDisplayMode(.inline)
    }

    // 2×2 四格：焦距 / 光圈 / 快门 / ISO，每格 label 13 → 数值 24 等宽 → 一句理由 16。
    // 对焦距离不展示数值格（AC-F1-2 最新口径），对焦建议走 tips。
    private var parameterCard: some View {
        Z30Card {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("起始设置", subtitle: "按现场光线调整")
                LazyVGrid(
                    columns: [GridItem(.flexible()), GridItem(.flexible())],
                    spacing: Z30Spacing.lg
                ) {
                    paramCell(
                        title: "焦距",
                        value: preset.focalLengthMm.map { "\(Z30Format.number($0))mm" } ?? "—",
                        reason: "决定视角与画面范围",
                        spoken: preset.focalLengthMm.map { "焦距 \(Z30Format.number($0)) 毫米" } ?? "焦距 无数据"
                    )
                    paramCell(
                        title: "光圈",
                        value: preset.aperture.map { "f/\(Z30Format.number($0))" } ?? "—",
                        reason: "数值越小，背景越虚",
                        spoken: preset.aperture.map { "光圈 f \(Z30Format.number($0))" } ?? "光圈 无数据"
                    )
                    paramCell(
                        title: "快门",
                        value: preset.shutter ?? "—",
                        reason: "越快越能凝固动作",
                        spoken: preset.shutter.map { "快门 \($0) 秒" } ?? "快门 自动，无数据"
                    )
                    paramCell(
                        title: "ISO",
                        value: preset.iso.map(String.init) ?? "—",
                        reason: "越低画质越干净",
                        spoken: preset.iso.map { "ISO \($0)" } ?? "ISO 自动，无数据"
                    )
                }
            }
        }
    }

    private func paramCell(title: String, value: String, reason: String, spoken: String) -> some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text(title).font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
            Text(value)
                .font(Z30Typography.number)
                .foregroundStyle(Z30Colors.number)
                .monospacedDigit()
                .minimumScaleFactor(0.8)
                .accessibilityLabel(spoken)
            Text(reason)
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
        .padding(Z30Spacing.md)
        .background(Z30Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.lg, style: .continuous))
    }

    private var tipsSection: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.md) {
            SectionHeader("为什么这样设")
            Text(preset.rationale)
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.ink)
            SectionHeader("现场怎么做")
            ForEach(Array(preset.tips.enumerated()), id: \.offset) { index, tip in
                HStack(alignment: .firstTextBaseline, spacing: Z30Spacing.sm) {
                    Text("\(index + 1).")
                        .font(Z30Typography.body)
                        .foregroundStyle(Z30Colors.accent)
                        .monospacedDigit()
                    Text(tip)
                        .font(Z30Typography.body)
                        .foregroundStyle(Z30Colors.ink)
                }
            }
        }
    }

    private var favoriteButton: some View {
        Button(action: onToggleFavorite) {
            HStack(spacing: Z30Spacing.sm) {
                Image(systemName: isFavorite ? IconSet.starFilled : IconSet.star)
                    .foregroundStyle(Z30Colors.onAccent)
                Text(isFavorite ? "已收藏这个场景" : "收藏这个场景")
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.onAccent)
            }
            .frame(height: 44)
            .frame(maxWidth: .infinity)
            .background(Z30Colors.accent)
            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var footnote: some View {
        HStack(spacing: Z30Spacing.xs) {
            Image(systemName: IconSet.warning)
                .foregroundStyle(Z30Colors.warning)
                .font(.system(size: 13))
                .accessibilityHidden(true)
            Text("起始参考，按现场光线调整")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.warning)
        }
    }
}
