#!/usr/bin/env bash
# Fails if Sources contain network APIs, URLs or subprocess launching (comment lines excluded).
set -euo pipefail
cd "$(dirname "$0")/.."

pattern='URLSession|NWConnection|URLRequest|http|Process\(|NSTask|posix_spawn|system\(|dlopen'
if grep -rnE --include='*.swift' "$pattern" Sources | grep -vE '^[^:]+:[0-9]+:[[:space:]]*//'; then
  echo "error: forbidden API in Sources (network or subprocess)" >&2
  exit 1
fi
echo "ok: no network or subprocess APIs in Sources"
