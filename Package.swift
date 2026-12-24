// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "mosslab",
  platforms: [.macOS(.v14)],
  products: [
    .executable(name: "mosslab", targets: ["mosslab"])
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0")
  ],
  targets: [
    .target(name: "MosslabCore"),
    .executableTarget(
      name: "mosslab",
      dependencies: [
        "MosslabCore",
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
      ]
    ),
    .testTarget(name: "MosslabCoreTests", dependencies: ["MosslabCore"]),
  ]
)
