// One press of Ctrl+X, sent to the active window. Lives at the end of
// BottomDock, after the keyboard toggle and CopyKey; the dock sets its size.
//
// Cutting a selection on the tablet screens otherwise means bringing up the
// whole on-screen keyboard for one chord. Everything CopyKey.qml says about
// focus and send_shortcut holds here too: the dock takes no keyboard focus, and
// Hyprland resolves X against the keymap it sends with.

import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.services

Pill {
    id: root

    required property ZonePalette zone

    text: "󰆐"
    tooltip: "Press Ctrl+X in the active window"

    fg: root.zone.valid ? root.zone.fg : Appearance.peach
    color: root.zone.valid ? root.zone.pill : Appearance.tint(Appearance.peach)

    TapHandler {
        onTapped: Hyprland.dispatch('hl.dsp.send_shortcut({ mods = "CTRL", key = "X", window = "activewindow" })')
    }
}
