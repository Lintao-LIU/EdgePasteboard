// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "EdgePasteboard",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "EdgePasteboard", targets: ["EdgePasteboard"])
    ],
    targets: [
        .executableTarget(
            name: "EdgePasteboard",
            path: "Sources/EdgePasteboard",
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
