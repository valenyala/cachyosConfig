#!/usr/bin/env bash
# Stage random per-monitor wallpapers for the login greeter.
#
# Runs as ROOT from the greeter-wallpapers systemd timer (hourly). Root can
# traverse the user's 0700 home dir, so it reads ~/Wallpapers and copies one
# random image per monitor into a world-readable staging dir the unprivileged
# `greeter` user can read. This is why the home dir never has to be opened up.
#
# Mirrors the layout of programs/hypr/randomizeWallpapers.sh:
#   DVI-D-1 / HDMI-A-1  <- ~/Wallpapers      (root files only)
#   DP-1                <- ~/Wallpapers/Games
set -uo pipefail

WALLDIR="${WALLDIR:?WALLDIR not set}"
GAMES_DIR="$WALLDIR/Games"
DEST="${DEST:-/var/lib/greeter-wallpapers}"

# monitor -> source directory
declare -A SRC=(
  [DVI-D-1]="$WALLDIR"
  [HDMI-A-1]="$WALLDIR"
  [DP-1]="$GAMES_DIR"
)

# Sources already handed to a monitor this round, so two monitors sharing a
# directory never get the same image.
declare -A USED=()

# What each monitor showed last round, so it doesn't repeat back to back. This
# process is short-lived (one timer firing), so the previous round is recovered
# from the manifest it left behind: the staged copies are named
# "<monitor>--<original basename>", so stripping the prefix off the old dest
# path names the source image.
declare -A PREV=()
if [ -r "$DEST/manifest" ]; then
  while IFS='|' read -r mon path; do
    [ -n "${mon:-}" ] && [ -n "${path:-}" ] || continue
    base="$(basename "$path")"
    PREV["$mon"]="${base#"$mon"--}"
  done < "$DEST/manifest"
fi

# pick <dir> <prev-basename> -- a random image from <dir>, preferring one that
# no monitor has taken this round AND that this monitor didn't just show.
# Constraints give way in priority order when <dir> holds too few images: first
# the no-repeat rule, then cross-monitor distinctness.
pick() {
  local dir="$1" prev="${2:-}"
  local -a pool=() unused=() fresh=() cand=() f
  mapfile -t pool < <(find "$dir" -maxdepth 1 -type f \
    \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) \
    2>/dev/null)

  for f in ${pool+"${pool[@]}"}; do
    [ -n "${USED[$f]:-}" ] && continue
    unused+=("$f")
    [ -n "$prev" ] && [ "$(basename "$f")" = "$prev" ] && continue
    fresh+=("$f")
  done

  if   [ ${#fresh[@]}  -gt 0 ]; then cand=("${fresh[@]}")
  elif [ ${#unused[@]} -gt 0 ]; then cand=("${unused[@]}")
  else cand=(${pool+"${pool[@]}"})
  fi
  [ ${#cand[@]} -gt 0 ] || return 0

  printf '%s\n' "${cand[@]}" | shuf -n 1
}

mkdir -p "$DEST"
chmod 0755 "$DEST"

tmp="$(mktemp "$DEST/manifest.XXXXXX")"
for mon in DVI-D-1 HDMI-A-1 DP-1; do
  src="$(pick "${SRC[$mon]}" "${PREV[$mon]:-}")"
  [ -n "$src" ] || continue
  USED["$src"]=1

  # Copy under a unique name (monitor prefix + original basename) so the path
  # STRING changes when the image changes -- hyprpaper keys its cache on the
  # path, so reusing a fixed name would make it skip reloading.
  base="$(basename "$src")"
  dest="$DEST/${mon}--${base}"
  install -m 0644 "$src" "$dest"

  # Drop the previous copy for this monitor (any other basename).
  find "$DEST" -maxdepth 1 -type f -name "${mon}--*" ! -name "${mon}--${base}" -delete

  printf '%s|%s\n' "$mon" "$dest" >> "$tmp"
done

chmod 0644 "$tmp"
mv -f "$tmp" "$DEST/manifest"
