#!/bin/bash
# Run from the checked-out main commit whose Source package workflow produced the archives.
set -euo pipefail
version=${1:?usage: publish-release.sh MAJOR.MINOR.PATCH MAIN_RUN_ID [NOTES.md]}
run=${2:?main run ID required}
repo=Provenance-Emu/PVLogging
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$run" =~ ^[0-9]+$ ]]
root=$(git rev-parse --show-toplevel)
scratch=$(mktemp -d)
cleanup() {
    if [[ -e "$scratch/tag/.git" ]]; then git -C "$root" worktree remove --force "$scratch/tag"; fi
    rm -rf "$scratch"
}
trap cleanup EXIT
run_info=$(gh api "repos/$repo/actions/runs/$run")
source=$(jq -er 'select(.event=="push" and .head_branch=="main" and .conclusion=="success" and .path==".github/workflows/source.yml") | .head_sha' <<<"$run_info")
test "$(git -C "$root" rev-parse HEAD)" = "$source"
test "$(gh api "repos/$repo/git/ref/heads/main" --jq .object.sha)" = "$source"
test -z "$(git -C "$root" status --porcelain --untracked-files=no)"
if [[ -n "$(git ls-remote "https://github.com/$repo.git" "refs/tags/$version")" ]]; then
    echo "The tag $version already exists. Inspect its release before retrying." >&2
    exit 1
fi
gh run download "$run" -R "$repo" -n xcframeworks -D "$scratch/archives"
python3 "$root/scripts/verify-xcframeworks.py" "$scratch/archives"
git -C "$root" worktree add --detach "$scratch/tag" "$source"
python3 - "$scratch/tag/Package.swift" "$scratch/archives" "$version" <<'PY'
from pathlib import Path
import hashlib,sys
manifest, archives = map(Path, sys.argv[1:3])
version=sys.argv[3]
key='let binaryRelease: (version: String, checksums: [String: String])? = '
source=manifest.read_text()
assert source.count(key+'nil')==1
checks=[]
for name in ('PVLoggingDynamic','PVLoggingStatic'):
    archive=archives/(name+'.xcframework.zip')
    digest=hashlib.sha256(archive.read_bytes()).hexdigest()
    assert digest==archive.with_suffix('.zip.sha256').read_text().split()[0]
    checks.append(f'    "{name}": "{digest}"')
manifest.write_text(source.replace(key+'nil', key+'("'+version+'", [\n'+',\n'.join(checks)+'\n])'))
PY
xcrun swift package --package-path "$scratch/tag" dump-package >/dev/null
git -C "$scratch/tag" add Package.swift
git -C "$scratch/tag" commit -m "Release PVLogging $version with verified XCFrameworks"
tag_commit=$(git -C "$scratch/tag" rev-parse HEAD)
git -C "$scratch/tag" push "https://github.com/$repo.git" "$tag_commit:refs/tags/$version"
if [[ -n ${3:-} ]]; then notes=(--notes-file "$3"); else notes=(--generate-notes); fi
gh release create "$version" "$scratch"/archives/*.zip "$scratch"/archives/*.sha256 -R "$repo" \
    --verify-tag --draft --title "PVLogging $version" "${notes[@]}"
gh release view "$version" -R "$repo" --json assets > "$scratch/assets.json"
python3 - "$scratch/assets.json" "$scratch/archives" <<'PY'
from pathlib import Path
import hashlib,json,sys
files={p.name: p for p in Path(sys.argv[2]).iterdir() if p.is_file()}
assets=json.loads(Path(sys.argv[1]).read_text())['assets']
assert len(files)==len(assets)==4 and {a['name'] for a in assets}==set(files)
for asset in assets:
    data=files[asset['name']].read_bytes()
    assert asset['size']==len(data) and asset['digest']=='sha256:'+hashlib.sha256(data).hexdigest()
PY
gh release edit "$version" -R "$repo" --draft=false --latest
gh workflow run verify-release.yml -R "$repo" --ref "$version"
