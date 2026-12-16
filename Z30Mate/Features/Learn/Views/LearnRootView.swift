// 职责：学习页 —— 页首常驻「已读 N/M」进度 + 分类列表；已完成分类显示 success + 文字双信号。
import SwiftUI

struct LearnRootView: View {
    @Bindable var viewModel: LearnViewModel

    var body: some View {
        NavigationStack {
            Group {
                if let error = viewModel.loadError {
                    ErrorStateView(message: error.errorDescription ?? "学习卡片加载失败")
                } else {
                    content
                }
            }
            .navigationTitle("学习")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                    Text("学习")
                        .font(Z30Typography.display)
                        .foregroundStyle(Z30Colors.ink)
                    Text(viewModel.progressText)
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.muted)
                        .monospacedDigit()
                        .accessibilityLabel(viewModel.progressText)
                }
                .padding(.top, Z30Spacing.sm)

                VStack(spacing: Z30Spacing.md) {
                    ForEach(viewModel.categories) { category in
                        NavigationLink {
                            LearningCardListView(
                                viewModel: viewModel,
                                category: category.name
                            )
                        } label: {
                            categoryRow(category)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if viewModel.categories.isEmpty {
                    Text("暂时没有可学习的卡片")
                        .font(Z30Typography.body)
                        .foregroundStyle(Z30Colors.muted)
                }

                NavigationLink {
                    AboutView()
                } label: {
                    HStack(spacing: Z30Spacing.md) {
                        Image(systemName: IconSet.info)
                            .font(.system(size: 20))
                            .foregroundStyle(Z30Colors.muted)
                            .accessibilityHidden(true)
                        Text("关于与许可")
                            .font(Z30Typography.headline)
                            .foregroundStyle(Z30Colors.ink)
                        Spacer()
                        Image(systemName: IconSet.chevronRight)
                            .font(.system(size: 16))
                            .foregroundStyle(Z30Colors.muted)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 56)
                    .padding(Z30Spacing.md)
                    .background(Z30Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
                .buttonStyle(.plain)
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
    }

    private func categoryRow(_ category: CardCategory) -> some View {
        HStack(spacing: Z30Spacing.md) {
            VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                Text(category.name)
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.ink)
                Text("\(category.cards.count) 张 · 已读 \(category.readCount)")
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.muted)
                    .monospacedDigit()
            }
            Spacer()
            if category.isCompleted {
                HStack(spacing: Z30Spacing.xs) {
                    Image(systemName: IconSet.readDone)
                        .foregroundStyle(Z30Colors.success)
                        .accessibilityHidden(true)
                    Text("已完成")
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.success)
                }
            }
            Image(systemName: IconSet.chevronRight)
                .font(.system(size: 16))
                .foregroundStyle(Z30Colors.muted)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 56)
        .padding(Z30Spacing.md)
        .background(Z30Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// 关于与许可：展示 App 身份、隐私一句话与第三方许可；全文随 THIRD_PARTY_LICENSES.txt 入 Bundle。
private struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                    Text("Z30Mate")
                        .font(Z30Typography.display)
                        .foregroundStyle(Z30Colors.ink)
                    Text("1.0 (demo)")
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.muted)
                        .monospacedDigit()
                    Text("离线速查工具，数据仅存本机")
                        .font(Z30Typography.body)
                        .foregroundStyle(Z30Colors.muted)
                }
                .padding(.top, Z30Spacing.sm)

                Z30Card {
                    VStack(alignment: .leading, spacing: Z30Spacing.md) {
                        SectionHeader("关于与许可", subtitle: "上架前随包附许可全文")
                        Text("第三方许可：EXIFKit (MIT)")
                            .font(Z30Typography.body)
                            .foregroundStyle(Z30Colors.ink)
                        Text("许可全文与数据署名见工程根目录 THIRD_PARTY_LICENSES.txt")
                            .font(Z30Typography.caption)
                            .foregroundStyle(Z30Colors.muted)
                    }
                }
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
        .navigationTitle("关于与许可")
        .navigationBarTitleDisplayMode(.inline)
    }
}
