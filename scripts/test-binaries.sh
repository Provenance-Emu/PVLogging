#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cp -R "$root/Packaging/Consumer" "$scratch/client"
if [[ -z ${PVLOGGING_TEST_VERSION:-} ]]; then
    artifacts=${1:?provide the XCFramework zip directory or set PVLOGGING_TEST_VERSION}
    export PVLOGGING_TEST_PACKAGE="$scratch/PVLogging"
    mkdir -p "$PVLOGGING_TEST_PACKAGE/Packaging"
    cp "$root/Package.swift" "$PVLOGGING_TEST_PACKAGE/"
    cp -R "$root/Packaging/ObjCModule" "$root/Packaging/SwiftLogDependency" "$PVLOGGING_TEST_PACKAGE/Packaging/"
    for variant in Dynamic Static; do
        ditto -x -k "$artifacts/PVLogging$variant.xcframework.zip" "$PVLOGGING_TEST_PACKAGE"
    done
    python3 - "$PVLOGGING_TEST_PACKAGE/Package.swift" <<'PY'
import pathlib, sys
p = pathlib.Path(sys.argv[1])
s = p.read_text().replace('? = nil', '? = ("0.0.0", ["PVLoggingDynamic": "", "PVLoggingStatic": ""])', 1)
start = s.index('.binaryTarget(name: name,')
end = s.index('checksum: checksum)', start) + len('checksum: checksum)')
p.write_text(s[:start]+r'.binaryTarget(name: name, path: "\(name).xcframework")'+s[end:])
PY
fi
cd "$scratch/client"
for product in PVLogging PVLogging-Static PVLogging-Dynamic PVLoggingObjC; do
    export PVLOGGING_TEST_PRODUCT="$product"
    for config in debug release; do
        xcrun swift build -c "$config"
        bin=$(xcrun swift build -c "$config" --show-bin-path)
        deps=$(otool -L "$bin/LogClient")
        if [[ $product == PVLogging-Static ]]; then
            if grep -q '@rpath/PVLogging.framework' <<<"$deps"; then exit 1; fi
        else
            grep -q '@rpath/PVLogging.framework' <<<"$deps"
        fi
        DYLD_FRAMEWORK_PATH="$bin" "$bin/LogClient"
    done
done
