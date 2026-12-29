// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "RandomImageWall",
    platforms: [.macOS(.v10_15)],
    products: [.executable(name: "RandomImageWall", targets: ["RandomImageWall"])],
    targets: [.executableTarget(name: "RandomImageWall")]
)