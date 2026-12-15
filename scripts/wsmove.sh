#!/usr/bin/env bash
# wsmove X Y -- move workspace X onto the monitor workspace Y is on, and show
# it there (in Y's place; Y stays on that monitor, just hidden behind X).
#
# Done as focus X + "move the current workspace" because that is the form the
# binds in hyprland.lua already use (hl.dsp.workspace.move({ monitor = ... }));
# the dispatcher builder does not validate its fields, so a guessed
# `workspace = X` key would fail silently rather than error.
set -euo pipefail

if [ $# -ne 2 ]; then
    echo "usage: wsmove <workspace-to-move> <workspace-whose-monitor-to-take>" >&2
    exit 2
fi
x=$1 y=$2

mon=$(hyprctl -j workspaces | jq -r --arg y "$y" '.[] | select(.name == $y) | .monitor')
if [ -z "$mon" ]; then
    echo "wsmove: workspace $y is not open (it has no monitor)" >&2
    exit 1
fi

# Lua string literals, not numbers, so named workspaces work too.
hyprctl eval "
hl.dispatch(hl.dsp.focus({ workspace = \"$x\" }))
hl.dispatch(hl.dsp.workspace.move({ monitor = \"$mon\" }))
hl.dispatch(hl.dsp.focus({ workspace = \"$x\" }))
" >/dev/null
