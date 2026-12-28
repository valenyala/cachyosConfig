#!/usr/bin/env bash
# While any special workspace is open on a monitor, park that monitor's normal
# windows on a hidden workspace so the wallpaper shows behind it; put them back
# when it closes. Switching between special workspaces keeps them parked.
# Hyprland has no "hide the rest" option -- dim_special only dims -- so this
# follows the socket2 `activespecial` event.
# Started from hyprland.lua; one instance per session.

state="${XDG_RUNTIME_DIR}/special-wallpaper"
mkdir -p "$state"

move() { # move <ws> <addr>...
    local ws=$1 cmd="" a; shift
    for a in "$@"; do
        cmd+="hl.dispatch(hl.dsp.window.move({ workspace = '$ws', follow = false, window = 'address:$a' })); "
    done
    [ -n "$cmd" ] && hyprctl eval "$cmd" >/dev/null
}

# The workspace a monitor is on, as "<address> <selector>". Not by id: hyprctl
# reports a null id for every named and special workspace, so matching on it
# would park all of their windows too and put them back on a workspace "null".
active() { # active <monitor>
    hyprctl -j monitors | jq -r --arg m "$1" '.[] | select(.name==$m) | .activeWorkspace
        | "\(.address) \(if .id then .id else "name:" + .name end)"'
}

hide() { # hide <monitor>
    local mon=$1 ws sel
    [ -e "$state/$mon" ] && return
    read -r ws sel < <(active "$mon")
    # already on the parking workspace: nothing to put back anywhere
    [ -z "$ws" ] || [ "$ws" = "hidden-$mon" ] && return
    hyprctl -j clients | jq -r --arg w "$ws" '.[] | select(.workspace.address==$w) | .address' >"$state/$mon"
    echo "$sel" >"$state/$mon.ws"
    mapfile -t addrs <"$state/$mon"
    move "name:hidden-$mon" "${addrs[@]}"
}

show() { # show <monitor>
    local mon=$1 ws sel
    [ -e "$state/$mon" ] || return
    mapfile -t addrs <"$state/$mon"
    sel=$(cat "$state/$mon.ws")
    move "$sel" "${addrs[@]}"
    # Cycling workspaces (e+1, m+1) can land on the parking one. It has just been
    # emptied, so do not leave the monitor there.
    read -r ws _ < <(active "$mon")
    [ "$ws" = "hidden-$mon" ] && hyprctl dispatch "hl.dsp.focus({ workspace = '$sel' })" >/dev/null
    rm -f "$state/$mon" "$state/$mon.ws"
}

socat -U - "UNIX-CONNECT:${XDG_RUNTIME_DIR}/hypr/${HYPRLAND_INSTANCE_SIGNATURE}/.socket2.sock" |
while IFS= read -r line; do
    case $line in
    activespecial\>\>*)
        IFS=, read -r name mon <<<"${line#*>>}"
        # an empty name means the special workspace closed
        if [ -n "$name" ]; then hide "$mon"; else show "$mon"; fi ;;
    esac
done
