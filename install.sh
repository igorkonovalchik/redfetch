#!/usr/bin/env bash
# install.sh — create the redfetch Python venv and install dependencies.
# Default venv: $HOME/.cache/redfetch/venv (override with $PARSING_VENV).
set -euo pipefail
VENV="${PARSING_VENV:-$HOME/.cache/redfetch/venv}"
WITH_BROWSER=0
[ "${1:-}" = "--with-browser" ] && WITH_BROWSER=1

echo "redfetch · installing into $VENV"
python3 -m venv "$VENV"
"$VENV/bin/pip" install --quiet --upgrade pip
echo "  · curl_cffi + trafilatura …"
"$VENV/bin/pip" install --quiet curl_cffi trafilatura
if [ "$WITH_BROWSER" -eq 1 ]; then
  echo "  · cloakbrowser (deep tier, ~200MB Chromium on first run) …"
  "$VENV/bin/pip" install --quiet cloakbrowser || echo "    (cloakbrowser optional — skipped on failure)"
fi

echo
echo "✅ installed. Verify:"
echo "   PARSING_VENV=$VENV bash $(cd "$(dirname "$0")" && pwd)/fetch-doctor.sh --offline"
echo
echo "Optional: put redproxy on PATH —"
echo "   ln -sf \"$(cd "$(dirname "$0")" && pwd)/redproxy.sh\" ~/.local/bin/redproxy"
