#!/usr/bin/env bash
# 00-pacman.sh — Ensure Color, ParallelDownloads, [multilib], core build tools, paru, and ananicy-cpp.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

PACMAN_CONF="/etc/pacman.conf"

log "Ensuring Color, ParallelDownloads, and [multilib] in $PACMAN_CONF (preserving [cachyos*] repos)"
sed -i 's/^#Color$/Color/' "$PACMAN_CONF"
sed -i 's/^#ParallelDownloads = .*/ParallelDownloads = 5/' "$PACMAN_CONF"

python3 - "$PACMAN_CONF" <<'PY'
import pathlib, re, sys
p = pathlib.Path(sys.argv[1])
text = p.read_text()
text = re.sub(
    r'(?m)^#\[multilib\]\n#(Include = /etc/pacman\.d/mirrorlist)',
    r'[multilib]\n\1',
    text,
)
p.write_text(text)
PY

log "Syncing package databases"
pacman -Sy --noconfirm

pacman_install base-devel git curl wget python

# paru ships prebuilt in the CachyOS repository
if pacman -Si paru >/dev/null 2>&1; then
  pacman_install paru
fi

# CachyOS auto-nice daemon for desktop & gaming responsiveness
if [ "${ENABLE_ANANICY:-1}" -eq 1 ]; then
  if pacman -Si ananicy-cpp >/dev/null 2>&1; then
    pacman_install ananicy-cpp cachyos-ananicy-rules
    systemctl enable --now ananicy-cpp.service || true
  fi
fi

ok "pacman, [multilib], paru, and CachyOS base tweaks configured."
