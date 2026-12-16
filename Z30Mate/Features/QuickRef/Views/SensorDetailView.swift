// 职责：传感器详情 —— 展示 DX 画幅尺寸、裁切系数、像素与 CoC 来源，供景深计算核对。
import SwiftUI

struct SensorDetailView: View {
    private let sensor: CameraSpec.SensorSpec

    init(sensor: CameraSpec.SensorSpec) {
        self.sensor = sensor
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Z30Spacing.xxl) {
                Z30Card {
                    VStack(alignment: .leading, spacing: Z30Spacing.md) {
                        SectionHeader("传感器规格", subtitle: sensor.type)
                        FourNumberHUD(items: [
                            HUDItem("宽", "\(Z30Format.number(sensor.widthMm))mm",
                                    spoken: "传感器宽 \(Z30Format.number(sensor.widthMm)) 毫米"),
                            HUDItem("高", "\(Z30Format.number(sensor.heightMm))mm",
                                    spoken: "传感器高 \(Z30Format.number(sensor.heightMm)) 毫米"),
                            HUDItem("像素", "\(Z30Format.number(sensor.megapixels))MP",
                                    spoken: "有效像素 \(Z30Format.number(sensor.megapixels)) 百万"),
                            HUDItem("裁切", "×\(Z30Format.number(sensor.cropFactor))",
                                    spoken: "DX 裁切系数 \(Z30Format.number(sensor.cropFactor))")
                        ])
                    }
                }

                Z30Card {
                    VStack(alignment: .leading, spacing: Z30Spacing.md) {
                        SectionHeader("景深计算基准")
                        SpecRow(label: "弥散圈 CoC", value: "\(Z30Format.number(sensor.cocMm)) mm")
                        SpecRow(label: "等效焦距", value: "焦距 × \(Z30Format.number(sensor.cropFactor))")
                        Text("DX 画幅固定取 CoC 0.02mm，作为薄透镜近似的模糊判据；景深结果标注为估算。")
                            .font(Z30Typography.caption)
                            .foregroundStyle(Z30Colors.muted)
                    }
                }

                Text("尺寸与像素为事实引用，来源：尼康官方公开规格页。")
                    .font(Z30Typography.footnote)
                    .foregroundStyle(Z30Colors.muted)
            }
            .padding(Z30Spacing.lg)
            .padding(.bottom, Z30Spacing.section)
        }
        .background(Z30Colors.bg)
        .navigationTitle("传感器")
        .navigationBarTitleDisplayMode(.inline)
    }
}
