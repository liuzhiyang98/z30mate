// 职责：分类卡片列表 —— 按 order 展示卡片、已读标记；点击进入单概念详情。
import SwiftUI

struct LearningCardListView: View {
    @Bindable var viewModel: LearnViewModel
    private let category: String

    init(viewModel: LearnViewModel, category: String) {
        self.viewModel = viewModel
        self.category = category
    }

    private var cards: [LearningCard] {
        viewModel.cards(in: category)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.lg) {
                if cards.isEmpty {
                    VStack(spacing: Z30Spacing.md) {
                        Text("这个分类暂时没有卡片")
                            .font(Z30Typography.headline)
                            .foregroundStyle(Z30Colors.ink)
                        Text("换个分类看看，或返回学习页。")
                            .font(Z30Typography.caption)
                            .foregroundStyle(Z30Colors.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Z30Spacing.xxl)
                } else {
                    ForEach(cards) { card in
                        NavigationLink {
                            LearningCardDetailView(viewModel: viewModel, card: card)
                        } label: {
                            cardRow(card)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
        .navigationTitle(category)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func cardRow(_ card: LearningCard) -> some View {
        Z30Card {
            VStack(alignment: .leading, spacing: Z30Spacing.sm) {
                HStack(alignment: .firstTextBaseline) {
                    Text(card.title)
                        .font(Z30Typography.headline)
                        .foregroundStyle(Z30Colors.ink)
                    Spacer()
                    if viewModel.isRead(card) {
                        HStack(spacing: Z30Spacing.xs) {
                            Image(systemName: IconSet.readDone)
                                .foregroundStyle(Z30Colors.success)
                                .accessibilityHidden(true)
                            Text("已读")
                                .font(Z30Typography.caption)
                                .foregroundStyle(Z30Colors.success)
                        }
                    }
                }
                Text(card.summary)
                    .font(Z30Typography.body)
                    .foregroundStyle(Z30Colors.muted)
                    .lineLimit(2)
                HStack(spacing: Z30Spacing.sm) {
                    Text("约 \(card.readingMinutes) 分钟")
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.muted)
                        .monospacedDigit()
                    ForEach(card.tags.prefix(3), id: \.self) { tag in
                        CardTagView(tag)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
