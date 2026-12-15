#!/usr/bin/env bash
# Shared helper library for ~/.config/cachyos/user/*.sh
set -euo pipefail

REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../config.env
source "$REPO_DIR/config.env"

log()  { printf '\033[1;36m[user]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

require_non_root() {
  [ "$(id -u)" -ne 0 ] || die "run user modules as your regular user, not root"
}

aur_cmd() {
  if command -v "$AUR_HELPER" >/dev/null 2>&1; then
    echo "$AUR_HELPER"
  elif command -v paru >/dev/null 2>&1; then
    echo "paru"
  elif command -v yay >/dev/null 2>&1; then
    echo "yay"
  else
    die "No AUR helper found — run user/00-aur-helper.sh first"
  fi
}

# Out-of-store symlink equivalent of Home Manager's repo.link (with -b backup semantics)
link_file() {
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")"

  if [ -L "$dst" ]; then
    local cur
    cur="$(readlink "$dst")"
    if [ "$cur" = "$src" ]; then
      return 0
    fi
    rm -f "$dst"
  elif [ -e "$dst" ]; then
    local backup="${dst}.backup.$(date +%Y%m%d%H%M%S)"
    warn "Backing up existing $dst -> $backup"
    mv "$dst" "$backup"
  fi

  ln -s "$src" "$dst"
  log "linked $dst -> $src"
}
