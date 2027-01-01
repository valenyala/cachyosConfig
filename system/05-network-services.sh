#!/usr/bin/env bash
# 05-network-services.sh — Avahi mDNS (+ nsswitch.conf), Deskflow, CachyOS default ufw LAN firewall, and sshd.
# Ported from nixos/mdns.nix, nixos/localsend.nix, nixos/deskflow.nix, nixos/urserver.nix, lib/lan.nix.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

# 1. Avahi mDNS + nss-mdns (/etc/nsswitch.conf)
log "Configuring Avahi mDNS (${MDNS_HOSTNAME}.local) and nss-mdns"
pacman_install avahi nss-mdns
install_file 0644 "$REPO_DIR/system/etc/avahi/avahi-daemon.conf" /etc/avahi/avahi-daemon.conf
sed -i "s|^host-name=.*|host-name=${MDNS_HOSTNAME}|" /etc/avahi/avahi-daemon.conf

if [ -f /etc/nsswitch.conf ] && ! grep -q 'mdns_minimal' /etc/nsswitch.conf; then
  log "Adding mdns_minimal [NOTFOUND=return] to /etc/nsswitch.conf"
  sed -i -E 's/^(hosts:.*)(resolve|dns)/\1mdns_minimal [NOTFOUND=return] \2/' /etc/nsswitch.conf
fi
# systemd-resolved's mDNS responder fights avahi for 5353; leave mDNS to avahi
install_file 0644 "$REPO_DIR/system/etc/systemd/resolved.conf.d/90-no-mdns.conf" /etc/systemd/resolved.conf.d/90-no-mdns.conf
if systemctl is-active --quiet systemd-resolved.service; then
  systemctl restart systemd-resolved.service
fi
systemctl enable avahi-daemon.service
systemctl restart avahi-daemon.service

# 2. Deskflow
log "Installing Deskflow"
pacman_install deskflow

# 3. CachyOS default firewall (ufw) — LAN-only rules for $LAN_SUBNET + mDNS
log "Configuring ufw LAN-only rules for ${LAN_SUBNET}"
pacman_install ufw

ufw default deny incoming >/dev/null
ufw default allow outgoing >/dev/null

# Avahi / mDNS
ufw allow 5353/udp comment 'mDNS' >/dev/null

# SSH (LAN only)
ufw allow from "$LAN_SUBNET" to any port 22 proto tcp comment 'SSH (LAN)' >/dev/null

# LocalSend (LAN only)
ufw allow from "$LAN_SUBNET" to any port 53317 proto tcp comment 'LocalSend (LAN)' >/dev/null
ufw allow from "$LAN_SUBNET" to any port 53317 proto udp comment 'LocalSend (LAN)' >/dev/null

# Deskflow (LAN only)
ufw allow from "$LAN_SUBNET" to any port 24800 proto tcp comment 'Deskflow (LAN)' >/dev/null

# Unified Remote (LAN only; web UI 9510 stays localhost-only)
ufw allow from "$LAN_SUBNET" to any port 9512 proto tcp comment 'Unified Remote (LAN)' >/dev/null
ufw allow from "$LAN_SUBNET" to any port 9511:9512 proto udp comment 'Unified Remote (LAN)' >/dev/null

# WayVNC (LAN only)
ufw allow from "$LAN_SUBNET" to any port 5900 proto tcp comment 'WayVNC (LAN)' >/dev/null

# Sunshine / Moonlight (LAN only, base port 47989)
for p in 47984 47989 47990 48010; do
  ufw allow from "$LAN_SUBNET" to any port "$p" proto tcp comment 'Sunshine (LAN)' >/dev/null
done
for p in 47998 47999 48000 48002 48010; do
  ufw allow from "$LAN_SUBNET" to any port "$p" proto udp comment 'Sunshine (LAN)' >/dev/null
done

systemctl enable --now ufw.service
ufw --force enable >/dev/null
ufw reload >/dev/null

# 4. OpenSSH server (after the firewall, so port 22 is only ever open to the LAN)
log "Enabling sshd"
pacman_install openssh
systemctl enable --now sshd.service

ok "Network services, ufw LAN firewall, and sshd configured."
