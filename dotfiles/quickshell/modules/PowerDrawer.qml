pragma ComponentBehavior: Bound

// The power drawer's contents: one button per action, stacked under the power
// pill.
//
// Each closes the drawer before running its command -- it is about to be torn
// down anyway (suspend/hibernate freeze it mid-fade, shutdown/reboot kill it
// outright), and closing first avoids leaving a drawer hanging over a screen
// that is about to be handed to the lock screen.
//
// The hover invert is new only in the sense that it now survives a generated
// palette: eww.scss gave every one of these a `:hover` rule, but the generated
// `.mon-X .zone-r .mod` selector outranked all four, so with wallpaper colours up
// -- which is nearly always -- they did not visibly hover at all. Here hover
// inverts to the palette's own on/fg pair, the same way the tray icons do.

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services

ColumnLayout {
    id: root

    required property var bar
    required property ZonePalette zone

    spacing: 2

    component PowerButton: Pill {
        id: button

        required property color accent      // the Catppuccin fallback colour
        required property var action        // argv, run detached

        Layout.fillWidth: true
        bar: root.bar

        readonly property color inverted: root.zone.valid ? root.zone.on : Appearance.crust
        readonly property color base: root.zone.valid ? root.zone.fg : button.accent

        fg: button.hovered ? button.inverted : button.base
        color: {
            if (button.hovered)
                return button.base;
            return root.zone.valid ? root.zone.panel : Appearance.solid(button.accent);
        }

        TapHandler {
            onTapped: {
                root.bar.closeDrawer();
                Quickshell.execDetached(button.action);
            }
        }
    }

    PowerButton {
        text: "󰒲 Suspend"
        accent: Appearance.lavender
        action: ["systemctl", "suspend"]
    }

    PowerButton {
        text: "󰋊 Hibernate"
        accent: Appearance.sky
        action: ["systemctl", "hibernate"]
    }

    // Ends the Hyprland session and drops back to the greeter. `hyprctl eval`,
    // not `hyprctl dispatch exit` -- hyprland.lua runs the non-legacy parser,
    // where the legacy dispatch syntax is a parse error.
    PowerButton {
        text: "󰍃 Logout"
        accent: Appearance.peach
        action: ["hyprctl", "eval", "hl.dispatch(hl.dsp.exit())"]
    }

    PowerButton {
        text: "󰜉 Reboot"
        accent: Appearance.yellow
        action: ["systemctl", "reboot"]
    }

    PowerButton {
        text: "󰐥 Shutdown"
        accent: Appearance.red
        action: ["systemctl", "poweroff"]
    }
}
