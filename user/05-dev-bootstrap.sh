#!/usr/bin/env bash
# 05-dev-bootstrap.sh — Clone nvim config, install ~/.npm-global Solidity/VSCode LSPs,
# and verify gh/rclone auth status.
# Ported from home.activation.{nvimConfig,nvimNpmTools,ghAuthReminder,gdriveConfigReminder}.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_non_root

# 1. Clone Neovim config if absent
NVIM_DIR="$HOME/.config/nvim"
if [ ! -d "$NVIM_DIR/.git" ]; then
  log "Cloning Neovim config into $NVIM_DIR"
  if ! git clone git@github.com:valenyala/nvim.git "$NVIM_DIR"; then
    warn "Could not clone git@github.com:valenyala/nvim.git (add SSH key to GitHub first, then re-run)"
  fi
else
  log "Neovim config already present at $NVIM_DIR"
fi

# 2. Global npm tools (Solidity + VSCode JSON/HTML/CSS LSPs) in ~/.npm-global
if command -v npm >/dev/null 2>&1; then
  mkdir -p "$HOME/.npm-global"
  export npm_config_prefix="$HOME/.npm-global"
  export PATH="$HOME/.npm-global/bin:$PATH"

  install_npm_tool() {
    local pkg="$1" bin="$2"
    if [ ! -x "$HOME/.npm-global/bin/$bin" ]; then
      log "npm install -g $pkg"
      npm install --global --no-fund --no-audit "$pkg" || warn "failed to install $pkg (offline?)"
    fi
  }

  install_npm_tool "solhint"                                 "solhint"
  install_npm_tool "@nomicfoundation/solidity-language-server" "nomicfoundation-solidity-language-server"
  install_npm_tool "solidity-code-metrics"                   "solidity-code-metrics"
  install_npm_tool "vscode-langservers-extracted"            "vscode-json-language-server"
else
  warn "npm not on PATH — skipping ~/.npm-global tools"
fi

mkdir -p "$HOME/Wallpapers/Games" "$HOME/Screenshots"

if [ ! -f "$HOME/.config/gh/hosts.yml" ]; then
  warn "GitHub CLI not authenticated — run: gh auth login"
fi

if command -v rclone >/dev/null 2>&1; then
  if ! rclone listremotes 2>/dev/null | grep -qx "gdrive:"; then
    warn "rclone remote 'gdrive' not configured — run: rclone config"
  fi
fi

ok "Dev bootstrap and auth checks complete."
