#!/usr/bin/env bash
# Runs the unit tests. With Command Line Tools only (no Xcode), SwiftPM finds the
# Swift Testing module but not its macro plugin, so pass the plugin path explicitly.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/check-no-network.sh

plugin_dir="$(dirname "$(xcrun --find swift)")/../lib/swift/host/plugins/testing"
if [[ -d "$plugin_dir" ]]; then
  swift test -Xswiftc -plugin-path -Xswiftc "$plugin_dir" "$@"
else
  swift test "$@" # Xcode toolchain: works without the extra flag
fi
