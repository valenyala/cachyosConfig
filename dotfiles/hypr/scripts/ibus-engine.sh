#!/usr/bin/env bash
# ExecStartPost for the `ibus` user service (programs/desktop/input.nix):
# put the engine back after the daemon comes up.
#
# Which engine depends on why we started, and that is encoded in whether
# $XDG_RUNTIME_DIR/ibus-last-engine exists:
#
#   login      hyprland.conf deletes the file before starting the unit, so this
#              falls through to English. ibus otherwise remembers the last-used
#              engine in dconf (engines-order) and a Chinese session would come
#              back up in rime days later.
#   resume     hypridle.conf's before_sleep_cmd writes the file.
#   crash      ~/.scripts/{dvorak,rime}.sh keep the file current on every
#              switch, so a mid-session restart lands back where you were
#              instead of snapping to English.
set -u

want=$(cat "$XDG_RUNTIME_DIR/ibus-last-engine" 2>/dev/null)
[ -n "$want" ] || want="xkb:us:dvorak-alt-intl:eng"

# rime loads its schemas on first select and can need a few seconds behind a
# cold daemon, so keep trying until the engine actually sticks. Checking the
# result matters: `ibus engine rime` exits 0 well before rime is ready.
for _ in $(seq 1 15); do
  ibus engine "$want" 2>/dev/null
  sleep 0.5
  [ "$(ibus engine 2>/dev/null)" = "$want" ] && exit 0
done

# rime never came up; leave a usable keyboard rather than a half-set engine.
ibus engine xkb:us:dvorak-alt-intl:eng 2>/dev/null
exit 0
