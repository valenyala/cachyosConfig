#!/usr/bin/env bash
# 03-dotfiles.sh — Symlink all dotfiles and scripts out-of-store (mirrors Home Manager repo.link).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_non_root

D="$REPO_DIR/dotfiles"
S="$REPO_DIR/scripts"

# Canonical path: hyprland.lua, config.fish, ibus.service and the docs all refer to
# ~/.config/cachyos. If the repo was cloned elsewhere (e.g. ~/.config/cachyosConfig),
# point that path at it so those references resolve.
if [ "$REPO_DIR" != "$HOME/.config/cachyos" ]; then
  link_file "$REPO_DIR" "$HOME/.config/cachyos"
fi

# Shell & user environment
link_file "$D/shell/.zshrc"                    "$HOME/.zshrc"
link_file "$D/shell/.zprofile"                 "$HOME/.zprofile"
link_file "$D/fish/config.fish"               "$HOME/.config/fish/config.fish"
link_file "$D/environment.d/10-user-path.conf" "$HOME/.config/environment.d/10-user-path.conf"

# Zathura
link_file "$D/zathura/zathurarc"               "$HOME/.config/zathura/zathurarc"

# X11 fallback & cursor theme
link_file "$D/x11/.xinitrc"                    "$HOME/.xinitrc"
link_file "$D/x11/default-cursor-index.theme"  "$HOME/.icons/default/index.theme"
link_file "$REPO_DIR/cursors/hollow-knight-cursor" "$HOME/.local/share/icons/hollow-knight-cursor"

# Quickshell & Waybar
link_file "$D/quickshell"                      "$HOME/.config/quickshell"
link_file "$D/waybar/config.jsonc"             "$HOME/.config/waybar/config.jsonc"
link_file "$D/waybar/style.css"                "$HOME/.config/waybar/style.css"

# i3 fallback
link_file "$D/i3/config"                       "$HOME/.config/i3/config"

# Terminals
link_file "$D/kitty/kitty.conf"                "$HOME/.config/kitty/kitty.conf"
link_file "$D/wezterm/wezterm.lua"             "$HOME/.config/wezterm/wezterm.lua"

# Rime (IBus)
link_file "$D/rime/default.custom.yaml"        "$HOME/.config/ibus/rime/default.custom.yaml"
link_file "$D/rime/ibus_rime.custom.yaml"      "$HOME/.config/ibus/rime/ibus_rime.custom.yaml"

# Hyprland configs & scripts
link_file "$D/hypr/hyprland.lua"               "$HOME/.config/hypr/hyprland.lua"
link_file "$D/hypr/hyprpaper.conf"             "$HOME/.config/hypr/hyprpaper.conf"
link_file "$D/hypr/hyprlock.conf"              "$HOME/.config/hypr/hyprlock.conf"
link_file "$D/hypr/hypridle.conf"              "$HOME/.config/hypr/hypridle.conf"
link_file "$D/hypr/randomizeWallpapers.sh"     "$HOME/.config/hypr/randomizeWallpapers.sh"

for f in "$D"/hypr/scripts/*.sh; do
  link_file "$f" "$HOME/.config/hypr/scripts/$(basename "$f")"
done

# Keyboard/input switcher scripts in ~/.scripts/
for s in dvorak.sh rime.sh qwerty.sh swich.sh; do
  link_file "$S/$s" "$HOME/.scripts/$s"
done

# Claude & Antigravity statuslines + skills
link_file "$D/claude/statusline.sh" "$HOME/.claude/statusline.sh"
link_file "$D/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
link_file "$D/claude/tmp-cleanup.sh" "$HOME/.claude/tmp-cleanup.sh"
link_file "$D/claude/skills/uv-python/SKILL.md" "$HOME/.claude/skills/uv-python/SKILL.md"
link_file "$D/claude/skills/cli-anything-libreoffice/SKILL.md" "$HOME/.claude/skills/cli-anything-libreoffice/SKILL.md"
link_file "$D/claude/skills/smear/SKILL.md" "$HOME/.claude/skills/smear/SKILL.md"
link_file "$D/claude/skills/immunefi-report/SKILL.md" "$HOME/.claude/skills/immunefi-report/SKILL.md"
link_file "$D/claude/skills/immunefi-recon/SKILL.md" "$HOME/.claude/skills/immunefi-recon/SKILL.md"
for f in "$D"/claude/skills/immunefi-recon/scripts/*.py; do
  link_file "$f" "$HOME/.claude/skills/immunefi-recon/scripts/$(basename "$f")"
done
link_file "$D/antigravity/statusline.sh" "$HOME/.gemini/antigravity-cli/statusline.sh"

# Point each CLI at its statusline. The CLIs rewrite their own settings.json, so
# merge the one key in instead of symlinking the file.
enable_statusline() {
  local settings="$1" script="$2" merged
  mkdir -p "$(dirname "$settings")"
  [ -s "$settings" ] || (umask 077; echo '{}' > "$settings")
  if ! merged="$(jq --arg c "$script" '.statusLine = ((.statusLine // {}) + {type: "command", command: $c})' "$settings")"; then
    warn "Could not parse $settings; statusline not enabled"
    return 0
  fi
  [ "$merged" = "$(jq . "$settings")" ] && return 0
  printf '%s\n' "$merged" > "$settings"
  log "enabled statusline in $settings"
}
enable_statusline "$HOME/.claude/settings.json" "$HOME/.claude/statusline.sh"
enable_statusline "$HOME/.gemini/antigravity-cli/settings.json" "$HOME/.gemini/antigravity-cli/statusline.sh"

# Claude Code SessionEnd hook that deletes the session's .tmp folder. Appended only
# if missing, so other hooks in settings.json are kept.
enable_claude_tmp_cleanup() {
  local settings="$HOME/.claude/settings.json" script="$HOME/.claude/tmp-cleanup.sh" merged
  if ! merged="$(jq --arg c "$script" 'if any(.hooks.SessionEnd[]?.hooks[]?; .command == $c) then .
      else .hooks.SessionEnd += [{hooks: [{type: "command", command: $c, timeout: 10}]}] end' "$settings")"; then
    warn "Could not parse $settings; .tmp cleanup hook not enabled"
    return 0
  fi
  [ "$merged" = "$(jq . "$settings")" ] && return 0
  printf '%s\n' "$merged" > "$settings"
  log "enabled the .tmp cleanup hook in $settings"
}
enable_claude_tmp_cleanup

# HackenProof MCP server for Claude Code, in every project (user scope). ~/.claude.json
# is rewritten by the CLI, so register through it. The API key stays out of the repo:
# hackenproof-headers.sh reads it from ~/.config/hackenproof/api-key.
link_file "$D/claude/mcp/hackenproof-headers.sh" "$HOME/.claude/mcp/hackenproof-headers.sh"

register_claude_mcp() {
  local name="$1" config="$2" claude="$HOME/.local/bin/claude"
  if [ ! -x "$claude" ]; then
    warn "Claude Code not installed; MCP server $name not registered"
    return 0
  fi
  if [ -s "$HOME/.claude.json" ]; then
    jq -e --arg n "$name" --argjson c "$config" '.mcpServers[$n] == $c' "$HOME/.claude.json" >/dev/null && return 0
    if jq -e --arg n "$name" '.mcpServers[$n] != null' "$HOME/.claude.json" >/dev/null; then
      "$claude" mcp remove --scope user "$name" >/dev/null || { warn "could not replace MCP server $name"; return 0; }
    fi
  fi
  if "$claude" mcp add-json --scope user "$name" "$config" >/dev/null; then
    log "registered MCP server $name in Claude Code (user scope)"
  else
    warn "could not register MCP server $name"
  fi
}
register_claude_mcp hackenproof "$(jq -nc --arg h "$HOME/.claude/mcp/hackenproof-headers.sh" \
  '{type: "http", url: "https://mcp.hackenproof.com/mcp", headersHelper: $h}')"

HACKENPROOF_KEY="${XDG_CONFIG_HOME:-$HOME/.config}/hackenproof/api-key"
if [ ! -e "$HACKENPROOF_KEY" ]; then
  install -d -m 700 "$(dirname "$HACKENPROOF_KEY")"
  install -m 600 /dev/null "$HACKENPROOF_KEY"
fi
if [ ! -s "$HACKENPROOF_KEY" ]; then
  warn "HackenProof MCP has no API key: get one at https://dashboard.hackenproof.com/user/profile and paste it into $HACKENPROOF_KEY"
fi

log "Setting executable permissions on all user & hyprland scripts"
chmod +x \
  "$D/hypr/randomizeWallpapers.sh" \
  "$D"/hypr/scripts/*.sh \
  "$D"/quickshell/scripts/*.sh \
  "$D/claude/statusline.sh" \
  "$D/claude/tmp-cleanup.sh" \
  "$D/claude/mcp/hackenproof-headers.sh" \
  "$D/antigravity/statusline.sh" \
  "$S"/*.sh \
  "$REPO_DIR"/user/bin/*

ok "All dotfiles linked and script permissions applied."
