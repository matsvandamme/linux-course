// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LinuxCourseKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "CourseKit", targets: ["CourseKit"]),
        .library(name: "ContainerKit", targets: ["ContainerKit"]),
        .library(name: "ProgressKit", targets: ["ProgressKit"]),
        .executable(name: "verify-content", targets: ["verify-content"]),
    ],
    targets: [
        .target(name: "DesignSystem"),
        .target(name: "CourseKit"),
        .target(name: "ContainerKit", dependencies: ["CourseKit"]),
        .target(name: "ProgressKit"),
        .executableTarget(name: "verify-content", dependencies: ["CourseKit", "ContainerKit"]),
        .testTarget(name: "CourseKitTests", dependencies: ["CourseKit"]),
        .testTarget(name: "ContainerKitTests", dependencies: ["ContainerKit", "CourseKit"]),
        .testTarget(name: "ProgressKitTests", dependencies: ["ProgressKit"]),
        .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystem"]),
    ],
    swiftLanguageModes: [.v6]
)
