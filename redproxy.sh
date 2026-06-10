#!/usr/bin/env bash
# redproxy — run any command / fetch a URL through a configured proxy.
#
# Proxy source (configure ONE; secret never hardcoded, never in argv):
#   • CFFI_PROXY=<proxy-url>                 — a literal proxy URL in the env
#   • CFFI_PROXY_REF=op://Vault/Item/field   — a 1Password ref (resolved via `op run`)
# The value is bound to the child ENV (CFFI_PROXY + all_proxy/https_proxy/
# http_proxy) so curl / curl_cffi / python-requests auto-use it. Never printed.
#
# Usage:
#   redproxy                       # self-test: direct vs proxied IP + geo
#   redproxy <url>                 # fetch ONE url through the proxy (cffi_get.sh)
#   redproxy <command> [args...]   # run ANY command proxied
#
# Examples:
#   CFFI_PROXY_REF=op://Personal/MyProxy/credential redproxy
#   CFFI_PROXY='http://user:pass@host:1080' redproxy curl -s https://api.ipify.org
#   redproxy bash ./fetch.sh --json https://example.com/
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CFFI_GET="$HERE/cffi_get.sh"

# _run <command...> — execute the command with the proxy injected into its env.
_run() {
  local ref="${CFFI_PROXY_REF:-}"
  if [ -n "$ref" ] && command -v op >/dev/null 2>&1; then
    op run --env-file=<(printf 'CFFI_PROXY=%s\nall_proxy=%s\nhttps_proxy=%s\nhttp_proxy=%s\n' "$ref" "$ref" "$ref" "$ref") -- "$@"
  elif [ -n "${CFFI_PROXY:-}" ]; then
    all_proxy="$CFFI_PROXY" https_proxy="$CFFI_PROXY" http_proxy="$CFFI_PROXY" CFFI_PROXY="$CFFI_PROXY" "$@"
  else
    echo "redproxy: no proxy configured — set CFFI_PROXY=<url> or CFFI_PROXY_REF=op://Vault/Item/field" >&2
    return 64
  fi
}

if [ "$#" -eq 0 ]; then
  echo "direct  IP : $(curl -s --max-time 12 https://api.ipify.org 2>/dev/null || echo '?')"
  _run bash -c '
    CFFI="${PARSING_VENV:-$HOME/.cache/redfetch/venv}/bin/curl-cffi"
    ip=$("$CFFI" get https://api.ipify.org --impersonate chrome --timeout 25 2>/dev/null)
    geo=$("$CFFI" get http://ip-api.com/json --impersonate chrome --timeout 25 2>/dev/null)
    echo "proxied IP : ${ip:-<no response>}"
    [ -n "$geo" ] && echo "geo        : $(printf "%s" "$geo" | jq -r "\"\(.city), \(.regionName), \(.country)\"" 2>/dev/null)"
  '
  exit $?
fi

# single bare URL → convenience: raw GET through the proxy via cffi_get.sh
if [ "$#" -eq 1 ] && printf '%s' "$1" | grep -qiE '^https?://'; then
  _run bash "$CFFI_GET" "$1"; exit $?
fi

# generic: run whatever command was given, proxied via env
_run "$@"
