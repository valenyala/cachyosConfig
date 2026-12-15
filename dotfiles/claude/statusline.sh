#!/usr/bin/env bash
# Claude Code status line: subscription rate-limit usage.
# Reads the session JSON on stdin and prints, for example:
#   5h 42% ↻14:30 · 7d 18% ↻Fri 09:00
# The rate_limits fields are absent before the first API response and for
# API-key users; each window is then left out.

input=$(cat)

fmt_reset() {
  # resets_at may be epoch seconds or an ISO-8601 string; date -d takes both.
  local v=$1
  [ -z "$v" ] && return
  [[ $v =~ ^[0-9]+(\.[0-9]+)?$ ]] && v="@${v%.*}"
  local epoch
  epoch=$(date -d "$v" +%s 2>/dev/null) || return
  # Same day: time only. Later: weekday and time.
  if [ "$(date -d "@$epoch" +%F)" = "$(date +%F)" ]; then
    date -d "@$epoch" +%H:%M
  else
    date -d "@$epoch" '+%a %H:%M'
  fi
}

window() {
  local label=$1 key=$2 pct reset out
  pct=$(jq -r ".rate_limits.$key.used_percentage // empty" <<<"$input")
  reset=$(jq -r ".rate_limits.$key.resets_at // empty" <<<"$input")
  [ -z "$pct" ] && [ -z "$reset" ] && return
  out="$label"
  [ -n "$pct" ] && out+=" $(printf '%.0f' "$pct")%"
  reset=$(fmt_reset "$reset")
  [ -n "$reset" ] && out+=" ↻$reset"
  # Colour by remaining share: green above 50%, yellow 20-50%, red below 20%.
  if [ -n "$pct" ]; then
    local left color
    left=$(( 100 - $(printf '%.0f' "$pct") ))
    if [ "$left" -gt 50 ]; then color=32
    elif [ "$left" -ge 20 ]; then color=33
    else color=31
    fi
    out=$'\e['"${color}m${out}"$'\e[0m'
  fi
  printf '%s' "$out"
}

five=$(window 5h five_hour)
seven=$(window 7d seven_day)

if [ -n "$five" ] && [ -n "$seven" ]; then
  printf '%s · %s' "$five" "$seven"
else
  printf '%s%s' "$five" "$seven"
fi
