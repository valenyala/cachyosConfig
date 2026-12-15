#!/usr/bin/env bash
# Toggle between dvorak (direct input) and rime (pinyin).
# Bound to Super+Space in hyprland.conf.
if [[ "$(ibus engine 2>/dev/null)" == "rime" ]]; then
    ~/.scripts/dvorak.sh
else
    ~/.scripts/rime.sh
fi
