// 职责：尼康 Z30 官方规格的纯值类型；字段名与 Data/z30_specs.json 逐字对齐。
import Foundation

struct CameraSpec: Codable, Sendable, Equatable {
    let id: String
    let make: String
    let model: String
    let mount: String
    let sensor: SensorSpec
    let processor: String
    let autofocusPoints: Int
    let iso: ISORange
    let video: [VideoMode]
    let display: DisplaySpec
    let shutter: ShutterSpec
    let battery: String
    let storage: String
    let weightGrams: Int

    // JSON key 与 §4.1 样例逐字一致（lowerCamelCase）；缺字段由 DataStore 大声失败。
    enum CodingKeys: String, CodingKey {
        case id, make, model, mount, sensor, processor, autofocusPoints
        case iso, video, display, shutter, battery, storage, weightGrams
    }

    struct SensorSpec: Codable, Sendable, Equatable {
        let type: String
        let widthMm: Double
        let heightMm: Double
        let cropFactor: Double
        let megapixels: Double
        let cocMm: Double

        enum CodingKeys: String, CodingKey {
            case type, widthMm, heightMm, cropFactor, megapixels, cocMm
        }
    }

    struct ISORange: Codable, Sendable, Equatable {
        let nativeMin: Int
        let nativeMax: Int
        let expandedMin: Int
        let expandedMax: Int

        enum CodingKeys: String, CodingKey {
            case nativeMin, nativeMax, expandedMin, expandedMax
        }
    }

    struct VideoMode: Codable, Sendable, Equatable {
        let format: String
        let maxFrameRate: Int

        enum CodingKeys: String, CodingKey {
            case format, maxFrameRate
        }
    }

    struct DisplaySpec: Codable, Sendable, Equatable {
        let sizeInches: Double
        let type: String

        enum CodingKeys: String, CodingKey {
            case sizeInches, type
        }
    }

    struct ShutterSpec: Codable, Sendable, Equatable {
        let fastest: String
        let slowest: String
        let flashSync: String

        enum CodingKeys: String, CodingKey {
            case fastest, slowest, flashSync
        }
    }
}
