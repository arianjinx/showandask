// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "ShowAndAsk",
  platforms: [.macOS(.v26)],
  targets: [
    .target(name: "ShowAndAskCore"),
    .target(name: "ShowAndAskMac", dependencies: ["ShowAndAskCore"]),
    .executableTarget(
      name: "ShowAndAsk",
      dependencies: ["ShowAndAskCore", "ShowAndAskMac"],
      swiftSettings: [.defaultIsolation(MainActor.self)]
    ),
    .testTarget(name: "ShowAndAskCoreTests", dependencies: ["ShowAndAskCore"]),
    .testTarget(name: "ShowAndAskMacTests", dependencies: ["ShowAndAskMac", "ShowAndAskCore"]),
    .testTarget(name: "ShowAndAskTests", dependencies: ["ShowAndAsk", "ShowAndAskMac", "ShowAndAskCore"]),
  ]
)
