#!/usr/bin/env bash
# Register ~/Wallpapers as Brave's new-tab-page custom backgrounds. Runs at login.
#
# Brave keeps its NTP background in two places: the image must live in
# <profile>/sanitized_background_images/, and <profile>/Preferences must name it
# under brave.new_tab_page. We symlink rather than copy -- Brave follows symlinks
# out of that directory, which saves duplicating ~250MB of wallpapers.
#
# Brave rewrites Preferences from memory while running, so any edit made with it
# open is lost on exit. Hence: login only, and bail out if it is already up.

set -euo pipefail

WALLDIR="$HOME/Wallpapers"
BRAVE_ROOT="$HOME/.config/BraveSoftware/Brave-Browser"

[ -d "$WALLDIR" ] || exit 0
[ -d "$BRAVE_ROOT" ] || exit 0

if pgrep -f "$BRAVE_ROOT" >/dev/null 2>&1; then
    echo "brave-ntp-wallpapers: brave is running, skipping" >&2
    exit 0
fi

# Root files only -- Wallpapers/Games is the right-monitor set, not for the NTP.
# -L so this still works if ~/Wallpapers is itself a symlink to another disk.
mapfile -d '' -t images < <(
    find -L "$WALLDIR" -maxdepth 1 -type f \
        \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" \) \
        -print0
)
[ ${#images[@]} -gt 0 ] || exit 0

# Every profile that has been initialised (Default, Profile 1, ...).
for profile in "$BRAVE_ROOT"/Default "$BRAVE_ROOT"/Profile\ *; do
    prefs="$profile/Preferences"
    [ -f "$prefs" ] || continue

    bgdir="$profile/sanitized_background_images"
    mkdir -p "$bgdir"

    # Drop only our own links; images uploaded through Brave's UI are real files.
    find "$bgdir" -maxdepth 1 -type l -delete

    names=()
    for img in "${images[@]}"; do
        # The name ends up in a chrome://custom-wallpaper/ URL, so keep it plain.
        safe=$(printf '%s' "${img##*/}" | tr ' ' '_' | tr -cd '[:alnum:]._-')
        ln -sfn "$img" "$bgdir/$safe"
        names+=("$safe")
    done

    # random=true makes Brave pick from the list itself; seeding selected_value
    # with a random one means the background still varies if it ever ignores it.
    start=$(printf '%s\n' "${names[@]}" | shuf -n 1)

    # Same-directory temp file so the swap is an atomic rename. A malformed
    # Preferences makes Brave reset the whole profile, so never write in place.
    tmp=$(mktemp "$prefs.XXXXXX")
    if jq --arg start "$start" --args '
          .brave.new_tab_page.background = {
              type: "custom_image",
              random: true,
              selected_value: $start
          }
        | .brave.new_tab_page.custom_background_image_list = $ARGS.positional
        | .brave.new_tab_page.show_background_image = true
        | .brave.new_tab_page.show_branded_background_image = false
        ' "${names[@]}" <"$prefs" >"$tmp"; then
        mv "$tmp" "$prefs"
        echo "brave-ntp-wallpapers: ${#names[@]} wallpapers -> ${profile##*/}" >&2
    else
        rm -f "$tmp"
        echo "brave-ntp-wallpapers: jq failed on $prefs, left untouched" >&2
    fi
done
