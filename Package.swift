// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Clean",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.9.6")
    ],
    targets: [
        .executableTarget(
            name: "Clean",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/Clean",
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
            ]
        )
    ]
)
