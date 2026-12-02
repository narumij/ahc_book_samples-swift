// swift-tools-version: 6.2
import PackageDescription

let samples: [(product: String, target: String)] = [
    ("01_greedy", "Greedy"),
    ("02_future_greedy", "FutureGreedy"),
    ("03_future_beam", "FutureBeam"),
    ("04_beam_big_width", "BeamBigWidth"),
    ("05_filter_beam", "FilterBeam"),
    ("11_hill_climb", "HillClimb"),
    ("12_output_update_time", "OutputUpdateTime"),
    ("13_multi_neighbor", "MultiNeighbor"),
    ("14_simulated_annealing", "SimulatedAnnealing"),
    ("15_long_time_sa", "LongTimeSA"),
    ("16_speedy_sa", "SpeedySA"),
    ("17_filter_sa", "FilterSA"),
]

let package = Package(
    name: "02_intro",
    platforms: [.macOS(.v26)],
    products: samples.map { .executable(name: $0.product, targets: [$0.target]) },
    dependencies: [
        .package(url: "https://github.com/narumij/swift-ac-foundation", branch: "release/AtCoder/2025"),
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
