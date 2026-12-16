// 职责：AI opt-in 同意页（D19②）—— 首次弹、逐项告知、默认关闭、每次上传前重新确认，不长期授权。
// 纪律：Provider 名字不进 UI；明确「核心功能始终离线」；不宣称全局照片不上传。
import SwiftUI

struct AIConsentSheet: View {
    let onAgree: () -> Void
    let onDecline: () -> Void

    @State private var acknowledged = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                    header
                    disclosureList
                    confirmToggle
                    actionButtons
                }
                .padding(Z30Spacing.lg)
                .padding(.bottom, Z30Spacing.section)
            }
            .background(Z30Colors.bg)
            .navigationTitle("AI 精修 · 先看清再决定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { onDecline() }
                        .foregroundStyle(Z30Colors.ink)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.sm) {
            HStack(spacing: Z30Spacing.sm) {
                Image(systemName: IconSet.privacy)
                    .font(.system(size: 24))
                    .foregroundStyle(Z30Colors.warning)
                    .accessibilityHidden(true)
                Text("AI 精修默认关闭")
                    .font(Z30Typography.title)
                    .foregroundStyle(Z30Colors.ink)
            }
            Text("核心功能（速查/辅助/相册/学习、一键出片、水印导出）始终离线，永远不会上传照片。只有你在此主动同意后，才会上传你当次点选的那一张。")
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.ink)
        }
    }

    private var disclosureList: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.md) {
            SectionHeader("逐项告知", subtitle: "每一项都要看清")
            disclosure("传什么", detail: "只传你这一次点选的 1 张照片，不含相册里的其它照片，不批量、不后台自动上传。上传前剥离 GPS、MakerNote、序列号，长边缩到 2048px 以内。")
            disclosure("传到哪", detail: "传到云端处理服务；服务提供方名称不在本页宣称，本次同意仅针对这一张图片的处理。")
            disclosure("留存多久", detail: "服务端副本按任务删除，留存不超过 24 小时；失败或取消不扣额度、不留半成品。")
            disclosure("是否用于训练", detail: "不用于模型训练。")
            disclosure("怎么撤销", detail: "本次处理完成后授权即失效；下一次使用仍需重新确认。你也可以随时取消，不上传任何内容。")
        }
    }

    private func disclosure(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text(title)
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.ink)
            Text(detail)
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Z30Spacing.md)
        .background(Z30Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
    }

    private var confirmToggle: some View {
        Toggle("我已阅读并同意上传这一张照片用于 AI 精修", isOn: $acknowledged)
            .font(Z30Typography.body)
            .foregroundStyle(Z30Colors.ink)
            .frame(minHeight: 44)
            .accessibilityLabel("我已阅读并同意上传这一张照片用于 AI 精修")
    }

    private var actionButtons: some View {
        VStack(spacing: Z30Spacing.sm) {
            Button {
                if acknowledged { onAgree() }
            } label: {
                Text("同意并上传这一张")
                    .font(Z30Typography.headline)
                    .foregroundStyle(acknowledged ? Z30Colors.onAccent : Z30Colors.muted)
                    .frame(height: 44)
                    .frame(maxWidth: .infinity)
                    .background(acknowledged ? Z30Colors.accent : Z30Colors.raised)
                    .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!acknowledged)
            .accessibilityLabel("同意并上传这一张")

            Button {
                onDecline()
            } label: {
                Text("不同意，保持离线")
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.ink)
                    .frame(height: 44)
                    .frame(maxWidth: .infinity)
                    .background(Z30Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous)
                            .stroke(Z30Colors.borderStrong, lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("不同意，保持离线")
        }
    }
}
