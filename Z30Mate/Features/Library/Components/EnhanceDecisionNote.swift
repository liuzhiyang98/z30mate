// 职责：可解释化组件（本地轨 ⑤）—— 显示「本次一键出片做了什么」，逐条具体理由，无模板味。
// 纪律：纯本地零上传；无未验证标记；只读取展示，不构造 EnhanceDecision。
import SwiftUI

struct EnhanceDecisionNote: View {
    let decisions: [EnhanceDecision]

    var body: some View {
        Z30Card(surface: Z30Colors.surface) {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("本次一键出片做了什么", subtitle: "纯本地处理，照片不上传")
                if decisions.isEmpty {
                    Text("本次没有生成调整记录。")
                        .font(Z30Typography.body)
                        .foregroundStyle(Z30Colors.muted)
                } else {
                    ForEach(decisions) { decision in
                        decisionRow(decision)
                    }
                }
            }
        }
    }

    private func decisionRow(_ decision: EnhanceDecision) -> some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            HStack(spacing: Z30Spacing.sm) {
                Image(systemName: IconSet.oneTap)
                    .font(.system(size: 16))
                    .foregroundStyle(Z30Colors.accent)
                    .accessibilityHidden(true)
                Text(decision.filterName)
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.ink)
                Spacer()
                Text(decision.source)
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.muted)
            }

            Text("\(decision.beforeValue) → \(decision.afterValue)")
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.number)
                .monospacedDigit()

            Text(decision.reason)
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.ink)
        }
        .padding(Z30Spacing.md)
        .background(Z30Colors.raised)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
