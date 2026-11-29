# Starts the proxy in this window. Ctrl+C stops it.
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try { & "$root\bin\cli-proxy-api.exe" -config "$root\config.yaml" } finally { Pop-Location }
