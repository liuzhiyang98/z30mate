// 职责：Design 令牌 —— 8 档字号（SF Pro 系统族 + SF Mono 等宽数字），取自 design-choice.json。
import SwiftUI

enum Z30Typography {
    // 字重映射：DESIGN 给 590/510，SwiftUI Font.Weight 只有 600(.semibold)/500(.medium) 语义档，
    // 取最接近系统档，不自造字重；功能界面字重上限 600，禁 700/800。
    static let numberHero = Font.system(size: 44, weight: .semibold, design: .monospaced) // 结果唯一主角
    static let display = Font.system(size: 28, weight: .semibold)                        // 页面标题 / 场景名
    static let number = Font.system(size: 24, weight: .semibold, design: .monospaced)     // 四列数值 / EXIF 四格
    static let title = Font.system(size: 22, weight: .semibold)                          // 区块标题
    static let headline = Font.system(size: 17, weight: .medium)                         // 卡片标题 / 字段值 / 按钮
    static let body = Font.system(size: 16, weight: .regular)                            // 理由 / 正文（保持 400）
    static let caption = Font.system(size: 13, weight: .regular)                         // label / 单位 / 提示
    static let footnote = Font.system(size: 11, weight: .regular)                        // 时间戳 / CoC / 免责脚注
}

// 所有数字读数的统一收口：等宽数字保证四列对齐，VoiceOver 读出完整语义。
// 用法：Text(value).font(Z30Typography.number).monospacedDigit()
extension Text {
    func z30Number() -> Text {
        self.monospacedDigit()
    }
}
