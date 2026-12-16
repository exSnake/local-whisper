// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Sottovoce",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "Sottovoce", targets: ["Sottovoce"])
    ],
    dependencies: [
        // Argmax Open-Source SDK (WhisperKit v1.0.0+)
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift", from: "1.1.1"),
        // FluidAudio (Parakeet models on CoreML)
        .package(url: "https://github.com/FluidInference/FluidAudio.git", from: "0.18.7"),
        // Sparkle (in-place updates from the appcast on GitHub Releases)
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0"),
    ],
    targets: [
        .executableTarget(
            name: "Sottovoce",
            dependencies: [
                .product(name: "WhisperKit", package: "argmax-oss-swift"),
                .product(name: "FluidAudio", package: "FluidAudio"),
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            path: "Sottovoce",
            exclude: ["Sottovoce.entitlements"],
            resources: [
                .copy("Resources/AppIcon.icns")
            ],
            linkerSettings: [
                // scripts/release.sh embeds Sparkle.framework in Contents/Frameworks.
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
            ]
        ),
        .testTarget(
            name: "SottovoceTests",
            dependencies: [
                "Sottovoce",
                .product(name: "WhisperKit", package: "argmax-oss-swift"),
            ],
            path: "Tests/SottovoceTests"
        )
    ]
)
