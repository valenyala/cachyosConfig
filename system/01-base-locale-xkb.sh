#!/usr/bin/env bash
# 01-base-locale-xkb.sh — Hostname, timezone, locales, localtime RTC, custom `valen` XKB + TTY keymap, base packages.
# Ported from nixos/configuration.nix + nixos/boot.nix + nixos/x11.nix (XKB registration).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_root

log "Installing base system tools"
pacman_install \
  git vim wget curl pciutils usbutils ntfs-3g \
  kbd terminus-font util-linux zsh fish networkmanager ufw \
  intel-ucode

# Hostname
log "Setting hostname to $HOSTNAME"
hostnamectl set-hostname "$HOSTNAME"

# Timezone & Localtime RTC (for Windows 11 dual-boot)
log "Setting timezone=$TIMEZONE and RTC=localtime"
timedatectl set-timezone "$TIMEZONE"
timedatectl set-local-rtc 1 --adjust-system-clock
systemctl enable --now systemd-timesyncd.service

# Install rtc-writeback service + daily timer
install_file 0755 "$REPO_DIR/system/bin/rtc-writeback" /usr/local/libexec/rtc-writeback
install_file 0644 "$REPO_DIR/system/systemd/rtc-writeback.service" /etc/systemd/system/rtc-writeback.service
install_file 0644 "$REPO_DIR/system/systemd/rtc-writeback.timer" /etc/systemd/system/rtc-writeback.timer
systemctl daemon-reload
systemctl enable rtc-writeback.service rtc-writeback.timer

# Locales: enable en_US.UTF-8 & es_UY.UTF-8 in /etc/locale.gen, then generate
log "Generating locales (${DEFAULT_LOCALE}, ${EXTRA_LOCALE})"
sed -i -E "s|^#(${DEFAULT_LOCALE}[[:space:]]+UTF-8)|\1|" /etc/locale.gen
sed -i -E "s|^#(${EXTRA_LOCALE}[[:space:]]+UTF-8)|\1|" /etc/locale.gen
locale-gen

cat > /etc/locale.conf <<EOF
LANG=${DEFAULT_LOCALE}
LC_TIME=${EXTRA_LOCALE}
LC_MONETARY=${EXTRA_LOCALE}
LC_MEASUREMENT=${EXTRA_LOCALE}
EOF

# Custom `valen` XKB layout:
# 1) /etc/xkb/symbols/valen -> picked up automatically by libxkbcommon (Wayland, Hyprland, greetd)
# 2) /usr/share/X11/xkb/symbols/valen -> picked up by Xorg / i3 fallback
log "Installing custom XKB layout 'valen' (dvorak-alt-intl + ñ/acute vowels)"
install_file 0644 "$REPO_DIR/xkb/symbols/valen" /etc/xkb/symbols/valen
install_file 0644 "$REPO_DIR/xkb/symbols/valen" /usr/share/X11/xkb/symbols/valen

# Register `valen` in /usr/share/X11/xkb/rules/evdev.xml (idempotent)
EVDEV_XML="/usr/share/X11/xkb/rules/evdev.xml"
if [ -f "$EVDEV_XML" ] && ! grep -q '<name>valen</name>' "$EVDEV_XML"; then
  log "Registering 'valen' layout in $EVDEV_XML"
  python3 - "$EVDEV_XML" <<'PY'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
text = p.read_text()
entry = """    <layout>
      <configItem>
        <name>valen</name>
        <shortDescription>en</shortDescription>
        <description>Dvorak with ñ and acute vowels</description>
        <languageList><iso639Id>eng</iso639Id></languageList>
      </configItem>
      <variantList>
        <variant>
          <configItem>
            <name>dvorak-alt-intl</name>
            <description>English (Dvorak, alt. intl., ES accents)</description>
          </configItem>
        </variant>
      </variantList>
    </layout>
  </layoutList>"""
if "</layoutList>" in text:
    p.write_text(text.replace("</layoutList>", entry, 1))
PY
fi

# TTY console keymap: keep whatever is already set (e.g. the compiled `valen` map) unless we compile it now
VCONSOLE_KEYMAP="$(sed -n 's/^KEYMAP=//p' /etc/vconsole.conf 2>/dev/null | head -n1 || true)"
: "${VCONSOLE_KEYMAP:=dvorak}"

# Compile TTY console keymap if ckbcomp is installed (AUR package `ckbcomp` installed in user/01-packages.sh)
if command -v ckbcomp >/dev/null 2>&1; then
  log "Compiling TTY console keymap valen-dvorak-alt-intl"
  KEYMAP_DIR="/usr/local/share/kbd/keymaps"
  install -d -m 0755 "$KEYMAP_DIR"
  ckbcomp -I/etc/xkb -layout valen -variant dvorak-alt-intl | gzip -9 > "${KEYMAP_DIR}/valen-dvorak-alt-intl.map.gz"
  if [ -d /usr/share/kbd/keymaps/i386/dvorak ]; then
    ln -sf "${KEYMAP_DIR}/valen-dvorak-alt-intl.map.gz" /usr/share/kbd/keymaps/i386/dvorak/valen-dvorak-alt-intl.map.gz
  fi
  VCONSOLE_KEYMAP="valen-dvorak-alt-intl"
else
  warn "ckbcomp not installed yet (AUR package); user/01-packages.sh will install it and compile the TTY keymap"
fi

# /etc/vconsole.conf: keymap + larger Terminus font (CONSOLE_FONT in config.env).
# Read by systemd-vconsole-setup and the mkinitcpio consolefont/sd-vconsole hook.
log "Writing /etc/vconsole.conf (KEYMAP=${VCONSOLE_KEYMAP}, FONT=${CONSOLE_FONT})"
cat > /etc/vconsole.conf <<EOF
KEYMAP=${VCONSOLE_KEYMAP}
FONT=${CONSOLE_FONT}
EOF
systemctl restart systemd-vconsole-setup.service \
  || warn "systemd-vconsole-setup failed; TTY font applies after reboot"

# X11 default keyboard snippet (for startx / i3 fallback)
install -d -m 0755 /etc/X11/xorg.conf.d
cat > /etc/X11/xorg.conf.d/00-keyboard.conf <<'EOF'
Section "InputClass"
        Identifier "system-keyboard"
        MatchIsKeyboard "on"
        Option "XkbLayout" "valen"
        Option "XkbVariant" "dvorak-alt-intl"
EndSection
EOF

systemctl enable --now NetworkManager.service
ok "Base locale, RTC, and custom XKB configured."
