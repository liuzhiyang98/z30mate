// 职责：Design 令牌 —— 深色工具主题的色彩 / 间距 / 圆角，逐值取自 design-choice.json。
// 每色后附 design-choice.json 与 DESIGN.md §1 的 sRGB 实测对比度（非估计）。
import SwiftUI

extension Color {
    // 以 sRGB 十六进制构造，避免系统语义色随设置漂移；本 App 恒定深色主题。
    init(z30Hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((z30Hex >> 16) & 0xFF) / 255,
            green: Double((z30Hex >> 8) & 0xFF) / 255,
            blue: Double(z30Hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

enum Z30Colors {
    static let bg = Color(z30Hex: 0x141415)            // 全页底（非纯黑）；正文 on bg 16.89:1
    static let surface = Color(z30Hex: 0x1C1C1C)       // 卡片 / 输入 / 字段面；正文 15.63:1
    static let raised = Color(z30Hex: 0x262627)       // 结果区 / 选中；数字 on raised 15.12:1，次要 6.74:1
    static let border = Color(z30Hex: 0x373839)       // 字段表发丝线；on bg 1.57:1，仅扫描对齐不当控件边界
    static let borderStrong = Color(z30Hex: 0x6B6F77) // 控件描边；on bg 3.65:1 / on surface 3.38:1（WCAG 1.4.11）
    static let ink = Color(z30Hex: 0xF5F5F5)          // 正文 / 标题 / 字段值；on bg 16.89:1
    static let muted = Color(z30Hex: 0xADADAE)        // label / 单位 / 脚注；on bg 8.21:1，不承载关键信息
    static let number = Color(z30Hex: 0xFFFFFF)       // 数字读数纯白等宽；on raised 15.12:1
    static let accent = Color(z30Hex: 0xFFB224)       // 琥珀主色；on bg 10.21:1 / on surface 9.45:1，每屏 ≤2 处
    static let onAccent = Color(z30Hex: 0x0B0B0B)     // 主色上文字；on accent 10.92:1
    static let focus = Color(z30Hex: 0xFFD166)        // 焦点环；on bg 12.77:1 / on surface 11.82:1
    static let success = Color(z30Hex: 0x6CD097)      // 已读 / 授权成功；on bg 9.74:1，另配文字信号
    static let warning = Color(z30Hex: 0xF1BC5F)      // 「估算」「起始参考」；on bg 10.61:1
    static let danger = Color(z30Hex: 0xDE625E)       // 错误；on bg 5.27:1 / on surface 4.88:1，另配图标信号
}

// 间距刻度（pt）：padding / gap 只用这些值，禁止孤立数值。
enum Z30Spacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
    static let xxxl: CGFloat = 32
    static let section: CGFloat = 40
    static let hero: CGFloat = 48
}

// 圆角刻度（pt）：标签 4 / 按钮·输入 8 / 卡片 12 / Sheet 16。
enum Z30Radius {
    static let sm: CGFloat = 4
    static let md: CGFloat = 8
    static let lg: CGFloat = 12
    static let xl: CGFloat = 16
}
