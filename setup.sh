#!/usr/bin/env bash
# Top-level entrypoint for ~/.config/cachyos
# Usage:
#   sudo ./setup.sh system          # Run all system/00..08 modules (as root)
#   ./setup.sh user                 # Run all user/00..05 modules (as regular user)
#   ./setup.sh all                  # Run system (via sudo) then user
#   ./setup.sh list                 # List available individual modules
#   [sudo] ./setup.sh <module>      # Run one module, e.g. system/04-greeter.sh or user/03-dotfiles.sh
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export REPO_DIR

usage() {
  cat <<'EOF'
usage: setup.sh <command>

Commands:
  system              Run all system setup modules (requires root / sudo)
  user                Run all user setup modules (run as your regular user — includes AUR/paru)
  all                 Run system (via sudo) followed by user
  list                List all system/ and user/ modules
  <module-path>       Run a single module script (e.g. system/04-greeter.sh or user/03-dotfiles.sh)
EOF
}

run_system() {
  if [ "$(id -u)" -ne 0 ]; then
    echo "error: 'setup.sh system' must be run as root (use: sudo $0 system)" >&2
    exit 1
  fi
  for script in "$REPO_DIR"/system/[0-9][0-9]-*.sh; do
    echo "==================================================================="
    echo "==> [system] $(basename "$script")"
    echo "==================================================================="
    bash "$script"
  done
}

run_user() {
  if [ "$(id -u)" -eq 0 ]; then
    echo "error: 'setup.sh user' must be run as your regular user, not root" >&2
    exit 1
  fi
  for script in "$REPO_DIR"/user/[0-9][0-9]-*.sh; do
    echo "==================================================================="
    echo "==> [user] $(basename "$script")"
    echo "==================================================================="
    bash "$script"
  done
}

case "${1:-}" in
  system)
    run_system
    ;;
  user)
    run_user
    ;;
  all)
    if [ "$(id -u)" -eq 0 ]; then
      echo "error: run 'setup.sh all' as your regular user (it invokes sudo for the system phase)" >&2
      exit 1
    fi
    sudo "$0" system
    run_user
    ;;
  list)
    echo "System modules (run with sudo):"
    for s in "$REPO_DIR"/system/[0-9][0-9]-*.sh; do echo "  system/$(basename "$s")"; done
    echo
    echo "User modules (run as regular user):"
    for s in "$REPO_DIR"/user/[0-9][0-9]-*.sh; do echo "  user/$(basename "$s")"; done
    ;;
  -h|--help|"")
    usage
    [ -n "${1:-}" ] && exit 0 || exit 1
    ;;
  *)
    target="$1"
    if [ -f "$REPO_DIR/$target" ]; then
      exec bash "$REPO_DIR/$target"
    elif [ -f "$target" ]; then
      exec bash "$target"
    else
      echo "error: unknown command or module '$target'" >&2
      usage >&2
      exit 1
    fi
    ;;
esac
