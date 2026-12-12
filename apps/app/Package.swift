// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Snapnote",
  platforms: [.macOS(.v26)],
  targets: [
    .target(name: "SnapnoteCore"),
    .target(name: "SnapnoteMac", dependencies: ["SnapnoteCore"]),
    .executableTarget(
      name: "Snapnote",
      dependencies: ["SnapnoteCore", "SnapnoteMac"],
      swiftSettings: [.defaultIsolation(MainActor.self)]
    ),
    .testTarget(name: "SnapnoteCoreTests", dependencies: ["SnapnoteCore"]),
    .testTarget(name: "SnapnoteMacTests", dependencies: ["SnapnoteMac", "SnapnoteCore"]),
    .testTarget(name: "SnapnoteTests", dependencies: ["Snapnote", "SnapnoteMac", "SnapnoteCore"]),
  ]
)
