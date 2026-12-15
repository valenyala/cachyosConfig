// One press of Ctrl+C, sent to the active window. Lives in BottomDock, which
// also sets its size.
//
// A companion to KeyboardToggle for the tablet screens, where the only input is
// a finger: copying a selection should not need the whole on-screen keyboard
// brought up for one chord.
//
// The active window is still the one that had focus before the click -- the dock
// takes no keyboard focus, so tapping it does not move focus onto the dock.
//
// send_shortcut rather than wtype, for the reason hyprland.lua gives at its
// mouse-button binds: Hyprland resolves the keysym against the keymap it is
// about to send with, so this is C under any layout or ibus engine, and no
// keymap of wtype's gets broadcast to every client along the way.

import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.services

Pill {
    id: root

    required property ZonePalette zone

    text: "󰆏"
    tooltip: "Press Ctrl+C in the active window"

    fg: root.zone.valid ? root.zone.fg : Appearance.blue
    color: root.zone.valid ? root.zone.pill : Appearance.tint(Appearance.blue)

    TapHandler {
        onTapped: Hyprland.dispatch('hl.dsp.send_shortcut({ mods = "CTRL", key = "C", window = "activewindow" })')
    }
}
