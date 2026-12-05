// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "CleanSlate",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.9.6")
    ],
    targets: [
        // Pure Foundation cleaning engine: grouping, scheduling rules, moving files.
        .target(name: "CleanSlateCore"),
        // The menu-bar app (SwiftUI + AppKit) and the `--clean-once` CLI.
        .executableTarget(
            name: "CleanSlate",
            dependencies: ["CleanSlateCore", .product(name: "Sparkle", package: "Sparkle")],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
            ]
        ),
        .testTarget(name: "CleanSlateCoreTests", dependencies: ["CleanSlateCore"]),
    ]
)
