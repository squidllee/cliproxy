#!/usr/bin/env bash
# Signs one account in through your browser. Run once per account; extra args pass through (e.g. -no-browser).
# Usage: scripts/login.sh claude | codex | codex-device | antigravity | kimi | kimi-ai | xai | copilot | devin | meta
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
provider="${1:?usage: $0 <provider> [extra args]}"; shift
case "$provider" in claude|codex|codex-device|antigravity|kimi|kimi-ai|xai|copilot|devin|meta) ;; *) echo "unknown provider: $provider" >&2; exit 2 ;; esac
cd "$root" && exec "$root/bin/cli-proxy-api" -config "$root/config.yaml" "-$provider-login" "$@"
