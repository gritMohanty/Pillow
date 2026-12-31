// swift-tools-version:6.2
// Equivalent to disabling all FluidAudio optional traits, omitting binary targets entirely.
import PackageDescription
let package = Package(name: "FluidAudio", platforms: [.macOS(.v26)], products: [
 .library(name:"FluidAudio",targets:["FluidAudio"])
], targets:[
 .target(name:"FastClusterWrapper",publicHeadersPath:"include"),
 .target(name:"MachTaskSelfWrapper",publicHeadersPath:"include"),
 .target(name:"FluidAudio",dependencies:["FastClusterWrapper","MachTaskSelfWrapper"],exclude:["ASR/Parakeet/Unified/benchmark.md"])
], cxxLanguageStandard:.cxx17)
