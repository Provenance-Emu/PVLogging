// swift-tools-version:6.0
// The swift-tools-version declares the minimum version of Swift required to build this package.
import PackageDescription
import Foundation

// The release tag records the checksums of the public archives. Branches build from source.
let binaryRelease: (version: String, checksums: [String: String])? = ("1.0.0", [
    "PVLoggingDynamic": "fd39f798094299988bb2c6600a8a4f222e07efe134b49aa9f78417d0fe48f56c",
    "PVLoggingStatic": "936e06b5308fa8cf32f4f00f6095d0a511c9fbb47f3e5634391a06fb6fd793bd"
])

let swiftLog: Target.Dependency = .product(name: "Logging", package: "swift-log")
let swiftLogTarget = Target.target(name: "PVLoggingDependencies", dependencies: [swiftLog],
                                   path: "Packaging/SwiftLogDependency")

#if os(Linux)
let coreDependencies: [Target.Dependency] = [swiftLog]
let loggingProductTargets: [String] = ["PVLogging"]
let extraProducts: [Product] = []
let extraTargets: [Target] = []
#else
let coreDependencies: [Target.Dependency] = []
let loggingProductTargets = ["PVLogging", "PVLoggingObjC", "PVLoggingDependencies"]
let extraProducts: [Product] = [
    .library(
        name: "PVLoggingObjC",
        targets: loggingProductTargets),
]
let extraTargets: [Target] = [
    swiftLogTarget,
    .target(
        name: "PVLoggingObjC",
        dependencies: [
            "PVLogging"
        ],
        publicHeadersPath: "include/"
    ),
]
#endif

#if os(Linux)
let useBinaries = false
#else
let useBinaries = binaryRelease != nil && ProcessInfo.processInfo.environment["PV_BUILD_FROM_SOURCE"] == nil
#endif

// Both archives expose the original PVLogging module. SwiftPM selects the archive
// through the chosen product, preserving the requested linkage.
let binaryProducts: [Product] = [
    ("PVLogging", "PVLoggingDynamic"), ("PVLogging-Dynamic", "PVLoggingDynamic"),
    ("PVLoggingObjC", "PVLoggingDynamic"), ("PVLogging-Static", "PVLoggingStatic")
].map { .library(name: $0.0, targets: [$0.1, "PVLoggingObjC", "PVLoggingDependencies"]) } + [
    .library(name: "PVLoggingCore", targets: ["PVLoggingDynamic"])
]

let binaryTargets: [Target] = binaryRelease.map { release in
    release.checksums.sorted { $0.key < $1.key }.map { name, checksum in
        .binaryTarget(name: name,
                      url: "https://github.com/Provenance-Emu/PVLogging/releases/download/\(release.version)/\(name).xcframework.zip",
                      checksum: checksum)
    } + [
        .target(name: "PVLoggingObjC", path: "Packaging/ObjCModule", publicHeadersPath: "include"),
        swiftLogTarget
    ]
} ?? []

let package = Package(
    name: "PVLogging",
    platforms: [
        .iOS(.v17),
        .tvOS(.v17),
        .watchOS(.v9),
        .macOS(.v14),
        .macCatalyst(.v17),
        .visionOS(.v1)
    ],
    products: useBinaries ? binaryProducts : [
        .library(name: "PVLoggingCore", targets: ["PVLogging"]),
        .library(
            name: "PVLogging",
            targets: loggingProductTargets),
        .library(
            name: "PVLogging-Dynamic",
            type: .dynamic,
            targets: loggingProductTargets),
        .library(
            name: "PVLogging-Static",
            type: .static,
            targets: loggingProductTargets),
    ] + extraProducts,
    dependencies: [
        .package(url: "https://github.com/apple/swift-log.git", from: "1.6.0"),
    ],
    targets: useBinaries ? binaryTargets : [
        .target(
            name: "PVLogging",
            dependencies: coreDependencies,
            resources: [.copy("PrivacyInfo.xcprivacy")]
        ),

        // MARK: SwiftPM tests
        .testTarget(
            name: "PVLoggingTests",
            dependencies: ["PVLogging"],
            path: "Tests")
    ] + extraTargets,
    swiftLanguageModes: [.v5, .v6],
    cLanguageStandard: .gnu17,
    cxxLanguageStandard: .gnucxx20
)
