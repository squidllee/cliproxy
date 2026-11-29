# Sets up CLIProxyAPI in this folder. Safe to re-run: existing keys and config are kept.
# Usage: .\scripts\setup.ps1 -Mode stock       (official release binary + official panel)
#        .\scripts\setup.ps1 -Mode custom      (builds the patched fork + custom panel; needs git, go, bun)
param(
  [Parameter(Mandatory)][ValidateSet('stock', 'custom')][string]$Mode,
  [int]$Port = 8317,
  [switch]$ForceConfig
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue' # the progress bar makes Invoke-WebRequest very slow
$root = Split-Path $PSScriptRoot -Parent
$upstream = @{}
Get-Content "$root\fork\UPSTREAM" | Where-Object { $_ -match '=' } | ForEach-Object {
  $k, $v = $_ -split '=', 2; $upstream[$k.Trim()] = $v.Trim()
}

function New-Secret([int]$bytes) {
  $buf = New-Object byte[] $bytes
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($buf)
  -join ($buf | ForEach-Object { $_.ToString('x2') })
}

function Get-OrCreateSecret([string]$name, [string]$prefix, [int]$bytes) {
  $path = "$root\.secrets\$name"
  if (-not (Test-Path $path)) { Set-Content -NoNewline -Path $path -Value ($prefix + (New-Secret $bytes)) }
  (Get-Content -Raw $path).Trim()
}

New-Item -ItemType Directory -Force "$root\.secrets", "$root\bin", "$root\auth" | Out-Null
$clientKey = Get-OrCreateSecret 'client-key.txt' 'sk-' 24
$managementKey = Get-OrCreateSecret 'management-key.txt' '' 24

$config = "$root\config.yaml"
if ((Test-Path $config) -and -not $ForceConfig) {
  Write-Host "Keeping existing config.yaml (use -ForceConfig to regenerate it)."
} else {
  if (Test-Path $config) { Copy-Item $config "$config.bak-$(Get-Date -Format yyyyMMddHHmmss)" }
  $isCustom = $Mode -eq 'custom'
  $text = (Get-Content -Raw "$root\config\config.template.yaml").
    Replace('__PORT__', "$Port").
    Replace('__STRATEGY__', $(if ($isCustom) { 'soonest-reset' } else { 'round-robin' })).
    Replace('__DISABLE_PANEL_UPDATE__', $(if ($isCustom) { 'true' } else { 'false' })).
    Replace('__CLIENT_KEY__', $clientKey).
    Replace('__MANAGEMENT_KEY__', $managementKey)
  [IO.File]::WriteAllText($config, $text)
  Write-Host "Wrote config.yaml for the $Mode setup."
}

if ($Mode -eq 'custom') {
  & "$PSScriptRoot\build-fork.ps1"
} else {
  $tag = $upstream.SERVER_TAG
  $version = $tag.TrimStart('v')
  $arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'aarch64' } else { 'amd64' }
  $asset = "CLIProxyAPI_${version}_windows_$arch.zip"
  $base = "https://github.com/router-for-me/CLIProxyAPI/releases/download/$tag"
  $tmp = Join-Path ([IO.Path]::GetTempPath()) "cliproxy-kit-$version"
  New-Item -ItemType Directory -Force $tmp | Out-Null
  Write-Host "Downloading $asset ..."
  Invoke-WebRequest "$base/$asset" -OutFile "$tmp\$asset" -UseBasicParsing
  Invoke-WebRequest "$base/checksums.txt" -OutFile "$tmp\checksums.txt" -UseBasicParsing
  $expected = (Select-String -Path "$tmp\checksums.txt" -Pattern ([regex]::Escape($asset)) | Select-Object -First 1).Line.Split(' ')[0]
  $actual = (Get-FileHash -Algorithm SHA256 "$tmp\$asset").Hash.ToLower()
  if (-not $expected -or $expected -ne $actual) { throw "Checksum mismatch for $asset" }
  Expand-Archive -Force "$tmp\$asset" "$tmp\out"
  Copy-Item -Force "$tmp\out\cli-proxy-api.exe" "$root\bin\cli-proxy-api.exe"
  Write-Host "Installed CLIProxyAPI $tag (checksum verified)."
}

Write-Host ""
Write-Host "Next:"
Write-Host "  1. .\scripts\login.ps1 claude    (once per Claude account; also: codex, antigravity, ...)"
Write-Host "  2. .\scripts\run.ps1             (or scripts\start-hidden.vbs for a windowless background run)"
Write-Host "  3. Point your agents at http://127.0.0.1:$Port - see clients\ for snippets."
Write-Host "Client key:     $root\.secrets\client-key.txt"
Write-Host "Management key: $root\.secrets\management-key.txt (panel: http://127.0.0.1:$Port/management.html)"
