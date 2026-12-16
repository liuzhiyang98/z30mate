// 职责：全项目唯一图标源 —— 集中定义 SF Symbols 符号名（5.0+），禁止 emoji、禁止第二套图标库。
// 功能性图标一律配文字标签或 accessibilityLabel；三档尺寸 16(inline)/20(button)/24(tab)。
enum IconSet {
    // Tab（standalone 24pt）
    static let tabQuickRef = "list.bullet.rectangle"
    static let tabGuide = "function"
    static let tabLibrary = "photo.stack"
    static let tabLearn = "book.closed"

    // 动作 / 导航（button 20pt · inline 16pt）
    static let search = "magnifyingglass"
    static let chevronRight = "chevron.right"
    static let chevronLeft = "chevron.left"
    static let close = "xmark.circle.fill"
    static let back = "arrow.left"
    static let next = "arrow.right"
    static let star = "star"
    static let starFilled = "star.fill"
    static let clear = "xmark"

    // 状态
    static let readDone = "checkmark.circle.fill"
    static let error = "exclamationmark.triangle"
    static let errorFilled = "exclamationmark.triangle.fill"
    static let info = "info.circle"
    static let clock = "clock"
    static let warning = "exclamationmark.triangle"

    // 相册授权 / 占位
    static let privacy = "hand.raised"
    static let settings = "gearshape"
    static let openSettings = "arrow.up.right"
    static let limitedPicker = "square.on.square"
    static let photoAccess = "photo"
    static let nefPlaceholder = "doc.badge.eye" // NEF 无缩略图占位（DESIGN §3.3 指定）
    static let photoPlaceholder = "photo"

    // 连接占位（仅辅助页脚注使用，无 Tab 入口）
    static let wifi = "wifi"

    // V1.1-A 照片编辑（button 20pt · 均配文字标签，禁止单独用图标表意）
    static let editRotate = "rotate.right"          // 顺时针旋转 90°
    static let editCrop = "crop"                    // 裁剪画幅预设
    static let editExport = "square.and.arrow.up"   // 导出副本并分享
    static let editWatermark = "text.badge.plus"    // 参数水印总开关 / EXIF 页编辑入口
    static let oneTap = "bolt"                      // 一键出片（快，不暗示 AI 修图）
}
