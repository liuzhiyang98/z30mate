// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Z30Core",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "Z30Core", targets: ["Z30Core"])
    ],
    dependencies: [
        // v0.1.0 是经 GitHub API 核验的唯一现存 tag（交付总监 2026-12-15）
        .package(url: "https://github.com/injekim/EXIFKit.git", exact: "0.1.0")
    ],
    targets: [
        // Mac 构建交接：SPEC §2 的源码位于 Models/ 与 Services/，而 SPM 默认从 Sources/Z30Core 读取。
        // 若以本 Package 独立构建，需在 Xcode 工程中映射路径，或在此 target 显式指定 path/sources。
        .target(
            name: "Z30Core",
            dependencies: [.product(name: "EXIFKit", package: "EXIFKit")]
        ),
        // 交付测试文件位于 Z30CoreTests/DepthCalculatorTests.swift；SPM 默认路径为 Tests/Z30CoreTests。
        .testTarget(name: "Z30CoreTests", dependencies: ["Z30Core"])
    ]
)
