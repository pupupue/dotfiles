# dotfiles

Claude Code + Neovim (LazyVim) setup, synced across machines.

```
claude/   -> goes into  %USERPROFILE%\.claude\   (Windows)  |  ~/.claude/   (macOS/Linux)
nvim/     -> goes into  %LOCALAPPDATA%\nvim\      (Windows)  |  ~/.config/nvim/ (macOS/Linux)
```

The `claude/` files here are the **Windows-ready** variants: rtk hook/permission removed,
the Mac-only `entertech` marketplace + its `elasticsearch-logs` plugin removed, and the
statusline disabled (see note below).

## Install on Windows

```powershell
git clone https://github.com/pupupue/dotfiles.git $env:USERPROFILE\dotfiles
cd $env:USERPROFILE\dotfiles
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

`install.ps1` backs up any existing config, then copies `claude/` -> `%USERPROFILE%\.claude\`
and `nvim/` -> `%LOCALAPPDATA%\nvim\`. (Or hand it to Claude: "Read HANDOFF.md and do it.")

Then launch `nvim` once — LazyVim will bootstrap and install plugins pinned by
`lazy-lock.json`. Mason will install LSP servers/tools as Windows binaries on first use.

## Notes

- **Statusline**: `claude/statusline-command.sh` is included but NOT enabled in
  `settings.json`, because it needs `sh` + `jq` + `git` on PATH. To re-enable on Windows,
  install Git for Windows (gives `sh`) and `jq`, then add this back to `settings.json`:
  ```json
  "statusLine": { "type": "command", "command": "sh ~/.claude/statusline-command.sh" }
  ```
- **Plugins**: `figma` and `typescript-lsp` are from the official marketplace and work
  cross-platform. They re-download on first run.
- `settings.local.json` (machine-local permission overrides) is intentionally not synced.
