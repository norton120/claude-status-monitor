// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ClaudeStatusMonitor",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "ClaudeStatusMonitor",
            path: "Sources/ClaudeStatusMonitor"
        )
    ]
)
