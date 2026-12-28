pragma ComponentBehavior: Bound

// Buttons for the special workspaces (the $mainMod+S / N / T scratchpads), shown
// on every monitor while the workspace exists, i.e. has been opened and still
// holds windows. The one currently open on this monitor is bold. Clicking
// toggles it on this monitor, same as the keybind; scrolling over the group
// steps through them (up -> previous, down -> next, no wrap). Each label is the
// letter of its keybind in hyprland.lua, not of the workspace name.
//
// The home entry in front of them is the normal workspace: clicking it, or
// scrolling up to it, closes whichever special workspace is open. It stays there
// while none is, so the bar does not shift under the cursor on the way back.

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
            label: "S"
        },
        {
            name: "special:background",
            label: "N"
        },
        {
            name: "special:background2",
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

    // Where the last dispatch is heading, until `shown` catches up. toggle_special
    // on the one already on screen closes it, so a fast wheel burst has to step
    // from the target, not from what the bar last saw. "" is the normal
    // workspace, undefined is nothing in flight; the timer only covers a toggle
    // that never lands.
    property var pending: undefined
    readonly property string current: pending ?? shown
    onShownChanged: {
        if (root.shown === root.pending)
            root.pending = undefined;
    }

    Timer {
        id: pendingTimeout
        interval: 500
        onTriggered: root.pending = undefined
    }

    // Switch this monitor to a special workspace, or to the normal one for "",
    // which is done by toggling the open one off.
    function go(name: string): void {
        const from = root.current;
        if (name === from)
            return;
        root.pending = name;
        pendingTimeout.restart();
        Hyprland.dispatch(`hl.dsp.workspace.toggle_special("${(name || from).replace("special:", "")}")`);
    }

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
            // Same as Workspaces.qml: up -> previous, no wrap. Home comes first.
            const names = ["", ...root.present.map(d => d.name)];
            const next = names.indexOf(root.current) + (event.angleDelta.y > 0 ? -1 : 1);
            if (next >= 0 && next < names.length)
                root.go(names[next]);
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Appearance.wsGap

        Repeater {
            model: [
                {
                    name: "",
                    label: "󰋜"
                },
                ...root.present
            ]

            delegate: Rectangle {
                id: btn

                required property var modelData
                readonly property bool home: modelData.name === ""
                readonly property bool active: root.shown === modelData.name

                implicitWidth: lbl.implicitWidth + 16
                implicitHeight: Appearance.pillHeight - 4
                radius: 8
                color: btn.active && !btn.home ? Appearance.tint(Appearance.mauve) : hov.hovered ? (root.zone.valid ? root.zone.pill : Appearance.surface0) : "transparent"

                Text {
                    id: lbl
                    anchors.centerIn: parent
                    text: btn.modelData.label
                    font.family: Appearance.fontFamily
                    font.pixelSize: Appearance.wsFontSize
                    font.bold: btn.active
                    renderType: Text.NativeRendering
                    color: {
                        // Mauve is for an open special workspace, so home does
                        // not take it, only the plain foreground.
                        if (btn.active && !btn.home)
                            return Appearance.mauve;
                        const lit = btn.active || hov.hovered;
                        if (root.zone.valid)
                            return lit ? root.zone.fg : root.zone.dim;
                        return lit ? Appearance.text : Appearance.subtext1;
                    }
                }

                HoverHandler {
                    id: hov
                }

                TapHandler {
                    onTapped: root.go(root.current === btn.modelData.name ? "" : btn.modelData.name)
                }
            }
        }
    }
}
