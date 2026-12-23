#!/usr/bin/env bash
# 09-file-sharing.sh — Samba share of $SHARE_PATH for the LAN (macOS-tuned), announced over Avahi.
# Needs 05-network-services.sh first (Avahi hostname + ufw).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

log "Installing Samba"
pacman_install samba

log "Sharing ${SHARE_PATH} as smb://${MDNS_HOSTNAME}.local/${SHARE_NAME}"
tmpconf="$(mktemp)"
trap 'rm -f "$tmpconf"' EXIT
sed \
  -e "s|@MDNS_HOSTNAME@|${MDNS_HOSTNAME}|g" \
  -e "s|@NETBIOS_NAME@|${NETBIOS_NAME}|g" \
  -e "s|@LAN_SUBNET@|${LAN_SUBNET}|g" \
  -e "s|@SHARE_NAME@|${SHARE_NAME}|g" \
  -e "s|@SHARE_PATH@|${SHARE_PATH}|g" \
  -e "s|@USERNAME@|${USERNAME}|g" \
  "$REPO_DIR/system/etc/samba/smb.conf" > "$tmpconf"
testparm -s "$tmpconf" >/dev/null || die "generated smb.conf is invalid"
install_file 0644 "$tmpconf" /etc/samba/smb.conf

ufw allow from "$LAN_SUBNET" to any port 445 proto tcp comment 'SMB (LAN)' >/dev/null

systemctl enable smb.service
systemctl restart smb.service

# Samba keeps its own password database, so the login password does not carry over
if ! pdbedit -L 2>/dev/null | grep -q "^${USERNAME}:"; then
  if [ -t 0 ]; then
    log "Choose the password the Mac will use to connect as ${USERNAME}"
    smbpasswd -a "$USERNAME"
  else
    warn "No Samba password for ${USERNAME} yet — run: sudo smbpasswd -a ${USERNAME}"
  fi
fi

ok "Samba share configured."
