// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "mosslab",
  platforms: [.macOS(.v14)],
  targets: [
    .target(name: "MosslabCore"),
    .testTarget(name: "MosslabCoreTests", dependencies: ["MosslabCore"]),
  ]
)
