// swift-tools-version:6.2
import PackageDescription
import Foundation
let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent(".lab").path
let lib = root + "/native/"
let package = Package(name:"DictationLab", platforms:[.macOS(.v26)],
    dependencies:[.package(path:"../.deps/FluidAudio")],
    targets:[
        .target(name:"Bench",swiftSettings:[.enableUpcomingFeature("BareSlashRegexLiterals")]),
        .target(name:"LocalBridge",cxxSettings:[.unsafeFlags(["-I"+root+"/whisper/include","-I"+root+"/whisper/ggml/include"])],
          linkerSettings:[.unsafeFlags(["src/libwhisper.a","ggml/src/libggml.a","ggml/src/libggml-cpu.a","ggml/src/ggml-blas/libggml-blas.a","ggml/src/ggml-metal/libggml-metal.a","ggml/src/libggml-base.a"].map{lib+$0}),.linkedFramework("Accelerate"),.linkedFramework("MetalKit"),.linkedFramework("Metal")]),
        .executableTarget(name:"Lab",dependencies:["Bench","LocalBridge","FluidAudio"]),
        .executableTarget(name:"BenchTests",dependencies:["Bench"],path:"Tests/BenchTests")
    ],swiftLanguageModes:[.v5],cxxLanguageStandard:.cxx17)
