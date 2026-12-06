#!/bin/bash
# Run the full suite on a fresh worktree of one pushed commit.
#   scripts/local-check.sh [commit]     default HEAD
#   LOCAL_CHECK_SECONDS                whole-run timeout, default 3600
# A developer run reports to the terminal. The upload script retains the
# release log and records success on GitHub after Apple accepts the upload.
set -uo pipefail

limit=${LOCAL_CHECK_SECONDS:-3600}
here=$(cd "$(dirname "$0")/.." && pwd)
started=$SECONDS

say() { printf '%s\n' "$*" >&2; }
die() { say "local-check: $*"; exit 2; }

command -v timeout >/dev/null || die "timeout (coreutils) is needed"

sha=$(git -C "$here" rev-parse --verify --quiet "${1:-HEAD}^{commit}") || die "no commit ${1:-HEAD}"
git -C "$here" fetch --quiet --prune origin || die "could not fetch origin"
[[ -n $(git -C "$here" for-each-ref --contains="$sha" --format="%(refname)" refs/remotes/origin/ 2>/dev/null) ]] ||
  die "$sha is on no branch on origin: push it first, so the status lands on what others see"
xcode=$(xcodebuild -version 2>/dev/null | tr '\n' ' ' | sed -E 's/ Build version / (/; s/ $/)/')
[[ -n $xcode ]] || die "no Xcode"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/tw-local-check.XXXXXX")
work=$tmp/throwingwood-ios
cleanup() {
  git -C "$here" worktree remove --force "$work" 2>/dev/null
  rm -rf "$tmp"
}
interrupted() {
  cleanup
  say "local-check: interrupted"
  exit 130
}
trap interrupted INT TERM HUP

git -C "$here" worktree add --quiet --detach "$work" "$sha" || { cleanup; die "could not make a worktree of $sha"; }
say "local-check: testing $sha, $xcode, in $work"

result=success
failed=""
timings=()
phase() { # <name> <command...>
  local name=$1 t0=$SECONDS left
  shift
  left=$(( limit - (SECONDS - started) ))
  if (( left <= 0 )); then
    result=failure; failed=${failed:-"$name (out of time)"}; timings+=("$name: not run"); return
  fi
  say ""
  say "== $name"
  (cd "$work" && timeout "$left" "$@")
  local code=$?
  timings+=("$name: $(( SECONDS - t0 ))s$( (( code )) && echo ", FAILED ($code)")")
  if (( code )); then result=failure; failed=${failed:-$name}; fi
}

phase "vendored engine" scripts/vendor-engine.sh check
phase "version arithmetic" scripts/version.sh test
phase "kit tests, Debug" env WATCH_SECONDS=900 scripts/test-watch.sh swift test --package-path ThrowingWoodKit
phase "kit build, optimized" swift build --build-tests -c release -Xswiftc -enable-testing --package-path ThrowingWoodKit
phase "kit tests, optimized" scripts/test-watch.sh swift test --skip-build -c release -Xswiftc -enable-testing --package-path ThrowingWoodKit
phase "no Apple libm" scripts/check-libm.sh --no-build
phase "iPhone app and scene picker UI tests" xcodebuild -project ThrowingWood.xcodeproj -scheme ThrowingWood \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' -derivedDataPath build/dd \
  -parallel-testing-enabled NO -only-testing:ThrowingWoodUITests CODE_SIGNING_ALLOWED=NO test

phase "app engine bundle" scripts/vendor-engine.sh check-artifact build/dd/Build/Products/Debug-iphonesimulator/ThrowingWood.app

trap - INT TERM HUP
cleanup
took=$(( SECONDS - started ))
say ""
say "== timings"
for t in "${timings[@]}"; do say "  $t"; done
say "  total: ${took}s"
if [[ $result == success ]]; then
  say "local-check: full suite passed for $sha"
  exit 0
fi
say "local-check: $failed failed for $sha"
exit 1
