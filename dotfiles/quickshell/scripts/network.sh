#!/usr/bin/env bash
# Primary network link as JSON {icon, class, tooltip} for the bar. Mirrors Waybar's
# network module: wifi glyph + essid/signal, ethernet glyph + connection name,
# or a red disconnected glyph.
set -u

line=$(nmcli -t -f TYPE,STATE,CONNECTION device status 2>/dev/null \
  | awk -F: '$2=="connected" && $1!="loopback" {print; exit}')

type=${line%%:*}
conn=${line##*:}

if [ -z "$type" ]; then
  printf '{"icon":"󰤭","class":"disconnected","tooltip":"No network"}\n'
  exit 0
fi

case "$type" in
  wifi)
    read -r signal ssid < <(nmcli -t -f IN-USE,SIGNAL,SSID device wifi 2>/dev/null \
      | awk -F: '$1=="*"{print $2, $3; exit}')
    printf '{"icon":"󰤨","class":"","tooltip":"%s: %s%%"}\n' "${ssid:-$conn}" "${signal:-?}"
    ;;
  *)
    printf '{"icon":"󰈀","class":"","tooltip":"%s"}\n' "$conn"
    ;;
esac
