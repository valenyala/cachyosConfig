pragma ComponentBehavior: Bound

// Buttons for the special workspaces (the $mainMod+S / N / T scratchpads), shown
// on every monitor while the workspace exists, i.e. has been opened and still
// holds windows. The one currently open on this monitor is bold. Clicking
// toggles it on this monitor, same as the keybind; scrolling over the group
// steps through them (up -> previous, down -> next, no wrap). Each label is the
// letter of its keybind in hyprland.lua, not of the workspace name.

import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.services

Rectangle {
    id: root

    required property string monitor
    required property ZonePalette zone

    readonly property var defs: [
        {
            name: "special:terminal",
            toggle: "terminal",
            label: "S"
        },
        {
            name: "special:background",
            toggle: "background",
            label: "N"
        },
        {
            name: "special:background2",
            toggle: "background2",
            label: "T"
        }
    ]

    readonly property var present: defs.filter(d => Hyprland.workspaces.values.some(w => w.name === d.name))
    // lastIpcObject is a snapshot that Quickshell does not refresh when a special
    // workspace opens or closes, nor on a config reload, so it is refreshed once
    // here and only supplies the starting state. After that the `activespecial`
    // event is the source: "<name>,<monitor>", with an empty name on close.
    property var shownByEvent: undefined
    readonly property string shown: shownByEvent ?? Hyprland.monitors.values.find(m => m.name === root.monitor)?.lastIpcObject?.specialWorkspace?.name ?? ""

    property string pending: ""
    onShownChanged: root.pending = ""

    Component.onCompleted: Hyprland.refreshMonitors()

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name !== "activespecial")
                return;
            const [name, monitor] = event.parse(2);
            if (monitor === root.monitor)
                root.shownByEvent = name;
        }
    }

    visible: root.present.length > 0
    color: root.zone.valid ? root.zone.center : Appearance.tint(Appearance.surface0)
    radius: Appearance.pillRadius
    implicitWidth: row.implicitWidth + 12
    implicitHeight: Appearance.pillHeight

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad

        onWheel: event => {
            const list = root.present;
            if (list.length === 0)
                return;
            const up = event.angleDelta.y > 0;
            const current = list.findIndex(d => d.name === (root.pending || root.shown));
            // Nothing open yet: scroll up starts at the first, down at the last.
            // Otherwise step like Workspaces.qml: up -> previous, no wrap.
            const next = current < 0 ? (up ? 0 : list.length - 1) : current + (up ? -1 : 1);
            if (next < 0 || next >= list.length)
                return;
            // toggle_special on the one already on screen would close it, so
            // remember the target until `shown` catches up (a fast wheel burst
            // otherwise re-toggles it off before the bar sees the change).
            root.pending = list[next].name;
            Hyprland.dispatch(`hl.dsp.workspace.toggle_special("${list[next].toggle}")`);
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Appearance.wsGap

        Repeater {
            model: root.present

            delegate: Rectangle {
                id: btn

                required property var modelData
                readonly property bool active: root.shown === modelData.name

                implicitWidth: lbl.implicitWidth + 16
                implicitHeight: Appearance.pillHeight - 4
                radius: 8
                color: btn.active ? Appearance.tint(Appearance.mauve) : hov.hovered ? (root.zone.valid ? root.zone.pill : Appearance.surface0) : "transparent"

                Text {
                    id: lbl
                    anchors.centerIn: parent
                    text: btn.modelData.label
                    font.family: Appearance.fontFamily
                    font.pixelSize: Appearance.wsFontSize
                    font.bold: btn.active
                    renderType: Text.NativeRendering
                    color: {
                        if (btn.active)
                            return Appearance.mauve;
                        if (root.zone.valid)
                            return hov.hovered ? root.zone.fg : root.zone.dim;
                        return hov.hovered ? Appearance.text : Appearance.subtext1;
                    }
                }

                HoverHandler {
                    id: hov
                }

                TapHandler {
                    onTapped: Hyprland.dispatch(`hl.dsp.workspace.toggle_special("${btn.modelData.toggle}")`)
                }
            }
        }
    }
}
