#!/bin/sh
# The App Store pictures (docs/store): ten portrait screens of the app on the iPhone 17
# Pro Max (1320 x 2868, Apple's large Dynamic Island class), the iPhone 17 (1206 x 2622,
# the medium Dynamic Island class, the one Apple's page names as required) and the iPad
# Pro 13-inch (2064 x 2752, the 13-inch class), from a Release simulator build, the
# status bar at 9:41 with a full battery, the whole framebuffer (no Dynamic Island or
# corners drawn, as a device's own screenshot), invented names, no words added. Every one
# is play on a pitch (the owner, 2026-11-22: "highlight some of the different scenes in
# the screenshots. no scoresheet -- show gameplay"): the first two sell the game (the
# timed throw, a double falling), then the scenes that look most different, the Beach
# first. docs/DISTRIBUTION.md "Screenshots".
#
#   tools/store-snapshots.sh [<app>] [<number>...]
#
# With numbers, only those pictures are retaken (e.g. 9 for the Tournament). Pictures the
# set no longer has are removed from docs/store. Number 3 was a match online until 2.0.0
# (it needed a second player on a local pitch server and still showed the clock); it is
# the Beach now. One simulator at a time: each device is booted, shot and shut down in
# turn (STORE_DEVICES names fewer).
set -eu
cd "$(dirname "$0")/.."
app=${1:-build/dd/Build/Products/Release-iphonesimulator/ThrowingWood.app}
[ $# -gt 0 ] && shift
want=" ${*:-1 2 3 4 5 6 7 8 9 10} "
devices=${STORE_DEVICES:-"iPhone 17 Pro Max|iPhone 17|iPad Pro 13-inch (M5)"}
out=build/store-set
mkdir -p "$out" docs/store
# number: name, the solo tool's shot, and its arguments.
shots='1 meter wound
2 double double
3 beach flight --scene beach
4 camping flight --scene night
5 techno double --scene neon
6 mars wound --scene mars
7 court flight --scene court
8 snow double --scene snow
9 tournament neighboursflight --scene tournament
10 bw double --scene bw'
echo "$devices" | tr '|' '\n' | while read -r phone; do
  echo "$shots" | while read -r n name shot rest; do
    case $want in *" $n "*) ;; *) continue ;; esac
    rm -f "$out"/*.png
    # shellcheck disable=SC2086
    python3 tools/solo-snapshots.py "$app" --capture-only --unmasked --out "$out" --player "Brave Birch" \
      --phone "$phone" --only "$shot" $rest
    for f in "$out"/*.png; do
      device=$(basename "$f" | sed -E 's/^(iphone-17-pro-max|iphone-17|ipad-pro-13)-.*/\1/')
      # one picture a number: an earlier set's picture under another name goes
      find docs/store -name "$device-$n-*.png" ! -name "$device-$n-$name.png" -exec rm {} +
      cp "$f" "docs/store/$device-$n-$name.png"
      # App Store Connect takes no alpha channel; simctl's PNGs have one
      swift tools/flatten-png.swift "docs/store/$device-$n-$name.png"
    done
  done
done
