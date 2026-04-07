// swift-tools-version: 5.10
// This manifest exists for SwiftPM build/test support only.
// To run the actual macOS menu bar app, open CodexAccountSwitcher.xcodeproj
// in Xcode and run the CodexAccountSwitcher app target.

import PackageDescription

let package = Package(
    name: "CodexAccountSwitcher",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "CodexAccountSwitcher",
            path: "CodexAccountSwitcher"
        ),
        .testTarget(
            name: "CodexAccountSwitcherTests",
            dependencies: ["CodexAccountSwitcher"],
            path: "CodexAccountSwitcherTests"
        )
    ]
)
