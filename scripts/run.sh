#!/usr/bin/env bash
# Starts the proxy in this terminal. Ctrl+C stops it.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root" && exec "$root/bin/cli-proxy-api" -config "$root/config.yaml"
