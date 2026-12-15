#!/usr/bin/env bash
# 00-aur-helper.sh — Ensure paru is installed (from CachyOS repo first, AUR fallback second).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_non_root

if command -v "$AUR_HELPER" >/dev/null 2>&1; then
  log "AUR helper '$AUR_HELPER' is already installed — skipping"
  exit 0
fi

if pacman -Si "$AUR_HELPER" >/dev/null 2>&1; then
  log "Installing $AUR_HELPER from CachyOS repositories"
  sudo pacman -S --needed --noconfirm "$AUR_HELPER"
  ok "AUR helper '$AUR_HELPER' installed from CachyOS repo."
  exit 0
fi

log "Bootstrapping ${AUR_HELPER_PKG} from the AUR"
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

git clone --depth 1 "https://aur.archlinux.org/${AUR_HELPER_PKG}.git" "$tmpdir/aur"
(
  cd "$tmpdir/aur"
  makepkg -si --noconfirm
)
rm -rf "$tmpdir"
trap - EXIT
ok "AUR helper '$AUR_HELPER' installed."
