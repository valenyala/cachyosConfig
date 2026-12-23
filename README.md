# CachyOS Desktop Configuration (`~/.config/cachyos`)

Native CachyOS port of `~/.config/nix` (NixOS + Home Manager) for this desktop machine:

- **Hardware & Kernel**: Intel i5-12400F (`x86-64-v3` optimized CachyOS repos + `linux-cachyos` BORE kernel), NVIDIA GTX 1660 Ti (TU116, respects CachyOS `chwd` / `linux-cachyos-nvidia-open` + NVENC, optional via `ENABLE_NVIDIA`), 3 monitors (`DVI-D-1`, `HDMI-A-1`, `DP-1`), dual-boot with Windows 11 (`Limine` or `systemd-boot`).
- **Desktop**: Hyprland 0.55+/0.57+ (`hyprland.lua`) + Quickshell (bar, lock screen, screensaver) + patched `gtkgreet` 0.8 under `greetd` + X11/i3 fallback (`startx`).
- **Input**: Custom `valen` XKB layout (`us(dvorak-alt-intl)` + `ñ`/acute vowels) on Wayland, X11, and TTY console (`ckbcomp`, Terminus `ter-132b` font), IBus + Rime (Wayland-only via `/usr/lib/ibus/ibus-ui-gtk3`, no `DISPLAY` to avoid XI2 crash), patched `wvkbd` with Dvorak landscape layers.
- **Services**: PipeWire + custom-built `audio-share` (`as-cmd`) with dynamic `ufw` helper, WayVNC + Sunshine/Moonlight headless virtual screens with sleep hooks, Avahi (`valenyalaCachyos.local` + `nss-mdns`), LAN-only `ufw` firewall (`192.168.1.0/24`, CachyOS default), Samba share of `/data` for the Mac (`smb://valenyalaCachyos.local/data`), LocalSend, Deskflow, Unified Remote, socket-activated Docker, VirtualBox (`DKMS` against `linux-cachyos-headers`), `cachyos-gaming-meta` + Steam + GameMode + MangoHud + Protontricks, `ananicy-cpp` + `cachyos-ananicy-rules`, and OBS Studio + `v4l2loopback-dkms`.
- *(Note: The NixOS `suspend-debug` / `keyboard-sleep-park` sleep-protection module is intentionally omitted.)*

## Quick Start

```bash
# 1. Inspect / customize settings if needed
nvim ~/.config/cachyos/config.env

# 2. Apply system layer (requires root)
sudo ~/.config/cachyos/setup.sh system

# 3. Reboot after first install (for DKMS modules + mkinitcpio/Limine early KMS + greetd)
sudo reboot

# 4. Apply user layer (as regular user from a TTY before first Hyprland start)
~/.config/cachyos/setup.sh user
```

Run individual modules anytime:

```bash
~/.config/cachyos/setup.sh list
sudo ~/.config/cachyos/setup.sh system/05-network-services.sh
~/.config/cachyos/setup.sh user/03-dotfiles.sh
```

Day-to-day fish aliases (in `dotfiles/fish/config.fish`):

| Alias | Action |
|---|---|
| `cachysys` | `sudo ~/.config/cachyos/setup.sh system` (replaces `nrs`) |
| `cachyuser` | `~/.config/cachyos/setup.sh user` (replaces `hms`) |
| `cachyall` | `~/.config/cachyos/setup.sh all` |
| `cachyup` | `paru -Syu` |
| `cachygc` | `paru -Sc --noconfirm` + remove orphan packages |

## Layout

```
~/.config/cachyos/
├── config.env       # Username, hostname, LAN subnet, ENABLE_NVIDIA, CachyOS toggles, pinned versions
├── setup.sh         # Top-level idempotent runner
├── INSTALL.md       # Full machine-specific CachyOS Calamares install & dual-boot guide
├── patches/         # Upstream patches for gtkgreet and wvkbd
├── xkb/             # Custom `valen` XKB symbols
├── cursors/         # hollow-knight-cursor Xcursor theme
├── firmware/        # Mistel MD770BT-M firmware & flash guide
├── system/          # Modular root setup (00..09), static /etc configs, /usr/local scripts, systemd units
├── user/            # Modular user setup (00..05: paru, pacman+AUR, custom tools, dotfiles, user units/dconf, dev bootstrap)
├── dotfiles/        # Out-of-store symlinked configs (live-editable without re-running setup)
└── scripts/         # Utility scripts (dvorak/rime/qwerty, askpass, docker-power, idle, wsmove, scrcpy, md770-flash)
```

## CachyOS-Specific Highlights (vs Vanilla Arch)

- **Kernel & NVIDIA**: Respects CachyOS's `chwd`-installed `linux-cachyos-nvidia-open` instead of clobbering it with `nvidia-open-dkms`, and automatically installs `linux-cachyos-headers` (plus any other installed CachyOS/Arch kernel headers) so `virtualbox-host-dkms` and `v4l2loopback-dkms` compile cleanly.
- **Bootloaders**: `system/02-nvidia-boot.sh` handles **Limine** (`/etc/default/limine` + `limine-update`/`limine-mkinitcpio`), **systemd-boot**, and **GRUB**.
- **Firewall**: Stays on CachyOS's default `ufw` (`ufw.service`), adding LAN-only rules (`192.168.1.0/24`) and managing dynamic `audio-share` openings with tagged `ufw` rules.
- **Gaming & Responsiveness**: Uses `cachyos-gaming-meta` (toggleable via `USE_CACHYOS_GAMING_META`), `ananicy-cpp` + `cachyos-ananicy-rules` (toggleable via `ENABLE_ANANICY`), and prebuilt `paru` from the `[cachyos]` repository.
- **Shell**: Keeps CachyOS's default `fish` as the login shell, layering `dotfiles/fish/config.fish` (all nixConfig zsh aliases/functions) on top of `cachyos-fish-config`. The old zsh config stays in `dotfiles/shell/` as a fallback.

See [INSTALL.md](./INSTALL.md) for the complete installation walkthrough.
