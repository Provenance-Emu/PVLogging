# PVLogging

PVLogging provides Swift logging functions, structured channels, signposts, log export and an Objective-C bridge. Its sources and license come from public Provenance develop at [749e61c0](https://github.com/Provenance-Emu/Provenance/tree/749e61c082641492e909282625300b79a56cc10c/PVLogging).

Add the Swift package at `https://github.com/Provenance-Emu/PVLogging.git`. On Apple platforms the version tag supplies prebuilt XCFrameworks. Select one linkage per executable. The default `PVLogging`, `PVLogging-Dynamic` and `PVLoggingObjC` products use the same dynamic framework. `PVLogging-Static` links the archive into the consumer. Each product exposes the original Swift and Objective-C module names and the transitive Apple swift-log dependency.

Downstream Apple frameworks that need PVLogging alone can select `PVLoggingCore` and still write `import PVLogging`. This product omits the transitive Logging product so the final app can link swift-log once. Linux uses swift-log as the implementation backend.

Swift callers can import PVLogging and call ILOG, WLOG, ELOG, DLOG or VLOG. Objective-C and Objective-C++ callers can use `@import PVLoggingObjC;` or `#import <PVLogging/PVLogging.h>`. The Objective-C switches in PVLoggingObjC.h control which macro arguments are evaluated. Define them on the consuming target when using Clang modules.

In a prebuilt Swift client DLOG and VLOG use the caller's Swift assertion configuration. Standard Debug builds evaluate enabled messages and standard Release builds skip them. For a custom build where the DEBUG compilation condition intentionally differs from the assertion configuration, use the source package with `PV_BUILD_FROM_SOURCE=1` to select using DEBUG. PVUnifiedLog.emitPublic takes a caller-owned OSLog and severity for preformatted text intended for public display. Use typed OSLog interpolation for messages with private fields.

Linux builds the Swift targets from source and uses apple/swift-log. Apple deployment minimums are iOS, Catalyst and tvOS 17, watchOS 9, macOS 14 and visionOS 1.

## Verification

Run `swift test` on Linux or `xcrun swift test` on macOS. On a Mac with Xcode and all platform SDKs, `scripts/build-xcframeworks.sh dist` builds both archive variants. Then run `scripts/test-binaries.sh dist` to link and run Swift and Objective-C++ clients of all four products in Debug and Release. Set `PVLOGGING_TEST_VERSION` to run the same checks against a published tag.

## Publishing a release

Every merge to `main` releases the next patch version: the **Release** workflow runs the command below five minutes after the merge's **Source package** run passes. A second merge in that time takes over, and a merge that changes only CI, docs or tests releases nothing. For a minor or major version, run **Release** by hand with the version and the passing run's ID, or run the command yourself.

From the clean main commit whose **Source package** workflow passed, run `scripts/publish-release.sh MAJOR.MINOR.PATCH MAIN_RUN_ID`. An optional third argument supplies a release-notes file. The command validates the hosted archives, publishes a manifest-only tag and verifies the uploaded asset digests. It then starts **Verify published release** on the tag. That job resolves the public SwiftPM dependency and runs the Debug, Release and downstream-framework clients. To repeat that check, dispatch `verify-release.yml` with the version tag as its ref.
