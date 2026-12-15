#!/usr/bin/env bash
# Antigravity CLI (agy) status line: plan quota used for the current model.
# Reads the session JSON on stdin and prints, for example:
#   5h 22% ↻14:30 · 7d 78% ↻Fri 09:00
# Same look as programs/claude/statusline.sh, but agy reports quota as
# *remaining* fractions (shown here as used = 100 - remaining), in four buckets: gemini-5h, gemini-weekly (Gemini
# models) and 3p-5h, 3p-weekly (third-party models). Only the pair that applies
# to the selected model is shown. A bucket that has never been used reports a
# reset_time of 1970-01-01; its reset is then left out.

input=$(cat)

fmt_reset() {
  local v=$1 epoch
  [ -z "$v" ] && return
  epoch=$(date -d "$v" +%s 2>/dev/null) || return
  # Epoch 0 means no reset is pending.
  [ "$epoch" -le 0 ] && return
  # Same day: time only. Later: weekday and time.
  if [ "$(date -d "@$epoch" +%F)" = "$(date +%F)" ]; then
    date -d "@$epoch" +%H:%M
  else
    date -d "@$epoch" '+%a %H:%M'
  fi
}

window() {
  local label=$1 key=$2 frac reset out left color
  frac=$(jq -r --arg k "$key" '.quota[$k].remaining_fraction // empty' <<<"$input")
  [ -z "$frac" ] && return
  left=$(jq -r --arg k "$key" '.quota[$k].remaining_fraction * 100 | round' <<<"$input")
  out="$label $((100 - left))%"
  reset=$(fmt_reset "$(jq -r --arg k "$key" '.quota[$k].reset_time // empty' <<<"$input")")
  [ -n "$reset" ] && out+=" ↻$reset"
  # Colour by remaining share: green above 50% left, yellow 20-50%, red below 20%.
  if [ "$left" -gt 50 ]; then color=32
  elif [ "$left" -ge 20 ]; then color=33
  else color=31
  fi
  printf '%s' $'\e['"${color}m${out}"$'\e[0m'
}

model=$(jq -r '.model.id // empty' <<<"$input")
if [[ ${model,,} == *gemini* ]]; then prefix=gemini; else prefix=3p; fi

five=$(window 5h "$prefix-5h")
seven=$(window 7d "$prefix-weekly")

if [ -n "$five" ] && [ -n "$seven" ]; then
  printf '%s · %s' "$five" "$seven"
else
  printf '%s%s' "$five" "$seven"
fi
