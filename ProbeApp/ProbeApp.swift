// 职责：探针 App 入口（第二个 target：Z30MateProbe）。
// 合规：实验性探针，非官方，仅供真机验证；无 AI / 水印 / 编辑功能。
import SwiftUI

@main
struct ProbeApp: App {
    var body: some Scene {
        WindowGroup {
            ProbeRootView()
        }
    }
}
