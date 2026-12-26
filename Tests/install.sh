#!/bin/bash
# Runs install.sh against the local dist archive in a temporary folder.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if pgrep -x -U "$(id -u)" KeepAlive > /dev/null; then
    echo "Quit KeepAlive first; the installer would close it." >&2
    exit 1
fi

export KEEPALIVE_NO_OPEN=1
export KEEPALIVE_APP="$TMP/apps/KeepAlive.app"
export KEEPALIVE_BASE_URL="file://$TMP/release"
mkdir -p "$TMP/apps" "$TMP/release"
cp "$ROOT"/build/KeepAlive.zip "$ROOT"/build/KeepAlive.zip.sha256 "$TMP/release/"

# Read from stdin, as with curl | bash
bash < "$ROOT/install.sh"
codesign --verify --strict "$KEEPALIVE_APP"
echo "PASS fresh install"

touch "$KEEPALIVE_APP/stale"
bash "$ROOT/install.sh"
[[ ! -e "$KEEPALIVE_APP/stale" ]]
[[ "$(ls -A "$TMP/apps")" == "KeepAlive.app" ]]
echo "PASS replaces the old app and leaves nothing behind"

echo "corrupt" >> "$TMP/release/KeepAlive.zip"
if bash "$ROOT/install.sh"; then
    echo "FAIL corrupt download accepted"
    exit 1
fi
codesign --verify --strict "$KEEPALIVE_APP"
[[ "$(ls -A "$TMP/apps")" == "KeepAlive.app" ]]
echo "PASS rejects a corrupt download and keeps the installed app"
