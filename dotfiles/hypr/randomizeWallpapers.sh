#!/usr/bin/env bash
# Hyprpaper wallpaper shuffler — runs at login, rotates every 30 minutes.
# Left/center (DVI-D-1, HDMI-A-1): ~/Wallpapers  (root files only, no subdirs)
# Right (DP-1):                     ~/Wallpapers/Games
#
# It also supervises hyprpaper, which is what "the wallpapers are gone" turned
# out to be. Three separate things were wrong:
#
#   * hyprpaper was started once, above the loop, and never checked again. When
#     it died -- a DP-1 unplug/replug can kill it with a Wayland protocol
#     error, see nixos/monitors.nix -- nothing brought it back.
#   * it does not only die, it *wedges*: still in the process table, spinning
#     at ~20% CPU, no longer answering IPC and ignoring SIGTERM. A liveness
#     check that only asks `pgrep` cannot see that, so the check below asks it
#     a question instead and SIGKILLs it when it will not answer.
#   * every `hyprctl hyprpaper preload` in here failed. hyprctl 0.55.4 only
#     forwards `wallpaper` and `listactive` to hyprpaper and rejects the rest
#     client-side with "invalid hyprpaper request" -- straight into &>/dev/null.
#     `wallpaper` loads the image by itself, so the preloads were never needed;
#     what they did cost us is any way to *unload*, hence the memory ceiling.
#
# The loop re-checks hyprpaper and the monitor list every few seconds and
# re-applies whenever either changed, so a screen that just came back gets its
# wallpaper without waiting out the rotation.
#
# It also runs one pick ahead of the screen. The trio for the next rotation is
# chosen as soon as the current one is applied and handed to the bar (prep()),
# which spends the idle time working out what colours that trio wants. The
# alternative -- the bar noticing the change after the fact -- is what it used
# to do, and meant the wallpaper changed and the bar caught up with it a few
# seconds later.

WALLDIR="$HOME/Wallpapers"
GAMES_DIR="$WALLDIR/Games"

ROTATE_EVERY=1800          # seconds between new picks
CHECK_EVERY=5              # seconds between health checks
HEALTH_TIMEOUT=5           # seconds to allow for one IPC round trip
RSS_LIMIT_KB=$((600*1024)) # restart hyprpaper if it grows past this

# Wait until hyprland is ready
until hyprctl monitors &>/dev/null; do
    sleep 1
done

# What each monitor is showing right now, so the next rotation can avoid it --
# and so a re-apply knows what to push without picking anything new.
LEFT=""
CENTER=""
RIGHT=""

# And the trio queued behind it. The rotation runs one pick ahead of the screen
# so the bar can derive its colours from the next wallpaper before that
# wallpaper is up, and change with it rather than a few seconds later; see
# prep() and programs/quickshell/scripts/wallcolors.sh.
NEXT_LEFT=""
NEXT_CENTER=""
NEXT_RIGHT=""

# images <dir> -- the image files directly in <dir>, one per line.
images() {
    find "$1" -maxdepth 1 -type f \
        \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) \
        2>/dev/null
}

# pick <exclude>... -- reads a pool on stdin, prints one random entry that is
# not among the excluded paths, or nothing if every entry is excluded. Callers
# retry with fewer exclusions to decide which constraint gives way first.
pick() {
    local -a pool=() ok=()
    local f x skip
    mapfile -t pool
    for f in ${pool+"${pool[@]}"}; do
        [ -n "$f" ] || continue
        skip=""
        for x in "$@"; do
            [ -n "$x" ] && [ "$f" = "$x" ] && { skip=1; break; }
        done
        [ -n "$skip" ] || ok+=("$f")
    done
    [ ${#ok[@]} -gt 0 ] || return 0
    printf '%s\n' "${ok[@]}" | shuf -n 1
}

# choose -- pick the images the *next* rotation will use, into NEXT_*. Kept one
# step ahead of what is on screen so the bar can sample them while nothing is
# happening; promote() is what makes them current. The avoid-lists are against
# LEFT/CENTER/RIGHT, so "do not repeat" still means "not the picture that is up".
choose() {
    local left center right pool games

    pool=$(images "$WALLDIR")
    games=$(images "$GAMES_DIR")

    # Left just avoids repeating itself.
    left=$(pick "$LEFT" <<<"$pool")
    [ -n "$left" ] || left=$(pick <<<"$pool")

    # Center must differ from left -- the two share ~/Wallpapers and showing one
    # image twice is the more obvious eyesore -- so when the pool is too small
    # for both rules, not repeating itself is what gives way first.
    center=$(pick "$CENTER" "$left" <<<"$pool")
    [ -n "$center" ] || center=$(pick "$left" <<<"$pool")
    [ -n "$center" ] || center="$left"

    # Right has ~/Wallpapers/Games to itself, so it only avoids repeating.
    right=$(pick "$RIGHT" <<<"$games")
    [ -n "$right" ] || right=$(pick <<<"$games")

    NEXT_LEFT="$left"
    NEXT_CENTER="$center"
    NEXT_RIGHT="$right"
}

# promote -- the trio chosen last time becomes the one to show.
promote() {
    LEFT="$NEXT_LEFT"
    CENTER="$NEXT_CENTER"
    RIGHT="$NEXT_RIGHT"
}

# apply -- push LEFT/CENTER/RIGHT at hyprpaper. Cheap and idempotent, which is
# what lets it double as the "a monitor came back" and "hyprpaper restarted
# with an empty cache" recovery path.
apply() {
    hyprctl hyprpaper wallpaper "DVI-D-1,$LEFT"    &>/dev/null
    hyprctl hyprpaper wallpaper "HDMI-A-1,$CENTER" &>/dev/null
    hyprctl hyprpaper wallpaper "DP-1,$RIGHT"      &>/dev/null

    # Wake wallcolors.sh instead of leaving it to poll.
    signal_bars 1
}

# signal_bars <line> -- write one line to the bar's wallcolors FIFO --
# programs/quickshell/scripts/wallcolors.sh reads qs-wallcolors.fifo. If the bar
# is not up the FIFO does not exist, and the loop skips it.
#
# Read-write open so this never blocks if the bar is not running to have opened
# the FIFO for reading.
signal_bars() {
    local fifo
    for fifo in "${XDG_RUNTIME_DIR:-/tmp}"/qs-wallcolors.fifo; do
        [ -p "$fifo" ] && { exec 4<>"$fifo"; printf '%s\n' "$1" >&4; exec 4>&-; } 2>/dev/null
    done
}

# prep -- hand the bar the trio that is coming, so it can derive the colours now
# instead of at the swap. Without this the bar cannot know: it reads what is on
# screen (`hyprctl hyprpaper listactive`), which by definition is the picture
# being replaced, so the sampling could only ever start *after* the wallpaper had
# already changed -- and it is nine full-size ImageMagick decodes, which is long
# enough to watch the bar catch up.
#
# One line per monitor, `prep <connector> <path>`: the monitor matters as much as
# the file, because the crop the bar samples depends on the geometry the picture
# is going to be shown at.
prep() {
    signal_bars "prep DVI-D-1 $NEXT_LEFT"
    signal_bars "prep HDMI-A-1 $NEXT_CENTER"
    signal_bars "prep DP-1 $NEXT_RIGHT"
}

hyprpaper_pid() {
    pgrep -x hyprpaper | head -n1
}

# healthy -- running, still answering, and not ballooning.
healthy() {
    local pid rss

    pid=$(hyprpaper_pid)
    [ -n "$pid" ] || return 1

    # The real test. A wedged hyprpaper passes `pgrep` and fails this.
    timeout "$HEALTH_TIMEOUT" hyprctl hyprpaper listactive &>/dev/null || return 1

    # With no working `unload` request (see the header), hyprpaper keeps every
    # image it has ever been given -- a few hundred MB per day of uptime, and
    # the wedged instances found so far were all large. Restarting is the only
    # lever available; the ceiling is high enough that this is rare.
    rss=$(awk '/^VmRSS:/{print $2}' "/proc/$pid/status" 2>/dev/null)
    [ -n "$rss" ] && [ "$rss" -gt "$RSS_LIMIT_KB" ] && return 1

    return 0
}

# restart_hyprpaper -- SIGTERM, then SIGKILL, because a wedged one sits through
# SIGTERM and `killall hyprpaper` alone leaves it spinning.
restart_hyprpaper() {
    local pid
    pid=$(hyprpaper_pid)
    if [ -n "$pid" ]; then
        kill "$pid" 2>/dev/null
        sleep 1
        if kill -0 "$pid" 2>/dev/null; then
            kill -9 "$pid" 2>/dev/null
            sleep 1
        fi
    fi
    hyprpaper &>/dev/null &
    sleep 1
}

# monitor_set -- the outputs Hyprland currently has, as one comparable line. A
# change means one was just added or removed, and anything new is showing
# nothing until we push a wallpaper at it.
monitor_set() {
    hyprctl monitors 2>/dev/null | awk '/^Monitor /{print $2}' | sort | tr '\n' ' '
}

healthy || restart_hyprpaper
MONITORS=$(monitor_set)

# The first trio has nobody to warn: the bar samples it the slow way, once, at
# login, while it is still coming up anyway. Every rotation after this one is
# prepared a whole ROTATE_EVERY in advance.
choose
promote
apply
choose
prep

elapsed=0
while true; do
    sleep "$CHECK_EVERY"
    elapsed=$(( elapsed + CHECK_EVERY ))

    reapply=0
    rotated=0
    relist=0

    if ! healthy; then
        restart_hyprpaper
        reapply=1
    fi

    now=$(monitor_set)
    if [ "$now" != "$MONITORS" ]; then
        MONITORS="$now"
        reapply=1
        # A monitor came or went, so the geometry the next trio was sampled at
        # is not the geometry it will be shown at, and what the bar worked out
        # is no longer about the right pixels. Ask again for the same images.
        relist=1
    fi

    if [ "$elapsed" -ge "$ROTATE_EVERY" ]; then
        elapsed=0
        promote
        reapply=1
        rotated=1
    fi

    if [ "$reapply" -eq 1 ]; then
        apply
    fi

    # After the swap, never before it: sampling the next trio is the expensive
    # part, and the point of all this is that it happens while nothing is
    # waiting on it.
    if [ "$rotated" -eq 1 ]; then
        choose
        prep
    elif [ "$relist" -eq 1 ]; then
        prep
    fi
done
