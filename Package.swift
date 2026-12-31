// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "Pillow",
    platforms: [.macOS(.v26)],
    dependencies: [.package(path: ".deps/FluidAudio")],
    targets: [.executableTarget(name: "Pillow", dependencies: ["FluidAudio"])],
    swiftLanguageModes: [.v5]
)
