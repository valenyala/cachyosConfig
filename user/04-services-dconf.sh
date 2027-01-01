#!/usr/bin/env bash
# 04-services-dconf.sh — Install user helper scripts, enable systemd --user units, and apply IBus dconf settings.
# Ported from programs/desktop/{input,polkit,keyboard}.nix, nixos/urserver.nix.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_non_root

mkdir -p "$HOME/.local/bin" "$HOME/.config/systemd/user/hyprpolkitagent.service.d"

# Install user helper binaries
install -m 0755 "$REPO_DIR/user/bin/vkbd-session" "$HOME/.local/bin/vkbd-session"
install -m 0755 "$REPO_DIR/user/bin/vkbd-toggle"  "$HOME/.local/bin/vkbd-toggle"
install -m 0755 "$REPO_DIR/user/bin/downloads-split-images" "$HOME/.local/bin/downloads-split-images"
install -m 0755 "$REPO_DIR/user/bin/downloads-upload-images" "$HOME/.local/bin/downloads-upload-images"

# Link systemd --user units & drop-ins
U="$REPO_DIR/dotfiles/systemd-user"
link_file "$U/ibus.service"                 "$HOME/.config/systemd/user/ibus.service"
link_file "$U/urserver.service"             "$HOME/.config/systemd/user/urserver.service"
link_file "$U/wallpapers-sync.service"      "$HOME/.config/systemd/user/wallpapers-sync.service"
link_file "$U/wallpapers-sync.timer"        "$HOME/.config/systemd/user/wallpapers-sync.timer"
link_file "$U/downloads-split.service"      "$HOME/.config/systemd/user/downloads-split.service"
link_file "$U/downloads-split.timer"        "$HOME/.config/systemd/user/downloads-split.timer"
link_file "$U/downloads-upload.service"     "$HOME/.config/systemd/user/downloads-upload.service"
link_file "$U/downloads-upload.timer"       "$HOME/.config/systemd/user/downloads-upload.timer"
link_file "$U/hyprpolkitagent-restart.conf" "$HOME/.config/systemd/user/hyprpolkitagent.service.d/restart.conf"

if systemctl --user show-environment >/dev/null 2>&1; then
  systemctl --user daemon-reload
  systemctl --user enable hyprpolkitagent.service 2>/dev/null || warn "hyprpolkitagent.service unit not found yet"
  if [ -x /usr/local/bin/urserver ]; then
    systemctl --user enable --now urserver.service || true
  fi
  systemctl --user enable --now wallpapers-sync.timer || warn "could not enable wallpapers-sync.timer"
  systemctl --user enable --now downloads-split.timer downloads-upload.timer || warn "could not enable the downloads timers"
  # Note: ibus.service is intentionally NOT enabled — hyprland.lua starts it
  # after dbus-update-activation-environment so it inherits WAYLAND_DISPLAY.
else
  warn "No active systemd --user bus (run again inside a login session to enable user units)"
fi

if command -v dconf >/dev/null 2>&1; then
  log "Applying IBus dconf settings"
  dconf write /desktop/ibus/general/preload-engines "['xkb:us::eng', 'rime']" || warn "dconf write failed (needs D-Bus session)"
  dconf write /desktop/ibus/general/engines-order "['xkb:us::eng', 'rime']" || true
  dconf write /desktop/ibus/panel/lookup-table-orientation "1" || true
  dconf write /desktop/ibus/panel/use-custom-theme "true" || true
  dconf write /desktop/ibus/panel/custom-theme "'Adwaita-dark'" || true
  dconf write /desktop/ibus/panel/use-custom-font "true" || true
  dconf write /desktop/ibus/panel/custom-font "'Sans 18'" || true
fi

ok "User systemd units, helper scripts, and IBus dconf settings configured."
