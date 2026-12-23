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

hide() { # hide <monitor>
    local mon=$1 wsid
    [ -e "$state/$mon" ] && return
    wsid=$(hyprctl -j monitors | jq -r --arg m "$mon" '.[] | select(.name==$m) | .activeWorkspace.id')
    hyprctl -j clients | jq -r --argjson w "$wsid" '.[] | select(.workspace.id==$w) | .address' >"$state/$mon"
    echo "$wsid" >"$state/$mon.ws"
    mapfile -t addrs <"$state/$mon"
    move "name:hidden-$mon" "${addrs[@]}"
}

show() { # show <monitor>
    local mon=$1
    [ -e "$state/$mon" ] || return
    mapfile -t addrs <"$state/$mon"
    move "$(cat "$state/$mon.ws")" "${addrs[@]}"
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
