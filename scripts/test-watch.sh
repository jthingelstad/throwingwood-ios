#!/bin/bash
# Runs a test command and, if it is still going after WATCH_SECONDS (480),
# prints where each test process is stuck and fails. `swift test` holds its
# output until the process ends, so a stalled run otherwise shows nothing
# until the job's own timeout.
#
#   scripts/test-watch.sh swift test --package-path ThrowingWoodKit
set -uo pipefail
limit=${WATCH_SECONDS:-480}
"$@" &
run=$!
waited=0
while kill -0 "$run" 2>/dev/null && [ "$waited" -lt "$limit" ]; do
  sleep 5
  waited=$((waited + 5))
done
if ! kill -0 "$run" 2>/dev/null; then
  wait "$run"
  exit $?
fi
# Walk only this command's family. Other checkouts can be testing on this Mac.
stop_tree() {
  local pid=$1 child command
  for child in $(pgrep -P "$pid" || true); do
    stop_tree "$child"
  done
  command=$(ps -o comm= -p "$pid") || return 0
  case "$command" in
    *swiftpm-testing*|*swiftpm-xctest*|*PackageTests*)
      echo "== process $pid: $command" >&2
      sample "$pid" 3 -mayDie 2>/dev/null | sed -n '/^Call graph:/,/^Total number in stack/p' | head -400 >&2
      ;;
  esac
  kill "$pid" 2>/dev/null || true
}
echo "Still running after ${waited}s. Sampling stalled tests:" >&2
stop_tree "$run"
exit 1
