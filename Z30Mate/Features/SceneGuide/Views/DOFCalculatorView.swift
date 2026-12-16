// 职责：计算器工作区 —— 上方输入卡（56pt 行 + decimalPad）+ 下方结果区；
// 总景深 44pt 等宽独占顶部，近界/远界 24pt 佐证，脚注固定 CoC 0.02mm；无穷远比界显示「∞」。
import SwiftUI

struct DOFCalculatorView: View {
    @Bindable var viewModel: SceneGuideViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                inputCard
                calculateButton
                resultSection
            }
            .padding(.horizontal, Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder
    private var inputCard: some View {
        if viewModel.selectedTool == .exposure {
            Z30Card {
                VStack(spacing: Z30Spacing.md) {
                    inputRow(
                        field: .iso,
                        label: "ISO",
                        unit: "",
                        placeholder: "100",
                        text: $viewModel.isoText
                    )
                    Divider().background(Z30Colors.border)
                    HStack(spacing: Z30Spacing.sm) {
                        Text("光照")
                            .font(Z30Typography.caption)
                            .foregroundStyle(Z30Colors.muted)
                            .frame(width: 96, alignment: .leading)
                        Picker("光照场景", selection: $viewModel.lightLevel) {
                            ForEach(LightLevel.allCases) { level in
                                Text(level.rawValue).tag(level)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Z30Colors.accent)
                    }
                    .frame(minHeight: 56)
                }
            }
        } else {
            Z30Card {
                VStack(spacing: Z30Spacing.md) {
                    inputRow(
                        field: .focalLength,
                        label: "焦距",
                        unit: "mm",
                        placeholder: "50",
                        text: $viewModel.focalLengthText
                    )
                    Divider().background(Z30Colors.border)
                    inputRow(
                        field: .aperture,
                        label: "光圈",
                        unit: "f/",
                        placeholder: "1.8",
                        text: $viewModel.apertureText
                    )
                    Divider().background(Z30Colors.border)
                    inputRow(
                        field: .focusDistance,
                        label: "对焦距离",
                        unit: "m",
                        placeholder: "2.0",
                        text: $viewModel.focusDistanceText
                    )
                }
            }
        }
    }

    private func inputRow(
        field: CalcField,
        label: String,
        unit: String,
        placeholder: String,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            HStack(spacing: Z30Spacing.sm) {
                Text(label)
                    .font(error(for: field) == nil ? Z30Typography.caption : Z30Typography.caption)
                    .foregroundStyle(error(for: field) == nil ? Z30Colors.muted : Z30Colors.danger)
                    .frame(width: 96, alignment: .leading)
                if unit == "f/" {
                    Text("f/")
                        .font(Z30Typography.number)
                        .foregroundStyle(Z30Colors.muted)
                }
                TextField(placeholder, text: text)
                    .font(Z30Typography.number)
                    .foregroundStyle(Z30Colors.number)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.decimalPad)
                    .onChange(of: text.wrappedValue) { _, _ in
                        if viewModel.showErrors { viewModel.markTouched(field) }
                    }
                if unit != "f/" {
                    Text(unit)
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.muted)
                        .frame(width: 24, alignment: .trailing)
                }
            }
            .frame(height: 56)
            if let message = error(for: field) {
                HStack(spacing: Z30Spacing.xs) {
                    Image(systemName: IconSet.errorFilled)
                        .font(.system(size: 13))
                        .foregroundStyle(Z30Colors.danger)
                        .accessibilityHidden(true)
                    Text(message)
                        .font(Z30Typography.caption)
                        .foregroundStyle(Z30Colors.danger)
                }
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .frame(height: 1)
                .foregroundStyle(Z30Colors.borderStrong)
                .opacity(error(for: field) == nil ? 0 : 1)
        }
    }

    private func error(for field: CalcField) -> String? {
        guard viewModel.showErrors else { return nil }
        return viewModel.fieldErrors[field]
    }

    private var calculateButton: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
                viewModel.calculate()
            }
        } label: {
            Text(viewModel.selectedTool == .exposure ? "估算曝光" : "计算景深")
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.onAccent)
                .frame(height: 44)
                .frame(maxWidth: .infinity)
                .background(Z30Colors.accent)
                .clipShape(RoundedRectangle(cornerRadius: Z30Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var resultSection: some View {
        switch viewModel.selectedTool {
        case .depthOfField:
            depthResult
        case .hyperfocal:
            hyperfocalResult
        case .exposure:
            exposureResult
        }
    }

    private var depthResult: some View {
        Z30Card(surface: Z30Colors.raised) {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("总景深", subtitle: "越大约虚化")
                if let result = viewModel.result {
                    totalDepthRow(result)
                    Divider().background(Z30Colors.border)
                    HStack(alignment: .top, spacing: Z30Spacing.lg) {
                        boundColumn(title: "近界", value: "\(Z30Format.precise(result.nearLimitM)) m")
                        boundColumn(
                            title: "远界",
                            value: result.farLimitM.map { "\(Z30Format.precise($0)) m" } ?? "∞"
                        )
                    }
                } else {
                    Text("填好三项就能算")
                        .font(Z30Typography.body)
                        .foregroundStyle(Z30Colors.muted)
                        .frame(maxWidth: .infinity, minHeight: 60)
                }
                footnote
            }
        }
    }

    private func totalDepthRow(_ result: DepthOfFieldResult) -> some View {
        let text = result.totalDepthM.map { "\(Z30Format.precise($0)) m" } ?? "∞"
        return Text(text)
            .font(Z30Typography.numberHero)
            .foregroundStyle(Z30Colors.number)
            .monospacedDigit()
            .minimumScaleFactor(0.8)
            .lineLimit(1)
            .accessibilityLabel("总景深 \(text)")
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func boundColumn(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
            Text(title).font(Z30Typography.caption).foregroundStyle(Z30Colors.muted)
            Text(value)
                .font(Z30Typography.number)
                .foregroundStyle(Z30Colors.number)
                .monospacedDigit()
                .minimumScaleFactor(0.8)
                .accessibilityLabel("\(title) \(value)")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hyperfocalResult: some View {
        Z30Card(surface: Z30Colors.raised) {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("超焦距", subtitle: "对焦在此距离，远景到近景都清晰")
                if let result = viewModel.result {
                    Text("\(Z30Format.precise(result.hyperfocalDistanceM)) m")
                        .font(Z30Typography.numberHero)
                        .foregroundStyle(Z30Colors.number)
                        .monospacedDigit()
                        .minimumScaleFactor(0.8)
                        .accessibilityLabel("超焦距 \(Z30Format.precise(result.hyperfocalDistanceM)) 米")
                    Text("清晰范围：\(Z30Format.precise(result.hyperfocalDistanceM / 2)) m → ∞")
                        .font(Z30Typography.number)
                        .foregroundStyle(Z30Colors.number)
                        .monospacedDigit()
                } else {
                    Text("填写焦距与光圈，对焦距离任意填 1 即可")
                        .font(Z30Typography.body)
                        .foregroundStyle(Z30Colors.muted)
                }
                footnote
            }
        }
    }

    private var exposureResult: some View {
        Z30Card(surface: Z30Colors.raised) {
            VStack(alignment: .leading, spacing: Z30Spacing.md) {
                SectionHeader("曝光估算", subtitle: "阳光16法则，仅供参考")
                if let iso = Double(viewModel.isoText), iso > 0 {
                    let aperture = Z30Format.number(viewModel.lightLevel.baseAperture)
                    let shutter = "1/\(Int(viewModel.lightLevel.shutterDenominator))"
                    HStack(spacing: Z30Spacing.lg) {
                        boundColumn(title: "光圈", value: "f/\(aperture)")
                        boundColumn(title: "快门", value: shutter)
                        boundColumn(title: "ISO", value: String(viewModel.isoText.prefix(6)))
                    }
                } else {
                    Text("填写 ISO 后显示建议组合")
                        .font(Z30Typography.body)
                        .foregroundStyle(Z30Colors.muted)
                }
                Text("阳光16法则估算，仅供参考")
                    .font(Z30Typography.caption)
                    .foregroundStyle(Z30Colors.warning)
            }
        }
    }

    private var footnote: some View {
        Text("薄透镜近似 · CoC \(Z30Format.precise(viewModel.cocMm))mm · 估算")
            .font(Z30Typography.footnote)
            .foregroundStyle(Z30Colors.muted)
    }
}
