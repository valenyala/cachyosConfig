#!/usr/bin/env bash
# 08-containers-vm-gaming-obs.sh — Socket-activated Docker + weekly prune, VirtualBox (DKMS against
# CachyOS kernel headers), CachyOS gaming stack + Steam/GameMode/MangoHud/Protontricks,
# OBS Studio + v4l2loopback-dkms, and user groups/fish login shell (CachyOS default).
# Ported from nixos/docker.nix, nixos/virtualbox.nix, nixos/steam.nix, nixos/obs.nix, nixos/users.nix.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

mapfile -t HEADER_PKGS < <(detect_kernel_headers)

# 1. Docker (socket-activated + weekly auto-prune + lazydocker)
log "Installing Docker (socket-activated) and lazydocker"
pacman_install docker docker-compose docker-buildx lazydocker
systemctl disable docker.service 2>/dev/null || true
systemctl enable --now docker.socket

install_file 0644 "$REPO_DIR/system/systemd/docker-prune.service" /etc/systemd/system/docker-prune.service
install_file 0644 "$REPO_DIR/system/systemd/docker-prune.timer" /etc/systemd/system/docker-prune.timer
systemctl daemon-reload
systemctl enable docker-prune.timer

# 2. VirtualBox (DKMS built against linux-cachyos-headers)
log "Installing VirtualBox and virtualbox-host-dkms (${HEADER_PKGS[*]})"
pacman_install dkms "${HEADER_PKGS[@]}" virtualbox virtualbox-host-dkms

# 3. Gaming stack: cachyos-gaming-meta (optional) + Steam + GameMode + MangoHud + Protontricks
if [ "${USE_CACHYOS_GAMING_META:-1}" -eq 1 ] && pacman -Si cachyos-gaming-meta >/dev/null 2>&1; then
  log "Installing cachyos-gaming-meta + Steam, GameMode, MangoHud, Protontricks"
  pacman_install cachyos-gaming-meta steam gamemode lib32-gamemode mangohud lib32-mangohud protontricks
else
  log "Installing Steam, GameMode, MangoHud, and Protontricks"
  pacman_install steam gamemode lib32-gamemode mangohud lib32-mangohud protontricks
fi

# 4. OBS Studio + v4l2loopback-dkms virtual camera (/dev/video1, "OBS Cam")
log "Installing OBS Studio and v4l2loopback-dkms"
pacman_install obs-studio v4l2loopback-dkms
install_file 0644 "$REPO_DIR/system/etc/modules-load.d/v4l2loopback.conf" /etc/modules-load.d/v4l2loopback.conf
install_file 0644 "$REPO_DIR/system/etc/modprobe.d/v4l2loopback.conf" /etc/modprobe.d/v4l2loopback.conf

# 5. User groups & login shell (fish, CachyOS default; zsh config kept as fallback)
if id -u "$USERNAME" >/dev/null 2>&1; then
  log "Ensuring user '$USERNAME' has all required groups and fish login shell"
  ensure_user_in_groups "$USERNAME" wheel video audio input uinput docker vboxusers
  FISH_PATH="$(command -v fish)"
  if [ -n "$FISH_PATH" ] && [ "$(getent passwd "$USERNAME" | cut -d: -f7)" != "$FISH_PATH" ]; then
    chsh -s "$FISH_PATH" "$USERNAME"
  fi
else
  warn "User '$USERNAME' does not exist yet — create it first and re-run 08-containers-vm-gaming-obs.sh"
fi

ok "Docker, VirtualBox, CachyOS gaming stack, OBS virtual cam, and user groups configured."
