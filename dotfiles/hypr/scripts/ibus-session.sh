#!/usr/bin/env bash
# ExecStart for the `ibus` user service (dotfiles/systemd-user/ibus.service).
#
# Runs ibus-ui-gtk3 in the foreground with DISPLAY unset so GTK3 does not open
# an X11 GdkDisplay on XWayland (which segfaults on XI2 device churn from
# Sunshine's virtual uinput devices — upstream ibus#2642).
set -u

# Arch packages ibus-ui-gtk3 under /usr/lib/ibus/ibus-ui-gtk3.
panel=""
for candidate in /usr/lib/ibus/ibus-ui-gtk3 /usr/libexec/ibus-ui-gtk3; do
  if [ -x "$candidate" ]; then
    panel="$candidate"
    break
  fi
done
[ -n "$panel" ] || { echo "ibus-ui-gtk3 not found under /usr/lib/ibus or /usr/libexec" >&2; exit 1; }

# Clear any orphaned daemon or hand-started panel holding org.freedesktop.IBus.
pkill -x ibus-daemon 2>/dev/null
pkill -x ibus-ui-gtk3 2>/dev/null
for _ in $(seq 1 20); do
  pgrep -x ibus-daemon >/dev/null || pgrep -x ibus-ui-gtk3 >/dev/null || break
  sleep 0.1
done

unset DISPLAY
exec "$panel" --enable-wayland-im --exec-daemon --daemon-args "--xim --panel disable"
