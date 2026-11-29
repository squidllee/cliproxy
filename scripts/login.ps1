# Signs one account in through your browser. Run once per account; extra args pass through (e.g. -no-browser).
# Usage: .\scripts\login.ps1 claude   |   .\scripts\login.ps1 codex
param(
  [Parameter(Mandatory)][ValidateSet('claude', 'codex', 'codex-device', 'antigravity', 'kimi', 'kimi-ai', 'xai', 'copilot', 'devin', 'meta')]$Provider,
  [Parameter(ValueFromRemainingArguments)]$Rest
)
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try { & "$root\bin\cli-proxy-api.exe" -config "$root\config.yaml" "-$Provider-login" @Rest } finally { Pop-Location }
