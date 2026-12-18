#!/usr/bin/env bash
# Builds build/FnSwitch.app (arm64), signed with hardened runtime and no entitlements.
#
#   ./build-app.sh                                  ad-hoc signature (default)
#   SIGN_IDENTITY="FnSwitch Local" ./build-app.sh   stable identity: Input Monitoring
#                                                   permission survives rebuilds
set -euo pipefail
cd "$(dirname "$0")"

SIGN_IDENTITY="${SIGN_IDENTITY:--}"
OUT_DIR="build"
APP_NAME="FnSwitch.app"

./scripts/check-no-network.sh

swift build -c release --arch arm64
BIN_DIR="$(swift build -c release --arch arm64 --show-bin-path)"

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
APP="$STAGE/$APP_NAME"

# Second line of defense: the linked binary must not import network or subprocess symbols.
if nm -u "$BIN_DIR/FnSwitch" | grep -iE 'URLSession|NSURLConnection|NWConnection|nw_|CFSocket|CFStream|socket|getaddrinfo|posix_spawn|NSTask|execv|fork'; then
  echo "error: binary imports network or subprocess symbols" >&2
  exit 1
fi

mkdir -p "$APP/Contents/MacOS"
cp "$BIN_DIR/FnSwitch" "$APP/Contents/MacOS/FnSwitch"
cp Resources/Info.plist "$APP/Contents/Info.plist"
plutil -lint -s "$APP/Contents/Info.plist"

# --timestamp=none: never contact a timestamp server (no network, even with a real identity).
codesign --force --options runtime --timestamp=none --sign "$SIGN_IDENTITY" "$APP"
codesign --verify --strict --verbose=2 "$APP"

mkdir -p "$OUT_DIR"
rm -rf "${OUT_DIR:?}/$APP_NAME"
ditto "$APP" "$OUT_DIR/$APP_NAME"
echo "Built $OUT_DIR/$APP_NAME (signed with: $SIGN_IDENTITY)"
