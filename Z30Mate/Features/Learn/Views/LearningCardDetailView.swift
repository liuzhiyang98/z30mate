// 职责：学习卡详情 —— 一张卡只讲一个概念、正文 16/1.6；进入即标记已读；底部前一张/下一张翻页。
import SwiftUI

struct LearningCardDetailView: View {
    @Bindable var viewModel: LearnViewModel
    private let card: LearningCard

    init(viewModel: LearnViewModel, card: LearningCard) {
        self.viewModel = viewModel
        self.card = card
    }

    private var neighbors: (previous: LearningCard?, next: LearningCard?) {
        viewModel.neighbors(of: card)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                VStack(alignment: .leading, spacing: Z30Spacing.md) {
                    HStack(spacing: Z30Spacing.sm) {
                        ForEach(card.tags, id: \.self) { tag in
                            CardTagView(tag)
                        }
                    }
                    Text(card.title)
                        .font(Z30Typography.display)
                        .foregroundStyle(Z30Colors.ink)
                    HStack(spacing: Z30Spacing.sm) {
                        Text("约 \(card.readingMinutes) 分钟")
                            .font(Z30Typography.caption)
                            .foregroundStyle(Z30Colors.muted)
                            .monospacedDigit()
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
                }
                .padding(.top, Z30Spacing.sm)

                Z30Card {
                    VStack(alignment: .leading, spacing: Z30Spacing.lg) {
                        Text(card.summary)
                            .font(Z30Typography.headline)
                            .foregroundStyle(Z30Colors.number)
                        Divider().background(Z30Colors.border)
                        Text(card.body)
                            .font(Z30Typography.body)
                            .foregroundStyle(Z30Colors.ink)
                            .lineSpacing(4) // 16pt × 1.6 ≈ 25.6pt 行高
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack(spacing: Z30Spacing.md) {
                    if let previous = neighbors.previous {
                        NavigationLink {
                            LearningCardDetailView(viewModel: viewModel, card: previous)
                        } label: {
                            pageButton(title: "上一张", systemImage: IconSet.chevronLeft)
                        }
                        .buttonStyle(.plain)
                    } else {
                        emptyPageButton("已经是第一张")
                    }

                    if let next = neighbors.next {
                        NavigationLink {
                            LearningCardDetailView(viewModel: viewModel, card: next)
                        } label: {
                            pageButton(title: "下一张", systemImage: IconSet.chevronRight)
                        }
                        .buttonStyle(.plain)
                    } else {
                        emptyPageButton("已经是最后一张")
                    }
                }

                Text("一次只讲一个概念；已读状态保存在本机。")
                    .font(Z30Typography.footnote)
                    .foregroundStyle(Z30Colors.muted)
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
        .navigationTitle("学习")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel.markRead(card.id)
        }
    }

    private func pageButton(title: String, systemImage: String) -> some View {
        HStack(spacing: Z30Spacing.sm) {
            Image(systemName: systemImage)
                .foregroundStyle(Z30Colors.onAccent)
            Text(title)
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.onAccent)
        }
        .frame(height: 44)
        .frame(maxWidth: .infinity)
        .background(Z30Colors.accent)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
    }

    private func emptyPageButton(_ text: String) -> some View {
        Text(text)
            .font(Z30Typography.caption)
            .foregroundStyle(Z30Colors.muted)
            .frame(height: 44)
            .frame(maxWidth: .infinity)
            .background(Z30Colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
    }
}
