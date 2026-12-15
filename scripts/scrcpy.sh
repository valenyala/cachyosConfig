#!/usr/bin/env bash
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "usage: $(basename "$0") <adb-port>" >&2
  exit 1
fi

ipPort="192.168.1.8:$1"
adb connect "$ipPort"
scrcpy -s "$ipPort"
