#!/usr/bin/env bash
# Reflash a half of the Mistel MD770 with the vendor's Windows updater, under
# Wine.
#
# WHY THIS EXISTS: the MD770 sometimes comes back from a failed suspend with one
# half's firmware corrupted, enumerating in IAP (flash) mode instead of as a
# keyboard -- see KEYBOARD EVIDENCE in nixos/suspend-debug.nix. Reflashing is
# the only way back. The vendor ships only Windows .exe files, but they reach
# the keyboard through HID.DLL and SETUPAPI alone, with no driver, so Wine can
# run them given hidraw nodes that are openable as you. The uaccess rule in
# nixos/desktop.nix is what grants that.
#
# Two things this handles that doing it by hand does not:
#
#   - It picks the image from the product id, not from you. 0419/1419 is the
#     right half and 041a/141a the left, in normal and IAP mode respectively;
#     running the left image against the right half is exactly the mistake that
#     leaves you with two dead halves instead of one.
#
#   - It re-applies the uaccess ACL before launching. The rule is correct, but
#     the ACL has been observed missing on a freshly enumerated node, and the
#     flasher's failure mode when it cannot open the device is not always loud.
#     A udevadm trigger puts it back; no ACL means no launch.
#
# Connect ONE half directly by USB -- not through the other half, not over
# Bluetooth, not through a hub -- and have a second keyboard attached, because
# the half being flashed is not a keyboard while this runs.
set -euo pipefail

# The vendor's images, vendored into firmware/md770 so this script keeps
# working when ~/Downloads is cleared -- the failure it repairs recurs, and a
# procedure whose payload has been deleted is not a procedure. Resolved
# relative to this file, not the cwd, so it runs from anywhere.
FW_DIR="${MD770_FW_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/firmware/md770}"
WINEPREFIX="${WINEPREFIX:-$HOME/.wine-md770}"
export WINEPREFIX

die() { echo "md770-flash: $*" >&2; exit 1; }

# The hidraw numbering shifts on every replug, so find the nodes by vendor
# rather than remembering which ones they were last time. 000004D9 is Holtek,
# whose MCU is in both halves.
mapfile -t nodes < <(
  grep -ls "HID_ID=0003:000004D9" /sys/class/hidraw/hidraw*/device/uevent 2>/dev/null |
    sed 's|/device/uevent||'
)
[ "${#nodes[@]}" -gt 0 ] || die "no MD770 on USB (is it plugged in directly?)"

pid=$(lsusb -d 04d9: | sed -n 's/.*ID 04d9:\([0-9a-f]*\).*/\1/p' | head -1)
[ -n "$pid" ] || die "found hidraw nodes but could not read the product id"

case "$pid" in
  0419|1419) half="right (master)"; exe=$(echo "$FW_DIR"/Right*/MD770R_FW_*.exe) ;;
  041a|141a) half="left (slave)";   exe=$(echo "$FW_DIR"/Left*/MD770L_FW_*.exe)  ;;
  *) die "04d9:$pid is not an MD770 half" ;;
esac
[ -f "$exe" ] || die "firmware image not found: $exe"

# 1419/141a mean the half is already sitting in the bootloader, which is the
# damaged state this script exists to repair. 0419/041a mean it is a working
# keyboard -- flashing one of those is a deliberate upgrade, not a repair.
case "$pid" in
  1419|141a) echo "md770-flash: $half is in IAP mode (needs reflashing)" ;;
  *)         echo "md770-flash: $half is running normally -- this would be an upgrade, not a repair" ;;
esac

for n in "${nodes[@]}"; do sudo udevadm trigger --action=change "$n"; done
sudo udevadm settle

for n in "${nodes[@]}"; do
  dev="/dev/$(basename "$n")"
  getfacl -p "$dev" 2>/dev/null | grep -q "^user:$USER:rw-" \
    || die "$dev is not openable as $USER; is /etc/udev/rules.d/70-mistel-md770.rules active?"
done

echo "md770-flash: flashing $half with $(basename "$exe")"
exec wine "$exe"
