# install.ps1 — install Claude Code + Neovim config on Windows.
# Run from the repo root:  powershell -ExecutionPolicy Bypass -File .\install.ps1
$ErrorActionPreference = 'Stop'
$repo = $PSScriptRoot

$claudeDst = Join-Path $env:USERPROFILE '.claude'
$nvimDst   = Join-Path $env:LOCALAPPDATA 'nvim'

# Back up existing config (don't clobber silently)
if (Test-Path (Join-Path $claudeDst 'settings.json')) {
  Copy-Item (Join-Path $claudeDst 'settings.json') (Join-Path $claudeDst 'settings.json.pre-handoff') -Force
  Write-Host "Backed up existing settings.json -> settings.json.pre-handoff"
}
if (Test-Path $nvimDst) {
  $bak = "$nvimDst.pre-handoff-" + ([guid]::NewGuid().ToString('N').Substring(0,6))
  Rename-Item $nvimDst $bak
  Write-Host "Backed up existing nvim config -> $bak"
}

# Install Claude config
New-Item -ItemType Directory -Force $claudeDst | Out-Null
Copy-Item -Recurse -Force (Join-Path $repo 'claude\*') $claudeDst
Write-Host "Installed claude/ -> $claudeDst"

# Install Neovim config
New-Item -ItemType Directory -Force $nvimDst | Out-Null
Copy-Item -Recurse -Force (Join-Path $repo 'nvim\*') $nvimDst
Write-Host "Installed nvim/ -> $nvimDst"

Write-Host ""
Write-Host "Done. Next:" -ForegroundColor Green
Write-Host "  1. Launch 'nvim' once  (LazyVim bootstraps + Mason installs LSPs; takes a minute)"
Write-Host "  2. Start 'claude'      (figma / typescript-lsp plugins re-download on first run)"
