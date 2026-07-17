// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "EdgePasteboard",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "EdgePasteboard", targets: ["EdgePasteboard"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/sparkle-project/Sparkle",
            exact: "2.9.4"
        )
    ],
    targets: [
        .executableTarget(
            name: "EdgePasteboard",
            dependencies: [
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/EdgePasteboard",
            resources: [
                .process("Localization")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6),
                .unsafeFlags(["-strict-concurrency=complete", "-warn-concurrency"])
            ]
        ),
        .testTarget(
            name: "EdgePasteboardTests",
            dependencies: ["EdgePasteboard"],
            path: "Tests/EdgePasteboardTests",
            swiftSettings: [
                .swiftLanguageMode(.v6),
                .unsafeFlags(["-strict-concurrency=complete", "-warn-concurrency"])
            ]
        )
    ],
    swiftLanguageModes: [.v6]
)
