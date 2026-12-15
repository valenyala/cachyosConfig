#!/usr/bin/env bash
# The lock screen. Everything that locks goes through here: hypridle.conf's idle
# timeout and its before_sleep_cmd, and SUPER+SHIFT+P in hyprland.lua.
#
# It is a second quickshell instance -- see ~/.config/quickshell/lock.qml for why
# it is a second one and not part of the bar. What used to be in this script,
# picking a wallpaper per monitor and writing hyprlock-bg.conf, is gone: the lock
# rotates its own wallpapers while it is up, so there is nothing to generate
# before launching it. lock-hyprlock.sh next to this file is the old version,
# still runnable.

# The screensaver (screensaver.sh) has usually been up for fifteen minutes by
# the time the idle timeout gets here, and its layer surfaces would be under the
# lock's, invisible and still decoding a 4K image per monitor every ninety
# seconds. It is not up on the SUPER+SHIFT+P path, or on a before_sleep from a
# machine that was in use -- hence `|| true`, since pkill exits 1 when it
# matched nothing and this script must not fail before it locks.
#
# Not left to hypridle's on-resume: that fires on input, and locking from the
# keybind or a suspend is not input arriving. The screensaver has to be shut
# down by whoever draws over it.
pkill -f 'quickshell/screensaver.qml' || true

# `-n` is the "already locked" guard: quickshell exits immediately if another
# instance of this config is running. It replaces the `pidof hyprlock ||` that
# used to sit in front of hypridle's lock_cmd, and it covers every caller rather
# than that one -- which matters for before_sleep_cmd, since suspending a machine
# the idle timeout has already locked is the normal case, not the odd one.
#
# On CachyOS there is a single system glibc shared by quickshell and /etc/pam.d/*,
# so plain `quickshell` off PATH works cleanly without any glibc mismatch.
exec quickshell -p "$HOME/.config/quickshell/lock.qml" -n
