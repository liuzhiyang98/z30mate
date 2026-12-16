// 职责：上传前最小化处理——剥掉全部元数据（含 GPS/MakerNote/序列号），长边缩到 ≤2048px，输出 JPEG。
// 做法：只取像素重绘，不复制任何 CGImageProperties；输出文件天然不含 EXIF/XMP/GPS。
// 纪律：只处理传入的这一张 Data，不做相册遍历、不落盘、不留半成品。
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

protocol ExifStripping: Sendable {
    func sanitizedJPEG(from data: Data, maxLongEdge: Int) throws -> Data
}

struct ExifStripper: ExifStripping {
    func sanitizedJPEG(from data: Data, maxLongEdge: Int) throws -> Data {
        guard maxLongEdge > 0 else {
            throw Z30Error.invalidInput("AI 上传长边上限必须为正，实际 \(maxLongEdge)")
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw Z30Error.unsupportedFormat("AI 上传图片无法解析")
        }
        let readOptions: [CFString: Any] = [kCGImageSourceShouldCacheImmediately: true]
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, readOptions as CFDictionary) else {
            throw Z30Error.dataCorrupted("AI 上传图片首帧解码为空")
        }

        let longest = max(image.width, image.height)
        let scale = min(1.0, CGFloat(maxLongEdge) / CGFloat(longest))
        let width = max(1, Int(CGFloat(image.width) * scale))
        let height = max(1, Int(CGFloat(image.height) * scale))

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw Z30Error.system("AI 上传图片缩放上下文创建失败")
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let resized = context.makeImage() else {
            throw Z30Error.system("AI 上传图片缩放结果为空")
        }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output, UTType.jpeg.identifier as CFString, 1, nil
        ) else {
            throw Z30Error.system("AI 上传 JPEG 编码器创建失败")
        }
        CGImageDestinationAddImage(destination, resized, nil) // 不传 properties：零元数据
        guard CGImageDestinationFinalize(destination) else {
            throw Z30Error.system("AI 上传 JPEG 编码失败")
        }
        return output as Data
    }
}
