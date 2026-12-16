// 职责：写入/回读的统一值类型；签名逐字对齐 SPEC_V1.1 §2.3。
// 重要：本文件已在阶段 B 骨架中一次定义。阶段 C 若按 §7.1 盘点到此文件，勿重复创建同名类型。
// 挡位码表 1=M 2=AUTO 3=A 4=S 5=P 来自 PROTOCOL_RESEARCH.md §2.1。
import Foundation

enum ParameterValue: Codable, Sendable, Equatable {
    case exposureMode(PTPExposureMode)
    case aperture(Double)   // f-number；非法值（≤0、非有限）在 PropertyCodec 入口拒绝
    case iso(Int)
    case shutter(ShutterValue)  // 仅供回读展示，禁止传给 writeProperty
    case exposureCompensation(Int16)
    case whiteBalance(UInt32)   // 枚举取值表未核验 TODO(HW-VERIFY HW-05)，本轮只回读原始值

    /// 挡位码表：1=M 2=AUTO 3=A 4=S 5=P（PROTOCOL_RESEARCH §2.1）
    enum PTPExposureMode: UInt32, Codable, Sendable, Equatable {
        case m = 1, auto = 2, a = 3, s = 4, p = 5
    }

    struct ShutterValue: Codable, Sendable, Equatable {
        let rawTenthMs: UInt32
        let display: String       // 例 "1/125"（80 → 8ms → 1/125）
    }
}
