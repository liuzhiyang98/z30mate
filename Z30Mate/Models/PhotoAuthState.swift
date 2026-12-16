// 职责：相册授权五态的独立建模；limited 态是有限照片库，不可与 authorized 合并。
import Foundation

enum PhotoAuthState: Sendable, Equatable {
    case notDetermined, restricted, denied, limited, authorized
}
