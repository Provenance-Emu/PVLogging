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
gh run download "$run" -R "$repo" -n xcframeworks -D "$scratch/archives"
python3 "$root/scripts/verify-xcframeworks.py" "$scratch/archives" "$version"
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
remote="https://github.com/$repo.git"
ref="refs/tags/$version"
existing=$(git ls-remote --refs "$remote" "$ref")
if [[ -n "$existing" ]]; then
    git -C "$scratch/tag" fetch --no-tags "$remote" "$ref"
    # Resume only the exact release tree, directly descended from the verified source.
    test "$(git -C "$scratch/tag" show -s --format=%P FETCH_HEAD)" = "$source"
    test "$(git -C "$scratch/tag" rev-parse 'FETCH_HEAD^{tree}')" = "$(git -C "$scratch/tag" write-tree)"
else
    git -C "$scratch/tag" commit -m "Release PVLogging $version with verified XCFrameworks"
    git -C "$scratch/tag" push "$remote" "HEAD:$ref"
fi
if [[ -n ${3:-} ]]; then notes=(--notes-file "$3"); else notes=(--generate-notes); fi
# Listing includes authenticated drafts and propagates API errors before any mutation.
release=$(gh api --paginate "repos/$repo/releases?per_page=100" | jq -sr --arg v "$version"     'add | map(select(.tag_name==$v)) | if length==0 then "missing" elif length==1 then (if .[0].draft then "draft" else "public" end) else error("ambiguous release") end')
if [[ "$release" = missing ]]; then
    gh release create "$version" -R "$repo" --verify-tag --draft --title "PVLogging $version" "${notes[@]}"
    release=draft
fi
if [[ "$release" = draft ]]; then
    gh release upload "$version" "$scratch"/archives/*.zip "$scratch"/archives/*.sha256 -R "$repo" --clobber
fi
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
if [[ "$release" = draft ]]; then gh release edit "$version" -R "$repo" --draft=false --latest; fi
gh workflow run verify-release.yml -R "$repo" --ref "$version"
