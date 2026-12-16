// 职责：所有 Service 对外唯一错误类型；公共接口处归一化，调用方只判断这一种。
import Foundation

enum Z30Error: Error, LocalizedError, Sendable, Equatable {
    case photoLibraryDenied
    case photoLibraryRestricted
    case assetMissing(String)
    case unsupportedFormat(String)
    case exifParseFailed(String)
    case invalidInput(String)
    case dataCorrupted(String)
    case cameraUnsupported(String)
    case cameraNotConnected
    case system(String)

    // V1.1 增量（SPEC_V1.1 §4.9）：additive 追加，V1.0 已有 case 与文案逐字不改。
    case editingFailed(String)        // 渲染无可用字段 / CI 返回空
    case propertyReadOnly(String)     // 0x500D 等本地拦截，未发包
    case cameraRejected(String)       // 设备返回非 OK 响应码（含 0x201C）
    case cameraTimeout(String)        // 超时预算表命中
    case pairingRequired              // 真机证明需要配对但本轮未实现
    case transferFailed(String)       // 数据阶段长度不符 / 落盘失败

    var errorDescription: String? {
        switch self {
        case .photoLibraryDenied:
            return "相册访问被拒绝。请在「设置 > 隐私与安全性 > 照片」中为 Z30Mate 开启读取权限；速查、场景与学习仍可使用。"
        case .photoLibraryRestricted:
            return "系统限制访问相册，可能由屏幕使用时间或设备管理策略导致。速查、场景与学习仍可使用。"
        case .assetMissing(let identifier):
            return "找不到照片资源（本地标识：\(identifier)）。它可能已被删除，请返回相册列表刷新。"
        case .unsupportedFormat(let uti):
            return "不支持的文件格式（UTI：\(uti)）。支持 JPEG、HEIC 与尼康 NEF。"
        case .exifParseFailed(let reason):
            return "读取拍摄参数失败：\(reason)。该文件可能不含标准 EXIF 标签。"
        case .invalidInput(let field):
            return "输入参数不合法：\(field)。光圈、焦距与对焦距离必须大于 0。"
        case .dataCorrupted(let reason):
            return "内置数据校验失败：\(reason)。这是打包错误，请重新安装 App 或联系开发者。"
        case .cameraUnsupported(let operation):
            return "「\(operation)」需要 Wi-Fi 遥控能力，将在 V1.1 支持。当前版本仅提供连接状态演示。"
        case .cameraNotConnected:
            return "相机尚未连接，请先在连接页发起连接。"
        case .system(let reason):
            return "系统能力调用失败：\(reason)。"
        case .editingFailed(let reason):
            return "照片编辑失败：\(reason)。原图未改动，可调整水印设置后重试。"
        case .propertyReadOnly(let property):
            return "「\(property)」在本机型不可远程写入，请在机身设置。"
        case .cameraRejected(let reason):
            return "相机拒绝了本次操作：\(reason)。请核对机身挡位后重试。"
        case .cameraTimeout(let operation):
            return "「\(operation)」等待相机应答超时。请确认 Wi-Fi 连接与相机是否休眠。"
        case .pairingRequired:
            return "这台相机需要先配对。请先用 SnapBridge 配对一次，再回到本 App。"
        case .transferFailed(let reason):
            return "传输失败：\(reason)。临时文件已清理，原图未受影响。"
        }
    }

    var failureReason: String? {
        switch self {
        case .photoLibraryDenied:
            return "PHAuthorizationStatus = .denied，用户可在系统设置中变更。"
        case .photoLibraryRestricted:
            return "PHAuthorizationStatus = .restricted，系统策略禁止访问。"
        case .assetMissing(let identifier):
            return "fetchAssets(withLocalIdentifiers:) 未返回 localIdentifier = \(identifier) 的资源。"
        case .unsupportedFormat(let uti):
            return "输入 UTI = \(uti)，不在 JPEG/HEIC/NEF 白名单内。"
        case .exifParseFailed(let reason):
            return "EXIF 解析失败：\(reason)。"
        case .invalidInput(let field):
            return "非法输入字段：\(field)。"
        case .dataCorrupted(let reason):
            return "内置 JSON 校验失败：\(reason)；应为随 App 发版的固定内容。"
        case .cameraUnsupported(let operation):
            return "MVP StubCameraConnection 未实现：\(operation)。"
        case .cameraNotConnected:
            return "Connection status 非 .connected/.simulated。"
        case .system(let reason):
            return "底层框架返回错误：\(reason)。"
        case .editingFailed(let reason):
            return "无可用水印字段或 Core Image/UIKit 合成返回空图像：\(reason)。"
        case .propertyReadOnly(let property):
            return "属性码在只读集合（如 0x500D）本地拦截，未发 PTP 包：\(property)。"
        case .cameraRejected(let reason):
            return "PTP Response 非 OK 码（含 0x201C）：\(reason)。"
        case .cameraTimeout(let operation):
            return "超时预算表命中：\(operation)。"
        case .pairingRequired:
            return "PairingFlow 本轮未实现；真机证明需要配对时抛出。"
        case .transferFailed(let reason):
            return "数据阶段字节数与 totalLength 不符或落盘失败：\(reason)。"
        }
    }
}
