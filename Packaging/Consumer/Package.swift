// swift-tools-version:6.0
import Foundation
import PackageDescription

let environment = ProcessInfo.processInfo.environment
let dependency: Package.Dependency
if let version = environment["PVLOGGING_TEST_VERSION"] {
    dependency = .package(url: "https://github.com/Provenance-Emu/PVLogging.git", exact: Version(version)!)
} else {
    dependency = .package(path: environment["PVLOGGING_TEST_PACKAGE"]!)
}
let product = Target.Dependency.product(name: environment["PVLOGGING_TEST_PRODUCT"] ?? "PVLogging", package: "PVLogging")
let core = Target.Dependency.product(name: "PVLoggingCore", package: "PVLogging")
let package = Package(name: "LogClient", platforms: [.macOS(.v14)], products: [.library(name: "FrameworkClient", type: .dynamic, targets: ["FrameworkClient"])],
    dependencies: [dependency], targets: [
    .target(name: "FrameworkClient", dependencies: [core]),
    .target(name: "ObjCProbe", dependencies: [product], cxxSettings: [
        .unsafeFlags(["-fmodules", "-fcxx-modules"]),
        .define("LOGGING_LEVEL_DEBUG", to: "1", .when(configuration: .debug)),
        .define("LOGGING_LEVEL_VERBOSE", to: "1", .when(configuration: .debug))
    ]),
    .executableTarget(name: "LogClient", dependencies: [product, "ObjCProbe"])
])
