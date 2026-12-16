// 职责：设备属性值 <-> PTP 原始 u32 的纯函数编解码（SPEC_V1.1 §4.4）。
// 事实来源：PROTOCOL_RESEARCH.md §2.1。只用已核验属性码：0x500E/0x5007/0x500F/0x500D/0x5010/0x5005。
// 纪律：0x500D 快门实测只读（D13），本文件不提供编码函数；写入统一入口在本地先拦截，未发包。
// TODO(HW-VERIFY HW-05)：Z30 是否同样只读、白平衡枚举取值，待真机核验后再补。
import Foundation

enum PropertyCodec {
    // MARK: - 曝光挡位 0x500E：1=M 2=AUTO 3=A 4=S 5=P

    static func encodeExposureMode(_ mode: ParameterValue.PTPExposureMode) -> UInt32 {
        mode.rawValue
    }

    /// 未知码返回 nil，由 UI 显示「未知挡位(码)」，不猜测、不回落默认值。
    static func decodeExposureMode(_ raw: UInt32) -> ParameterValue.PTPExposureMode? {
        ParameterValue.PTPExposureMode(rawValue: raw)
    }

    // MARK: - 光圈 0x5007：f×100

    static func encodeAperture(_ fNumber: Double) throws -> UInt32 {
        guard fNumber.isFinite, fNumber > 0 else { throw PTPIPError.invalidInput("光圈必须为正有限数") }
        let scaled = fNumber * 100
        guard scaled.isFinite, scaled <= Double(UInt32.max) else {
            throw PTPIPError.invalidInput("光圈数值超出设备可表示范围")
        }
        return UInt32(round(scaled))
    }

    static func decodeAperture(_ raw: UInt32) -> Double {
        Double(raw) / 100
    }

    // MARK: - ISO 0x500F：原生值

    static func encodeISO(_ iso: Int) throws -> UInt32 {
        guard iso > 0, iso <= Int(UInt32.max) else { throw PTPIPError.invalidInput("ISO 必须为正整数") }
        return UInt32(iso)
    }

    static func decodeISO(_ raw: UInt32) -> Int {
        Int(raw)
    }

    // MARK: - 快门 0x500D：0.1ms 单位，只读，只解码展示

    static func decodeShutter(_ rawTenthMs: UInt32) -> ParameterValue.ShutterValue {
        ParameterValue.ShutterValue(rawTenthMs: rawTenthMs, display: shutterDisplay(rawTenthMs))
    }

    private static func shutterDisplay(_ rawTenthMs: UInt32) -> String {
        guard rawTenthMs > 0 else { return "未知快门(\(rawTenthMs))" }
        let seconds = Double(rawTenthMs) / 10_000
        if seconds >= 1 { return "\(Int(round(seconds)))s" }
        return "1/\(Int(round(1 / seconds)))"
    }

    // MARK: - 曝光补偿 0x5010：s16 符号扩展到 u32

    static func encodeExposureCompensation(_ value: Int16) -> UInt32 {
        UInt32(bitPattern: Int32(value))
    }

    static func decodeExposureCompensation(_ raw: UInt32) -> Int16 {
        Int16(truncatingIfNeeded: raw)
    }

    // MARK: - 写入统一入口：先按属性码拦截只读，再按值类型编码

    static func encodeForWrite(_ property: DeviceProperty, _ value: ParameterValue) throws -> UInt32 {
        switch property {
        case .shutter, .focalLength:
            throw PTPIPError.blockedReadOnly(String(format: "0x%04X", property.rawValue))
        default:
            break
        }

        switch (property, value) {
        case (.exposureMode, .exposureMode(let mode)):
            return encodeExposureMode(mode)
        case (.aperture, .aperture(let fNumber)):
            return try encodeAperture(fNumber)
        case (.iso, .iso(let iso)):
            return try encodeISO(iso)
        case (.exposureCompensation, .exposureCompensation(let ev)):
            return encodeExposureCompensation(ev)
        case (.whiteBalance, .whiteBalance(_)):
            throw PTPIPError.unsupported("白平衡取值表未核验 TODO(HW-VERIFY HW-05)")
        default:
            throw PTPIPError.invalidInput(
                "值类型与属性 \(String(format: "0x%04X", property.rawValue)) 不匹配"
            )
        }
    }
}
