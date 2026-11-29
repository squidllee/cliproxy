# Builds the patched server and panel from pinned upstream tags plus fork\*.patch.
# Needs git, Go 1.26+, and Bun. Stop the proxy first: Windows locks a running exe.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$upstream = @{}
Get-Content "$root\fork\UPSTREAM" | Where-Object { $_ -match '=' } | ForEach-Object {
  $k, $v = $_ -split '=', 2; $upstream[$k.Trim()] = $v.Trim()
}
foreach ($tool in 'git', 'go', 'bun') {
  if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "$tool is required for the custom profile" }
}

function Invoke-Checked([scriptblock]$cmd) {
  & $cmd
  if ($LASTEXITCODE -ne 0) { throw "Command failed ($LASTEXITCODE): $cmd" }
}

# Fresh checkout of $tag with $patch applied. The build dir is owned by this script.
function Get-PatchedSource([string]$repo, [string]$tag, [string]$dir, [string]$patch) {
  if (-not (Test-Path "$dir\.git")) {
    Invoke-Checked { git -c core.autocrlf=false clone -q --depth 1 --branch $tag $repo $dir }
  }
  Invoke-Checked { git -C $dir -c core.autocrlf=false fetch -q --depth 1 origin tag $tag }
  Invoke-Checked { git -C $dir -c core.autocrlf=false checkout -q -f $tag }
  Invoke-Checked { git -C $dir clean -fdq }
  Invoke-Checked { git -C $dir apply --whitespace=nowarn $patch }
}

New-Item -ItemType Directory -Force "$root\build", "$root\bin", "$root\static" | Out-Null

Write-Host "Building server ($($upstream.SERVER_TAG) + fork patch) ..."
$server = "$root\build\server"
Get-PatchedSource $upstream.SERVER_REPO $upstream.SERVER_TAG $server "$root\fork\server.patch"
$ldflags = "-s -w -X main.Version=$($upstream.SERVER_VERSION) -X main.Commit=$($upstream.SERVER_TAG)-fork"
Push-Location $server
try { Invoke-Checked { go build -ldflags $ldflags -o "$root\bin\cli-proxy-api.exe" ./cmd/server } } finally { Pop-Location }

Write-Host "Building panel ($($upstream.PANEL_TAG) + fork patch) ..."
$panel = "$root\build\panel"
Get-PatchedSource $upstream.PANEL_REPO $upstream.PANEL_TAG $panel "$root\fork\panel.patch"
Push-Location $panel
try {
  Invoke-Checked { bun install --frozen-lockfile }
  Invoke-Checked { bun run build }
} finally { Pop-Location }
Copy-Item -Force "$panel\dist\index.html" "$root\static\management.html"
Write-Host "Custom server in bin\, custom panel in static\management.html."
