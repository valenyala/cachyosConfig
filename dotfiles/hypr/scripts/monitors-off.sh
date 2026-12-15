#!/usr/bin/env bash
# Close (turn off) every monitor via DPMS. Bound to SUPER+A.
# Wake them again with SUPER+O (monitors-on.sh), or any key press / mouse move
# (key_press_enables_dpms / mouse_move_enables_dpms in hyprland.conf).
#
# The wake-on-key that makes this comfortable is also what made it useless. In
# Hyprland's InputManager (setupKeyboard) both the key and the modifiers
# listener end with the same three lines:
#
#     if (PKEEB->m_enabled && *PDPMS && !g_pCompositor->m_dpmsStateOn)
#         Config::Actions::dpms(TOGGLE_ACTION_ENABLE, ...);
#
# with no test for press versus release. So finishing the chord re-lit the
# screens: `dpms off` landed a few milliseconds after the keybind fired, and
# then letting go of A and of SUPER each delivered an event that turned them
# straight back on. Firing on release (bindr) only narrowed that gap -- the
# modifier is still held when A comes up, and its release is still on its way.
#
# So take the wake path out for as long as the chord could plausibly still be
# held, blank, and put it back. Only the keyboard half is suspended:
# mouse_move_enables_dpms keeps working the whole time, which is also the way
# out if this script dies between the two keywords and the trap never runs.

# Belt and braces: an interrupted run must not leave the keyboard unable to
# wake the screens. `hyprctl reload` would also undo it, but nothing prompts you
# to run that when you cannot see anything.
restore() {
    hyprctl eval 'hl.config({ misc = { key_press_enables_dpms = true } })' >/dev/null
}
trap restore EXIT INT TERM HUP

hyprctl eval 'hl.config({ misc = { key_press_enables_dpms = false } })' >/dev/null

# dpms-set.sh, not a bare dispatch: `hl.dsp.dpms(...)` ignores its arguments
# and is really just `dpms toggle` (see its comment), so it takes reading the
# current state to know whether a toggle is the right way round. No --relink:
# there is nothing to re-commit on the way down.
~/.config/hypr/scripts/dpms-set.sh off

# Long enough to outlast a held SUPER, short enough that the keyboard is a way
# back in again almost immediately.
sleep 2
