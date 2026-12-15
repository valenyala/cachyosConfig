#!/usr/bin/env bash
# The screensaver. Two callers: hypridle.conf's 5-minute listener, and SUPER+P
# in hyprland.lua -- the same pair the lock has, one step earlier on the idle
# timeline and one modifier down on the keyboard.
#
# A third quickshell instance, next to the bar and the lock -- see
# ~/.config/quickshell/screensaver.qml for why it is its own process. `-n` is
# the same "already up" guard lock.sh uses: quickshell exits immediately if
# another instance of this config is running, so pressing the keybind twice, or
# pressing it on a machine that has already idled into the screensaver, cannot
# stack a second set of layer surfaces on every monitor.
#
# Nothing stops it from here. It quits itself on a key, a click or a mouse
# movement, and hypridle's on-resume for the same listener is a backstop with a
# pkill matching the -p path below.
exec quickshell -p "$HOME/.config/quickshell/screensaver.qml" -n
