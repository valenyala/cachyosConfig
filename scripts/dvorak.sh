#!/usr/bin/env bash
# Switch to US Dvorak direct input.
# - Tells ibus to use the dvorak-alt-intl xkb engine (no IME processing)
# - Restores Hyprland's keyboard to dvorak-alt-intl
# Hyprland does the layout mapping; ibus just passes keysyms through.
# ibus only has the stock us variants in its registry, and on Wayland it maps
# keys with the engine's own layout unless use-system-keyboard-layout is on --
# AltGr+vowel then gives the stock à ô é û î instead of valen's á ó é ú í. So it
# is on here, and rime.sh turns it off again.
#
# `hyprctl eval`, not `hyprctl keyword`: hyprland.lua runs the non-legacy
# config parser, and keyword answers "keyword can't work with non-legacy
# parsers. Use eval." under it -- silently, since nothing here checked its exit
# status. These two lines had stopped doing anything at all, which left the
# layout on whatever hyprland.lua set at startup.
#
# One call rather than two: each one reloads every keyboard's keymap, and a
# reload between the layout and its variant briefly compiles valen without a
# variant. Naming only these two keys leaves the rest of the input section
# (follow_mouse, sensitivity, the touchpad block) exactly as hyprland.lua left
# it; hl.config merges rather than replaces.
hyprctl eval 'hl.config({ input = { kb_layout = "valen", kb_variant = "dvorak-alt-intl" } })' >/dev/null
gsettings set org.freedesktop.ibus.general use-system-keyboard-layout true
ibus engine xkb:us:dvorak-alt-intl:eng

# Remember it, so a restart of ibus.service comes back here rather than
# defaulting to English. Read by the unit's ExecStartPost -- see
# programs/hypr/scripts/ibus-engine.sh.
echo "xkb:us:dvorak-alt-intl:eng" > "$XDG_RUNTIME_DIR/ibus-last-engine"

# Wake the bar's language badge instead of leaving it to poll --
# programs/quickshell/scripts/ibus.sh reads qs-ibus.fifo. If the bar is not
# up the FIFO does not exist, and the loop skips it.
#
# Read-write open so this never blocks if the bar is not running to have opened
# the FIFO for reading.
for fifo in "${XDG_RUNTIME_DIR:-/tmp}"/qs-ibus.fifo; do
    [ -p "$fifo" ] && { exec 4<>"$fifo"; echo 1 >&4; exec 4>&-; } 2>/dev/null
done
