#!/usr/bin/env bash
# fetch.sh — tiered self-hosted web fetcher with anti-bot bypass.
#
# Tiers (cheapest first; escalates only on a detected block):
#   1. curl_cffi   — browser TLS/JA3 impersonation, no JS  (fast, free)
#   2. cloakbrowser — stealth Chromium, renders JS          (heavier, free)
#   + auto-retry through a residential proxy on a block (opt-in via env).
#
# This wrapper:
#   • validates the URL through url-guard.sh (SSRF defense) BEFORE any request
#   • runs the bundled venv python on fetch_tiered.py
#   • returns extracted markdown on stdout; with --json, a meta line on stderr
#
# Usage:
#   bash fetch.sh "<url>"                # light(curl_cffi) -> deep(browser)
#   bash fetch.sh --json "<url>"         # + meta JSON on stderr
#   bash fetch.sh --no-deep "<url>"      # curl_cffi only, never launch browser
#   bash fetch.sh --deep "<url>"         # straight to stealth browser
#   PROXY — prefer the env form (a secret in argv via --proxy is visible in ps):
#     CFFI_PROXY='socks5h://user:pass@host:port' bash fetch.sh "<url>"
#     # or inject from a secrets manager (1Password):
#     op run --env-file=<(echo 'CFFI_PROXY=op://Vault/Item/field') -- bash fetch.sh "<url>"
#
# Exit: 0 ok | 1 blocked/empty | 2 SSRF/url-guard block | 3 deps missing
#       | 4 hard error | 64 usage error
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_PY="${PARSING_VENV:-$HOME/.cache/redfetch/venv}/bin/python"
GUARD="$HERE/url-guard.sh"
PYSCRIPT="$HERE/fetch_tiered.py"

# last arg is the URL; everything before is passthrough flags
if [ "$#" -lt 1 ]; then
  echo "usage: fetch.sh [--deep|--no-deep|--json|--debug|--impersonate X|--timeout N|--proxy URL|--humanize] <url>" >&2
  exit 64
fi
URL="${!#}"

# SSRF guard (vendored url-guard.sh). Forward its stderr (the block reason) so
# legitimate-URL rejections are debuggable; only stdout (OK line) is dropped.
if [ -f "$GUARD" ]; then
  if ! bash "$GUARD" "$URL" >/dev/null; then
    echo "BLOCKED by url-guard: $URL" >&2
    exit 2
  fi
elif [ "${FETCH_ALLOW_NO_GUARD:-0}" = "1" ]; then
  echo "WARN: url-guard.sh not found — SSRF check SKIPPED (FETCH_ALLOW_NO_GUARD=1)" >&2
else
  # FAIL CLOSED: no guard beside fetch.sh and override not set.
  echo "BLOCKED: url-guard.sh not found next to fetch.sh — refusing to fetch unguarded" >&2
  echo "  (set FETCH_ALLOW_NO_GUARD=1 to override; the python layer still re-checks)" >&2
  exit 2
fi

if [ ! -x "$VENV_PY" ]; then
  echo "deps missing: parsing venv not found at $VENV_PY" >&2
  echo "  python3 -m venv ~/.cache/redfetch/venv && ~/.cache/redfetch/venv/bin/pip install curl_cffi trafilatura" >&2
  echo "  (optional deep tier: pip install cloakbrowser — see README)" >&2
  exit 3
fi

exec "$VENV_PY" "$PYSCRIPT" "$@"
