// 职责：探针指令清单（每条写清「这是什么码 + 什么含义」）+ PTP/IP 响应帧最小解析。
// 事实来源：docs/PROTOCOL_RESEARCH.md §2.1/2.2/2.3、docs/V2_PROBE_SPEC.md §1/§2。
// 纪律：只描述已核验来源的码；未知码原样打印，不猜、不吞成成功。
import Foundation

/// 探针指令。code 是实际发出的 Operation Code；属性类指令的「属性码」写在 meaning 与 parameters 里。
/// 满足后端 PTPIPSessionSupport.ProbeCommandProtocol（code + parameters + initPayload 默认实现）。
enum ProbeCommand: String, CaseIterable, Identifiable, Sendable, ProbeCommandProtocol {
    case getDeviceInfo
    case readExposureMode
    case readAperture
    case readISO
    case readShutter
    case initHandshake
    case probe
    case testCapture

    var id: String { rawValue }

    // MARK: - 实际发送的 Operation Code 与参数

    var code: UInt16 {
        switch self {
        case .getDeviceInfo:    return 0x1001  // GetDeviceInfo
        case .readExposureMode: return 0x1014  // GetDevicePropDesc
        case .readAperture:     return 0x1015  // GetDevicePropValue
        case .readISO:          return 0x1015
        case .readShutter:      return 0x1015
        case .initHandshake:    return 0x0001  // 非 Operation；仅展示包类型 1
        case .probe:            return 0x000D  // 非 Operation；传输层探测包类型
        case .testCapture:      return 0x9207  // InitiateCaptureRecInMedia
        }
    }

    /// Operation_Request 的 u32 参数；属性读取把「属性码」作为参数传入。
    var parameters: [UInt32] {
        switch self {
        case .readExposureMode: return [0x500E] // 曝光挡位属性码
        case .readAperture:     return [0x5007] // 光圈属性码
        case .readISO:          return [0x500F] // ISO 属性码
        case .readShutter:      return [0x500D] // 快门属性码
        default:                return []
        }
    }

    var codeHex: String { Self.hex16(code) }

    var parameterHex: String {
        parameters.isEmpty ? "无参数" : parameters.map(Self.hex32).joined(separator: " ")
    }

    // MARK: - 按钮文案（数字旁必须有含义）

    var title: String {
        switch self {
        case .getDeviceInfo:    return "GetDeviceInfo · 0x1001"
        case .readExposureMode: return "读曝光挡位 · 0x1014"
        case .readAperture:     return "读光圈 · 0x5007"
        case .readISO:          return "读 ISO · 0x500F"
        case .readShutter:      return "读快门 · 0x500D"
        case .initHandshake:    return "发起 Init 握手 · 包类型 1"
        case .probe:            return "探测包 · 0x0D"
        case .testCapture:      return "试拍 · 0x9207"
        }
    }

    /// 「这是什么码 + 什么含义」。空话一律不写。
    var meaning: String {
        switch self {
        case .getDeviceInfo:
            return "0x1001 = GetDeviceInfo：读厂商/型号/固件等设备信息。响应应为包类型 7，OK 码 0x2001。"
        case .readExposureMode:
            return "0x1014 = GetDevicePropDesc（读属性描述）；参数 0x500E = 曝光挡位属性（1=M 2=AUTO 3=A 4=S 5=P）。"
        case .readAperture:
            return "0x5007 = 光圈属性码（f 值 ×100，例 560 = f/5.6）。实际发 0x1015 GetDevicePropValue，参数 0x5007。"
        case .readISO:
            return "0x500F = ISO 属性码（原生值，例 400）。实际发 0x1015 GetDevicePropValue，参数 0x500F。"
        case .readShutter:
            return "0x500D = 快门属性码（0.1ms 单位，例 80 = 8ms = 1/125s），实测机型只读。实际发 0x1015，参数 0x500D。"
        case .initHandshake:
            return "包类型 1 = Init_Command_Request；相机回包类型 2 = Init_Command_Ack。本按钮重连并重做 Init，用于 HW-02 字段布局抓包。"
        case .probe:
            return "0x0D = 传输层探测包 Probe_Request（包类型 13），相机应回 0x0E Probe_Response（包类型 14），延时须 <100ms（HW-10）。负载为空是预期：GUID/版本布局未核验，不伪造。"
        case .testCapture:
            return "0x9207 = InitiateCaptureRecInMedia：静态拍摄。观察是否出现数据阶段 9/0x0A/0x0C；只回 Response 也算有效结论（HW-08）。"
        }
    }

    var hwTag: String {
        switch self {
        case .getDeviceInfo, .readExposureMode, .readAperture, .readISO, .readShutter: return "HW-01"
        case .initHandshake: return "HW-02"
        case .probe:         return "HW-10"
        case .testCapture:   return "HW-08"
        }
    }

    /// Init 由 connect() 内部完成，不重复发原始 Init 负载（布局未核验，禁止伪造 GUID 字节）。
    var initPayload: Data? { nil }

    /// 走 connect() 重连路径而非 sendCommand 的指令。
    var usesConnectPath: Bool { self == .initHandshake }

    // MARK: - 十六进制工具

    static func hex16(_ value: UInt16) -> String { String(format: "0x%04X", Int(value)) }
    static func hex32(_ value: UInt32) -> String { String(format: "0x%08X", Int(value)) }

    static func hex(_ bytes: Data) -> String {
        bytes.map { String(format: "%02X", Int($0)) }.joined(separator: " ")
    }
}

// MARK: - 响应帧最小解析（只解 header 与 ResponseCode，其余交后端 parsed 文本）

struct ProbeFrameInfo: Sendable {
    let typeCode: UInt32
    let typeName: String
    let lengthField: UInt32
    let actualLength: Int
    let responseCode: UInt16?
    let responseCodeHex: String?
    let isOK: Bool

    /// 从完整帧（含 8 字节头）解出包类型与 ResponseCode。解不出时原样保留，不猜。
    static func parse(_ raw: Data) -> ProbeFrameInfo {
        let bytes = [UInt8](raw)
        let length = bytes.count >= 4 ? ProbeFrameInfo.le32(bytes, 0) : 0
        let type = bytes.count >= 8 ? ProbeFrameInfo.le32(bytes, 4) : 0
        var code: UInt16?
        if type == 7, bytes.count >= 10 { // Response 负载：code u16 + tid u32
            code = UInt16(bytes[8]) | (UInt16(bytes[9]) << 8)
        }
        return ProbeFrameInfo(
            typeCode: type,
            typeName: typeName(for: type),
            lengthField: length,
            actualLength: bytes.count,
            responseCode: code,
            responseCodeHex: code.map(ProbeCommand.hex16),
            isOK: (code == 0x2001) // OK 码；非 OK / 解不出一律不是成功
        )
    }

    private static func typeName(for type: UInt32) -> String {
        switch type {
        case 1:  return "Init_Command_Request（Init 请求）"
        case 2:  return "Init_Command_Ack（Init 应答）"
        case 3:  return "Init_Event_Request（事件 Init 请求）"
        case 4:  return "Init_Event_Ack（事件 Init 应答）"
        case 6:  return "Operation_Request（操作请求）"
        case 7:  return "Response（响应）"
        case 9:  return "Start_Data（数据开始）"
        case 10: return "Data（数据）"
        case 12: return "End_Data（数据结束）"
        case 13: return "Probe_Request（探测请求）"
        case 14: return "Probe_Response（探测应答）"
        default: return "未知包类型 0x\(String(format: "%08X", Int(type)))（原样显示，不猜）"
        }
    }

    private static func le32(_ bytes: [UInt8], _ offset: Int) -> UInt32 {
        var value: UInt32 = 0
        for index in 0..<4 { value |= UInt32(bytes[offset + index]) << UInt32(index * 8) }
        return value
    }
}
