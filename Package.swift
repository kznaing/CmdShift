// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CmdShift",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "CmdShift", targets: ["CmdShift"])
    ],
    targets: [
        .target(
            name: "CmdShiftCore",
            path: "Sources/CmdShiftCore"
        ),
        .executableTarget(
            name: "CmdShift",
            dependencies: ["CmdShiftCore"],
            path: "Sources/CmdShift"
        ),
        .testTarget(
            name: "CmdShiftCoreTests",
            dependencies: ["CmdShiftCore"],
            path: "Tests/CmdShiftCoreTests"
        )
    ]
)
