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
TAG=v1.13.10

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

# Run on the two golden files copied from the tag. Record both byte digests so a
# different driver or an edited corpus with the same version cannot pass check.
golden_pin() {
  jq -e --arg tag "$TAG" --arg driver "$(sha "$1/drive.lua")" --arg hashes "$(sha "$1/hashes.json")" '
    select((.version | type) == "string" and (.matches | type) == "array" and (.matches | length) > 0) |
    {tag: $tag, corpus: .version, matches: (.matches | length), sha256: {"drive.lua": $driver, "hashes.json": $hashes}}
  ' "$1/hashes.json"
}

# The checkout is touched only after both staged directories have passed check_engine.
stage_engine() {
  local commit=$1 engine=$2 golden=$3 path f
  mkdir -p "$engine" "$golden"
  # Blobs straight from the tag's tree: no working tree, no filters.
  git -C "$source_dir" ls-tree -r --name-only "$commit" -- "${engine_paths[@]}" > "$stage/files"
  while IFS= read -r path; do
    mkdir -p "$engine/$(dirname "$path")"
    git -C "$source_dir" cat-file blob "$commit:$path" > "$engine/$path"
  done < "$stage/files"
  for path in "${engine_paths[@]}"; do
    [[ -e $engine/$path ]] || { echo "missing from $TAG: $path" >&2; exit 1; }
  done
  for f in "${golden_files[@]}"; do
    git -C "$source_dir" cat-file blob "$commit:tests/golden/$f" > "$golden/$f"
  done
  golden_pin "$golden" > "$golden/pin.json"
}

check_engine() {
  local engine=$1 golden=$2 version count name want f corpus named
  corpus=none
  [[ -f $engine/engine.json ]] || { fail "no ${engine#"$root"/}/engine.json; run sync"; return; }
  version=$(jq -er .version "$engine/engine.json")
  [[ "v$version" == "$TAG" ]] || fail "engine.json is version $version, the tag is $TAG; run sync"
  # Parse the complete map before checking files, so malformed entries fail validation.
  named=$(jq -er '.files | select(type == "object" and length > 0) | to_entries[] |
    if (.key | test("^[^[:space:]]+[.]lua$") and all(split("/")[]; length > 0 and . != "." and . != "..")) and (.value | test("^[0-9a-f]{64}$"))
    then "\(.key) \(.value)" else error("invalid file in engine manifest") end' "$engine/engine.json") || {
    fail "invalid or empty files map in engine.json"; return;
  }
  count=0
  while read -r name want; do
    count=$((count + 1))
    if [[ ! -f $engine/$name ]]; then
      fail "missing: $name"
    elif [[ $(sha "$engine/$name") != "$want" ]]; then
      fail "changed: $name (vendored files are never edited; fix it in kubb-engine and move to its next tag)"
    fi
  done <<< "$named"
  # Nothing beside what engine.json names, but its own LICENSE and itself.
  named=$'\n'$named
  while IFS= read -r f; do
    name=${f#"$engine"/}
    case $name in engine.json | LICENSE) continue ;; esac
    [[ $named == *$'\n'"$name "* ]] || fail "extra: $name (not in engine.json)"
  done < <(find "$engine" -type f | LC_ALL=C sort)
  [[ -s $engine/LICENSE ]] || fail "missing: LICENSE"
  for f in "${golden_files[@]}"; do [[ -s $golden/$f ]] || fail "missing: golden/$f"; done
  if [[ -s $golden/hashes.json ]]; then
    corpus=$(jq -er .version "$golden/hashes.json")
    if [[ ! -s $golden/pin.json ]] || ! golden_pin "$golden" | cmp -s - "$golden/pin.json"; then
      fail "golden files differ from the pin for $TAG; run sync"
    fi
  fi
  if [[ $status == 0 ]]; then
    echo "engine $(minor_of "$TAG"): kubb-engine $TAG, $count files match engine.json, golden corpus recorded by $corpus"
  fi
}

status=0
fail() { echo "$*" >&2; status=1; }

check_package() {
  [[ -f $root/ThrowingWoodKit/Package.swift ]] || { fail "missing: Package.swift"; return; }
  if grep -q '\.copy("Engines")' "$root/ThrowingWoodKit/Package.swift"; then
    fail "Package.swift copies Engines; the app carries the newest engine only"
  fi
}

# Keep the old engine and fixtures together until the entire install succeeds.
finish_sync() {
  local result=$? i
  trap - EXIT
  trap '' HUP INT TERM
  if [[ $result != 0 && -d $stage/backup ]]; then
    for i in "${!destinations[@]}"; do
      if [[ -e $stage/backup/$i || -L $stage/backup/$i ]]; then
        rm -rf "${destinations[$i]}"
        mv "$stage/backup/$i" "${destinations[$i]}"
      elif [[ -f $stage/absent-$i ]]; then
        rm -rf "${destinations[$i]}"
      fi
    done
  fi
  rm -rf "$stage"
  exit "$result"
}

case "${1:-}" in
  sync)
    commit=$(git -C "$source_dir" rev-parse --verify --quiet "refs/tags/$TAG^{commit}") || {
      echo "$source_dir has no tag $TAG; fetch its tags first." >&2; exit 1;
    }
    stage=$root/.vendor-engine.sync
    mkdir "$stage" || { echo "sync staging directory in use: $stage" >&2; exit 1; }
    destinations=("$engine" "$golden" "$sources/Engines" "$fixtures/engines" "$sources/Supported.swift")
    trap finish_sync EXIT
    trap 'exit 1' HUP INT TERM
    stage_engine "$commit" "$stage/Engine" "$stage/golden"
    check_engine "$stage/Engine" "$stage/golden"
    check_package
    [[ $status == 0 ]] || exit "$status"
    mkdir -p "$sources" "$fixtures" "$stage/backup"
    for i in "${!destinations[@]}"; do
      if [[ -e ${destinations[$i]} || -L ${destinations[$i]} ]]; then
        mv "${destinations[$i]}" "$stage/backup/$i"
      else
        touch "$stage/absent-$i"
      fi
    done
    mv "$stage/Engine" "$engine"
    mv "$stage/golden" "$golden"
    echo "vendored kubb-engine $TAG (${commit:0:7}) and its golden driver and corpus"
    ;;
  check)
    check_engine "$engine" "$golden"
    # The newest engine only: no older engine folder, no list of older engines, and
    # no Engines resource in the package.
    for d in "$sources/Engines" "$fixtures/engines" "$sources/Supported.swift"; do
      [[ ! -e $d ]] || fail "older engine: ${d#"$root"/} (the app carries the newest engine only; run sync)"
    done
    check_package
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
