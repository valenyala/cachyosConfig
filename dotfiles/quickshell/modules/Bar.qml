// One monitor's bar: the strip itself, the overlay window its drawers and
// tooltips are drawn in, and the small amount of state the two share.
//
// ---------------------------------------------------------------------------
// Why the bar is on the `bottom` layer
// ---------------------------------------------------------------------------
// So a fullscreen window covers the bar instead of the other way round. Hyprland
// only hides top-layer surfaces from a fullscreen window by fading their alpha to
// 0 at the moment fullscreen is *entered*; a surface mapped after that comes up
// with alpha 1 and aboveFullscreen set, so any redraw of the bar while a game is
// fullscreen re-created it on top of the game, where it stayed until fullscreen
// was toggled again. On the bottom layer there is no such state to get wrong --
// the fullscreen window is simply painted over it. Nothing is lost the rest of
// the time: the bar is exclusive, so tiled windows are laid out below it anyway.
// The one difference is that a floating window dragged over the top strip covers
// the bar rather than sliding under it.
//
// Keyboard focus is `None`: nothing on the bar takes keyboard input, and letting
// a click grab focus onto the bar layer could race the volume module's
// `focuswindow` for the mixer -- a window only ever focused indirectly, via IPC,
// never by a direct click -- and clobber it, leaving Hyprland's active window on
// whatever had focus before the mixer opened. The close button's `killactive`
// then closed the wrong window.
//
// ---------------------------------------------------------------------------
// The drawers
// ---------------------------------------------------------------------------
// Three pills (CPU, clock, power) are handles: hovering one drops a panel under
// it. The panel is drawn in the overlay window at the bottom of this file, for
// the layering reason spelled out there.
//
// Both edges are debounced, but far less than eww needed. eww's drawer.sh used a
// 0.7s dwell and a 0.8s close grace, and the 0.8 was not a design choice: a pill
// whose label was re-polled (the clock every second, the CPU every four) dropped
// and regained GTK hover on its own with the cursor sitting perfectly still --
// measured at hover held ~1.09s, then a ~0.40s gap, over and over -- so a shorter
// grace let a spurious hover-lost close the drawer, and the dwell in front of the
// reopen meant it never settled. Redrawing a Text here does not touch hover, so
// that whole failure mode is gone, and only the two intentional delays are left:
// a dwell so a drawer does not flash up every time the cursor crosses the pills
// on its way to the tray, and a grace for crossing the gap between the pill and
// the drawer, which is hover-lost territory.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

Scope {
    id: root

    required property ShellScreen screen

    // screen goes null while a monitor is being torn down (e.g. sunshine's
    // virtual screen when a stream ends).
    readonly property string monitor: root.screen?.name ?? ""

    // --------------------------------------------------------------- colours
    // One palette per zone. wallcolors.sh samples the wallpaper separately under
    // each of the three groups, because a picture that is pitch dark under the
    // workspaces and blown out under the clock has no single answer.
    ZonePalette {
        id: zoneL
        source: Colors.zone(root.monitor, "l")
    }

    ZonePalette {
        id: zoneC
        source: Colors.zone(root.monitor, "c")
    }

    ZonePalette {
        id: zoneR
        source: Colors.zone(root.monitor, "r")
    }

    // ---------------------------------------------------------- drawer state
    property string hoveredDrawer: ""   // the handle or drawer under the cursor
    property string openDrawer: ""      // the one actually mapped
    property real drawerRight: 0        // window-x of the open drawer's right edge

    property Item drawerAnchorItem: null

    function setDrawerHover(id: string, on: bool, item: Item): void {
        if (on) {
            root.hoveredDrawer = id;
            if (item) {
                root.drawerAnchorItem = item;
                root.reposition();
            }
        } else if (root.hoveredDrawer === id) {
            root.hoveredDrawer = "";
        }
    }

    // Used by the power buttons, which are about to tear the session down and
    // should not leave a drawer hanging over the screen on the way out.
    function closeDrawer(): void {
        openTimer.stop();
        closeTimer.stop();
        root.hoveredDrawer = "";
        root.openDrawer = "";
    }

    onHoveredDrawerChanged: {
        if (root.hoveredDrawer === "") {
            openTimer.stop();
            closeTimer.restart();
        } else {
            closeTimer.stop();
            // Moving from one handle straight to another swaps immediately: the
            // dwell is there to ignore a cursor passing over the bar, and one that
            // has already opened a drawer is plainly not passing through.
            if (root.openDrawer === "")
                openTimer.restart();
            else
                root.openDrawer = root.hoveredDrawer;
        }
    }

    Timer {
        id: openTimer
        interval: 400
        onTriggered: if (root.hoveredDrawer !== "")
            root.openDrawer = root.hoveredDrawer
    }

    Timer {
        id: closeTimer
        interval: 250
        onTriggered: if (root.hoveredDrawer === "")
            root.openDrawer = ""
    }

    // --------------------------------------------------------------- tooltips
    property Item tooltipAnchorItem: null
    property string tooltipText: ""
    property real tooltipCenter: 0

    function setTooltip(item: Item, text: string): void {
        if (text === "") {
            // Only the item that put the tooltip up may take it down; a pill
            // handing hover to its neighbour must not clear the neighbour's.
            if (root.tooltipAnchorItem === item) {
                root.tooltipAnchorItem = null;
                root.tooltipText = "";
            }
            return;
        }
        root.tooltipAnchorItem = item;
        root.tooltipText = text;
        root.reposition();
    }

    // ------------------------------------------------------------- tray menu
    property real trayMenuX: 0

    function openTrayMenu(item: Item, menu: var): void {
        root.trayMenuX = item.mapToItem(null, item.width / 2, 0).x;
        overlay.showTrayMenu(menu);
    }

    // ------------------------------------------------------------ positioning
    // A drawer and a tooltip are anchored to a pill, and the pills move: the clock
    // changes width every second and shifts everything to its right along with it.
    // mapToItem is a function call, not a bindable property read, so it cannot be
    // left as a binding to re-evaluate itself -- hence a cheap re-read while
    // something is actually open, and nothing at all the rest of the time.
    function reposition(): void {
        if (root.drawerAnchorItem)
            root.drawerRight = root.drawerAnchorItem.mapToItem(null, root.drawerAnchorItem.width, 0).x;
        if (root.tooltipAnchorItem)
            root.tooltipCenter = root.tooltipAnchorItem.mapToItem(null, root.tooltipAnchorItem.width / 2, 0).x;
    }

    Timer {
        interval: 200
        repeat: true
        running: root.openDrawer !== "" || root.tooltipText !== ""
        onTriggered: root.reposition()
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    // ------------------------------------------------------------------- bar
    PanelWindow {
        id: bar

        screen: root.screen
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "quickshell:bar"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors {
            top: true
            left: true
            right: true
        }

        implicitHeight: Appearance.barHeight

        Item {
            anchors.fill: parent
            anchors.leftMargin: Appearance.barPadding
            anchors.rightMargin: Appearance.barPadding

            // -------------------------------------------------------- zone-l
            RowLayout {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Appearance.pillGap

                SpecialWorkspaces {
                    monitor: root.monitor
                    zone: zoneL
                }

                Workspaces {
                    monitor: root.monitor
                    zone: zoneL
                }
            }

            // -------------------------------------------------------- zone-c
            // Anchored to the centre rather than laid out as a centerbox's middle
            // child. The title is capped at 30 characters, so the centre group
            // cannot grow into either side group the way an uncapped one could.
            RowLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                WindowTitle {
                    bar: root
                    zone: zoneC
                }
            }

            // -------------------------------------------------------- zone-r
            RowLayout {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Appearance.pillGap

                StatusPill {
                    bar: root
                    zone: zoneR
                    accent: Appearance.green
                    toggle: "wayvnc-toggle"
                    text: VirtualScreens.vncText
                    tooltip: VirtualScreens.vncTooltip
                }

                StatusPill {
                    bar: root
                    zone: zoneR
                    accent: Appearance.sky
                    toggle: "sunshine-kick"
                    text: VirtualScreens.sunshineText
                    tooltip: VirtualScreens.sunshineTooltip
                }

                Volume {
                    bar: root
                    zone: zoneR
                }

                // The CPU pill is the hardware drawer's handle: GPU, RAM and the
                // network link drop out from under it.
                Pill {
                    bar: root
                    drawerId: "hw"
                    text: `󰻠 ${SysInfo.cpu}%`
                    fg: zoneR.valid ? zoneR.fg : Appearance.mauve
                    color: zoneR.valid ? zoneR.pill : Appearance.tint(Appearance.mauve)
                }

                // The clock is the calendar drawer's handle.
                Pill {
                    bar: root
                    drawerId: "cal"
                    bold: true
                    text: Qt.formatDateTime(clock.date, "ddd, dd/MM/yyyy HH:mm:ss")
                    fg: zoneR.valid ? zoneR.fg : Appearance.blue
                    color: zoneR.valid ? zoneR.pill : Appearance.tint(Appearance.blue)
                }

                // Hidden entirely when it has nothing to show -- an empty Row would
                // still take its pillGap from the layout on either side.
                Tray {
                    bar: root
                    zone: zoneR
                }

                LanguageBadge {
                    bar: root
                    zone: zoneR
                }

                // The power pill has no click action of its own; hovering it drops
                // the list of power options under the bar.
                Pill {
                    bar: root
                    drawerId: "pwr"
                    text: "󰐥"
                    fg: zoneR.valid ? zoneR.fg : Appearance.red
                    color: zoneR.valid ? zoneR.pill : Appearance.tint(Appearance.red)
                }
            }
        }
    }

    // --------------------------------------------------------------- overlay
    DrawerLayer {
        id: overlay
        screen: root.screen
        bar: root
        zone: zoneR
    }

    // ------------------------------------------------------------ bottom dock
    // The on-screen keyboard toggle, Ctrl+C and Ctrl+X, revealed from the
    // bottom edge.
    BottomDock {
        screen: root.screen
        monitor: root.monitor
    }
}
