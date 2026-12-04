// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ScoreCore", platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "ScoreCore", targets: ["ScoreCore"])],
    dependencies: [.package(url: "https://github.com/scinfu/SwiftSoup.git", exact: "2.14.3")],
    targets: [
        .target(name: "ScoreCore", dependencies: ["SwiftSoup"]),
        .testTarget(name: "ScoreCoreTests", dependencies: ["ScoreCore"])
    ]
)
