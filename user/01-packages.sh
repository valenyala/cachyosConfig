#!/usr/bin/env bash
# 01-packages.sh — Install official Arch [extra] + AUR packages and apply post-AUR system wiring.
# Ported from programs/* and AUR-hosted system daemons (sunshine, localsend, urserver, ckbcomp).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_non_root

AUR="$(aur_cmd)"

log "Installing official Arch user packages via pacman"
sudo pacman -S --needed --noconfirm \
  kitty wezterm wofi \
  jq imagemagick socat waybar \
  grim slurp wl-clipboard wtype \
  dunst libnotify playerctl brightnessctl pavucontrol network-manager-applet \
  xdg-utils gnome-themes-extra acl openvpn \
  firefox calibre libreoffice-fresh hunspell-en_us hunspell-es_uy vlc obsidian \
  wine winetricks \
  android-tools scrcpy \
  zathura zathura-pdf-mupdf poppler \
  rclone \
  htop github-cli neovim zellij eza bat zoxide starship lazygit glow \
  ripgrep fd fastfetch tree zip unzip ffmpeg direnv fzf \
  go make gcc nodejs npm yarn pnpm rustup uv \
  antigravity-cli \
  jdk-openjdk \
  tree-sitter-cli lua-language-server bash-language-server pyright texlab \
  gobuster sqlmap hydra

# TeX Live full (~5GB download); set SKIP_TEXLIVE=1 to install later
if [ "${SKIP_TEXLIVE:-0}" -eq 0 ]; then
  log "Installing texlive-meta (set SKIP_TEXLIVE=1 to skip)"
  sudo pacman -S --needed --noconfirm texlive-meta
else
  warn "Skipping texlive-meta because SKIP_TEXLIVE=1"
fi

log "Installing AUR packages via $AUR"
AUR_PKGS=(
  sunshine
  dotool
  localsend-bin
  unified-remote-server
  brave-bin
  google-chrome
  ckbcomp
  mdcat
  ffuf
  herdr-bin
  obs-pipewire-audio-capture
  wlrobs
  obs-advanced-scene-switcher
  discordo-git
)
for pkg in "${AUR_PKGS[@]}"; do
  "$AUR" -S --needed --noconfirm "$pkg" || warn "AUR package '$pkg' failed to install — install manually later"
done

# Optional heavier AUR packages (skip by default if SKIP_OPTIONAL_AUR=1)
if [ "${SKIP_OPTIONAL_AUR:-0}" -eq 0 ]; then
  for pkg in medusa android-studio; do
    "$AUR" -S --needed --noconfirm "$pkg" || warn "optional AUR package '$pkg' skipped/failed"
  done
fi

# Post-AUR wiring 1: grant CAP_SYS_ADMIN to sunshine
if command -v sunshine >/dev/null 2>&1; then
  sunshine_bin="$(readlink -f "$(command -v sunshine)")"
  log "Setting cap_sys_admin+p on $sunshine_bin"
  sudo setcap cap_sys_admin+p "$sunshine_bin" || warn "setcap failed on $sunshine_bin"
fi

# Post-AUR wiring 2: symlink /usr/local/bin/urserver for urserver.service
if [ ! -x /usr/local/bin/urserver ] && [ -x /opt/urserver/urserver ]; then
  sudo ln -sf /opt/urserver/urserver /usr/local/bin/urserver
fi

# Post-AUR wiring 3: compile custom TTY console keymap now that ckbcomp is installed
if command -v ckbcomp >/dev/null 2>&1 && [ -f /etc/xkb/symbols/valen ]; then
  log "Compiling TTY console keymap valen-dvorak-alt-intl via ckbcomp"
  sudo install -d -m 0755 /usr/local/share/kbd/keymaps
  ckbcomp -I/etc/xkb -layout valen -variant dvorak-alt-intl \
    | gzip -9 \
    | sudo tee /usr/local/share/kbd/keymaps/valen-dvorak-alt-intl.map.gz >/dev/null
  if [ -d /usr/share/kbd/keymaps/i386/dvorak ]; then
    sudo ln -sf /usr/local/share/kbd/keymaps/valen-dvorak-alt-intl.map.gz \
      /usr/share/kbd/keymaps/i386/dvorak/valen-dvorak-alt-intl.map.gz
  fi
  printf 'KEYMAP=valen-dvorak-alt-intl\nFONT=%s\n' "$CONSOLE_FONT" | sudo tee /etc/vconsole.conf >/dev/null
  sudo systemctl restart systemd-vconsole-setup.service || true
fi

ok "Official and AUR packages installed."
