#!/usr/bin/env bash
# 06-virtual-screens.sh — WayVNC, Sunshine scripts/config, virtual-screens-place, and sleep.target hooks.
# Ported from nixos/wayvnc.nix, nixos/sunshine.nix, lib/headless-stream.nix, lib/virtual-screens.nix.
# Note: `sunshine` itself is installed from AUR via paru in user/01-packages.sh (makepkg cannot run as root).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

log "Installing wayvnc and virtual screen runtime dependencies"
pacman_install wayvnc jq libnotify iproute2 gawk procps-ng libcap

# Apply cap_sys_admin+p if sunshine is already installed
if command -v sunshine >/dev/null 2>&1; then
  sunshine_bin="$(readlink -f "$(command -v sunshine)")"
  log "Setting cap_sys_admin+p on $sunshine_bin"
  setcap cap_sys_admin+p "$sunshine_bin" || warn "setcap failed on $sunshine_bin"
fi

# Install Sunshine base templates
install_file 0644 "$REPO_DIR/system/etc/sunshine/base.conf" /etc/sunshine/base.conf
install_file 0644 "$REPO_DIR/system/etc/sunshine/apps.json" /etc/sunshine/apps.json
sed -i "s|^encoder = .*|encoder = ${SUNSHINE_ENCODER}|" /etc/sunshine/base.conf
sed -i "s|^sunshine_name = .*|sunshine_name = ${MDNS_HOSTNAME}|" /etc/sunshine/base.conf

# Install user-callable virtual screen scripts into /usr/local/bin
for bin in \
  virtual-screens-place \
  wayvnc-toggle \
  wayvnc-status \
  wayvnc-resume \
  sunshine-server \
  sunshine-kick \
  sunshine-status \
  sunshine-screen-up \
  sunshine-screen-down
do
  install_file 0755 "$REPO_DIR/system/bin/$bin" "/usr/local/bin/$bin"
done

# Install root sleep-hook helpers into /usr/local/libexec
install_file 0755 "$REPO_DIR/system/bin/wayvnc-stop-for-sleep" /usr/local/libexec/wayvnc-stop-for-sleep
install_file 0755 "$REPO_DIR/system/bin/sunshine-stop-for-sleep" /usr/local/libexec/sunshine-stop-for-sleep

# Enable sleep.target stop units (prevent Hyprland screencopy crash on resume)
install_file 0644 "$REPO_DIR/system/systemd/wayvnc-stop-for-sleep.service" /etc/systemd/system/wayvnc-stop-for-sleep.service
install_file 0644 "$REPO_DIR/system/systemd/sunshine-stop-for-sleep.service" /etc/systemd/system/sunshine-stop-for-sleep.service
systemctl daemon-reload
systemctl enable wayvnc-stop-for-sleep.service sunshine-stop-for-sleep.service

ok "WayVNC, Sunshine scripts, virtual-screens-place, and sleep hooks configured."
