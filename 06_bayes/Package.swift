// swift-tools-version: 6.2
import PackageDescription

let samples: [(product: String, target: String)] = [
  ("01_dijkstra", "Sample01"),
  ("02_simple_mean", "Sample02"),
  ("03_single_kalman", "Sample03"),
  ("04_double_kalman", "Sample04"),
  ("05_kalman_mcmc", "Sample05"),
]

let package = Package(
  name: "06_bayes",
  platforms: [.macOS(.v26)],
  products: samples.map { .executable(name: $0.product, targets: [$0.target]) },
  dependencies: [
    .package(url: "https://github.com/apple/swift-collections", exact: "1.2.1"),
    .package(url: "https://github.com/narumij/swift-ac-foundation", branch: "release/AtCoder/2025"),
  ],
  targets: samples.map { sample in
    .executableTarget(
      name: sample.target,
      dependencies: [
        .product(name: "AcFoundation", package: "swift-ac-foundation"),
        .product(name: "Collections", package: "swift-collections"),
      ],
      path: "Sources",
      exclude: samples.filter { $0.product != sample.product }.map { $0.product + ".swift" },
      sources: [sample.product + ".swift"],
      swiftSettings: [.defaultIsolation(nil)]
    )
  }
)
