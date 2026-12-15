#!/usr/bin/env bash
# idle-toggle [on|off] -- switch hypridle (screensaver, lock, screens off) on or off.
#
# No argument flips the current state. hyprland.lua starts hypridle at login,
# so "off" lasts until you run this again or log back in.
#
# setsid -f: started from a terminal, hypridle would otherwise die with it.

set -euo pipefail

running() { pgrep -x hypridle >/dev/null; }

notify() {
    echo "$1"
    command -v notify-send >/dev/null && notify-send -t 2000 "hypridle" "$1" || true
}

off() {
    if running; then pkill -x hypridle; fi
    notify "idle off: no screensaver, lock or screens off"
}

on() {
    if ! running; then setsid -f hypridle >/dev/null 2>&1; fi
    notify "idle on"
}

case "${1:-}" in
    on) on ;;
    off) off ;;
    "") if running; then off; else on; fi ;;
    *)
        echo "usage: idle-toggle [on|off]" >&2
        exit 2
        ;;
esac
