// swift-tools-version: 6.2
import PackageDescription

let samples: [(product: String, target: String)] = [
  ("01_greedy", "Sample01"),
  ("02_montecarlo", "Sample02"),
  ("03_rule", "Sample03"),
  ("04_rule_montecarlo", "Sample04"),
  ("05_pre_generate_p", "Sample05"),
  ("06_best_pattern", "Sample06"),
]

let package = Package(
  name: "05_mc",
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
