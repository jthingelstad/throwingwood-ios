#!/bin/bash
# Archives Throwing Wood for the App Store and uploads it to TestFlight,
# for internal testers only (Config/ExportOptions-TestFlight.plist). Builds
# come from a clean commit on main: Apple's build number is the commit
# count, so it only goes up, and the app's Info.plist names the commit.
#
#   scripts/testflight.sh               internal testers only
#   scripts/testflight.sh --external    a build outside testers can get too,
#                                       once Apple's Beta App Review passes it
#
#   scripts/testflight.sh --visionos --archive-only    signed local headset candidate
#   scripts/testflight.sh --visionos                   internal visionOS upload
#
#   scripts/testflight.sh --tvos --archive-only        signed local Apple TV candidate
#   scripts/testflight.sh --tvos                       internal tvOS upload
#
# See AGENTS.md and docs/DISTRIBUTION.md for distribution ownership.
#
# Needs the team in Config/Signing.local.xcconfig and the app made in App
# Store Connect for com.throwingwood.app. Signing is automatic: either the
# developer account signed in to Xcode (Settings > Accounts), which only a
# login session (Terminal) has, or an App Store Connect API key, which
# works from any shell: a team key with the Admin role (Apple's
# cloud-managed distribution certificate takes Admin), its
# AuthKey_<key id>.p8 in ~/.appstoreconnect/private_keys, and its ids in
# Config/AppStoreConnect.local, which git ignores:
#   ASC_KEY_ID=<key id>
#   ASC_ISSUER_ID=<issuer id>
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

options=Config/ExportOptions-TestFlight.plist
platform=iOS
scheme=ThrowingWood
archive_only=0
external=0
usage() { echo "Usage: scripts/testflight.sh [--visionos | --tvos] [--external | --archive-only]"; }
for arg in "$@"; do
  case $arg in
    --visionos) platform=visionOS; scheme=ThrowingWoodVision ;;
    --tvos) platform=tvOS; scheme=ThrowingWoodTV ;;
    --external) external=1 ;;
    --archive-only) archive_only=1 ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; exit 64 ;;
  esac
done
if (( archive_only && external )); then usage >&2; exit 64; fi

signing=${THROWINGWOOD_SIGNING_CONFIG:-$root/Config/Signing.local.xcconfig}
if ! grep -qE '^[[:space:]]*DEVELOPMENT_TEAM[[:space:]]*=[[:space:]]*[A-Z0-9]{10}' "$signing" 2>/dev/null; then
  echo "Set DEVELOPMENT_TEAM in Config/Signing.local.xcconfig or point THROWINGWOOD_SIGNING_CONFIG at your local signing config." >&2
  exit 1
fi
if [[ -n $(git status --porcelain) ]]; then
  echo "The checkout has changes. TestFlight builds come from a clean commit." >&2
  exit 1
fi
git fetch -q origin main
if ! git merge-base --is-ancestor HEAD origin/main; then
  echo "This commit isn't on main. TestFlight builds come from main." >&2
  exit 1
fi

sha=$(git rev-parse HEAD)
build=$(git rev-list --count "$sha")
version=$(scripts/version.sh)
# Identify the destination before uploading so an unavailable GitHub client is
# found while the operation can still be retried without another Apple build.
if (( ! archive_only )); then repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner); fi
auth=()
if [[ $archive_only == 0 && -f Config/AppStoreConnect.local ]]; then
  key_id=$(sed -nE 's/^ASC_KEY_ID=([A-Z0-9]+)$/\1/p' Config/AppStoreConnect.local)
  issuer=$(sed -nE 's/^ASC_ISSUER_ID=([0-9a-f-]+)$/\1/p' Config/AppStoreConnect.local)
  key=$HOME/.appstoreconnect/private_keys/AuthKey_$key_id.p8
  if [[ -z $key_id || -z $issuer || ! -f $key ]]; then
    echo "Config/AppStoreConnect.local needs ASC_KEY_ID and ASC_ISSUER_ID, and the key in $HOME/.appstoreconnect/private_keys." >&2
    exit 1
  fi
  auth=(-authenticationKeyPath "$key" -authenticationKeyID "$key_id" -authenticationKeyIssuerID "$issuer")
fi

build_dir=$root/build/testflight/$version-$build
if [[ $platform != iOS ]]; then build_dir=$build_dir/$platform; fi
mkdir -p "$build_dir"
out=$(mktemp -d "$build_dir/run.XXXXXX")
scripts/local-check.sh "$sha" 2>&1 | tee "$out/release-tests.log"
if [[ $(git rev-parse HEAD) != "$sha" || -n $(git status --porcelain) ]]; then
  echo "The checkout changed during the full suite. Start the release again." >&2
  exit 1
fi
if (( external )); then
  # Apple: builds uploaded as internal only "can only be added to internal
  # tester groups", so an outside testers' build leaves the key out.
  cp "$options" "$out/ExportOptions-external.plist"
  options=$out/ExportOptions-external.plist
  /usr/libexec/PlistBuddy -c "Delete :testFlightInternalTestingOnly" "$options"
  echo "For outside testers too, once Beta App Review passes it."
fi
archive="$out/$scheme.xcarchive"
echo "Throwing Wood for $platform $version, build $build ($sha)"
provision=()
if (( ! archive_only )); then provision=(-allowProvisioningUpdates); fi
xcodebuild -project ThrowingWood.xcodeproj -scheme "$scheme" -configuration Release \
  -destination "generic/platform=$platform" -archivePath "$archive" -xcconfig "$signing" \
  ${provision[@]+"${provision[@]}"} ${auth[@]+"${auth[@]}"} -quiet archive
app="$archive/Products/Applications/$scheme.app"
archived=$(/usr/libexec/PlistBuddy -c 'Print :ThrowingWoodCommit' "$app/Info.plist")
if [[ $archived != "$sha" || $(git rev-parse HEAD) != "$sha" || -n $(git status --porcelain) ]]; then
  echo "The archive or checkout differs from the tested commit. Start the release again." >&2
  exit 1
fi
codesign --verify --deep --strict "$app"
if (( archive_only )); then
  echo "Verified signed archive: $archive"
  exit 0
fi
xcodebuild -exportArchive -archivePath "$archive" \
  -exportOptionsPlist "$options" -exportPath "$out/export" \
  -allowProvisioningUpdates ${auth[@]+"${auth[@]}"}
echo "Uploaded. App Store Connect takes a few minutes to process it; then it is in TestFlight."
# App Store promotion uses this same binary and commit. If GitHub is down
# after upload, repeat only the command printed here.
status=(gh api --silent -X POST "repos/$repo/statuses/$sha"
  -f state=success -f context=release-tests -f description="Full Mac suite passed for Throwing Wood $version build $build")
if ! "${status[@]}"; then
  echo "Build $build uploaded. Restore the release record without uploading again:" >&2
  printf ' %q' "${status[@]}" >&2
  printf '\n' >&2
  exit 1
fi
