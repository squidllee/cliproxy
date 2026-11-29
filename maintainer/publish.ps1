# Maintainer only: one command to bring the public kit in line with your live setup.
#   1. re-exports fork\*.patch from your server and panel checkouts (committed work only)
#   2. reports settings in your config.yaml that differ from config\config.template.yaml
#   3. runs the secret scan
#   4. commits with your GitHub noreply identity and pushes (skip with -DryRun)
# Usage: .\maintainer\publish.ps1 [-DryRun] [-Message "what changed"]
param(
  [switch]$DryRun,
  [string]$Message = 'Sync with the maintainer setup',
  [string]$LiveRoot = (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent),
  [string]$Identity = 'squidllee <199256621+squidllee@users.noreply.github.com>'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

& "$PSScriptRoot\export.ps1" -ServerDir (Join-Path $LiveRoot 'server') -PanelDir (Join-Path $LiveRoot 'panel')

# Settings that are secret, per machine, or set per mode by setup; they are never synced.
$skip = @(
  'server.server-id', 'server.port', 'server.trusted-proxies', 'management.allow-remote',
  'management.secret-key', 'management.disable-auto-update-panel', 'access.api-keys',
  'oauth.auth-dir', 'routing.strategy'
)

# Flattens the block-style YAML used here into "a.b.c" => "value" (comments and list items dropped).
function Read-Settings([string]$path) {
  $settings = [ordered]@{}
  $stack = New-Object System.Collections.ArrayList
  foreach ($line in Get-Content $path) {
    if ($line -notmatch '^(\s*)([A-Za-z0-9_-]+):\s*(.*)$') { continue }
    $indent = $Matches[1].Length; $key = $Matches[2]
    $value = ($Matches[3] -replace '\s+#.*$', '').Trim()
    while ($stack.Count -and $stack[-1].Indent -ge $indent) { $stack.RemoveAt($stack.Count - 1) }
    $full = (@($stack | ForEach-Object { $_.Key }) + $key) -join '.'
    if ($value) { $settings[$full] = $value } else { [void]$stack.Add([pscustomobject]@{ Indent = $indent; Key = $key }) }
  }
  $settings
}

$liveConfig = Join-Path $LiveRoot 'config.yaml'
if (Test-Path $liveConfig) {
  $live = Read-Settings $liveConfig
  $template = Read-Settings "$root\config\config.template.yaml"
  $drift = @()
  foreach ($k in $live.Keys) {
    if ($skip -contains $k) { continue }
    if (-not $template.Contains($k)) { $drift += "  only in your config:   $k = $($live[$k])" }
    elseif ($template[$k] -ne $live[$k]) { $drift += "  different:             $k = $($live[$k])  (template: $($template[$k]))" }
  }
  foreach ($k in $template.Keys) {
    if ($skip -notcontains $k -and -not $live.Contains($k)) { $drift += "  only in the template:  $k = $($template[$k])" }
  }
  if ($drift) {
    Write-Warning "Config drift. Edit config\config.template.yaml by hand if these should be public:"
    $drift | ForEach-Object { Write-Host $_ }
  } else { Write-Host 'Config template matches your config (secret and per-machine settings excluded).' }
}

Push-Location $root
try {
  if (-not (git status --porcelain)) { Write-Host 'Nothing to publish; the public kit is already in sync.'; return }
  git status --short
  if ($DryRun) { Write-Host 'Dry run: nothing committed or pushed.'; return }
  if ($Identity -notmatch '^(.+?) <(.+)>$') { throw "Identity must look like 'Name <email>'" }
  $name, $email = $Matches[1], $Matches[2]
  git add -A
  git -c "user.name=$name" -c "user.email=$email" commit -q -m $Message
  if ($LASTEXITCODE -ne 0) { throw 'git commit failed' }
  & "$PSScriptRoot\scan-secrets.ps1" # re-run so the new commit's identity is checked too
  git push -q origin HEAD
  if ($LASTEXITCODE -ne 0) { throw 'git push failed' }
  Write-Host "Published $(git rev-parse --short HEAD) to $(git remote get-url origin)"
} finally { Pop-Location }
