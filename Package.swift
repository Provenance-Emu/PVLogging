// swift-tools-version:6.0
// The swift-tools-version declares the minimum version of Swift required to build this package.
import PackageDescription
import Foundation

// The release tag records the checksums of the public archives. Branches build from source.
let binaryRelease: (version: String, checksums: [String: String])? = nil

#if os(Linux)
let loggingProductTargets: [String] = ["PVLogging"]
let extraProducts: [Product] = []
let extraTargets: [Target] = []
#else
let loggingProductTargets: [String] = ["PVLogging", "PVLoggingObjC"]
let extraProducts: [Product] = [
    .library(
        name: "PVLoggingObjC",
        targets: ["PVLogging", "PVLoggingObjC"]),
]
let extraTargets: [Target] = [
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
].map { .library(name: $0.0, targets: [$0.1, "PVLoggingObjC", "PVLoggingDependencies"]) }

let binaryTargets: [Target] = binaryRelease.map { release in
    release.checksums.sorted { $0.key < $1.key }.map { name, checksum in
        .binaryTarget(name: name,
                      url: "https://github.com/Provenance-Emu/PVLogging/releases/download/\(release.version)/\(name).xcframework.zip",
                      checksum: checksum)
    } + [
        .target(name: "PVLoggingObjC", path: "Packaging/ObjCModule", publicHeadersPath: "include"),
        .target(name: "PVLoggingDependencies", dependencies: [.product(name: "Logging", package: "swift-log")],
                path: "Packaging/SwiftLogDependency")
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
            dependencies: [
                .product(name: "Logging", package: "swift-log"),
            ],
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
