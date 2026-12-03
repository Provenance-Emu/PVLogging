"""Verify both archive variants after extraction, before tagging or embedding."""
from pathlib import Path
import hashlib
import plistlib
import re
import subprocess
import sys
import tempfile

artifacts = Path(sys.argv[1]).resolve()
license_bytes = (Path(__file__).resolve().parents[1] / "LICENSE.md").read_bytes()
platforms = {
    ("ios", ""), ("ios", "simulator"), ("ios", "maccatalyst"), ("macos", ""),
    ("tvos", ""), ("tvos", "simulator"), ("watchos", ""), ("watchos", "simulator"),
    ("xros", ""), ("xros", "simulator"),
}


def uuids(path):
    output = subprocess.check_output(["dwarfdump", "--uuid", path], text=True)
    return set(re.findall(r"UUID: ([\w-]+) \(([^)]+)\)", output))


expected_version = sys.argv[2] if len(sys.argv) > 2 else None
first_versions = None
for variant in ("Dynamic", "Static"):
    name = "PVLogging" + variant
    archive = artifacts / (name + ".xcframework.zip")
    checksum = hashlib.sha256(archive.read_bytes()).hexdigest()
    assert archive.with_suffix(".zip.sha256").read_text().split()[0] == checksum
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["ditto", "-x", "-k", archive, tmp], check=True)
        root = Path(tmp) / (name + ".xcframework")
        libs = plistlib.loads((root / "Info.plist").read_bytes())["AvailableLibraries"]
        assert len(libs) == len(platforms)
        assert {(lib["SupportedPlatform"], lib.get("SupportedPlatformVariant", "")) for lib in libs} == platforms
        for lib in libs:
            directory = root / lib["LibraryIdentifier"]
            framework = directory / lib["LibraryPath"]
            binary = framework / "PVLogging"
            assert (framework / "Headers/PVLoggingObjC.h").is_file()
            assert (framework / "Headers/PVLogging-Swift.h").is_file()
            resources = framework / "Resources" if (framework / "Resources").is_dir() else framework
            info = plistlib.loads((resources / "Info.plist").read_bytes())
            short = info.get("CFBundleShortVersionString")
            build = info.get("CFBundleVersion")
            location = f"{name}/{lib['LibraryIdentifier']}/PVLogging.framework"
            if not isinstance(short, str) or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", short):
                raise ValueError(f"{location}: invalid CFBundleShortVersionString {short!r}")
            if not isinstance(build, str) or not re.fullmatch(r"[1-9][0-9]*(?:\.[0-9]+){0,2}", build):
                raise ValueError(f"{location}: invalid CFBundleVersion {build!r}")
            if expected_version is not None and short != expected_version:
                raise ValueError(f"{location}: expected release {expected_version}, found {short}")
            if first_versions is None:
                first_versions = (short, build)
            elif first_versions != (short, build):
                raise ValueError(f"{location}: {(short, build)} differs from {first_versions}")
            assert (resources / "LICENSE.md").read_bytes() == license_bytes
            assert (resources / "PrivacyInfo.xcprivacy").is_file()
            arches = subprocess.check_output(["lipo", "-archs", binary], text=True).split()
            assert set(arches) == set(lib["SupportedArchitectures"])
            if variant == "Dynamic":
                symbols = directory / lib["DebugSymbolsPath"] / "PVLogging.framework.dSYM"
                ids = uuids(binary)
                assert ids == uuids(symbols) and {arch for _, arch in ids} == set(arches)
                links = subprocess.check_output(["otool", "-L", binary], text=True)
                assert "Logging.framework/Logging" not in links
            else:
                assert "ar archive" in subprocess.check_output(["file", "-L", binary], text=True)
            print(name, lib["LibraryIdentifier"], *arches, f"version {short} build {build}")
    print(name, checksum)
