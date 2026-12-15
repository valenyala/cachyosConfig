#!/usr/bin/env bash
# Shared helper library for ~/.config/cachyos/system/*.sh
set -euo pipefail

REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../config.env
source "$REPO_DIR/config.env"

log()  { printf '\033[1;34m[system]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

require_root() {
  [ "$(id -u)" -eq 0 ] || die "must be run as root (use sudo)"
}

pacman_install() {
  log "pacman -S --needed: $*"
  pacman -S --needed --noconfirm "$@"
}

install_file() {
  local mode="$1" src="$2" dst="$3"
  install -d -m 0755 "$(dirname "$dst")"
  install -m "$mode" "$src" "$dst"
}

ensure_group() {
  local grp="$1"
  getent group "$grp" >/dev/null 2>&1 || groupadd -r "$grp"
}

ensure_user_in_groups() {
  local user="$1"; shift
  local grp
  for grp in "$@"; do
    ensure_group "$grp"
    usermod -aG "$grp" "$user"
  done
}

# Print matching -headers packages for every installed CachyOS / Arch kernel
detect_kernel_headers() {
  local k headers=()
  for k in \
    linux-cachyos \
    linux-cachyos-lts \
    linux-cachyos-bore \
    linux-cachyos-eevdf \
    linux-cachyos-rc \
    linux \
    linux-lts \
    linux-zen
  do
    if pacman -Q "$k" >/dev/null 2>&1; then
      headers+=("${k}-headers")
    fi
  done
  if [ "${#headers[@]}" -eq 0 ]; then
    headers=(linux-cachyos-headers)
  fi
  printf '%s\n' "${headers[@]}"
}
