// swift-tools-version: 6.2
import PackageDescription

let samples: [(product: String, target: String)] = [
  ("01_greedy", "Sample01"),
  ("02_beam", "Sample02"),
  ("03_dfs", "Sample03"),
  ("04_hill_climb", "Sample04"),
  ("05_sa", "Sample05"),
  ("06_sa_pruning", "Sample06"),
  ("07_sa_reverse", "Sample07"),
]

let package = Package(
  name: "04_local",
  platforms: [.macOS(.v26)],
  products: samples.map { .executable(name: $0.product, targets: [$0.target]) },
  dependencies: [
    .package(url: "https://github.com/narumij/swift-ac-foundation", branch: "release/AtCoder/2025")
  ],
  targets: samples.map { sample in
    .executableTarget(
      name: sample.target,
      dependencies: [.product(name: "AcFoundation", package: "swift-ac-foundation")],
      path: "Sources",
      exclude: samples.filter { $0.product != sample.product }.map { $0.product + ".swift" },
      sources: [sample.product + ".swift"],
      swiftSettings: [.defaultIsolation(nil)]
    )
  }
)
