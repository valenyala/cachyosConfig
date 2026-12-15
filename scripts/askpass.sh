#!/usr/bin/env bash
# SUDO_ASKPASS helper: prompt for a password in a wofi popup.
#
# Replaces /usr/local/bin/wofi-askpass.sh, a Manjaro-era path that never
# existed under Nix -- see the note this removes from INSTALL.md.
#
# Only reached when sudo has no terminal to prompt on: a Hyprland keybind, a
# script run from a GUI launcher, `sudo -A`. Interactive `sudo` in a terminal
# still prompts on the tty and never runs this.
#
# The contract is narrow: print the password on stdout and nothing else, so
# every diagnostic here goes to stderr. sudo reads one line and treats an empty
# result as a refusal, which is what cancelling the popup produces.

# sudo passes its prompt as $1; it is empty for `sudo -A` with a cached prompt.
prompt="${1:-Password:}"

# </dev/null because dmenu mode otherwise blocks waiting on a list that is
# never coming -- the typed line is the whole point, not a selection.
exec wofi --dmenu --password --prompt "$prompt" --lines 1 --width 400 </dev/null
