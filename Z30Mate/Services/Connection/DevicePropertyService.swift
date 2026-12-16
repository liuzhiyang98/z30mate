// 职责：属性读写；复用 PropertyCodec 编解码，写后必回读，快门/焦段本地拦截。
// [未真机验证] 指令码、参数布局、回读等待时长均来自公开调研与 Z50II 经验，Z30 未跑真机。
// 纪律：错误归一到 Z30Error；非 OK 码不吞成成功；解析失败保留原始值不回落默认值。
import Foundation

actor DevicePropertyService {
    private let transport: PTPPropertyTransport

    init(transport: PTPPropertyTransport) {
        self.transport = transport
    }

    // MARK: - 读

    func read(_ property: DeviceProperty) async throws -> PropertyReadResult {
        let started = Date()
        let code = readOperationCode(for: property)
        let raw = try await transport.send(code, [UInt32(property.rawValue)])
        let response = try decodePTPResponse(raw)
        try requirePTPOK(response, operation: "读取属性 0x\(Self.hex(UInt32(property.rawValue)))")
        let value = response.parameters.first ?? 0
        let elapsed = UInt64(max(0, Date().timeIntervalSince(started) * 1000))
        return PropertyReadResult(
            property: property,
            raw: value,
            decoded: decode(property, value),
            waitMilliseconds: elapsed
        )
    }

    /// 解码失败返回 nil，UI 显示「原始值 0x…」；绝不猜属性枚举或回落默认。
    private func decode(_ property: DeviceProperty, _ raw: UInt32) -> ParameterValue? {
        switch property {
        case .exposureMode:
            return PropertyCodec.decodeExposureMode(raw).map(ParameterValue.exposureMode)
        case .aperture:
            return .aperture(PropertyCodec.decodeAperture(raw))
        case .iso:
            return .iso(PropertyCodec.decodeISO(raw))
        case .shutter:
            return .shutter(PropertyCodec.decodeShutter(raw))
        case .exposureCompensation:
            return .exposureCompensation(PropertyCodec.decodeExposureCompensation(raw))
        case .whiteBalance:
            return .whiteBalance(raw) // 枚举取值表未核验，只回读原始值
        case .focalLength:
            return nil // 只读且解码表未核验
        }
    }

    // MARK: - 写

    func write(_ property: DeviceProperty, _ value: ParameterValue) async throws -> PropertyWriteResult {
        let encoded: UInt32
        do {
            encoded = try PropertyCodec.encodeForWrite(property, value)
        } catch let error as PTPIPError {
            if case .blockedReadOnly = error {
                return PropertyWriteResult(
                    property: property,
                    outcome: .blockedReadOnly,
                    verifiedByReadback: false
                )
            }
            throw asZ30Error(error)
        }

        let raw = try await transport.send(writeOperationCode(for: property), [UInt32(property.rawValue), encoded])
        let response = try decodePTPResponse(raw)
        guard response.rawCode == 0x2001 else {
            return PropertyWriteResult(
                property: property,
                outcome: .rejectedByDevice(rawCode: response.rawCode),
                verifiedByReadback: false
            )
        }

        // [未真机验证] 450ms 借自 Z50II（HW-04），Z30 写后回读延时未测。
        do {
            try await Task.sleep(nanoseconds: 450_000_000)
        } catch {
            throw asZ30Error(error)
        }
        let readback = try await read(property)
        guard readback.raw == encoded else {
            throw Z30Error.cameraRejected(
                "写后回读不一致：期望 0x\(Self.hex(encoded))，实得 0x\(Self.hex(readback.raw))"
            )
        }
        return PropertyWriteResult(property: property, outcome: .written, verifiedByReadback: true)
    }

    private static func hex(_ value: UInt32) -> String {
        String(format: "%08X", value)
    }
}
