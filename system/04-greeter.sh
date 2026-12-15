#!/usr/bin/env bash
# 04-greeter.sh — greetd + patched gtkgreet 0.8 (focus-monitor + remember-user + bare idle screens)
# running inside minimal Hyprland with per-monitor rotating wallpapers.
# Ported from nixos/greeter.nix.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

log "Installing greetd and gtkgreet build dependencies"
pacman_install \
  greetd \
  meson ninja gcc pkgconf \
  gtk3 gtk-layer-shell json-c scdoc git

# Ensure greeter user exists and has GPU + input permissions
if ! id -u greeter >/dev/null 2>&1; then
  useradd -r -M -s /sbin/nologin greeter
fi
ensure_user_in_groups greeter video input

# Build patched gtkgreet into /usr/local/bin/gtkgreet (idempotent check via --focus-monitor flag)
if [ ! -x /usr/local/bin/gtkgreet ] || ! /usr/local/bin/gtkgreet --help 2>&1 | grep -q -- '--focus-monitor'; then
  log "Building patched gtkgreet v${GTKGREET_VERSION} from source"
  tmpdir="$(mktemp -d)"
  trap 'rm -rf "$tmpdir"' EXIT

  git clone --depth 1 --branch "$GTKGREET_VERSION" \
    https://github.com/kennylevinsen/gtkgreet.git "$tmpdir/gtkgreet" \
    || git clone --depth 1 --branch "$GTKGREET_VERSION" \
         https://git.sr.ht/~kennylevinsen/gtkgreet "$tmpdir/gtkgreet"

  (
    cd "$tmpdir/gtkgreet"
    patch -p1 < "$REPO_DIR/patches/gtkgreet-focus-and-remember-user.patch"
    meson setup build -Dlayershell=enabled --prefix=/usr/local
    ninja -C build
    ninja -C build install
  )
  rm -rf "$tmpdir"
  trap - EXIT
else
  log "Patched /usr/local/bin/gtkgreet already installed — skipping build"
fi

# Deploy /etc/greetd configs
log "Installing /etc/greetd configuration and greeter helper scripts"
install_file 0644 "$REPO_DIR/system/etc/greetd/config.toml" /etc/greetd/config.toml
install_file 0644 "$REPO_DIR/system/etc/greetd/gtkgreet.css" /etc/greetd/gtkgreet.css
install_file 0644 "$REPO_DIR/system/etc/greetd/hyprland-greeter.lua" /etc/greetd/hyprland-greeter.lua
install_file 0644 "$REPO_DIR/system/etc/greetd/hyprpaper.conf" /etc/greetd/hyprpaper.conf

install_file 0755 "$REPO_DIR/system/bin/greeter/greeter-session" /usr/local/libexec/greeter/greeter-session
install_file 0755 "$REPO_DIR/system/bin/greeter/gtkgreet-run" /usr/local/libexec/greeter/gtkgreet-run
install_file 0755 "$REPO_DIR/system/bin/greeter/stage-wallpapers.sh" /usr/local/libexec/greeter/stage-wallpapers.sh
install_file 0755 "$REPO_DIR/system/bin/greeter/apply-wallpapers.sh" /usr/local/libexec/greeter/apply-wallpapers.sh

sed -i "s|--focus-monitor \"[^\"]*\"|--focus-monitor \"${GREETER_FOCUS_MONITOR}\"|" /usr/local/libexec/greeter/gtkgreet-run

# Tmpfiles for /var/lib/greeter-wallpapers and /var/lib/greeter
install_file 0644 "$REPO_DIR/system/etc/tmpfiles.d/greeter.conf" /etc/tmpfiles.d/greeter.conf
systemd-tmpfiles --create /etc/tmpfiles.d/greeter.conf

# Wallpaper staging service & hourly timer
install_file 0644 "$REPO_DIR/system/systemd/greeter-wallpapers.service" /etc/systemd/system/greeter-wallpapers.service
sed -i "s|Environment=WALLDIR=.*|Environment=WALLDIR=/home/${USERNAME}/Wallpapers|" /etc/systemd/system/greeter-wallpapers.service
install_file 0644 "$REPO_DIR/system/systemd/greeter-wallpapers.timer" /etc/systemd/system/greeter-wallpapers.timer

for dm in gdm sddm lightdm lxdm ly; do
  systemctl disable "${dm}.service" 2>/dev/null || true
done
systemctl daemon-reload
systemctl enable greetd.service greeter-wallpapers.service greeter-wallpapers.timer

ok "greetd + patched gtkgreet configured."
