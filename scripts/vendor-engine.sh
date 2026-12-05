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
  echo "vendored kubb-engine $TAG (${commit:0:7}): $count files, and the golden driver and corpus"
}

check_engine() {
  local version count name want f corpus expected named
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
    # A hash-neutral patch ships the exact corpus of the last release that changed
    # hashes (kubb-engine docs/VERSIONING.md "Release notes"). Arbitrary older
    # corpora are not accepted when moving to another release.
    case $version in
      1.9.1) expected=1.9.0 ;;
      1.13.1 | 1.13.2 | 1.13.3 | 1.13.4 | 1.13.5 | 1.13.6 | 1.13.7 | 1.13.8) expected=1.13.0 ;;
      *) expected=$version ;;
    esac
    [[ $corpus == "$expected" ]] || fail "golden corpus is $corpus, expected $expected; run sync"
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
    # A local build that still holds an engine folder no longer vendored (SwiftPM leaves a
    # resource folder in its bundle when Package.swift stops copying it).
    while IFS= read -r d; do
      fail "stale build: ${d#"$root"/} is an engine no longer vendored; remove that bundle (or the whole build folder) and build again"
    done < <(find "$root/ThrowingWoodKit/.build" "$root/build" -type d -path '*KubbEngine*/Engines' -prune 2>/dev/null)
    exit $status
    ;;
  *)
    echo "usage: scripts/vendor-engine.sh sync | check" >&2
    exit 64
    ;;
esac
