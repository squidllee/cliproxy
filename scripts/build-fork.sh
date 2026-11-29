#!/usr/bin/env bash
# Builds the patched server and panel from pinned upstream tags plus fork/*.patch.
# Needs git, Go 1.26+, and Bun.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "$root/fork/UPSTREAM"
for tool in git go bun; do command -v "$tool" >/dev/null || { echo "$tool is required for the custom setup" >&2; exit 1; }; done

# Fresh checkout of $2 with $4 applied. The build dir is owned by this script.
patched_source() { # repo tag dir patch
  [[ -d "$3/.git" ]] || git -c core.autocrlf=false clone -q --depth 1 --branch "$2" "$1" "$3"
  git -C "$3" fetch -q --depth 1 origin tag "$2"
  git -C "$3" -c core.autocrlf=false checkout -q -f "$2"
  git -C "$3" clean -fdq
  git -C "$3" apply --whitespace=nowarn "$4"
}

mkdir -p "$root/build" "$root/bin" "$root/static"

echo "Building server ($SERVER_TAG + fork patch) ..."
patched_source "$SERVER_REPO" "$SERVER_TAG" "$root/build/server" "$root/fork/server.patch"
(cd "$root/build/server" && go build -ldflags "-s -w -X main.Version=$SERVER_VERSION -X main.Commit=$SERVER_TAG-fork" \
  -o "$root/bin/cli-proxy-api" ./cmd/server)

echo "Building panel ($PANEL_TAG + fork patch) ..."
patched_source "$PANEL_REPO" "$PANEL_TAG" "$root/build/panel" "$root/fork/panel.patch"
(cd "$root/build/panel" && bun install --frozen-lockfile && bun run build)
cp "$root/build/panel/dist/index.html" "$root/static/management.html"
echo "Custom server in bin/, custom panel in static/management.html."
