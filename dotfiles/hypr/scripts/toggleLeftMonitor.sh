#!/usr/bin/env bash
if hyprctl monitors | grep -q "DVI-D-1"; then
    hyprctl eval 'hl.monitor({ output = "DVI-D-1", disabled = true })'
else
    # disabled = false is required, not just omittable: hl.monitor() only
    # patches the fields you pass, so leaving it out keeps the monitor
    # disabled even though every other field is being reasserted.
    hyprctl eval 'hl.monitor({ output = "DVI-D-1", mode = "1920x1080@60", position = "0x0", scale = 1.25, disabled = false })'
fi
