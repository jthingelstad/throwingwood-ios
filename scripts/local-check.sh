#!/bin/bash
# The full suite on this Mac, for one pushed commit, posted to GitHub as the
# `local-tests` commit status on that commit. Everything the full run on main
# (.github/workflows/full.yml) runs, nothing dropped: the vendored engine,
# the version arithmetic, the ThrowingWoodKit tests in Debug and optimized
# (each through test-watch.sh), no Apple libm, and the app's simulator build.
#
#   scripts/local-check.sh [commit]     default HEAD
#
# It refuses a commit no branch on origin contains, builds in a fresh git
# worktree of exactly that commit (removed after), and posts success only when
# every phase passed in this run. Posting is its last step. Nothing here boots
# a simulator: the app is built for the generic simulator destination.
#
#   LOCAL_CHECK_SECONDS   the whole run's limit (default 3600)
set -uo pipefail

context=local-tests
limit=${LOCAL_CHECK_SECONDS:-3600}
here=$(cd "$(dirname "$0")/.." && pwd)
started=$SECONDS

say() { printf '%s\n' "$*" >&2; }
die() { say "local-check: $*"; exit 2; }

command -v gh >/dev/null || die "gh is needed to post the status"
command -v timeout >/dev/null || die "timeout (coreutils) is needed"
gh auth status >/dev/null 2>&1 || die "gh is not signed in"

sha=$(git -C "$here" rev-parse --verify --quiet "${1:-HEAD}^{commit}") || die "no commit ${1:-HEAD}"
git -C "$here" fetch --quiet --prune origin || die "could not fetch origin"
[[ -n $(git -C "$here" for-each-ref --contains="$sha" --format="%(refname)" refs/remotes/origin/ 2>/dev/null) ]] ||
  die "$sha is on no branch on origin: push it first, so the status lands on what others see"
slug=$(cd "$here" && gh repo view --json nameWithOwner --jq .nameWithOwner) || die "could not name the repository"
xcode=$(xcodebuild -version 2>/dev/null | tr '\n' ' ' | sed -E 's/ Build version / (/; s/ $/)/')
[[ -n $xcode ]] || die "no Xcode"

post() { # <state> <description>
  gh api --silent -X POST "repos/$slug/statuses/$sha" \
    -f state="$1" -f context="$context" -f description="${2:0:140}"
}

tmp=$(mktemp -d "${TMPDIR:-/tmp}/tw-local-check.XXXXXX")
work=$tmp/throwingwood-ios
cleanup() {
  git -C "$here" worktree remove --force "$work" 2>/dev/null
  rm -rf "$tmp"
}
interrupted() {
  cleanup
  post failure "interrupted after $(( (SECONDS - started) / 60 ))m, $xcode"
  exit 130
}
trap interrupted INT TERM HUP

git -C "$here" worktree add --quiet --detach "$work" "$sha" || { cleanup; die "could not make a worktree of $sha"; }
say "local-check: $slug at $sha, $xcode, in $work"
post pending "running on a Mac, $xcode" || say "local-check: could not post pending (going on)"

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
phase "no Apple libm" scripts/check-libm.sh
phase "app build" xcodebuild -project ThrowingWood.xcodeproj -scheme ThrowingWood \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build

trap - INT TERM HUP
cleanup
took=$(( SECONDS - started ))
say ""
say "== timings"
for t in "${timings[@]}"; do say "  $t"; done
say "  total: ${took}s"
if [[ $result == success ]]; then
  post success "full suite passed in $((took / 60))m$((took % 60))s, $xcode" || die "the suite passed but the status could not be posted"
  say "local-check: posted success to $sha"
  exit 0
fi
post failure "$failed failed, after $((took / 60))m$((took % 60))s, $xcode" || die "the suite failed at $failed and the status could not be posted"
say "local-check: posted failure to $sha ($failed)"
exit 1
