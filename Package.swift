// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FnSwitch",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure logic: no AppKit / CoreGraphics / Carbon. Unit-tested.
        .target(name: "FnSwitchCore"),
        // Event tap, TIS adapter, menu bar UI, login item.
        .executableTarget(name: "FnSwitch", dependencies: ["FnSwitchCore"]),
        .testTarget(name: "FnSwitchCoreTests", dependencies: ["FnSwitchCore"]),
    ]
)
