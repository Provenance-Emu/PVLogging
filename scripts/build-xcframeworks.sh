#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
output=${1:?output directory required}
mkdir -p "$output"
output=$(cd "$output" && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
project="$root/Packaging/LoggingFramework.xcodeproj"
dynamic=()
static=()
destinations=("iOS" "iOS Simulator" "tvOS" "tvOS Simulator" "watchOS" "watchOS Simulator" "visionOS" "visionOS Simulator" "macOS" "macOS,variant=Mac Catalyst")
for idx in "${!destinations[@]}"; do
    for variant in Dynamic Static; do
        archive="$scratch/$idx-$variant.xcarchive"
        settings=(CODE_SIGNING_ALLOWED=NO)
        if [[ $variant == Static ]]; then settings+=(MACH_O_TYPE=staticlib); fi
        xcodebuild -quiet archive -project "$project" -scheme PVLogging -configuration Release \
            -destination "generic/platform=${destinations[$idx]}" -archivePath "$archive" \
            -derivedDataPath "$scratch/derived" "${settings[@]}"
        framework="$archive/Products/Library/Frameworks/PVLogging.framework"
        if [[ $variant == Dynamic ]]; then
            dynamic+=(-framework "$framework" -debug-symbols "$archive/dSYMs/PVLogging.framework.dSYM")
        else
            static+=(-framework "$framework")
        fi
    done
    rm -rf "$scratch/derived/Build"
done
for variant in Dynamic Static; do
    name="PVLogging$variant"
    args=("${dynamic[@]}")
    if [[ $variant == Static ]]; then args=("${static[@]}"); fi
    xcodebuild -create-xcframework "${args[@]}" -output "$scratch/$name.xcframework"
    ditto -c -k --keepParent "$scratch/$name.xcframework" "$output/$name.xcframework.zip"
    (cd "$output"; shasum -a 256 "$name.xcframework.zip" > "$name.xcframework.zip.sha256")
done
