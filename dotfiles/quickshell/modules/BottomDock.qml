// The bottom dock: the on-screen keyboard toggle, Ctrl+C and Ctrl+X, kept out of
// sight until the cursor rests on the bottom edge of the screen.
//
// One per bar (see Bar.qml), so one per monitor, and like DrawerLayer it is an
// overlay window whose input region is only the part that is actually there.
// While the dock is hidden that is a 3px strip along the bottom edge -- the one
// sliver of every screen this takes from the windows under it.
//
// Hovering the strip slides the dock up after a short dwell, so a cursor merely
// crossing the edge -- into the virtual-screen row under HDMI-A-1, say -- does
// not flash it. It goes away again a little after the cursor leaves both.
//
// Two states override the hover:
//
//   keyboard up on this monitor   the dock stays out. Its toggle is the way to
//                                 close the keyboard, and cut and copy are
//                                 wanted most while typing on it.
//   fullscreen window             the whole window is unmapped. An overlay
//                                 surface is drawn above fullscreen, and a game
//                                 should keep its bottom edge.
//
// Sits *above* the keyboard rather than on top of it, with nothing measured
// here: exclusionMode Normal with a zone of 0 has Hyprland place the dock inside
// the usable area, which wvkbd's exclusive zone has already shrunk.
//
// The checked-in palette, not a wallpaper-derived one: wallcolors.sh samples
// only the bar's strip at the top of the screen, so it has nothing to say about
// what is behind the bottom edge.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services

PanelWindow {
    id: root

    required property string monitor

    readonly property bool keyboardHere: Keyboard.output === root.monitor
    readonly property bool hovered: stripHover.hovered || dockHover.hovered
    property bool revealed: false
    readonly property bool shown: root.revealed || root.keyboardHere

    // The dock is keyHeight + topPadding = 10px tall. hyprland.lua's bottom
    // gaps_out is the same 10, so tiled windows end where the dock begins --
    // change the two together.
    readonly property int keyHeight: 9
    readonly property int topPadding: 1
    readonly property int keyFontSize: 8
    readonly property int keyHPadding: 24
    readonly property int margin: 8

    // Never valid, so every pill falls back to their Catppuccin colours.
    readonly property ZonePalette fixedPalette: ZonePalette {}

    // Looked up by name rather than with monitorFor(root.screen): reading the
    // window's own `screen` from its `visible` is a binding loop.
    readonly property HyprlandMonitor hyprMonitor: Hyprland.monitors.values.find(m => m.name === root.monitor) ?? null

    // Only a real fullscreen window (Hyprland's mode 2) hides the dock.
    // hasFullscreen alone is not enough: Hyprland sets it for a *maximized*
    // window too (mode 1), and leaving a browser's fullscreen often drops the
    // window back to maximized -- which left the dock unmapped on a screen with
    // nothing covering its bottom edge.
    readonly property bool fullscreenHere: {
        const ws = root.hyprMonitor?.activeWorkspace;
        if (!(ws?.hasFullscreen ?? false))
            return false;
        return ws.toplevels.values.some(t => (t.lastIpcObject?.fullscreen ?? 0) === 2);
    }

    visible: !root.fullscreenHere

    // A toplevel's lastIpcObject is only as fresh as the last refresh, and
    // nothing refreshes it on a fullscreen change by itself.
    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name === "fullscreen")
                Hyprland.refreshToplevels();
        }
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:dock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0

    implicitHeight: dock.implicitHeight
    color: "transparent"

    // The strip always, the dock only while it is out. The strip has to stay in
    // even then: dropping it would send the cursor resting on the edge a leave,
    // the dock would close under it, and the strip would open it again.
    mask: Region {
        item: strip

        Region {
            item: root.shown ? dock : null
        }
    }

    onHoveredChanged: {
        if (root.hovered) {
            closeTimer.stop();
            if (!root.revealed)
                openTimer.restart();
        } else {
            openTimer.stop();
            closeTimer.restart();
        }
    }

    Timer {
        id: openTimer
        interval: 250
        onTriggered: if (root.hovered)
            root.revealed = true
    }

    Timer {
        id: closeTimer
        interval: 600
        onTriggered: if (!root.hovered)
            root.revealed = false
    }

    Item {
        id: strip

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 3

        HoverHandler {
            id: stripHover
        }
    }

    // Nearly the full width of the screen: the keyboard toggle at the left end,
    // then Ctrl+C and Ctrl+X splitting everything else evenly, so either can be
    // hit without aiming.
    Rectangle {
        id: dock

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.margin
        anchors.rightMargin: root.margin
        // Slid below the window's bottom edge, which clips it, while hidden.
        y: root.shown ? 0 : root.height
        Behavior on y {
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }

        // Padding above and at the sides only: the pills sit flush on the
        // bottom edge of the screen.
        implicitHeight: root.keyHeight + root.topPadding

        radius: Appearance.pillRadius
        // Square where it meets the screen edge.
        bottomLeftRadius: 0
        bottomRightRadius: 0
        color: Qt.rgba(Appearance.base.r, Appearance.base.g, Appearance.base.b, 0.92)
        border.width: 1
        border.color: Appearance.surface0

        HoverHandler {
            id: dockHover
        }

        RowLayout {
            id: keys

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.topPadding
            anchors.rightMargin: root.topPadding
            spacing: Appearance.pillGap

            KeyboardToggle {
                id: toggle
                monitor: root.monitor
                zone: root.fixedPalette
                implicitHeight: root.keyHeight
                fontSize: root.keyFontSize
                hPadding: root.keyHPadding
            }

            // Half of what is left after the toggle; Ctrl+X fills the rest.
            CopyKey {
                Layout.preferredWidth: (keys.width - toggle.width - keys.spacing * 2) / 2
                zone: root.fixedPalette
                implicitHeight: root.keyHeight
                fontSize: root.keyFontSize
                hPadding: root.keyHPadding
            }

            CutKey {
                Layout.fillWidth: true
                zone: root.fixedPalette
                implicitHeight: root.keyHeight
                fontSize: root.keyFontSize
                hPadding: root.keyHPadding
            }
        }
    }
}
