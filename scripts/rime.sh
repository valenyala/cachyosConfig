#!/usr/bin/env bash
# Switch to Rime (pinyin).
# First resets ibus to plain QWERTY so rime inherits a clean US layout,
# then switches to rime. Hyprland's dvorak layout is left untouched.
#
# `us`, not `valen` -- the same Dvorak arrangement without the AltGr Spanish
# accents that ../xkb/symbols/valen adds on top of it. The *variant* stays
# dvorak-alt-intl, so this is still Dvorak: pinyin is typed on the Dvorak
# positions, and nothing here puts the keyboard back to QWERTY.
#
# `hyprctl eval`, not `hyprctl keyword`, and one call rather than two: see the
# matching comment in dvorak.sh for both.
hyprctl eval 'hl.config({ input = { kb_layout = "us", kb_variant = "dvorak-alt-intl" } })' >/dev/null
# Off for rime: it has no layout of its own, so ibus keeps the one set by the
# xkb:us::eng line below. dvorak.sh turns this on, and why is explained there.
gsettings set org.freedesktop.ibus.general use-system-keyboard-layout false
ibus engine xkb:us::eng
ibus engine rime

# Remember it, so a restart of ibus.service comes back into rime rather than
# defaulting to English. Read by the unit's ExecStartPost -- see
# programs/hypr/scripts/ibus-engine.sh.
echo "rime" > "$XDG_RUNTIME_DIR/ibus-last-engine"

# Wake the bar's language badge instead of leaving it to poll --
# programs/quickshell/scripts/ibus.sh reads qs-ibus.fifo. If the bar is not
# up the FIFO does not exist, and the loop skips it.
#
# Read-write open so this never blocks if the bar is not running to have opened
# the FIFO for reading.
for fifo in "${XDG_RUNTIME_DIR:-/tmp}"/qs-ibus.fifo; do
    [ -p "$fifo" ] && { exec 4<>"$fifo"; echo 1 >&4; exec 4>&-; } 2>/dev/null
done
