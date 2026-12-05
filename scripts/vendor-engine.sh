#!/bin/bash
# The game engine, vendored from a tagged release of kubb-engine
# (jthingelstad/kubb-engine), byte for byte, as the engine's own docs ask
# (its docs/VERSIONING.md "Releases and vendoring"). The app carries the newest
# engine only (the owner, 2026-12-01: "Just drop backward compatibility and
# playing saved games as a requirement until we get further along";
# docs/ENGINES.md):
#
#   ThrowingWoodKit/Sources/KubbEngine/Engine/   the engine (TAG): core/,
#       pitch/, session/, tune/, version.lua, engine.json (the engine's
#       manifest: its version and a sha256 for every Lua file) and LICENSE
#   ThrowingWoodKit/Tests/KubbEngineTests/Fixtures/golden/   its golden
#       driver and corpus (tests/golden/drive.lua and hashes.json), the hashes
#       its reference platform gives, which the tests must match
#
#   scripts/vendor-engine.sh sync    copy them from the kubb-engine checkout
#                                    beside this repo, at its tag (the tag's
#                                    tree, never the working tree; the
#                                    checkout is only read)
#   scripts/vendor-engine.sh check   the vendored copy is the release its tag
#                                    names: every Lua file as its engine.json
#                                    says, byte for byte, no file missing or
#                                    extra, the corpus recorded by this engine
#                                    version or the release it retains
#                                    (kubb-engine docs/VERSIONING.md), and no
#                                    older engine folder left beside it. Needs
#                                    no kubb-engine checkout (CI runs it)
#
#   scripts/vendor-engine.sh check-artifact path/to/game.app
#                                    check the engine in this built app or archive
#
# To move to a new patch or a new minor: change TAG, run sync, then the tests
# (AGENTS.md); the old minor goes with it.

set -euo pipefail

# The engine every match plays on, decided here and nowhere else (docs/ENGINES.md).
TAG=v1.13.8

root=$(cd "$(dirname "$0")/.." && pwd)
source_dir=${KUBB_ENGINE_SOURCE:-$root/../kubb-engine}
sources=$root/ThrowingWoodKit/Sources/KubbEngine
fixtures=$root/ThrowingWoodKit/Tests/KubbEngineTests/Fixtures
engine=$sources/Engine
golden=$fixtures/golden

minor_of() { local v=${1#v}; echo "${v%.*}"; }

# What is copied: engine paths into the engine's folder, test paths into golden/.
engine_paths=(core pitch session tune version.lua engine.json LICENSE)
golden_files=(drive.lua hashes.json)

sha() { shasum -a 256 "$1" | cut -d' ' -f1; }

# engine.json's "files" map as "<path> <sha256>" lines (it is written one
# entry a line by the engine's tools/manifest.mjs).
manifest_files() {
  sed -nE '/^  "files": \{/,/^  \}/s/^ *"([^"]+\.lua)": "([0-9a-f]{64})",?$/\1 \2/p' "$1/engine.json"
}

json_version() {
  sed -nE 's/^ *"version": "([^"]+)",?$/\1/p' "$1" | head -1
}

# Run on the two golden files copied from the tag. Record both byte digests so a
# different driver or an edited corpus with the same version cannot pass check.
golden_pin() {
  jq -e --arg tag "$TAG" --arg driver "$(sha "$golden/drive.lua")" --arg hashes "$(sha "$golden/hashes.json")" '
    select((.version | type) == "string" and (.matches | type) == "array" and (.matches | length) > 0) |
    {tag: $tag, corpus: .version, matches: (.matches | length), sha256: {"drive.lua": $driver, "hashes.json": $hashes}}
  ' "$golden/hashes.json"
}

sync_engine() {
  local commit count path f
  commit=$(git -C "$source_dir" rev-parse --verify --quiet "$TAG^{commit}") || {
    echo "$source_dir has no tag $TAG; fetch its tags first (git -C $source_dir fetch --tags)." >&2
    exit 1
  }
  rm -rf "$engine" "$golden"
  mkdir -p "$engine" "$golden"
  # Blobs straight from the tag's tree: no working tree, no filters.
  count=0
  while IFS= read -r path; do
    mkdir -p "$engine/$(dirname "$path")"
    git -C "$source_dir" cat-file blob "$commit:$path" > "$engine/$path"
    count=$((count + 1))
  done < <(git -C "$source_dir" ls-tree -r --name-only "$commit" -- "${engine_paths[@]}")
  for f in "${golden_files[@]}"; do
    git -C "$source_dir" cat-file blob "$commit:tests/golden/$f" > "$golden/$f"
  done
  golden_pin > "$golden/pin.json"
  echo "vendored kubb-engine $TAG (${commit:0:7}): $count files, and the golden driver and corpus"
}

check_engine() {
  local version count name want f corpus named
  corpus=none
  [[ -f $engine/engine.json ]] || { fail "no ${engine#"$root"/}/engine.json; run sync"; return; }
  version=$(json_version "$engine/engine.json")
  [[ "v$version" == "$TAG" ]] || fail "engine.json is version $version, the tag is $TAG; run sync"
  count=0
  while read -r name want; do
    count=$((count + 1))
    if [[ ! -f $engine/$name ]]; then
      fail "missing: $name"
    elif [[ $(sha "$engine/$name") != "$want" ]]; then
      fail "changed: $name (vendored files are never edited; fix it in kubb-engine and move to its next tag)"
    fi
  done < <(manifest_files "$engine")
  [[ $count -gt 0 ]] || fail "engine.json names no files"
  # Nothing beside what engine.json names, but its own LICENSE and itself. The
  # list is read once: `manifest_files | grep -q` under pipefail fails whenever
  # grep exits before sed has written everything (SIGPIPE), which on Linux
  # reported most files as extra.
  named=$'\n'$(manifest_files "$engine")
  while IFS= read -r f; do
    name=${f#"$engine"/}
    case $name in engine.json | LICENSE) continue ;; esac
    [[ $named == *$'\n'"$name "* ]] || fail "extra: $name (not in engine.json)"
  done < <(find "$engine" -type f | LC_ALL=C sort)
  [[ -s $engine/LICENSE ]] || fail "missing: LICENSE"
  for f in "${golden_files[@]}"; do [[ -s $golden/$f ]] || fail "missing: golden/$f"; done
  if [[ -s $golden/hashes.json ]]; then
    corpus=$(json_version "$golden/hashes.json")
    if [[ ! -s $golden/pin.json ]] || ! golden_pin | cmp -s - "$golden/pin.json"; then
      fail "golden files differ from the pin for $TAG; run sync"
    fi
  fi
  if [[ $status == 0 ]]; then
    echo "engine $(minor_of "$TAG"): kubb-engine $TAG, $count files match engine.json, golden corpus recorded by $corpus"
  fi
}

status=0
fail() { echo "$*" >&2; status=1; }

case "${1:-}" in
  sync)
    git -C "$source_dir" rev-parse --git-dir > /dev/null
    rm -rf "$sources/Engines" "$fixtures/engines" "$sources/Supported.swift"
    sync_engine
    exec "$0" check
    ;;
  check)
    check_engine
    # The newest engine only: no older engine folder, no list of older engines, and
    # no Engines resource in the package.
    for d in "$sources/Engines" "$fixtures/engines" "$sources/Supported.swift"; do
      [[ ! -e $d ]] || fail "older engine: ${d#"$root"/} (the app carries the newest engine only; run sync)"
    done
    grep -q '\.copy("Engines")' "$root/ThrowingWoodKit/Package.swift" &&
      fail "Package.swift copies Engines; the app carries the newest engine only"
    exit $status
    ;;
  check-artifact)
    artifact=${2:?supply the built app, engine bundle, or archive}
    [[ -d $artifact ]] || { echo "no built artifact: $artifact" >&2; exit 1; }
    bundles=$(find "$artifact" -type d -name 'ThrowingWoodKit_KubbEngine.bundle' -prune)
    [[ -n $bundles ]] || { echo "no engine bundle in $artifact" >&2; exit 1; }
    while IFS= read -r bundle; do
      resources=$bundle
      [[ ! -d $bundle/Contents/Resources ]] || resources=$bundle/Contents/Resources
      [[ ! -e $resources/Engines ]] || fail "older engines in $bundle"
      diff -qr "$engine" "$resources/Engine" || fail "engine in $bundle differs from vendored $TAG"
    done <<< "$bundles"
    exit $status
    ;;
  *)
    echo "usage: scripts/vendor-engine.sh sync | check | check-artifact path" >&2
    exit 64
    ;;
esac
