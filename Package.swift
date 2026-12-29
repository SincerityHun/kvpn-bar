// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "KVPNBar",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "KVPNCore"),
        .executableTarget(name: "kvpnctl", dependencies: ["KVPNCore"]),
        .executableTarget(name: "KVPNBar", dependencies: ["KVPNCore"]),
        .testTarget(name: "KVPNCoreTests", dependencies: ["KVPNCore"])
    ]
)
