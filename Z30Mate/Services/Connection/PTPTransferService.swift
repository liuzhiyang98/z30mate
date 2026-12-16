// 职责：拍完传图与去重、双目标备份；只消费会话层数据阶段，不新写网络栈。
// [未真机验证] HW-08 未跑：0x9207 可能只回 Response 不推数据阶段；NEF 下载与文件枚举均未真机验证。
// 失败降级：只回 Response → 提示文件在卡上；NEF 失败 → 仅 JPEG 成功项入库；长度不符 → 不落盘。
import Foundation

enum TransferFormat: Sendable, Equatable {
    case nef, jpeg, both
}

/// 双目标：照片库需外部注入保存闭包（本服务不碰 Photos 权限）；本地目录不上云。
enum BackupTarget: Sendable, Equatable {
    case photoLibrary
    case localDirectory(URL)
}

struct TransferItemResult: Sendable, Equatable {
    let fileName: String
    let url: URL?
    let reason: String?
}

actor PTPTransferService {
    private let connection: any CameraConnection
    private let backupTargets: [BackupTarget]
    private let downloadDirectory: URL
    private let photoLibrarySaver: (@Sendable (URL) async throws -> Void)?
    private var seenKeys: Set<String> = []

    private(set) var lastCaptureNotice: String?
    private(set) var lastResults: [TransferItemResult] = []

    init(
        connection: any CameraConnection,
        backupTargets: [BackupTarget] = [.photoLibrary],
        downloadDirectory: URL? = nil,
        photoLibrarySaver: (@Sendable (URL) async throws -> Void)? = nil
    ) {
        self.connection = connection
        self.backupTargets = backupTargets
        self.photoLibrarySaver = photoLibrarySaver
        self.downloadDirectory = downloadDirectory
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true).appendingPathComponent("PTPImports")
    }

    /// 去重键：objectHandle + size + modifiedAt；同一张卡上文件重复枚举不重复入库。
    func dedupKey(objectHandle: UInt32, size: Int64, modifiedAt: Date?) -> String {
        let timestamp = modifiedAt.map { String(Int($0.timeIntervalSince1970)) } ?? "none"
        return "\(objectHandle)|\(size)|\(timestamp)"
    }

    func listFiles(in directory: String?) async throws -> [RemoteFile] {
        do {
            return try await connection.listFiles(in: directory)
        } catch {
            throw asZ30Error(error)
        }
    }

    func downloadFile(
        _ file: RemoteFile,
        to destination: URL,
        progress: (@Sendable (Double) -> Void)?
    ) async throws -> URL {
        do {
            return try await connection.downloadFile(file, to: destination, progress: progress)
        } catch {
            throw asZ30Error(error)
        }
    }

    /// [未真机验证] 触发 0x9207 后读数据阶段；只回 Response 时返回空数组并写入 lastCaptureNotice。
    func captureAndDownload(format: TransferFormat) async throws -> [URL] {
        lastCaptureNotice = nil
        lastResults = []
        guard let capability = connection as? any PTPCameraCapability else {
            throw Z30Error.cameraUnsupported("触发拍摄与数据阶段读取")
        }
        do {
            try await capability.triggerCapture()
        } catch {
            throw asZ30Error(error)
        }
        let blob: Data
        do {
            blob = try await capability.readDataPhase()
        } catch {
            throw asZ30Error(error)
        }
        if blob.isEmpty {
            lastCaptureNotice = "已触发拍摄，文件在卡上；请用 SnapBridge 或读卡器导入。0x9207 未回数据阶段，未验证自动下载。"
            return []
        }

        let detected = detectFormat(blob)
        guard format.accepts(detected) else {
            lastCaptureNotice = "收到 \(detected == .nef ? "NEF" : "JPEG") 数据，但本次选择不导入该格式。"
            return []
        }

        let key = dedupKey(
            objectHandle: Self.stableHandle(blob),
            size: Int64(blob.count),
            modifiedAt: nil
        )
        guard seenKeys.insert(key).inserted else {
            lastCaptureNotice = "该文件已导入过（去重键 \(key)），本次跳过。"
            return []
        }

        let fileName = "capture-\(key.prefix(12)).\(detected == .nef ? "nef" : "jpg")"
        let destination = downloadDirectory.appendingPathComponent(fileName)
        do {
            try FileManager.default.createDirectory(at: downloadDirectory, withIntermediateDirectories: true)
            try blob.write(to: destination, options: .atomic)
        } catch {
            seenKeys.remove(key)
            throw Z30Error.transferFailed("写入 \(fileName) 失败：\(error)")
        }

        var saved: [URL] = [destination]
        for target in backupTargets {
            switch target {
            case .localDirectory(let directory):
                do {
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    let backup = directory.appendingPathComponent(fileName)
                    try blob.write(to: backup, options: .atomic)
                    saved.append(backup)
                } catch {
                    lastResults.append(TransferItemResult(fileName: fileName, url: nil, reason: "备份目录写入失败：\(error)"))
                }
            case .photoLibrary:
                guard let saver = photoLibrarySaver else {
                    lastResults.append(TransferItemResult(fileName: fileName, url: nil, reason: "照片库保存未接线，需外部注入"))
                    continue
                }
                do {
                    try await saver(destination)
                } catch {
                    lastResults.append(TransferItemResult(fileName: fileName, url: nil, reason: "照片库保存失败：\(asZ30Error(error).localizedDescription)"))
                }
            }
        }
        lastResults.append(TransferItemResult(fileName: fileName, url: destination, reason: nil))
        return saved
    }

    /// 仅按文件头判格式，不解析 NEF 字段布局；判不出一律按 JPEG 走，失败由解码端报。
    private func detectFormat(_ data: Data) -> TransferFormat {
        let head = data.prefix(16)
        let isTIFF = head.count >= 4 && head[0] == 0x49 && head[1] == 0x49 && head[2] == 0x2A
        return isTIFF ? .nef : .jpeg
    }

    /// [未真机验证] 无 objectHandle 时用前 4KB 的 FNV-1a 作稳定指纹；真机枚举接通后改用真实 handle。
    private static func stableHandle(_ data: Data) -> UInt32 {
        var hash: UInt32 = 2_166_136_261
        for byte in data.prefix(4096) {
            hash ^= UInt32(byte)
            hash = hash &* 16_777_619
        }
        return hash
    }
}

extension TransferFormat {
    func accepts(_ detected: TransferFormat) -> Bool {
        switch self {
        case .both: return true
        case .nef: return detected == .nef
        case .jpeg: return detected == .jpeg
        }
    }
}
