// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "CleanSlate",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.9.6")
    ],
    targets: [
        .executableTarget(
            name: "CleanSlate",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/CleanSlate",
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
            ]
        )
    ]
)
