// 职责：相机规格列表 —— 速查页二级入口，展示 Z30 官方规格（事实引用，不复制手册）。
import SwiftUI

struct CameraSpecListView: View {
    private let spec: CameraSpec?

    init(spec: CameraSpec?) {
        self.spec = spec
    }

    var body: some View {
        Group {
            if let spec {
                list(spec)
            } else {
                ErrorStateView(message: "相机规格数据不可用")
            }
        }
        .navigationTitle("Z30 完整规格")
        .navigationBarTitleDisplayMode(.inline)
        .background(Z30Colors.bg)
    }

    private func list(_ spec: CameraSpec) -> some View {
        List {
            Section {
                NavigationLink {
                    SensorDetailView(sensor: spec.sensor)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: Z30Spacing.xs) {
                            Text("传感器")
                                .font(Z30Typography.headline)
                                .foregroundStyle(Z30Colors.ink)
                            Text("\(Z30Format.number(spec.sensor.widthMm)) × \(Z30Format.number(spec.sensor.heightMm))mm · \(Z30Format.number(spec.sensor.megapixels)) 万像素")
                                .font(Z30Typography.caption)
                                .foregroundStyle(Z30Colors.muted)
                                .monospacedDigit()
                        }
                        Spacer()
                        Image(systemName: IconSet.chevronRight)
                            .foregroundStyle(Z30Colors.muted)
                            .accessibilityHidden(true)
                    }
                }
                .listRowBackground(Z30Colors.surface)
            } header: {
                Text("成像").foregroundStyle(Z30Colors.muted)
            }

            Section("机身与处理") {
                specRow("卡口", spec.mount)
                specRow("影像处理器", spec.processor)
                specRow("对焦点", "\(spec.autofocusPoints) 点", numeric: true)
                specRow("原生 ISO", "\(spec.iso.nativeMin) – \(spec.iso.nativeMax)", numeric: true)
                specRow("扩展 ISO", "\(spec.iso.expandedMin) – \(spec.iso.expandedMax)", numeric: true)
            }

            Section("视频") {
                ForEach(spec.video, id: \.format) { mode in
                    specRow(mode.format, "最高 \(mode.maxFrameRate)p", numeric: true)
                }
            }

            Section("取景与快门") {
                specRow("显示屏", "\(Z30Format.number(spec.display.sizeInches)) 英寸 · \(spec.display.type)")
                specRow("最快快门", spec.shutter.fastest, numeric: true)
                specRow("最慢快门", spec.shutter.slowest, numeric: true)
                specRow("闪光同步", spec.shutter.flashSync, numeric: true)
            }

            Section("电源与体积") {
                specRow("电池", spec.battery)
                specRow("存储卡", spec.storage)
                specRow("重量", "约 \(spec.weightGrams) g", numeric: true)
            }

            Section {
                Text("规格数值引自尼康官方公开规格页；机型名称与图标不使用尼康商标。")
                    .font(Z30Typography.footnote)
                    .foregroundStyle(Z30Colors.muted)
            }
        }
        .scrollContentBackground(.hidden)
        .listStyle(.insetGrouped)
        .environment(\.colorScheme, .dark)
    }

    private func specRow(_ label: String, _ value: String, numeric: Bool = false) -> some View {
        HStack {
            Text(label).font(Z30Typography.headline).foregroundStyle(Z30Colors.ink)
            Spacer()
            Text(value)
                .font(Z30Typography.headline)
                .foregroundStyle(Z30Colors.number)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .accessibilityLabel(numeric ? value : "\(label) \(value)")
        }
        .frame(minHeight: 44)
        .listRowBackground(Z30Colors.surface)
    }
}
