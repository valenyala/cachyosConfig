#!/usr/bin/env bash
# The previous lock screen, kept whole and still runnable.
#
# lock.sh launches the quickshell lock (~/.config/quickshell/lock.qml) now. This
# is the hyprlock arrangement it replaced, unchanged: pick three wallpapers,
# write them into hyprlock-bg.conf, and start hyprlock -- which is the whole
# reason the picking happens out here in the shell, since hyprlock reads its
# backgrounds once at startup and cannot be told to change them afterwards.
#
# Restoring it is editing lock.sh to exec this instead, and nothing else.
# ../hyprlock.conf and the hyprlock package are both still in the repo.
WALLDIR="$HOME/Wallpapers"
GAMES_DIR="$WALLDIR/Games"
BG_CONF="$HOME/.config/hypr/hyprlock-bg.conf"

left=$(find "$WALLDIR" -maxdepth 1 -type f \
    \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) \
    | shuf -n 1)
center=$(find "$WALLDIR" -maxdepth 1 -type f \
    \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) \
    | shuf -n 1)
right=$(find "$GAMES_DIR" -maxdepth 1 -type f \
    \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) \
    | shuf -n 1)

cat > "$BG_CONF" <<BGEOF
background {
    monitor = DVI-D-1
    path = $left
    blur_passes = 0
}

background {
    monitor = HDMI-A-1
    path = $center
    blur_passes = 0
}

background {
    monitor = DP-1
    path = $right
    blur_passes = 0
}
BGEOF

hyprlock
