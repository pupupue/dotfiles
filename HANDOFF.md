# HANDOFF — install this setup on the Windows machine

**You are Claude Code running natively on a Windows machine.** Your job is to install the
Claude Code + Neovim config from this repo into the correct Windows locations and verify it.
This must run locally on Windows (a cloud sandbox cannot write to the user's real filesystem).

## Context / what already happened
- This repo (`pupupue/dotfiles`) was created on a Mac to transfer the user's setup to Windows.
- `claude/` and `nvim/` already contain **Windows-ready** configs:
  - rtk hook + permission removed (rtk is a Mac-only binary; do NOT add it back).
  - The Mac-only `entertech` marketplace and its `elasticsearch-logs` plugin were removed
    (they pointed at a Mac filesystem path that doesn't exist here).
  - The statusline is included as a script but **disabled** in `settings.json` (needs `sh`+`jq`).
- There is no "shared instance" — Claude Code is local per machine; this repo IS the sync mechanism.

## Target locations
| repo folder | Windows destination |
|---|---|
| `claude/*` | `%USERPROFILE%\.claude\` |
| `nvim/*`   | `%LOCALAPPDATA%\nvim\`  |

## Steps (PowerShell)
1. Make sure this repo is cloned locally, e.g. `git clone https://github.com/pupupue/dotfiles.git $env:USERPROFILE\dotfiles` and `cd` into it.
2. **Back up any existing config first** (don't clobber silently):
   ```powershell
   if (Test-Path $env:USERPROFILE\.claude\settings.json) { Copy-Item $env:USERPROFILE\.claude\settings.json $env:USERPROFILE\.claude\settings.json.pre-handoff -Force }
   if (Test-Path $env:LOCALAPPDATA\nvim) { Rename-Item $env:LOCALAPPDATA\nvim "nvim.pre-handoff-$([guid]::NewGuid().ToString('N').Substring(0,6))" }
   ```
3. Copy the configs in:
   ```powershell
   New-Item -ItemType Directory -Force $env:USERPROFILE\.claude | Out-Null
   Copy-Item -Recurse -Force claude\* $env:USERPROFILE\.claude\
   New-Item -ItemType Directory -Force $env:LOCALAPPDATA\nvim | Out-Null
   Copy-Item -Recurse -Force nvim\*  $env:LOCALAPPDATA\nvim\
   ```

## Verify (success criteria — check each)
- [ ] `Get-Content $env:USERPROFILE\.claude\settings.json` is valid JSON and has NO `hooks`/`rtk`/`entertech` keys.
- [ ] `$env:USERPROFILE\.claude\CLAUDE.md` exists and contains NO "RTK" section.
- [ ] `$env:USERPROFILE\.claude\skills\commit-message` and `skills\migrate-branch` exist.
- [ ] `$env:LOCALAPPDATA\nvim\init.lua` and `lazy-lock.json` exist.
- [ ] Launch `nvim` once: LazyVim bootstraps and installs plugins pinned by `lazy-lock.json`
      (Mason installs LSP servers as Windows binaries — this takes a minute on first run).
      Run `:checkhealth` and report anything red.
- [ ] Start a new `claude` session: confirm model is `claude-opus-4-8`, theme dark, and the
      `figma` / `typescript-lsp` plugins load (they re-download on first run).

## Out of scope — do NOT do these
- Do NOT install or reference `rtk` (Mac-only).
- Do NOT re-add the `elasticsearch-logs` plugin or `entertech` marketplace.
- Do NOT copy the user's Mac `projects/`, `history.jsonl`, caches, or `settings.local.json` —
  those are machine-specific and were intentionally left out.

## Optional: re-enable the statusline
Only if the user wants it. Requires Git for Windows (`sh`) + `jq` on PATH, then add to settings.json:
```json
"statusLine": { "type": "command", "command": "sh ~/.claude/statusline-command.sh" }
```

## Report back
When done, summarize: what was backed up, what was installed, verify-checklist results, and
anything that needed manual intervention (e.g. missing `jq`, Mason failures).
