#!/usr/bin/env bash
# 05-network-services.sh — SSH, Avahi mDNS (+ nsswitch.conf), Deskflow, and native nftables LAN firewall.
# Disables CachyOS's default ufw service so nftables.service owns the ruleset cleanly without conflict.
# Ported from nixos/ssh.nix, nixos/mdns.nix, nixos/localsend.nix, nixos/deskflow.nix, nixos/urserver.nix, lib/lan.nix.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

# 1. OpenSSH server
log "Configuring OpenSSH server"
pacman_install openssh
install_file 0644 "$REPO_DIR/system/etc/ssh/sshd_config.d/90-local.conf" /etc/ssh/sshd_config.d/90-local.conf
sed -i "s|^AllowUsers .*|AllowUsers ${USERNAME}|" /etc/ssh/sshd_config.d/90-local.conf
sshd -t
systemctl enable --now sshd.service

# 2. Avahi mDNS + nss-mdns (/etc/nsswitch.conf)
log "Configuring Avahi mDNS (${MDNS_HOSTNAME}.local) and nss-mdns"
pacman_install avahi nss-mdns
install_file 0644 "$REPO_DIR/system/etc/avahi/avahi-daemon.conf" /etc/avahi/avahi-daemon.conf
sed -i "s|^host-name=.*|host-name=${MDNS_HOSTNAME}|" /etc/avahi/avahi-daemon.conf

if [ -f /etc/nsswitch.conf ] && ! grep -q 'mdns_minimal' /etc/nsswitch.conf; then
  log "Adding mdns_minimal [NOTFOUND=return] to /etc/nsswitch.conf"
  sed -i -E 's/^(hosts:.*)(resolve|dns)/\1mdns_minimal [NOTFOUND=return] \2/' /etc/nsswitch.conf
fi
systemctl enable --now avahi-daemon.service

# 3. Deskflow
log "Installing Deskflow"
pacman_install deskflow

# 4. Native nftables firewall (disable CachyOS's default ufw first to avoid conflicts)
if systemctl list-unit-files ufw.service >/dev/null 2>&1; then
  log "Disabling CachyOS default ufw.service in favor of native nftables.service"
  systemctl disable --now ufw.service 2>/dev/null || true
fi

log "Configuring /etc/nftables.conf for LAN ${LAN_SUBNET}"
pacman_install nftables
tmpdir_nft="$(mktemp)"
sed "s|^define LAN = .*|define LAN = ${LAN_SUBNET}|" "$REPO_DIR/system/etc/nftables.conf" > "$tmpdir_nft"
nft -c -f "$tmpdir_nft"
install -m 0644 "$tmpdir_nft" /etc/nftables.conf
rm -f "$tmpdir_nft"
systemctl enable --now nftables.service
nft -f /etc/nftables.conf

ok "Network services and nftables LAN firewall configured."
