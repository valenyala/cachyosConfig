#!/usr/bin/env bash
# Force every monitor's DPMS state to $1 (on/off). With --relink, additionally
# recover a monitor that Hyprland believes is awake but which is actually dark.
#
# Usage: dpms-set.sh on|off [--relink]
#
# `hyprctl eval 'hl.dispatch(hl.dsp.dpms("on"))'` -- the only way left to
# dispatch dpms since Hyprland 0.55 dropped the legacy `dispatch dpms,on`
# socket syntax in favour of routing everything through the Lua evaluator --
# ignores its arguments entirely. Not just the "on"/"off" keyword and the
# optional monitor name: passing nothing at all, or a garbage string, behaves
# identically. Every form is `dpms toggle` across all outputs at once,
# confirmed against 0.55.4 by dispatching each in turn and watching all three
# monitors flip every single time:
#
#     dpms("on")   3 -> 0      dpms("toggle")    3 -> 0
#     dpms("on")   0 -> 3      dpms("garbage")   0 -> 3
#     dpms("off")  3 -> 0      dpms()            3 -> 0
#     dpms("off")  0 -> 3      dpms("on","DP-1") 0 -> 3
#
# So the keyword has to be honoured here instead: read the current aggregate
# state, and toggle only when it already disagrees with the target.
#
# --relink is the separate, rarer problem, and deliberately opt-in: a monitor
# switched off at its own power button leaves Hyprland's dpmsStatus reading 1
# with the panel dark (exactly what nixos/monitors.nix pins DP-1's connector
# for -- a sleeping DisplayPort sink must not be mistaken for an unplug, so
# Hyprland is never told). No dispatch helps there, because as far as Hyprland
# is concerned there is nothing to do. Only re-committing the output re-runs
# the modeset and re-trains the link, and an off->on cycle is what does that.
#
# It is opt-in because the cycle is actively harmful on an ordinary wake. In
# Hyprland's InputManager the wake-on-input path is
#
#     if (PKEEB->m_enabled && *PDPMS && !g_pCompositor->m_dpmsStateOn)
#         Config::Actions::dpms(TOGGLE_ACTION_ENABLE, ...);
#
# -- it fires whenever the flag is off. During the cycle's one dark second the
# flag *is* off, so any key or mouse event arriving in that window makes
# Hyprland turn DPMS back on underneath us, and our closing toggle then turns
# it off for real. That is not a rare race: the input that prompted the wake
# is still arriving. So the cycle suspends both wake paths for its duration,
# and hypridle's idle-wake does not ask for it at all -- see hypridle.conf.
#
# dpms, deliberately, and never `monitor,disable`: the cycle has to leave the
# wl_output alive. Destroying it is what kills clients holding stale proxies
# (see nixos/monitors.nix, and the warning in toggleRightMonitor.sh).
set -eu

target=${1:?usage: dpms-set.sh on|off [--relink]}
relink=${2:-}

state() {
    hyprctl monitors 2>/dev/null | awk '
        /dpmsStatus:/ { n++; if ($2 == 1) on++ }
        END { if (n == 0) print "unknown"; else if (on == n) print "on"; else if (on == 0) print "off"; else print "mixed" }
    '
}

toggle() { hyprctl eval 'hl.dispatch(hl.dsp.dpms("toggle"))' >/dev/null; }

wake_paths() {
    hyprctl eval "hl.config({ misc = { key_press_enables_dpms = $1, mouse_move_enables_dpms = $1 } })" >/dev/null
}

# Retry rather than read once. On the after_sleep path this can land before
# Hyprland is answering on its socket again, and a single miss would mean the
# wake never happens at all -- five seconds is far longer than a resume has
# ever taken to start replying. On every other path the first read succeeds
# and this costs nothing.
current=unknown
for _ in $(seq 1 10); do
    current=$(state)
    [ "$current" != "unknown" ] && break
    sleep 0.5
done

# A toggle is unconditional, so guessing from a state we could not read would
# be as likely to blank the screens as to fix them. Do nothing instead.
[ "$current" = "unknown" ] && { echo "dpms-set: cannot read monitor state" >&2; exit 1; }

if [ "$current" != "$target" ]; then
    toggle
    exit 0
fi

# Already where we were asked to be. Nothing to do unless this is the liar
# case and the caller explicitly wants the output re-committed.
[ "$target" = "on" ] && [ "$relink" = "--relink" ] || exit 0

# Belt and braces: an interrupted cycle must not leave the wake paths off,
# which would strand a dark screen with no way back in short of a tty.
trap 'wake_paths true' EXIT INT TERM HUP
wake_paths false

# 1s is enough for the sink to notice the link drop on the way down; less than
# that and some panels sleep straight through the cycle.
toggle
sleep 1
toggle
