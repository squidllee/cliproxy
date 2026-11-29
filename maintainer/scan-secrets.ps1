# Fails if any publishable file in the kit looks like it contains a secret or personal data.
# Pattern checks always run. When the maintainer's live setup is found (-LiveRoot), the real key
# values and account emails from it are searched for literally as well.
param([string]$LiveRoot = (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent))
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

$patterns = [ordered]@{
  'API key'          = 'sk-[A-Za-z0-9_-]{20,}'
  'bcrypt hash'      = '\$2[aby]\$\d\d\$[./A-Za-z0-9]{20,}'
  'GitHub token'     = '\bgh[pousr]_[A-Za-z0-9]{30,}'
  'JWT'              = '\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}'
  'OAuth token field'= '"(access_token|refresh_token|id_token)"\s*:\s*"[^"<]{12,}'
  'home directory'   = '(?i)([A-Z]:[\\/]Users[\\/](?!<|Public)[^\\/<"\s]+|/Users/(?!<|Shared)[a-z0-9._-]+/|/home/(?!<|runner)[a-z0-9._-]+/)'
  'personal email'   = '(?i)[a-z0-9._%+-]+@(gmail|outlook|hotmail|yahoo|icloud|proton(mail)?)\.[a-z.]+'
}

$literals = @()
if (Test-Path (Join-Path $LiveRoot '.secrets')) {
  $literals += Get-ChildItem (Join-Path $LiveRoot '.secrets') -Filter '*.txt' | ForEach-Object { (Get-Content -Raw $_.FullName).Trim() }
}
$liveConfig = Join-Path $LiveRoot 'config.yaml'
if (Test-Path $liveConfig) {
  $literals += Select-String -Path $liveConfig -Pattern '(secret-key|^\s*-)\s*:?\s*"([^"]{16,})"' | ForEach-Object { $_.Matches[0].Groups[2].Value }
}
if (Test-Path (Join-Path $LiveRoot 'auth')) {
  $literals += Get-ChildItem (Join-Path $LiveRoot 'auth') -Filter '*.json' |
    ForEach-Object { [regex]::Matches($_.Name, '[^-]+@[^-]+\.[a-z]+') | ForEach-Object { $_.Value } }
}
$literals = $literals | Where-Object { $_ -and $_.Length -ge 8 } | Sort-Object -Unique

Push-Location $root
try {
  $files = git ls-files -co --exclude-standard
  if ($LASTEXITCODE -ne 0) { throw 'git ls-files failed; run this inside the kit repository' }
} finally { Pop-Location }

$found = 0
foreach ($rel in $files) {
  $path = Join-Path $root $rel
  if (-not (Test-Path $path -PathType Leaf)) { continue }
  $text = [IO.File]::ReadAllText($path)
  foreach ($name in $patterns.Keys) {
    foreach ($m in [regex]::Matches($text, $patterns[$name])) {
      $line = ($text.Substring(0, $m.Index) -split "`n").Count
      Write-Host "${rel}:${line}: possible $name"
      $found++
    }
  }
  foreach ($lit in $literals) {
    if ($text.Contains($lit)) { Write-Host "${rel}: contains a value from your live setup"; $found++ }
  }
}
Push-Location $root
try { $commitEmails = git log --format='%ae%n%ce' 2>$null | Sort-Object -Unique } finally { Pop-Location }
foreach ($email in $commitEmails) {
  if ($email -match $patterns['personal email'] -or $literals -contains $email) {
    Write-Host "commit history: author/committer email $email would be published (use your GitHub noreply address)"
    $found++
  }
}
if ($found) { Write-Error "$found finding(s). Do not publish until they are removed." }
Write-Host "Secret scan clean ($($files.Count) files, $($literals.Count) live values checked)."
