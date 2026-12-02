// swift-tools-version: 6.2
import PackageDescription

let samples: [(product: String, target: String)] = [
  ("01_swap_ordinal", "Sample01"),
  ("02_swap_reverse", "Sample02"),
  ("03_big_greedy", "Sample03"),
  ("04_big_beam", "Sample04"),
  ("05_p_beam", "Sample05"),
  ("06_hash_beam", "Sample06"),
  ("07_euler_beam", "Sample07"),
  ("08_euler_action", "Sample08"),
  ("09_nohash", "Sample09"),
]

let package = Package(
  name: "03_koutiku",
  platforms: [.macOS(.v26)],
  products: samples.map { .executable(name: $0.product, targets: [$0.target]) } + [
    .library(name: "EdgeBeamLibrary", targets: ["EdgeBeamLibrary"]),
  ],
  dependencies: [
    .package(url: "https://github.com/narumij/swift-ac-library", branch: "release/AtCoder/2025"),
    .package(url: "https://github.com/narumij/swift-ac-foundation", branch: "release/AtCoder/2025"),
  ],
  targets: samples.map { sample in
    .executableTarget(
      name: sample.target,
      dependencies: [
        .product(name: "AcFoundation", package: "swift-ac-foundation"),
        .product(name: "AtCoder", package: "swift-ac-library"),
      ],
      path: "Sources",
      exclude: samples.filter { $0.product != sample.product }.map { $0.product + ".swift" },
      sources: [sample.product + ".swift"],
      swiftSettings: [.defaultIsolation(nil)]
    )
  } + [
    .target(
      name: "EdgeBeamLibrary",
      dependencies: [
        .product(name: "AtCoder", package: "swift-ac-library"),
      ],
      path: "Lib",
      swiftSettings: [.defaultIsolation(nil)]
    ),
  ]
)
