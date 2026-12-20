// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "RevioCore", platforms: [.macOS(.v14)],
    products: [.library(name: "RevioCore", targets: ["RevioCore"])],
    targets: [
        .target(name: "RevioCore", path: "Revio",
            exclude: [
                "App", "Configuration", "DesignSystem", "Features/Auth", "Resources",
                "Features/Learning/LearningViews.swift", "Features/Learning/LibraryView.swift", "Features/Recall/RecallViews.swift",
                "Features/Recall/Views", "Features/Practice/Views"
            ]),
        .testTarget(name: "RevioCoreTests", dependencies: ["RevioCore"], path: "Tests/RevioCoreTests")
    ], swiftLanguageModes: [.v5])
