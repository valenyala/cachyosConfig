#!/usr/bin/env bash
# Recolour the bar from whatever wallpaper is on each monitor.
#
# Run from hyprland.lua's autostart. Blocks on a FIFO that randomizeWallpapers.sh
# signals after every apply(), and regenerates ../colors.json -- per monitor and
# per bar zone -- whenever the set of wallpapers actually changed. The FIFO read
# also times out every POLL seconds, so a wallpaper set by hand (hyprctl hyprpaper
# wallpaper typed directly, bypassing randomizeWallpapers.sh) is still picked up,
# just on that slower cadence rather than instantly.
#
# The FIFO carries two things. Any line at all means "look at what is on screen
# again"; a line of `prep <connector> <path>` additionally names a wallpaper that
# is *going* to be shown there. Deriving a palette is nine ImageMagick decodes of
# full-size photos, so doing it when the wallpaper appears means doing it while
# someone is watching -- the picture changed seconds ago and the bar is still
# wearing the old one's colours. randomizeWallpapers.sh therefore runs one pick
# ahead of the screen and sends the coming trio as soon as the current one is
# applied; warm() samples it into CACHE during the idle rotation, and the
# generate() that follows the swap finds everything it needs already there.
#
# The old behaviour is still the floor, not a fallback that has to be maintained
# separately: a `prep` that never arrived, or named a file that has since been
# deleted, or was sampled for a monitor that has since changed size, is a cache
# miss and nothing more.
#
# This is the old eww bar's wallcolors.sh with its output changed and nothing else.
# The sampling, the crop correction and the contrast maths in wallcolors.awk are
# the hard part and are unchanged; all that differs is that the derived colours
# come out as JSON for services/Colors.qml to read, rather than as a SCSS block
# for eww's stylesheet to import. There is no cascade here to import something
# into, and no reason to invent one: six values per zone is what wallcolors.awk
# actually produces, and everything the old block() spelled out beyond that was an
# alpha of one of them, which services/ZonePalette.qml now derives.
#
# All modules in a zone share one accent. The point here is legibility against an
# arbitrary photo, which per-module hues actively work against. wallcolors.awk
# does the derivation (and the contrast maths); this script decides *which pixels*
# each group of modules is actually sitting on, which is the other half of the
# problem: a wallpaper that is pitch dark under the workspaces and blown out
# under the clock has no single answer.
#
# Two corrections are needed to sample the right pixels:
#
#   * hyprpaper scales a wallpaper to *cover* the monitor and crops the overflow,
#     so image pixels are not screen pixels. Most of the collection is 16:9 like
#     the monitors and crops to nothing, but a handful are wider (up to 2.07:1)
#     and lose their sides. crop_for() undoes that mapping.
#   * the bar's three groups sit at known places (left edge, centred, right edge)
#     rather than spread evenly, so the strip has to be cut where they actually
#     are.
#
# Finer than this -- a rect per pill rather than per group -- would now be
# *possible*, since the bar knows its own widget geometry, but it is still the
# wrong idea: the pills move whenever the clock or the window title changes width,
# and a palette that shifted every second would be worse than one that is a little
# coarse.
set -u

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
out="$here/../colors.json"
awkfile="$here/wallcolors.awk"

POLL=10        # fallback: seconds between wallpaper checks if never signaled
SEGMENTS=16    # slices across a zone that contrast is checked against
BAR_H=40       # sampled strip height; a little taller than the 34px bar on purpose

# Zones, as logical-pixel rects: <class> <x> <y> <w> <h>, where W and H are
# substituted with the monitor's logical size. These track the three zones in
# ../modules/Bar.qml and are cut a little wider than the pills they cover, which
# the percentile in wallcolors.awk absorbs.
ZONES=(
    "l  0          0  240  $BAR_H"    # workspaces, flush left
    "c  W/2-240    0  480  $BAR_H"    # window title + close, centred
    "r  W-480      0  480  $BAR_H"    # audio/cpu/clock/tray/ibus/power, flush right
)
# The drawers deliberately have no zone of their own. Their rects are known
# exactly, but unlike the bar they are not in the exclusive zone, so what is
# behind them is usually a window rather than the wallpaper -- colours derived
# from the picture underneath would be wrong most of the time. They reuse zone-r
# instead, which is also what they should look like: each hangs off a zone-r pill,
# and sampling separately made the hardware drawer visibly disagree with the cpu
# pill it grew out of.

# dims <image> -- "<w> <h>", memoised. Asked once per zone per monitor and the
# answer never changes for a given file, but `identify` still has to open and
# parse a 10MB PNG to say it -- which was most of what a swap paid once the
# palettes themselves were being precomputed.
declare -A DIMS
dims() {
    local img="$1"
    [ -n "${DIMS[$img]:-}" ] || DIMS[$img]=$(identify -format '%w %h' "$img" 2>/dev/null)
    printf '%s\n' "${DIMS[$img]}"
}

# crop_for <image> <mon-w> <mon-h> <x> <y> <w> <h> -- turn a logical-pixel rect
# on screen into the ImageMagick crop of the wallpaper that ends up there.
crop_for() {
    dims "$1" \
      | awk -v mw="$2" -v mh="$3" -v rx="$4" -v ry="$5" -v rw="$6" -v rh="$7" '{
            W = $1; H = $2
            if (W <= 0 || H <= 0) exit 1
            # hyprpaper covers: scale up until both axes fit, crop the overflow
            # evenly off both sides. s is image px -> screen px.
            s = (mw / W > mh / H) ? mw / W : mh / H
            x0 = (W - mw / s) / 2          # first image column that is on screen
            y0 = (H - mh / s) / 2
            x = x0 + rx / s; y = y0 + ry / s
            w = rw / s;      h = rh / s
            # Clamp into the image; a zone can hang off the edge on an odd
            # aspect ratio, and ImageMagick would rather not be asked.
            if (x < 0) { w += x; x = 0 }
            if (y < 0) { h += y; y = 0 }
            if (x + w > W) w = W - x
            if (y + h > H) h = H - y
            if (w < 1 || h < 1) exit 1
            printf "%dx%d+%d+%d", w, h, x, y
        }'
}

# palette <image> <crop> -- `key=value` lines for one zone of one wallpaper.
# Memoised: the rotation revisits images, and each miss costs three ImageMagick
# decodes of a full-size photo.
declare -A CACHE
palette() {
    local img="$1" crop="$2" key="$1|$2" p
    if [ -n "${CACHE[$key]:-}" ]; then
        printf '%s\n' "${CACHE[$key]}"
        return
    fi

    p=$({
        printf 'AVG %s\n' "$(magick "$img" -crop "$crop" +repage \
                                 -resize 1x1\! -depth 8 -format '%[hex:p{0,0}]' info:)"
        # Quantised histogram: `-resize 160x` first so the quantiser sees a
        # manageable number of pixels regardless of wallpaper resolution, which
        # also keeps the timing stable across monitors.
        magick "$img" -crop "$crop" +repage \
               -resize 160x -colors 12 -depth 8 -format '%c' histogram:info: \
          | awk '{ if (match($0, /#[0-9A-Fa-f]{6}/))
                     printf "HIST %d %s\n", $1 + 0, substr($0, RSTART + 1, 6) }'
        # The zone squashed to SEGMENTS columns: what the pills sit on at each
        # point across it. The mean alone is not enough to judge contrast -- a
        # zone dark at one end and blown out at the other averages to a mid-tone
        # that describes neither end.
        magick "$img" -crop "$crop" +repage \
               -resize "${SEGMENTS}x1"\! -depth 8 txt:- \
          | awk '{ if (match($0, /#[0-9A-Fa-f]{6}/))
                     printf "SEG %s\n", substr($0, RSTART + 1, 6) }'
    } 2>/dev/null | awk -f "$awkfile")

    [ -n "$p" ] || return 1
    CACHE[$key]="$p"
    printf '%s\n' "$p"
}

# fields <monitor> <zone> -- one flat line per zone, from `palette` output on
# stdin, for the jq pass in generate() to assemble into an object. Every value is
# a hex colour or a number and the monitor is a connector name, so there is
# nothing here that needs quoting.
#
# `solid` rather than `bg`: wallcolors.awk emits the pill fill both as an "r,g,b"
# triple and as a hex string, and the two are the same colour -- the hex one is
# what QML wants.
fields() {
    local mon="$1" zone="$2"
    local fg dim on alert solid alpha k v
    while IFS='=' read -r k v; do
        case "$k" in
            fg) fg=$v ;; dim) dim=$v ;; on) on=$v ;;
            alert) alert=$v ;; solid) solid=$v ;; alpha) alpha=$v ;;
        esac
    done
    [ -n "${fg:-}" ] || return 1
    printf '%s %s %s %s %s %s %s %s\n' "$mon" "$zone" "$fg" "$dim" "$on" "$alert" "$solid" "$alpha"
}

# geometry -- "<monitor> <logical-w> <logical-h>" per line.
#
# Held for the length of one pass of the main loop, which clears GEO. zone_crops
# is called once per monitor and once per prep, and this is an hyprctl round
# trip and a jq -- worth asking once per wake rather than six times, and the
# answer cannot change mid-pass in any way that matters.
GEO=""
geometry() {
    [ -n "$GEO" ] || GEO=$(hyprctl -j monitors 2>/dev/null \
      | jq -r '.[] | "\(.name) \((.width / .scale) | round) \((.height / .scale) | round)"')
    printf '%s\n' "$GEO"
}

# zone_crops <monitor> <image> -- the ImageMagick crop for each of this
# monitor's zones, one `<zone> <crop>` per line. Both generate() and warm() want
# this and neither wants the rect arithmetic inline.
zone_crops() {
    local mon="$1" img="$2" geo mw mh spec zone rx ry rw rh crop
    geo="$(geometry)"
    read -r mw mh < <(awk -v m="$mon" '$1 == m { print $2, $3; exit }' <<<"$geo")
    [ -n "${mw:-}" ] && [ -n "${mh:-}" ] || return 1

    for spec in "${ZONES[@]}"; do
        # shellcheck disable=SC2086
        set -- $spec
        # The rect columns are arithmetic in W and H (see ZONES); substitute
        # this monitor's logical size and let the shell do it.
        zone=$1
        rx=$(( ${2//W/$mw} )); ry=$(( ${3//H/$mh} ))
        rw=$(( ${4//W/$mw} )); rh=$(( ${5//H/$mh} ))

        crop=$(crop_for "$img" "$mw" "$mh" "$rx" "$ry" "$rw" "$rh") || continue
        [ -n "$crop" ] || continue
        printf '%s %s\n' "$zone" "$crop"
    done
}

# warm <monitor> <image> -- sample a wallpaper that is not on screen yet, for
# the monitor it is going to be shown on, and keep the result. Nothing is
# written and nothing is restyled; this only fills CACHE, so that the generate()
# which follows the actual swap is arithmetic on values already in hand instead
# of nine ImageMagick decodes.
#
# randomizeWallpapers.sh sends these (its prep()) as soon as it has applied the
# current trio, so this runs with a whole rotation of nothing-else-happening to
# do it in. The monitor is part of the request and not a guess: the crop depends
# on the geometry the image will be shown at, and a palette sampled for the
# wrong monitor is a cache entry that will never be hit.
#
# Failure is silence. A file deleted between the pick and here, or a monitor
# that has since gone away, just means the swap pays the old cost.
warm() {
    local mon="$1" img="$2" zone crop
    [ -n "$mon" ] && [ -n "$img" ] && [ -r "$img" ] || return 0

    # Measure the file here, in this shell, before zone_crops asks: it is read
    # through a process substitution, and a subshell cannot put anything back
    # into DIMS. Priming it first is what makes the entry outlive this call and
    # be there for the generate() after the swap -- subshells inherit, they just
    # cannot export upwards.
    dims "$img" >/dev/null 2>&1 || true

    while read -r zone crop; do
        [ -n "$crop" ] || continue
        palette "$img" "$crop" >/dev/null 2>&1 || true
    done < <(zone_crops "$mon" "$img" 2>/dev/null)
}

generate() {
    local wallpapers="$1" mon img zone crop tmp
    tmp="$out.tmp.$$"

    {
        while read -r mon img; do
            [ -n "${img:-}" ] && [ -r "$img" ] || continue
            dims "$img" >/dev/null 2>&1 || true   # in this shell; see warm()

            while read -r zone crop; do
                [ -n "$crop" ] || continue
                palette "$img" "$crop" | fields "$mon" "$zone" || true
            done < <(zone_crops "$mon" "$img")
        done <<<"$wallpapers"
    } | jq -R -n '
          reduce (inputs | select(length > 0) | split(" ")) as $f ({};
            .[$f[0]] += {
              ($f[1]): {
                fg:    $f[2],
                dim:   $f[3],
                on:    $f[4],
                alert: $f[5],
                base:  $f[6],
                alpha: ($f[7] | tonumber)
              }
            })' >"$tmp" || { rm -f "$tmp"; return 1; }

    # Only touch the real file when the colours actually differ: the bar watches
    # it, and rewriting identical content would restyle every bar for nothing.
    if [ -e "$out" ] && cmp -s "$tmp" "$out"; then
        rm -f "$tmp"
        return 1
    fi
    mv "$tmp" "$out"
}

# active -- "<monitor> <path>" per line, for monitors that have a wallpaper.
active() {
    hyprctl hyprpaper listactive 2>/dev/null | sed -n 's/^\([^:]*\): \(.*\)$/\1 \2/p'
}

until hyprctl monitors &>/dev/null; do sleep 1; done

# Unlike the eww port there is no empty file to lay down first. eww.scss ended in
# `@import "colors"` and a missing import was a hard scss compile error, so the
# daemon came up with no stylesheet at all on a fresh checkout; services/Colors.qml
# treats a missing colors.json as "no palette yet" and the bar wears its
# checked-in Catppuccin fallback until this loop produces one.

fifo="${XDG_RUNTIME_DIR:-/tmp}/qs-wallcolors.fifo"
[ -p "$fifo" ] || mkfifo "$fifo"
# Read-write open so the loop never sees EOF between writers (a plain read-only
# open would spin once the last writer closes), and so a signal sent before we
# finish starting up isn't lost.
exec 3<>"$fifo"

last=""
while true; do
    GEO=""          # re-asked once per pass; see geometry()
    now="$(active)"
    if [ -n "$now" ] && [ "$now" != "$last" ]; then
        last="$now"
        # The bar reloads colors.json on its own when the file changes; there is
        # nothing to poke here.
        #
        # This is the step the look-ahead is for. Everything it needs was
        # sampled a rotation ago by the `prep` branch below, so with the cache
        # warm it is awk and one jq -- fast enough that the colours land with
        # the wallpaper rather than after it. A cold cache still works and is
        # simply the old speed, which is what a wallpaper set by hand gets.
        generate "$now" || true
    fi

    # Blocks until randomizeWallpapers.sh signals the FIFO, or POLL seconds pass
    # -- the fallback that still catches a wallpaper set by hand.
    if read -r -t "$POLL" line <&3; then
        case "$line" in
            # `prep <connector> <path>`: a wallpaper that is not up yet. Sample
            # it now, while the loop has nothing else to do.
            'prep '*)
                line=${line#prep }
                warm "${line%% *}" "${line#* }"
                ;;
        esac
    fi
done
