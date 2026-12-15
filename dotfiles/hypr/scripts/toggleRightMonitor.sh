#!/usr/bin/env bash
# `disable` on purpose rather than `dispatch dpms off DP-1`: it is what pushes
# workspaces 5 and 6 back onto the other two screens while this one is off.
#
# The cost is that it destroys the monitor's wl_output and re-creates it, which
# is the one thing nixos/monitors.nix cannot protect against -- see the crash it
# describes. If a round trip through this key ever takes waybar or the
# wallpapers with it, that is why, and dpms is the trade to make.
if hyprctl monitors | grep -q "DP-1"; then
    hyprctl eval 'hl.monitor({ output = "DP-1", disabled = true })'
else
    # Explicit position, matching hyprland.lua -- see the comment there for
    # why this is not `auto`.
    #
    # disabled = false is required here, not just omittable: hl.monitor()
    # only patches the fields you pass, so leaving it out keeps the monitor
    # disabled even though every other field is being reasserted.
    hyprctl eval 'hl.monitor({ output = "DP-1", mode = "1920x1080@60", position = "3136x0", scale = 1.25, disabled = false })'
fi
