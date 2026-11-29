#!/usr/bin/env bash
# Sets up CLIProxyAPI in this folder. Safe to re-run: existing keys and config are kept.
# Usage: scripts/setup.sh stock    (official release binary + official panel)
#        scripts/setup.sh custom   (builds the patched fork + custom panel; needs git, go, bun)
# Env: PORT (default 8317), FORCE_CONFIG=1 to regenerate config.yaml.
set -euo pipefail
mode="${1:-}"
[[ "$mode" == stock || "$mode" == custom ]] || { echo "usage: $0 stock|custom" >&2; exit 2; }
root="$(cd "$(dirname "$0")/.." && pwd)"
port="${PORT:-8317}"
# shellcheck disable=SC1091
source "$root/fork/UPSTREAM"

umask 077
mkdir -p "$root/.secrets" "$root/bin" "$root/auth"
secret() { # name prefix
  local f="$root/.secrets/$1"
  [[ -s "$f" ]] || printf '%s%s' "$2" "$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n')" > "$f"
  cat "$f"
}
client_key="$(secret client-key.txt sk-)"
management_key="$(secret management-key.txt '')"

config="$root/config.yaml"
if [[ -f "$config" && "${FORCE_CONFIG:-}" != 1 ]]; then
  echo "Keeping existing config.yaml (FORCE_CONFIG=1 regenerates it)."
else
  [[ -f "$config" ]] && cp "$config" "$config.bak-$(date +%Y%m%d%H%M%S)"
  if [[ "$mode" == custom ]]; then strategy=soonest-reset; keep_panel=true; else strategy=round-robin; keep_panel=false; fi
  sed -e "s/__PORT__/$port/" -e "s/__STRATEGY__/$strategy/" -e "s/__DISABLE_PANEL_UPDATE__/$keep_panel/" \
      -e "s/__CLIENT_KEY__/$client_key/" -e "s/__MANAGEMENT_KEY__/$management_key/" \
      "$root/config/config.template.yaml" > "$config"
  echo "Wrote config.yaml for the $mode setup."
fi

if [[ "$mode" == custom ]]; then
  "$root/scripts/build-fork.sh"
else
  version="${SERVER_TAG#v}"
  case "$(uname -s)" in Darwin) os=darwin ;; Linux) os=linux ;; FreeBSD) os=freebsd ;; *) echo "unsupported OS" >&2; exit 1 ;; esac
  case "$(uname -m)" in arm64|aarch64) arch=aarch64 ;; x86_64|amd64) arch=amd64 ;; *) echo "unsupported CPU" >&2; exit 1 ;; esac
  asset="CLIProxyAPI_${version}_${os}_${arch}.tar.gz"
  base="https://github.com/router-for-me/CLIProxyAPI/releases/download/$SERVER_TAG"
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  echo "Downloading $asset ..."
  curl -fsSL -o "$tmp/$asset" "$base/$asset"
  curl -fsSL -o "$tmp/checksums.txt" "$base/checksums.txt"
  expected="$(awk -v a="$asset" '$2 == a { print $1 }' "$tmp/checksums.txt")"
  if command -v sha256sum >/dev/null; then actual="$(sha256sum "$tmp/$asset" | cut -d' ' -f1)"
  else actual="$(shasum -a 256 "$tmp/$asset" | cut -d' ' -f1)"; fi
  [[ -n "$expected" && "$expected" == "$actual" ]] || { echo "Checksum mismatch for $asset" >&2; exit 1; }
  tar -xzf "$tmp/$asset" -C "$tmp" cli-proxy-api
  install -m 755 "$tmp/cli-proxy-api" "$root/bin/cli-proxy-api"
  echo "Installed CLIProxyAPI $SERVER_TAG (checksum verified)."
fi

cat <<EOF

Next:
  1. scripts/login.sh claude   (once per Claude account; also: codex, antigravity, ...)
  2. scripts/run.sh
  3. Point your agents at http://127.0.0.1:$port - see clients/ for snippets.
Client key:     $root/.secrets/client-key.txt
Management key: $root/.secrets/management-key.txt (panel: http://127.0.0.1:$port/management.html)
EOF
