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
# Every upload is Jamie's call (AGENTS.md, docs/DISTRIBUTION.md).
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
case ${1:-} in
  "") ;;
  --external) external=1 ;;
  *) echo "Usage: scripts/testflight.sh [--external]" >&2; exit 64 ;;
esac

if ! grep -qE '^[[:space:]]*DEVELOPMENT_TEAM[[:space:]]*=[[:space:]]*[A-Z0-9]{10}' Config/Signing.local.xcconfig 2>/dev/null; then
  echo "Put DEVELOPMENT_TEAM = <your team ID> in Config/Signing.local.xcconfig first." >&2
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
repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
auth=()
if [[ -f Config/AppStoreConnect.local ]]; then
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
mkdir -p "$build_dir"
out=$(mktemp -d "$build_dir/run.XXXXXX")
scripts/local-check.sh "$sha" 2>&1 | tee "$out/release-tests.log"
if [[ $(git rev-parse HEAD) != "$sha" || -n $(git status --porcelain) ]]; then
  echo "The checkout changed during the full suite. Start the release again." >&2
  exit 1
fi
if [[ -n ${external:-} ]]; then
  # Apple: builds uploaded as internal only "can only be added to internal
  # tester groups", so an outside testers' build leaves the key out.
  cp "$options" "$out/ExportOptions-external.plist"
  options=$out/ExportOptions-external.plist
  /usr/libexec/PlistBuddy -c "Delete :testFlightInternalTestingOnly" "$options"
  echo "For outside testers too, once Beta App Review passes it."
fi
echo "Throwing Wood $version, build $build ($sha)"
xcodebuild -project ThrowingWood.xcodeproj -scheme ThrowingWood -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$out/ThrowingWood.xcarchive" \
  -allowProvisioningUpdates ${auth[@]+"${auth[@]}"} -quiet archive
archived=$(/usr/libexec/PlistBuddy -c 'Print :ThrowingWoodCommit' "$out/ThrowingWood.xcarchive/Products/Applications/ThrowingWood.app/Info.plist")
if [[ $archived != "$sha" || $(git rev-parse HEAD) != "$sha" || -n $(git status --porcelain) ]]; then
  echo "The archive or checkout differs from the tested commit. Start the release again." >&2
  exit 1
fi
xcodebuild -exportArchive -archivePath "$out/ThrowingWood.xcarchive" \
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
