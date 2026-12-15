#!/usr/bin/env bash
# Toggle between valen Dvorak (dvorak.sh) and plain US QWERTY.
# Run again from QWERTY to go back to Dvorak. Anything else (rime, or
# dvorak with the "us" layout) counts as "not QWERTY" and switches to QWERTY.
#
# `hyprctl eval`, one call, and the bar FIFO wake: see dvorak.sh.
if [ "$(hyprctl getoption input:kb_layout | awk '/^str:/{print $2}')" = "us" ] \
    && [ -z "$(hyprctl getoption input:kb_variant | awk '/^str:/{print $2}')" ]; then
    exec "$(dirname "$0")/dvorak.sh"
fi

hyprctl eval 'hl.config({ input = { kb_layout = "us", kb_variant = "" } })' >/dev/null
ibus engine xkb:us::eng
echo "xkb:us::eng" > "$XDG_RUNTIME_DIR/ibus-last-engine"

for fifo in "${XDG_RUNTIME_DIR:-/tmp}"/qs-ibus.fifo; do
    [ -p "$fifo" ] && { exec 4<>"$fifo"; echo 1 >&4; exec 4>&-; } 2>/dev/null
done
