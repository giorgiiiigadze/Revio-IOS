// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "RevioCore", platforms: [.macOS(.v14)],
    products: [.library(name: "RevioCore", targets: ["RevioCore"])],
    targets: [
        .target(name: "RevioCore", path: "Revio",
            exclude: ["ContentView.swift", "LearningViews.swift", "PracticeViews.swift", "RevioApp.swift", "Assets.xcassets", "Info.plist"]),
        .testTarget(name: "RevioCoreTests", dependencies: ["RevioCore"], path: "Tests/RevioCoreTests")
    ], swiftLanguageModes: [.v5])
