# Installing CachyOS Alongside Windows 11

Written for this exact desktop machine (ported from `~/.config/nix/INSTALL.md`):

| | |
|---|---|
| CPU | Intel i5-12400F (no iGPU, supports `x86-64-v3`) |
| GPU | NVIDIA GTX 1660 Ti (Turing / TU116) |
| RAM | 15 GiB |
| Disk 0 | Kingston SNV2S500G, 466 GB — **Windows**: ESP + MSR + `C:` + Recovery |
| Disk 1 | Patriot M.2 P300, 477 GB — NTFS `D:` (~227 GiB) + ~250 GiB Linux space |

Target partition layout on Disk 1 (identical to the NixOS layout — if you are replacing NixOS on Disk 1, you can reuse `p2`/`p3`/`p4` directly without touching `D:`!):

| Partition | Size | Mount / Role |
|---|---|---|
| `nvme?n1p1` | ~227 GiB | NTFS (`D:`) — **DO NOT FORMAT / UNTOUCHED** |
| `nvme?n1p2` | 1 GiB | FAT32 ESP (`/boot` for Limine / systemd-boot) |
| `nvme?n1p3` | 16 GiB | `swap` (≥ RAM so hibernation works) |
| `nvme?n1p4` | ~233 GiB | `btrfs` or `ext4` root (`/`) |

---

## 1. Before You Boot the Installer

1. **Back up anything on `D:` you cannot lose.**
2. **In Windows** (if not already done):
   - Disable **Fast Startup** (Control Panel → Power Options).
   - Verify **BitLocker** is off/suspended (`Get-BitLockerVolume`).
   - If `D:` has not been shrunk yet, defragment `D:` (*Optimize Drives*) and shut Windows down cleanly (*Shut down*, not *Restart*).
   - Keep **Secure Boot disabled** in UEFI firmware (can be re-enabled later with `sbctl` if wanted).
3. Write the **CachyOS Desktop ISO** from <https://cachyos.org/download/> to a USB stick and boot it.

---

## 2. Run the CachyOS Installer (Calamares)

1. Connect to Ethernet/Wi-Fi in the live environment and launch **Install CachyOS**.
2. **Bootloader**: Choose **Limine** (CachyOS default — great Btrfs snapshot support & easy Windows dual-boot) or **systemd-boot**.
3. **Partitions** → Choose **Manual partitioning** on the **Patriot M.2 P300 (477 GB)** drive (verify by model/size — **do NOT touch `p1` NTFS `D:`** or the Kingston Windows disk):
   - Reformat `p2` (1 GiB FAT32) → mount point **`/boot`**, flag **`boot`** (ESP).
   - Reformat `p3` (16 GiB) → **`linuxswap`**.
   - Reformat `p4` (~233 GiB) → **`btrfs`** (recommended on CachyOS for Snapper snapshots) or **`ext4`**, mount point **`/`**.
4. **Desktop Environment**: Choose **"No Desktop"** (CLI/minimal).
   - *Why not CachyOS's Hyprland preset?* That preset installs CachyOS's own SDDM, Waybar/Noctalia, and Hyprland dotfiles that conflict with ours. "No Desktop" gives you CachyOS's optimized kernel, `[cachyos-v3]` repos, `chwd` NVIDIA driver (`linux-cachyos-nvidia-open`), and `paru` with zero desktop clutter.
5. **User**:
   - Full name: `Valentin Yang`
   - Username: `valenyala`
   - Hostname: `cachyos-desktop`
6. Finish installation and **Reboot** (remove the USB stick).

---

## 3. First Boot (TTY) — Clone & Run System Setup

Log in at the TTY as `valenyala` (`fish`, the CachyOS default, stays the login shell).

```bash
git clone https://github.com/valenyala/cachyosConfig.git ~/.config/cachyos
```

Inspect `config.env` (`ENABLE_NVIDIA=1`, `USE_CACHYOS_GAMING_META=1`, `ENABLE_ANANICY=1`, `SUNSHINE_ENCODER="nvenc"`):

```bash
vim ~/.config/cachyos/config.env
```

Run the full system setup as root:

```bash
sudo ~/.config/cachyos/setup.sh system
```

What this does (idempotently):
- `00-pacman.sh`: Preserves `[cachyos*]` repos, ensures `Color`, `ParallelDownloads = 5`, `[multilib]`, `base-devel`, prebuilt `paru`, and `ananicy-cpp` + `cachyos-ananicy-rules`.
- `01-base-locale-xkb.sh`: Configures hostname, `America/Montevideo`, `en_US` + `es_UY` locales, localtime RTC + `systemd-timesyncd` + `rtc-writeback` timer, and installs `/etc/xkb/symbols/valen` + Xorg `evdev.xml`.
- `02-nvidia-boot.sh`: Keeps `chwd`'s `linux-cachyos-nvidia-open` (or installs it if missing), installs `linux-cachyos-headers` + 32-bit GL/Vulkan + VAAPI, updates `/etc/mkinitcpio.conf` + rebuilds initramfs (`limine-mkinitcpio` / `mkinitcpio -P`), adds `nvidia_drm.modeset=1 nvidia.NVreg_PreserveVideoMemoryAllocations=1` to Limine/systemd-boot/GRUB, enables `nvidia-{suspend,hibernate,resume}`, and installs `pin-drm-connector` (boot + resume sleep hook).
- `03-desktop-audio-bt.sh`: Installs Hyprland + ecosystem, Quickshell, `/etc/pam.d/quickshell-lock`, `uinput` + Mistel MD770 udev rules, PipeWire + 32-bit ALSA, BlueZ (`AutoEnable=true`) + Blueman, Xorg + i3 fallback, IBus + Rime, JetBrainsMono Nerd Font + Sarasa Gothic + Noto + FontAwesome, and `hollow-knight-cursor`.
- `04-greeter.sh`: Installs `greetd`, builds patched `gtkgreet` 0.8 from source, installs greeter scripts/units, switches display manager to `greetd`.
- `05-network-services.sh`: Configures Avahi (`valenyalaCachyos.local`) + `/etc/nsswitch.conf` `mdns_minimal`, Deskflow, LAN-only `ufw` rules (`192.168.1.0/24`, keeping CachyOS's default firewall), and `sshd` (LAN-only).
- `06-virtual-screens.sh`: Installs WayVNC, Sunshine configs/scripts, `virtual-screens-place`, and `sleep.target` stop units.
- `07-audio-share.sh`: Compiles `audio-share` (`as-cmd` v0.3.4) from source with the protobuf/asio patches, installs the `ufw` `audio-share-firewall` helper + narrow NOPASSWD sudoers rule + `audio-share-{up,down,restart}`.
- `08-containers-vm-gaming-obs.sh`: Installs socket-activated Docker + weekly prune timer + `lazydocker`, VirtualBox (`virtualbox-host-dkms` built against `linux-cachyos-headers`), `cachyos-gaming-meta` + Steam + GameMode + MangoHud + Protontricks, OBS Studio + `v4l2loopback-dkms`, sets user groups (`wheel`, `video`, `audio`, `input`, `uinput`, `docker`, `vboxusers`), and makes sure your login shell is `fish`.
- `09-file-sharing.sh`: Shares `/data` over Samba (`smb://valenyalaCachyos.local/data`, LAN-only, macOS-tuned) and asks for a Samba password on first run.

Reboot so the DKMS modules, early KMS initramfs, and `greetd` come up cleanly:

```bash
sudo reboot
```

---

## 4. Second Boot (TTY before Hyprland) — SSH Key, AUR & User Setup

> **Stay at a TTY before logging into Hyprland the first time!**
> At the `greetd`/`gtkgreet` screen, press `Ctrl+Alt+F2` and log in as `valenyala` (in `fish`).

### 4a. SSH Key (so Neovim config clones cleanly)

```bash
ssh-keygen -t ed25519 -C valenyala@gmail.com
cat ~/.ssh/id_ed25519.pub   # add at https://github.com/settings/keys
ssh -T git@github.com
```

### 4b. Run User Setup

```bash
# Add SKIP_TEXLIVE=1 (and/or SKIP_OPTIONAL_AUR=1) for a faster first pass:
~/.config/cachyos/setup.sh user
```

What this does:
- `00-aur-helper.sh`: Confirms `paru` is installed from CachyOS repos.
- `01-packages.sh`: Installs official + CachyOS/AUR packages (`sunshine`, `dotool`, `localsend-bin`, `unified-remote-server`, `brave-bin`, `google-chrome`, `ckbcomp`, `blobdrop`, `mdcat`, `discordo-git`, optional `medusa`/`android-studio`), sets `cap_sys_admin+p` on `sunshine`, symlinks `/usr/local/bin/urserver`, and compiles the `valen-dvorak-alt-intl` TTY console keymap with `ckbcomp`.
- `02-custom-tools.sh`: Builds patched `wvkbd-mobintl` from source, installs Atlas, Foundry + `foundry-zksync` (`foundry-toolchain`), Agave + Anchor, `fnm`, Go recon tools, `uv` tools (`solc-select`, `slither-analyzer`, `neovim-remote`), `ngrok`, `smear` (tried before `ffmpeg`), and Claude Code.
- `03-dotfiles.sh`: Out-of-store symlinks every config from `~/.config/cachyos/dotfiles/` (backing up any pre-existing file to `*.backup.<ts>`).
- `04-services-dconf.sh`: Installs `~/.local/bin/{vkbd-session,vkbd-toggle,downloads-split-images,downloads-upload-images}`, enables user systemd units (`hyprpolkitagent`, `urserver`, the hourly `wallpapers-sync.timer`, `downloads-split.timer`, the daily `downloads-upload.timer`, plus `ibus.service` launched by Hyprland), and applies IBus `dconf` settings.
- `05-dev-bootstrap.sh`: Clones `~/.config/nvim`, installs `~/.npm-global` Solidity/VSCode LSPs, creates `~/Wallpapers/Games` and `~/Screenshots`, and checks `gh`/`rclone` auth.

Verify the Hyprland symlink landed:

```bash
readlink -f ~/.config/hypr/hyprland.lua
# -> /home/valenyala/.config/cachyos/dotfiles/hypr/hyprland.lua
```

Switch back to `Ctrl+Alt+F1` and log into Hyprland via `gtkgreet`!

---

## 5. Manual Post-Install Steps

1. **GitHub CLI**: `gh auth login`
2. **HackenProof MCP (Claude Code)**: get an API key at <https://dashboard.hackenproof.com/user/profile> and paste it into `~/.config/hackenproof/api-key` (created empty, mode 600, by `03-dotfiles.sh`; never commit it). Then reconnect from `/mcp`.
3. **Sunshine / Moonlight Pairing**:
   - Visit `https://localhost:47990` and pair Moonlight.
   - If the stream is black under NVENC DMA-BUF, set `SUNSHINE_ENCODER="software"` in `~/.config/cachyos/config.env` and re-run `sudo ~/.config/cachyos/setup.sh system/06-virtual-screens.sh`.
4. **Optional apps**:
   - **Google Antigravity IDE (`agy`)**: Install via AUR or <https://antigravity.google>.
   - **Burp Suite Community**: Unpack to `~/BurpSuiteCommunity/` (`burp` alias).
   - **EZVIZ Studio (Wine)**: Prefix at `~/.local/share/wineprefixes/ezviz` (`ezviz` / `ezvizK` aliases).
5. **Wallpaper sync**: run `rclone config` and add a Google Drive remote named `google-drive`. `wallpapers-sync.timer` then mirrors its `Wallpapers` folder into `~/Wallpapers` every hour. It is one way: images that are not on Drive are deleted locally. `downloads-split.timer` sorts images in `~/Downloads` whose file names contain no real words hourly into `Mobile-Wallpaper` (vertical) and `Wallpaper` (the rest), and `downloads-upload.timer` moves those to Drive at midnight, deleting the local copies: vertical ones into a dated folder, `Mobile wallpapers/Mobile-Wallpaper-YYYY-MM-DD`, and the rest into `Wallpapers`.

---

## 6. Dual-Booting Windows 11 (Limine or systemd-boot)

- **If you chose Limine**: CachyOS's `limine-mkinitcpio-hook` / `limine-scan` can automatically detect Windows on Disk 0:
  ```bash
  sudo limine-scan
  ```
- **If you chose systemd-boot**: Use `edk2-shell` to chainload Windows's ESP on Disk 0:
  ```bash
  sudo pacman -S --needed edk2-shell
  sudo cp /usr/share/edk2-shell/x64/Shell_Full.efi /boot/shellx64.efi
  ```
  and add `/boot/loader/entries/windows.conf` with your Windows EFI handle (e.g. `HD1b:\EFI\Microsoft\Boot\Bootmgfw.efi`).

Set **CachyOS** first in your UEFI firmware boot order.

---

## 7. CachyOS Maintenance Notes

- **System updates**: `cachyup` (`paru -Syu`). Pacman hooks automatically rebuild DKMS (`virtualbox-host-dkms`, `v4l2loopback-dkms`) and Limine/initramfs images when `linux-cachyos` updates.
- **Inspecting firewall rules**: `sudo ufw status verbose` (dynamic audio-share rules are tagged `# audio-share` and removed by `audio-share-down`).
- **Mistel MD770 keyboard recovery**: If a half enters IAP mode (`04d9:1419` / `041a`), run `~/.config/cachyos/scripts/md770-flash.sh`.
