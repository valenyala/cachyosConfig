#!/usr/bin/env bash
# Apply the staged per-monitor wallpapers inside the greeter's Hyprland session.
#
# Runs as the `greeter` user (exec-once in the greeter Hyprland config). It waits
# for Hyprland + hyprpaper to come up, applies whatever the staging timer put in
# the manifest, and re-applies whenever that manifest changes -- so the login
# screen rotates (roughly hourly, driven by the root timer) while it stays up.
set -uo pipefail

DEST="${DEST:-/var/lib/greeter-wallpapers}"

# Wait for the compositor.
until hyprctl monitors >/dev/null 2>&1; do sleep 1; done

# Wait for hyprpaper's IPC socket. It is a sibling exec-once, so it can still be
# starting when we get here, and every request fails until its socket is up.
# `listactive` is the read-only probe; unlike a wallpaper request it can't half
# apply anything while we poll.
until hyprctl hyprpaper listactive >/dev/null 2>&1; do sleep 0.1; done

# Apply every monitor in the manifest. Returns 0 only when EVERY entry was set:
# treating a partial result as success used to latch `last` below and leave the
# monitors that missed out blank until the next hourly rotation.
#
# No preload pass: hyprpaper 0.8.4 answers "invalid hyprpaper request" to both
# `preload` and `unload`, so those calls were silently doing nothing. `wallpaper`
# loads the image itself.
apply() {
  local total=0 set=0 mon path
  [ -r "$DEST/manifest" ] || return 1
  while IFS='|' read -r mon path; do
    [ -n "${mon:-}" ] && [ -r "${path:-}" ] || continue
    total=$((total + 1))
    if hyprctl hyprpaper wallpaper "$mon,$path" >/dev/null 2>&1; then
      set=$((set + 1))
    fi
  done < "$DEST/manifest"
  [ "$total" -gt 0 ] && [ "$set" -eq "$total" ]
}

# Poll hard until the first successful apply so the wallpaper lands with the
# login form, then idle back to a slow tick that only has to notice the hourly
# rotation. A later manifest that fails to apply drops us back to fast retries.
last=""
interval=0.2
while true; do
  if [ -r "$DEST/manifest" ]; then
    cur="$(stat -c %Y "$DEST/manifest" 2>/dev/null || echo 0)"
    if [ "$cur" != "$last" ]; then
      if apply; then
        last="$cur"
        interval=10
      else
        interval=0.2
      fi
    fi
  fi
  sleep "$interval"
done
