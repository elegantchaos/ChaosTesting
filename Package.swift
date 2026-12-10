// swift-tools-version: 6.0
// Package: MyPackage

import PackageDescription

let package = Package(
  name: "ChaosTesting",
  platforms: [
    .macOS(.v15), .iOS(.v18), .tvOS(.v18), .watchOS(.v11),
  ],
  products: [
    .library(
      name: "ChaosTesting",
      targets: ["ChaosTesting"])
  ],
  targets: [
    .target(name: "ChaosTesting"),
    .testTarget(
      name: "ChaosTestingTests",
      dependencies: ["ChaosTesting"]),
  ]
)
