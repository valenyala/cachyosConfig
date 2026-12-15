pragma ComponentBehavior: Bound

// Only the workspaces living on this bar's monitor are shown -- Waybar's
// all-outputs:false, which eww reproduced by filtering on a connector name passed
// in at `eww open`. Here the monitor comes from the bar's own ShellScreen, so
// there is nothing to pass and nothing to keep in sync.
//
// Scrolling the group walks this monitor's workspaces only, and stops at both
// ends rather than wrapping. `up` goes to the *lower* id, which is deliberately
// the other way round from the keybind in hyprland.lua ($mainMod+mouse_up ->
// `workspace, e+1`) and from the on-scroll-up the Waybar module had, so do not
// "fix" it back to match them. The reason not to use Hyprland's own `workspace
// e+1` is unchanged too: it walks every existing workspace regardless of which
// screen it is on, and wraps at the ends, which would move focus to a screen the
// cursor is not on.
//
// The whole group carries the scroll, not each button, so it works over the gaps
// between them as well as over a button.

import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.services

Rectangle {
    id: root

    required property string monitor
    required property ZonePalette zone

    readonly property var list: Hyprland.workspaces.values.filter(w => w.monitor?.name === root.monitor && w.id > 0).sort((a, b) => a.id - b.id)

    color: root.zone.valid ? root.zone.center : Appearance.tint(Appearance.surface0)
    radius: Appearance.pillRadius
    // eww: `.workspaces { padding: 2px 6px }` -- the horizontal half of it. The
    // height is the shared pill height instead, so the group lines up with the
    // pills in the other zones rather than standing 8px taller than all of them.
    implicitWidth: row.implicitWidth + 12
    implicitHeight: Appearance.pillHeight

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Appearance.wsGap

        Repeater {
            model: root.list

            delegate: Rectangle {
                id: ws

                required property var modelData
                readonly property bool active: modelData.active

                // eww: `.ws { padding: 2px 8px; margin: 2px; border-radius: 8px }`.
                // Only the width still follows the label: at 20px its line box is
                // 27px, as tall as the whole pill, so a height derived from it
                // leaves the group nowhere to put its own 2px of padding. The
                // digits themselves ink about half that, so a hover highlight
                // inset from the group still sits comfortably around them.
                implicitWidth: wsLabel.implicitWidth + 16
                implicitHeight: Appearance.pillHeight - 4
                radius: 8

                color: {
                    if (!wsHover.hovered)
                        return "transparent";
                    return root.zone.valid ? root.zone.pill : Appearance.surface0;
                }

                Text {
                    id: wsLabel
                    anchors.centerIn: parent
                    text: ws.modelData.id
                    font.family: Appearance.fontFamily
                    font.pixelSize: Appearance.wsFontSize
                    font.bold: ws.active
                    renderType: Text.NativeRendering

                    color: {
                        if (root.zone.valid)
                            return (ws.active || wsHover.hovered) ? root.zone.fg : root.zone.dim;
                        if (ws.active)
                            return Appearance.mauve;
                        return wsHover.hovered ? Appearance.text : Appearance.subtext1;
                    }
                }

                HoverHandler {
                    id: wsHover
                }

                TapHandler {
                    onTapped: ws.modelData.activate()
                }
            }
        }
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

        onWheel: event => {
            const ids = root.list;
            if (ids.length === 0)
                return;
            const current = ids.findIndex(w => w.active);
            if (current < 0)
                return;
            // Scroll up -> the lower id. No wrap: at either end of this monitor's
            // list there is simply nothing to go to.
            const next = current + (event.angleDelta.y > 0 ? -1 : 1);
            if (next >= 0 && next < ids.length)
                ids[next].activate();
        }
    }
}
