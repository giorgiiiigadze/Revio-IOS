// swift-tools-version: 6.0
import PackageDescription

// A macOS test harness for the app's models and services. Views stay in the Xcode target.
let package = Package(name: "RevioCore", platforms: [.macOS(.v14)],
    products: [.library(name: "RevioCore", targets: ["RevioCore"])],
    targets: [
        .target(name: "RevioCore", path: "Revio",
            exclude: [
                "App", "Configuration", "Resources",
                "DesignSystem/Components", "DesignSystem/Styles", "DesignSystem/RevioDesign.swift",
                "Features/Auth", "Features/Library", "Features/Onboarding", "Features/Profile",
                "Features/Home/Views", "Features/Learning/Views", "Features/Practice/Views", "Features/Recall/Views",
                "Features/Streak/Views"
            ],
            sources: [
                "Core",
                "DesignSystem/RevioBadgePalette.swift",
                "Features/Home/Models",
                "Features/Learning/Models", "Features/Learning/Services",
                "Features/Practice/Models", "Features/Practice/Services", "Features/Practice/Preview",
                "Features/Recall/Models", "Features/Recall/Services",
                "Features/Streak/Models", "Features/Streak/Services"
            ]),
        .testTarget(name: "RevioCoreTests", dependencies: ["RevioCore"], path: "Tests/RevioCoreTests")
    ], swiftLanguageModes: [.v5])
