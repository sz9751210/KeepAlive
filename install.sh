#!/bin/bash
# KeepAlive - Installer and updater.
# Downloads the latest release, verifies it, then replaces the installed app.
# The app bundles this script and runs it for menu updates.

set -euo pipefail

readonly BASE_URL="${KEEPALIVE_BASE_URL:-https://github.com/sz9751210/KeepAlive/releases/latest/download}"
readonly BUNDLE_ID="local.keepalive"

WORK_DIR=""
STAGED=""
BACKUP=""
TARGET=""

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

# Restore the previous app if the swap was interrupted.
cleanup() {
    if [[ -n "$BACKUP" && -d "$BACKUP" ]]; then
        if [[ -d "$TARGET" ]]; then rm -rf "$BACKUP"; else mv "$BACKUP" "$TARGET"; fi
    fi
    if [[ -n "$STAGED" ]]; then rm -rf "$STAGED"; fi
    if [[ -n "$WORK_DIR" ]]; then rm -rf "$WORK_DIR"; fi
}

choose_target() {
    if [[ -n "${KEEPALIVE_APP:-}" ]]; then
        printf '%s\n' "$KEEPALIVE_APP"
    elif [[ -w /Applications ]]; then
        printf '%s\n' "/Applications/KeepAlive.app"
    else
        mkdir -p "$HOME/Applications"
        printf '%s\n' "$HOME/Applications/KeepAlive.app"
    fi
}

# -a includes ancestors, which pkill skips by default: during a menu update
# the running app is this script's parent.
quit_running_app() {
    pkill -a -x -U "$(id -u)" KeepAlive || return 0
    local attempt
    for attempt in {1..50}; do
        pgrep -a -x -U "$(id -u)" KeepAlive > /dev/null || return 0
        sleep 0.1
    done
    fail "KeepAlive 無法結束，請手動結束後再試一次"
}

main() {
    [[ "$(uname -s)" == "Darwin" ]] || fail "KeepAlive 只支援 macOS"
    [[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 13 ]] || fail "KeepAlive 需要 macOS 13 或更高版本"

    TARGET="$(choose_target)"
    local parent
    parent="$(dirname "$TARGET")"
    [[ -w "$parent" ]] || fail "無法寫入 $parent"

    trap cleanup EXIT
    trap 'exit 1' INT TERM
    WORK_DIR="$(mktemp -d)"

    echo "下載 KeepAlive..."
    curl -fsSL --retry 2 -o "$WORK_DIR/KeepAlive.zip" "$BASE_URL/KeepAlive.zip" || fail "下載失敗，請檢查網路連線"
    curl -fsSL --retry 2 -o "$WORK_DIR/KeepAlive.zip.sha256" "$BASE_URL/KeepAlive.zip.sha256" || fail "下載失敗，請檢查網路連線"

    (cd "$WORK_DIR" && shasum -a 256 -c KeepAlive.zip.sha256 > /dev/null 2>&1) || fail "檔案驗證失敗，未做任何變更"
    ditto -x -k "$WORK_DIR/KeepAlive.zip" "$WORK_DIR/unpacked" || fail "解壓縮失敗，未做任何變更"

    local app="$WORK_DIR/unpacked/KeepAlive.app" bundle_id version
    codesign --verify --strict "$app" 2> /dev/null || fail "App 簽章驗證失敗，未做任何變更"
    bundle_id="$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")"
    [[ "$bundle_id" == "$BUNDLE_ID" ]] || fail "下載的 App 不正確，未做任何變更"
    version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"

    # Copy next to the target first, so the swap is only two renames.
    STAGED="$parent/.KeepAlive.new.$$"
    ditto "$app" "$STAGED"

    quit_running_app
    if [[ -d "$TARGET" ]]; then
        BACKUP="$parent/.KeepAlive.old.$$"
        mv "$TARGET" "$BACKUP"
    fi
    mv "$STAGED" "$TARGET"

    echo "已安裝 KeepAlive $version 到 $TARGET"
    if [[ -z "${KEEPALIVE_NO_OPEN:-}" ]]; then open "$TARGET"; fi
}

main "$@"
