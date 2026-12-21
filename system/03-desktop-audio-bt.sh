#!/usr/bin/env bash
# 03-desktop-audio-bt.sh — Hyprland stack, Quickshell, PAM lock, uinput/MD770 udev,
# PipeWire + 32-bit ALSA, Bluetooth + Blueman, IBus + Rime, X11 + i3 fallback, and fonts.
# Ported from nixos/desktop.nix, nixos/audio.nix, nixos/bluetooth.nix, nixos/x11.nix.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

# 1. Hyprland ecosystem + Quickshell + XDG portals + desktop plumbing
log "Installing Hyprland, Quickshell, portals, and desktop services"
pacman_install \
  hyprland \
  hyprpaper \
  hypridle \
  hyprlock \
  hyprpolkitagent \
  hyprshot \
  xdg-desktop-portal \
  xdg-desktop-portal-hyprland \
  xdg-desktop-portal-gtk \
  quickshell \
  xorg-xwayland \
  polkit dconf gvfs \
  ibus ibus-rime

# 2. PAM service for Quickshell lock.qml
log "Installing /etc/pam.d/quickshell-lock"
install_file 0644 "$REPO_DIR/system/etc/pam.d/quickshell-lock" /etc/pam.d/quickshell-lock

# 3. uinput module + group + udev rules (for dotool, urserver, sunshine) + Mistel MD770 udev rule
log "Configuring uinput and Mistel MD770 udev rules"
ensure_group uinput
install_file 0644 "$REPO_DIR/system/etc/modules-load.d/uinput.conf" /etc/modules-load.d/uinput.conf
install_file 0644 "$REPO_DIR/system/etc/udev/rules.d/99-uinput.rules" /etc/udev/rules.d/99-uinput.rules
install_file 0644 "$REPO_DIR/system/etc/udev/rules.d/70-mistel-md770.rules" /etc/udev/rules.d/70-mistel-md770.rules
rm -f /etc/udev/rules.d/99-mistel-md770.rules  # uaccess must be tagged before 73-seat-late.rules
modprobe uinput || true
udevadm control --reload-rules
udevadm trigger

# 4. Audio: PipeWire + WirePlumber + rtkit + 32-bit ALSA/PipeWire plugins (for Steam/Wine)
log "Installing PipeWire, WirePlumber, rtkit, and 32-bit audio plugins"
pacman_install \
  pipewire pipewire-alsa pipewire-pulse wireplumber rtkit \
  lib32-pipewire lib32-alsa-lib
systemctl enable --now rtkit-daemon.service || true

# 5. Bluetooth: BlueZ + Blueman, powerOnBoot (AutoEnable=true)
log "Installing Bluetooth stack and enabling AutoEnable=true"
pacman_install bluez bluez-utils blueman
if [ -f /etc/bluetooth/main.conf ]; then
  if grep -qE '^#?AutoEnable=' /etc/bluetooth/main.conf; then
    sed -i -E 's/^#?AutoEnable=.*/AutoEnable=true/' /etc/bluetooth/main.conf
  else
    printf '\n[Policy]\nAutoEnable=true\n' >> /etc/bluetooth/main.conf
  fi
fi
systemctl enable --now bluetooth.service

# 6. X11 + i3 fallback (manual startx on another VT; greetd stays primary DM)
log "Installing Xorg + i3 + xterm fallback session"
pacman_install \
  xorg-server xorg-xinit xorg-xauth xorg-xrandr xorg-xset \
  i3-wm i3status i3lock dmenu xterm

# 7. Fonts: JetBrainsMono Nerd Font, Noto, Emoji, FontAwesome, Sarasa Gothic
log "Installing system fonts"
pacman_install \
  ttf-jetbrains-mono-nerd \
  noto-fonts noto-fonts-emoji \
  ttf-font-awesome \
  ttf-sarasa-gothic

# System-wide Hollow Knight cursor theme (also symlinked per-user in user/03-dotfiles.sh)
log "Installing hollow-knight-cursor system-wide"
install -d -m 0755 /usr/share/icons/hollow-knight-cursor
cp -a "$REPO_DIR/cursors/hollow-knight-cursor/." /usr/share/icons/hollow-knight-cursor/

fc-cache -f
ok "Desktop stack, audio, Bluetooth, X11/i3 fallback, and fonts configured."
