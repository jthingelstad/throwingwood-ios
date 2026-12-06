#!/bin/bash
# Exercise sync in disposable source and client checkouts.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export KUBB_ENGINE_SOURCE=$temp/upstream
client=$temp/client
engine=ThrowingWoodKit/Sources/KubbEngine/Engine
golden=ThrowingWoodKit/Tests/KubbEngineTests/Fixtures/golden
tag=v$(jq -r .version "$root/$engine/engine.json")

mkdir -p "$client/scripts" "$client/ThrowingWoodKit" "$KUBB_ENGINE_SOURCE/tests/golden"
cp "$root/scripts/vendor-engine.sh" "$client/scripts/"
cp "$root/ThrowingWoodKit/Package.swift" "$client/ThrowingWoodKit/"
cp -R "$root/$engine/." "$KUBB_ENGINE_SOURCE/"
cp "$root/$golden/"{drive.lua,hashes.json} "$KUBB_ENGINE_SOURCE/tests/golden/"
cd "$KUBB_ENGINE_SOURCE"
git init -q
snapshot() {
  git add -A
  git -c user.name=Test -c user.email=test@example.invalid -c commit.gpgsign=false commit -qm snapshot
  git -c tag.gpgSign=false tag -f "$tag" >/dev/null
}
snapshot
sync="$client/scripts/vendor-engine.sh"
"$sync" sync
"$sync" check
diff -qr "$root/$engine" "$client/$engine"
diff -qr "$root/$golden" "$client/$golden"

# Keep recognizable prior data, including legacy paths, to catch partial replacement.
echo previous > "$client/$engine/LICENSE"
echo previous > "$client/$golden/drive.lua"
legacy=$(dirname "$client/$engine")/Supported.swift
echo previous > "$legacy"
cp -R "$client/ThrowingWoodKit" "$temp/before"
expect_failure() {
  if "$sync" sync; then echo "invalid sync unexpectedly succeeded" >&2; exit 1; fi
  diff -qr "$temp/before" "$client/ThrowingWoodKit"
}
rm tests/golden/hashes.json
snapshot
expect_failure
git restore --source=HEAD^ tests/golden/hashes.json
echo modified >> version.lua
snapshot
expect_failure

# Fail the second installation rename after the first has succeeded.
git restore --source=HEAD^ version.lua
snapshot
mkdir "$temp/bin"
cat > "$temp/bin/mv" <<'STUB'
#!/bin/bash
case $1 in */.vendor-engine.sync/golden) exit 1 ;; esac
exec /bin/mv "$@"
STUB
chmod +x "$temp/bin/mv"
PATH="$temp/bin:$PATH" expect_failure
"$sync" sync
"$sync" check
diff -qr "$root/$engine" "$client/$engine"
diff -qr "$root/$golden" "$client/$golden"
[[ ! -e $legacy ]]
