#!/usr/bin/env bash
# 02-nvidia-boot.sh — CachyOS NVIDIA open driver (respecting chwd / linux-cachyos-nvidia-open),
# mkinitcpio early KMS, Limine / systemd-boot / GRUB kernel cmdline, suspend VRAM preservation, and DP-1 pin.
# Ported from nixos/nvidia.nix and nixos/monitors.nix.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

if [ "${ENABLE_NVIDIA:-1}" -eq 1 ]; then
  mapfile -t HEADER_PKGS < <(detect_kernel_headers)

  # Respect whatever NVIDIA kernel module CachyOS `chwd` already installed
  # (e.g. linux-cachyos-nvidia-open) instead of causing a package conflict.
  DRIVER_PKGS=()
  if pacman -Q linux-cachyos-nvidia-open >/dev/null 2>&1 \
     || pacman -Q linux-cachyos-nvidia >/dev/null 2>&1 \
     || pacman -Q nvidia-open-dkms >/dev/null 2>&1 \
     || pacman -Q nvidia-dkms >/dev/null 2>&1; then
    log "Existing NVIDIA kernel module package detected — keeping it"
  else
    if pacman -Q linux-cachyos >/dev/null 2>&1; then
      if [ "$NVIDIA_DRIVER_VARIANT" = "open" ]; then
        DRIVER_PKGS+=(linux-cachyos-nvidia-open)
      else
        DRIVER_PKGS+=(linux-cachyos-nvidia)
      fi
    else
      if [ "$NVIDIA_DRIVER_VARIANT" = "open" ]; then
        DRIVER_PKGS+=(nvidia-open-dkms)
      else
        DRIVER_PKGS+=(nvidia-dkms)
      fi
    fi
  fi

  log "Installing kernel headers (${HEADER_PKGS[*]}), NVIDIA userspace/32-bit/VAAPI/Vulkan"
  pacman_install \
    dkms "${HEADER_PKGS[@]}" "${DRIVER_PKGS[@]}" \
    nvidia-utils lib32-nvidia-utils nvidia-settings \
    libva-nvidia-driver libva-utils \
    vulkan-icd-loader lib32-vulkan-icd-loader

  # Modprobe options: NVreg_PreserveVideoMemoryAllocations=1 + nvidia-drm.modeset=1
  install_file 0644 "$REPO_DIR/system/etc/modprobe.d/nvidia-power.conf" /etc/modprobe.d/nvidia-power.conf

  # Add NVIDIA modules to /etc/mkinitcpio.conf for early KMS (greetd + Hyprland)
  if [ -f /etc/mkinitcpio.conf ]; then
    log "Ensuring NVIDIA modules are listed in /etc/mkinitcpio.conf"
    python3 - /etc/mkinitcpio.conf <<'PY'
import pathlib, re, sys
p = pathlib.Path(sys.argv[1])
text = p.read_text()
needed = ["nvidia", "nvidia_modeset", "nvidia_uvm", "nvidia_drm"]

def patch_modules(match):
    current = match.group(1).split()
    for mod in needed:
        if mod not in current:
            current.append(mod)
    return f"MODULES=({' '.join(current)})"

new_text, count = re.subn(r'(?m)^MODULES=\(([^)]*)\)', patch_modules, text, count=1)
if count and new_text != text:
    p.write_text(new_text)
PY
    if command -v limine-mkinitcpio >/dev/null 2>&1; then
      limine-mkinitcpio
    else
      mkinitcpio -P
    fi
  fi

  # Enable NVIDIA suspend/hibernate/resume services (prevents Xid 13 / black screen on resume)
  log "Enabling NVIDIA suspend/hibernate/resume services"
  systemctl enable nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service

  # Add kernel cmdline args for Limine (CachyOS default), systemd-boot, or GRUB
  KARGS="nvidia_drm.modeset=1 nvidia.NVreg_PreserveVideoMemoryAllocations=1"
  updated_boot=0

  if [ -f /etc/default/limine ]; then
    for arg in $KARGS; do
      if ! grep -qF "$arg" /etc/default/limine; then
        printf '\nKERNEL_CMDLINE[default]+="%s"\n' "$arg" >> /etc/default/limine
        updated_boot=1
      fi
    done
    if [ "$updated_boot" -eq 1 ] && command -v limine-update >/dev/null 2>&1; then
      log "Updating Limine bootloader entries"
      limine-update
    fi
  elif [ -d /boot/loader/entries ]; then
    for entry in /boot/loader/entries/*.conf; do
      [ -f "$entry" ] || continue
      if grep -q '^options ' "$entry"; then
        for arg in $KARGS; do
          if ! grep -qF "$arg" "$entry"; then
            sed -i "/^options / s|$| ${arg}|" "$entry"
            updated_boot=1
          fi
        done
      fi
    done
    [ "$updated_boot" -eq 1 ] && log "Updated systemd-boot entries with: $KARGS"
  elif [ -f /etc/default/grub ]; then
    for arg in $KARGS; do
      if ! grep -qF "$arg" /etc/default/grub; then
        sed -i -E "s|^(GRUB_CMDLINE_LINUX_DEFAULT=\"[^\"]*)\"|\1 ${arg}\"|" /etc/default/grub
        updated_boot=1
      fi
    done
    if [ "$updated_boot" -eq 1 ] && command -v grub-mkconfig >/dev/null 2>&1; then
      grub-mkconfig -o /boot/grub/grub.cfg
    fi
  else
    warn "No Limine, systemd-boot, or GRUB config detected; add manually to kernel cmdline: $KARGS"
  fi
else
  log "ENABLE_NVIDIA=0 — skipping NVIDIA driver and kernel params"
fi

# Monitor DP-1 DRM pin (boot service + system-sleep post-resume hook)
log "Installing pin-drm-connector service and sleep hook"
install_file 0755 "$REPO_DIR/system/bin/pin-drm-connector" /usr/local/libexec/pin-drm-connector
install_file 0644 "$REPO_DIR/system/systemd/pin-drm-connector.service" /etc/systemd/system/pin-drm-connector.service
install_file 0755 "$REPO_DIR/system/systemd/system-sleep/50-pin-drm-connector" /usr/lib/systemd/system-sleep/50-pin-drm-connector

systemctl daemon-reload
systemctl enable pin-drm-connector.service
ok "CachyOS NVIDIA/boot configuration and DP-1 pin complete."
