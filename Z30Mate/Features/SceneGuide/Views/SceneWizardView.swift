// 职责：场景参数向导视图（挂辅助 Tab）—— 选主体+效果 → 生成 → 推送 → 命名保存复用。
// 纪律：[未真机验证]、快门机身自调、非 OK 原样显示，三项常驻可见。
import SwiftUI

struct SceneWizardView: View {
    @Bindable var viewModel: SceneWizardViewModel
    @State private var preview: NamedSceneConfig?

    var body: some View {
        Z30Card(surface: Z30Colors.surface) {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("场景参数向导", subtitle: "引导式选主体 + 效果 → 生成参数")
                unverifiedNote

                Text("主体").font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
                optionRow(
                    titles: SceneWizardViewModel.Subject.allCases.map(\.rawValue),
                    selection: viewModel.subject.rawValue
                ) { value in
                    if let subject = SceneWizardViewModel.Subject(rawValue: value) { viewModel.subject = subject }
                    preview = nil
                }

                Text("效果").font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
                optionRow(
                    titles: SceneWizardViewModel.Effect.allCases.map(\.rawValue),
                    selection: viewModel.effect.rawValue
                ) { value in
                    if let effect = SceneWizardViewModel.Effect(rawValue: value) { viewModel.effect = effect }
                    preview = nil
                }

                TextField("场景名称（保存后可复用）", text: $viewModel.sceneName)
                    .textFieldStyle(.roundedBorder)
                    .font(Z30Typography.body)
                    .frame(minHeight: 44)
                    .accessibilityLabel("场景名称")

                HStack(spacing: Z30Spacing.sm) {
                    actionButton(title: "生成参数", primary: false) {
                        preview = viewModel.generatedConfig()
                    }
                    actionButton(title: viewModel.isPushing ? "推送中…" : "推送相机", primary: true) {
                        let config = preview ?? viewModel.generatedConfig()
                        preview = config
                        Task { await viewModel.pushToCamera(config) }
                    }
                    .disabled(viewModel.isPushing)
                }

                if let config = preview {
                    previewCard(config)
                    actionButton(title: "命名保存", primary: false) {
                        _ = viewModel.save(config)
                    }
                }

                if !viewModel.pushResults.isEmpty {
                    resultsCard
                }
                if let error = viewModel.lastError {
                    ErrorStateView(message: error).frame(maxHeight: 180)
                }

                if !viewModel.savedScenes.isEmpty {
                    savedScenesCard
                }
            }
        }
    }

    private var unverifiedNote: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text("[未真机验证] 参数可写性（HW-05）未在 Z30 验证；不可写项仅给建议值。")
                .font(Z30Typography.body)
                .foregroundStyle(Z30Colors.warning)
            Text("快门 0x500D 实测只读：本向导固定提示「机身自调」，不尝试写入。")
                .font(Z30Typography.caption)
                .foregroundStyle(Z30Colors.muted)
        }
    }

    private func previewCard(_ config: NamedSceneConfig) -> some View {
        // 抽成局部值，避免 SwiftUI Text 内联多层插值触发类型检查超时。
        let apertureText: String = {
            guard let aperture = config.aperture else { return "未给建议值（机身自调）" }
            return "f/\(Int(aperture))"
        }()
        let isoText: String = config.iso.map(String.init) ?? "未给建议值"
        let exposureText: String = config.exposureMode ?? "不给建议值"
        return VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text("生成结果").font(Z30Typography.headline).foregroundStyle(Z30Colors.ink)
            Text("光圈 0x5007：\(apertureText)")
                .font(Z30Typography.body).foregroundStyle(Z30Colors.ink)
            Text("ISO 0x500F：\(isoText)")
                .font(Z30Typography.body).foregroundStyle(Z30Colors.ink)
            Text("挡位 0x500E：\(exposureText)")
                .font(Z30Typography.body).foregroundStyle(Z30Colors.ink)
            Text(config.shutterSuggestion ?? "快门请机身自调")
                .font(Z30Typography.body).foregroundStyle(Z30Colors.warning)
        }
        .padding(Z30Spacing.md)
        .background(Z30Colors.raised)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
    }

    private var resultsCard: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text("推送结果（逐项）").font(Z30Typography.headline).foregroundStyle(Z30Colors.ink)
            ForEach(viewModel.pushResults, id: \.self) { line in
                Text(line).font(Z30Typography.body).foregroundStyle(Z30Colors.ink)
            }
        }
        .padding(Z30Spacing.md)
        .background(Z30Colors.raised)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
    }

    private var savedScenesCard: some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text("已保存场景").font(Z30Typography.headline).foregroundStyle(Z30Colors.ink)
            ForEach(viewModel.savedScenes) { scene in
                HStack {
                    Text(scene.name).font(Z30Typography.body).foregroundStyle(Z30Colors.ink)
                    Spacer()
                    Button("复用") {
                        preview = scene
                        viewModel.sceneName = scene.name
                        viewModel.subject = SceneWizardViewModel.Subject(rawValue: scene.subject) ?? .portrait
                        viewModel.effect = SceneWizardViewModel.Effect(rawValue: scene.effect) ?? .normal
                    }
                    .font(Z30Typography.headline)
                    .foregroundStyle(Z30Colors.accent)
                }
                .frame(minHeight: 44)
            }
        }
        .padding(Z30Spacing.md)
        .background(Z30Colors.raised)
        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
    }

    private func optionRow(titles: [String], selection: String, onTap: @escaping (String) -> Void) -> some View {
        HStack(spacing: Z30Spacing.xs) {
            ForEach(titles, id: \.self) { title in
                Button { onTap(title) } label: {
                    Text(title)
                        .font(Z30Typography.caption)
                        .foregroundStyle(title == selection ? Z30Colors.onAccent : Z30Colors.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(title == selection ? Z30Colors.accent : Z30Colors.raised)
                        .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(title == selection ? [.isSelected] : [])
            }
        }
    }

    private func actionButton(title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Z30Typography.headline)
                .foregroundStyle(primary ? Z30Colors.onAccent : Z30Colors.ink)
                .frame(height: 44)
                .frame(maxWidth: .infinity)
                .background(primary ? Z30Colors.accent : Z30Colors.raised)
                .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
