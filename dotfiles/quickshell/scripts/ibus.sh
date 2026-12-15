#!/usr/bin/env bash
# Current ibus engine -> {label, class, tip} for the bar's input-method widget.
# Emits once at startup, then again every time dvorak.sh/rime.sh signal a switch
# through the FIFO below -- no polling. The engine maps to a language the way
# swich.sh toggles them: rime = Chinese pinyin, the xkb:us:* variants = English.
# "off" when the daemon is down.
set -u

fifo="${XDG_RUNTIME_DIR:-/tmp}/qs-ibus.fifo"
[ -p "$fifo" ] || mkfifo "$fifo"

emit() {
  local e
  e=$(ibus engine 2>/dev/null)
  case "$e" in
    rime)              printf '{"label":"中","class":"zh","tip":"Rime (pinyin)"}\n' ;;
    xkb:us:dvorak*)    printf '{"label":"EN","class":"en","tip":"English (Dvorak)"}\n' ;;
    xkb:us*)           printf '{"label":"EN","class":"en","tip":"English (US)"}\n' ;;
    ""|*"No engine"*)  printf '{"label":"--","class":"off","tip":"ibus not running"}\n' ;;
    *)                 printf '{"label":"IM","class":"other","tip":"%s"}\n' "$e" ;;
  esac
}

emit
# Open the FIFO read-write on our own fd so it never sees EOF between writers (a
# plain read-only open would make the loop spin once the last writer closes);
# re-emit on every signal, whatever byte it carries.
exec 3<>"$fifo"
while read -r _ <&3; do emit; done
