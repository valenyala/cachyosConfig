#!/usr/bin/env bash
# Wake every monitor. Bound to SUPER+O.
#
# --relink because this is the one path that has to cope with a monitor
# switched off at its own power button, which leaves Hyprland's dpmsStatus
# reading 1 over a dark panel -- the case no plain dispatch can recover from,
# since Hyprland believes there is nothing to do. See dpms-set.sh for why the
# cycle that fixes it is opt-in rather than something every wake does.
exec ~/.config/hypr/scripts/dpms-set.sh on --relink
